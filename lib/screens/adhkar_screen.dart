import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/adhkar_data.dart';

class AdhkarScreen extends StatefulWidget {
  const AdhkarScreen({super.key});

  @override
  State<AdhkarScreen> createState() => _AdhkarScreenState();
}

class _AdhkarScreenState extends State<AdhkarScreen> {
  static const Color _primaryGreen = Color(0xFF10533F);
  static const Color _lightGreen = Color(0xFFEAF4EF);
  static const Color _pageBackground = Color(0xFFF7F9F7);

  final Map<String, int> _counts = <String, int>{};
  String? _selectedCategoryId;
  bool _isLoading = true;
  bool _isResettingCategory = false;
  String? _loadError;

  /// تسلسل عمليات الحفظ حتى لا تتداخل الكتابات على SharedPreferences.
  Future<void> _saveQueue = Future<void>.value();

  AdhkarCategory? get _selectedCategory {
    if (adhkarCategories.isEmpty) return null;
    for (final category in adhkarCategories) {
      if (category.id == _selectedCategoryId) return category;
    }
    return adhkarCategories.first;
  }

  @override
  void initState() {
    super.initState();
    if (adhkarCategories.isNotEmpty) {
      _selectedCategoryId = adhkarCategories.first.id;
    }
    _loadCounts();
  }

  Future<void> _loadCounts() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _loadError = null;
      });
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final loadedCounts = <String, int>{};

      for (final category in adhkarCategories) {
        for (final item in category.items) {
          final savedValue = prefs.getInt(_storageKey(item.id));
          loadedCounts[item.id] = savedValue != null && savedValue >= 0
              ? savedValue
              : 0;
        }
      }

      if (!mounted) return;
      setState(() {
        _counts
          ..clear()
          ..addAll(loadedCounts);
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'تعذر تحميل العدادات المحفوظة. تحقق من مساحة التخزين ثم أعد المحاولة.';
      });
    }
  }

  String _storageKey(String id) => 'dhikr_$id';

  Future<bool> _persistCount(String id, int value) async {
    final completer = Completer<bool>();

    _saveQueue = _saveQueue.catchError((Object _) {}).then((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final saved = await prefs.setInt(_storageKey(id), value);
        if (!completer.isCompleted) completer.complete(saved);
      } catch (error, stackTrace) {
        if (!completer.isCompleted) {
          completer.completeError(error, stackTrace);
        }
      }
    });

    try {
      return await completer.future;
    } catch (_) {
      return false;
    }
  }

  int _countFor(DhikrItem item) => _counts[item.id] ?? 0;

  bool _isCompleted(DhikrItem item) {
    if (!item.hasFixedRepetitions) return false;
    return _countFor(item) >= item.repetitions;
  }

  Future<void> _increment(DhikrItem item) async {
    final current = _countFor(item);
    if (item.hasFixedRepetitions && current >= item.repetitions) return;
    if (current >= 0x7fffffffffffffff) {
      _showMessage('وصل العداد إلى الحد الأقصى الذي يدعمه الجهاز.');
      return;
    }

    final nextValue = current + 1;
    setState(() => _counts[item.id] = nextValue);

    final saved = await _persistCount(item.id, nextValue);
    if (!mounted) return;

    if (!saved) {
      setState(() => _counts[item.id] = current);
      _showMessage('لم يتم حفظ العداد. حاول مرة أخرى.');
      return;
    }

    if (item.hasFixedRepetitions && nextValue == item.repetitions) {
      _showMessage('أحسنت، اكتمل العدد المحدد لهذا الذكر.');
    }
  }

  Future<void> _resetItem(DhikrItem item) async {
    final previousValue = _countFor(item);
    if (previousValue == 0) return;

    setState(() => _counts[item.id] = 0);
    final saved = await _persistCount(item.id, 0);
    if (!mounted) return;

    if (!saved) {
      setState(() => _counts[item.id] = previousValue);
      _showMessage('تعذر تصفير العداد وحفظ التغيير.');
      return;
    }
    _showMessage('تم تصفير العداد.');
  }

  Future<void> _resetCategory() async {
    final category = _selectedCategory;
    if (category == null || _isResettingCategory) return;

    final shouldReset = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تصفير عدادات القسم'),
        content: Text('هل تريد تصفير جميع عدادات «${category.title}»؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('تصفير'),
          ),
        ],
      ),
    );

    if (shouldReset != true || !mounted) return;

    final previousValues = <String, int>{
      for (final item in category.items) item.id: _countFor(item),
    };

    setState(() {
      _isResettingCategory = true;
      for (final item in category.items) {
        _counts[item.id] = 0;
      }
    });

    var allSaved = true;
    for (final item in category.items) {
      final saved = await _persistCount(item.id, 0);
      if (!saved) allSaved = false;
    }

    if (!mounted) return;
    if (!allSaved) {
      // محاولة إعادة القيم القديمة إلى التخزين حتى لا تختلف الشاشة عن البيانات المحفوظة.
      for (final item in category.items) {
        final oldValue = previousValues[item.id] ?? 0;
        await _persistCount(item.id, oldValue);
      }
    }

    if (!mounted) return;
    setState(() {
      _isResettingCategory = false;
      if (!allSaved) _counts.addAll(previousValues);
    });

    _showMessage(
      allSaved
          ? 'تم تصفير عدادات القسم وحفظها.'
          : 'تعذر حفظ التصفير بالكامل؛ أُعيدت القيم السابقة قدر الإمكان.',
    );
  }

  void _selectCategory(String? categoryId) {
    if (categoryId == null ||
        !adhkarCategories.any((category) => category.id == categoryId)) {
      return;
    }
    setState(() => _selectedCategoryId = categoryId);
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message, textAlign: TextAlign.center),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  Widget _buildHeader(AdhkarCategory category) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _primaryGreen,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            category.title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 21,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            'اختر الذكر، واقرأه، ثم اضغط على زر التسبيح لتسجيل العدد.',
            style: TextStyle(
              color: Colors.white.withOpacity(0.9),
              fontSize: 13,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategorySelector() {
    return DropdownButtonFormField<String>(
      value: _selectedCategoryId,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'قسم الأذكار',
        prefixIcon: const Icon(Icons.menu_book_rounded),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE1E9E3)),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      ),
      items: adhkarCategories
          .map(
            (category) => DropdownMenuItem<String>(
              value: category.id,
              child: Text(category.title),
            ),
          )
          .toList(growable: false),
      onChanged: _selectCategory,
    );
  }

  Widget _buildDhikrCard(DhikrItem item, int index) {
    final count = _countFor(item);
    final completed = _isCompleted(item);
    final fixed = item.hasFixedRepetitions;
    final progress = fixed
        ? (count / item.repetitions).clamp(0.0, 1.0).toDouble()
        : null;

    return Card(
      elevation: 1.5,
      margin: const EdgeInsets.only(bottom: 14),
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: completed ? const Color(0xFFB9D8C5) : const Color(0xFFE8EEE9),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: _lightGreen,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${index + 1}',
                    style: const TextStyle(
                      color: _primaryGreen,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text(
                      item.title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: _primaryGreen,
                      ),
                    ),
                  ),
                ),
                if (completed)
                  const Icon(Icons.check_circle, color: Colors.green),
                IconButton(
                  tooltip: 'تصفير عداد هذا الذكر',
                  onPressed: count == 0 ? null : () => _resetItem(item),
                  icon: const Icon(Icons.refresh_rounded),
                  color: Colors.blueGrey,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Directionality(
              textDirection: TextDirection.rtl,
              child: SelectableText(
                item.text,
                textAlign: TextAlign.justify,
                style: const TextStyle(
                  fontSize: 20,
                  height: 2.0,
                  color: Color(0xFF26332B),
                ),
              ),
            ),
            const SizedBox(height: 13),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F8F5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.menu_book_outlined, size: 16, color: Colors.blueGrey),
                      const SizedBox(width: 6),
                      const Text(
                        'المصدر:',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          item.source,
                          textAlign: TextAlign.start,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF53645A),
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'العداد',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        fixed ? '$count / ${item.repetitions}' : '$count • عدد مفتوح',
                        style: const TextStyle(
                          color: _primaryGreen,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                  if (fixed) ...[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 7,
                        backgroundColor: const Color(0xFFDCE8DF),
                        valueColor: const AlwaysStoppedAnimation<Color>(_primaryGreen),
                      ),
                    ),
                  ] else ...[
                    const SizedBox(height: 5),
                    const Text(
                      'لا يوجد عدد محدد في هذا العنصر؛ يمكنك الاستمرار دون حد.',
                      style: TextStyle(fontSize: 11, color: Colors.blueGrey),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 13),
            SizedBox(
              height: 48,
              child: FilledButton.icon(
                onPressed: completed || _isResettingCategory
                    ? null
                    : () => _increment(item),
                style: FilledButton.styleFrom(
                  backgroundColor: _primaryGreen,
                  disabledBackgroundColor: const Color(0xFFDDE8E0),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                icon: Icon(completed ? Icons.check_rounded : Icons.touch_app_rounded),
                label: Text(
                  completed ? 'اكتمل العدد' : 'تسبيح • اضغط للعد',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: _primaryGreen),
      );
    }

    if (_loadError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_rounded, size: 42, color: Colors.blueGrey),
              const SizedBox(height: 12),
              Text(_loadError!, textAlign: TextAlign.center),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: _loadCounts,
                icon: const Icon(Icons.refresh),
                label: const Text('إعادة المحاولة'),
              ),
            ],
          ),
        ),
      );
    }

    final category = _selectedCategory;
    if (category == null) {
      return const Center(child: Text('لا توجد أقسام أذكار متاحة حاليًا.'));
    }

    if (category.items.isEmpty) {
      return Center(child: Text('لا توجد أذكار في قسم ${category.title} حاليًا.'));
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        _buildHeader(category),
        const SizedBox(height: 14),
        _buildCategorySelector(),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                'الأذكار (${category.items.length})',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: _primaryGreen,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: _isResettingCategory ? null : _resetCategory,
              icon: const Icon(Icons.restart_alt_rounded, size: 19),
              label: const Text('تصفير القسم'),
              style: TextButton.styleFrom(foregroundColor: _primaryGreen),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (var index = 0; index < category.items.length; index++)
          _buildDhikrCard(category.items[index], index),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _pageBackground,
      appBar: AppBar(
        title: const Text(
          'الأذكار',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        backgroundColor: _primaryGreen,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: _buildContent(),
    );
  }
}
