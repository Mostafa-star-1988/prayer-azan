
import 'dart:async';

import 'package:flutter/material.dart';
import '../services/prayer_theme_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/adhkar_data.dart';

class AdhkarScreen extends StatefulWidget {
  const AdhkarScreen({super.key});

  @override
  State<AdhkarScreen> createState() => _AdhkarScreenState();
}

class _AdhkarScreenState extends State<AdhkarScreen> {
  static const Color _primaryGreen = Color(0xFF3A2543);
  static const Color _lightGreen = Color(0xFFF1EAF2);
  static const Color _pageBackground = Color(0xFFF8F5EF);

  final Map<String, int> _counts = <String, int>{};

  String? _selectedCategoryId;

  bool _isLoading = true;
  bool _isResettingCategory = false;
  bool _hasSaveError = false;

  String? _loadError;

  // تسلسل عمليات الحفظ لمنع تداخل الكتابات.
  Future<void> _saveQueue = Future<void>.value();

  // الأعداد التي تحتاج إلى إعادة حفظ.
  final Set<String> _pendingSaveIds = <String>{};

  // رقم إصدار لكل عداد لمنع التعامل مع تحديث قديم.
  final Map<String, int> _countVersions = <String, int>{};

  DhikrCategory? get _selectedCategory {
    if (adhkarCategories.isEmpty) return null;

    for (final category in adhkarCategories) {
      if (category.id == _selectedCategoryId) {
        return category;
      }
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

  String _storageKey(String id) => 'dhikr_$id';

  int _countFor(DhikrItem item) => _counts[item.id] ?? 0;

  int _nextVersion(String id) {
    final next = (_countVersions[id] ?? 0) + 1;
    _countVersions[id] = next;
    return next;
  }

  bool _isCompleted(DhikrItem item) {
    if (!item.hasFixedRepetitions) return false;
    if (item.repetitions <= 0) return false;

    return _countFor(item) >= item.repetitions;
  }

  Future<void> _loadCounts() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final loadedCounts = <String, int>{};

      for (final category in adhkarCategories) {
        for (final item in category.items) {
          final savedValue = prefs.getInt(_storageKey(item.id));

          loadedCounts[item.id] =
              savedValue != null && savedValue >= 0
                  ? savedValue
                  : 0;
        }
      }

      if (!mounted) return;

      setState(() {
        _counts
          ..clear()
          ..addAll(loadedCounts);

        _countVersions.clear();
        _pendingSaveIds.clear();
        _hasSaveError = false;
        _isLoading = false;
      });
    } catch (error) {
      debugPrint('Adhkar loading error: $error');

      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _loadError =
            'تعذر تحميل العدادات المحفوظة. تحقق من مساحة التخزين ثم أعد المحاولة.';
      });
    }
  }

  // حفظ قيمة واحدة مع ترتيب العمليات.
  Future<bool> _persistCount(String id, int value) async {
    final completer = Completer<bool>();

    _saveQueue = _saveQueue.catchError((Object error) {
      debugPrint('Previous adhkar save error: $error');
    }).then((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();

        final saved = await prefs.setInt(
          _storageKey(id),
          value,
        );

        if (!completer.isCompleted) {
          completer.complete(saved);
        }
      } catch (error, stackTrace) {
        debugPrint('Adhkar save error: $error');

        if (!completer.isCompleted) {
          completer.complete(false);
        }
      }
    });

    return completer.future;
  }

  // تحديث حالة الخطأ بناءً على العناصر التي ما زالت تحتاج إلى حفظ.
  void _updateSaveError() {
    if (!mounted) return;

    final hasError = _pendingSaveIds.isNotEmpty;

    if (_hasSaveError != hasError) {
      setState(() {
        _hasSaveError = hasError;
      });
    }
  }

  // حفظ آخر قيمة للعداد، دون إرجاع الشاشة إلى قيمة قديمة.
  Future<void> _saveCurrentCount(
    String id,
    int value,
    int version,
  ) async {
    final saved = await _persistCount(id, value);

    if (!mounted) return;

    if (saved) {
      // لا نمسح علامة التحديث إلا إذا كانت هذه أحدث نسخة.
      if (_countVersions[id] == version) {
        _pendingSaveIds.remove(id);
      }
    } else {
      _pendingSaveIds.add(id);
    }

    _updateSaveError();
  }

  // زيادة العداد.
  Future<void> _increment(DhikrItem item) async {
    if (_isLoading || _isResettingCategory) return;

    final current = _countFor(item);

    if (item.hasFixedRepetitions &&
        item.repetitions > 0 &&
        current >= item.repetitions) {
      return;
    }

    if (current >= 0x7fffffffffffffff) {
      _showMessage('وصل العداد إلى الحد الأقصى الذي يدعمه الجهاز.');
      return;
    }

    final nextValue = current + 1;
    final version = _nextVersion(item.id);

    setState(() {
      _counts[item.id] = nextValue;
      _pendingSaveIds.add(item.id);
    });

    await _saveCurrentCount(
      item.id,
      nextValue,
      version,
    );

    if (!mounted) return;

    if (item.hasFixedRepetitions &&
        item.repetitions > 0 &&
        nextValue == item.repetitions) {
      _showMessage('أحسنت، اكتمل العدد المحدد لهذا الذكر.');
    }
  }

  // تصفير عداد ذكر واحد.
  Future<void> _resetItem(DhikrItem item) async {
    if (_isLoading || _isResettingCategory) return;

    final previousValue = _countFor(item);

    if (previousValue == 0) return;

    final version = _nextVersion(item.id);

    setState(() {
      _counts[item.id] = 0;
      _pendingSaveIds.add(item.id);
    });

    await _saveCurrentCount(
      item.id,
      0,
      version,
    );

    if (!mounted) return;

    if (_pendingSaveIds.contains(item.id)) {
      _showMessage('تعذر حفظ تصفير العداد. يمكنك إعادة الحفظ.');
    } else {
      _showMessage('تم تصفير العداد.');
    }
  }

  // تصفير جميع عدادات القسم الحالي.
  Future<void> _resetCategory() async {
    final category = _selectedCategory;

    if (category == null ||
        _isResettingCategory ||
        _isLoading) {
      return;
    }

    final hasCounts = category.items.any(
      (item) => _countFor(item) > 0,
    );

    if (!hasCounts) {
      _showMessage('عدادات هذا القسم مصفرة بالفعل.');
      return;
    }

    final shouldReset = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تصفير عدادات القسم'),
        content: Text(
          'هل تريد تصفير جميع عدادات «${category.title}»؟',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop(false);
            },
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(dialogContext).pop(true);
            },
            child: const Text('تصفير'),
          ),
        ],
      ),
    );

    if (shouldReset != true || !mounted) return;

    final items = category.items;

    setState(() {
      _isResettingCategory = true;

      for (final item in items) {
        _counts[item.id] = 0;
        _nextVersion(item.id);
        _pendingSaveIds.add(item.id);
      }
    });

    var allSaved = true;

    for (final item in items) {
      final version = _countVersions[item.id] ?? 0;

      await _saveCurrentCount(
        item.id,
        0,
        version,
      );

      if (_pendingSaveIds.contains(item.id)) {
        allSaved = false;
      }
    }

    if (!mounted) return;

    setState(() {
      _isResettingCategory = false;
      _hasSaveError = _pendingSaveIds.isNotEmpty;
    });

    if (allSaved) {
      _showMessage('تم تصفير عدادات القسم وحفظها.');
    } else {
      _showMessage(
        'تم تصفير العدادات على الشاشة، لكن بعض القيم لم تُحفظ. استخدم إعادة الحفظ.',
      );
    }
  }

  // إعادة حفظ جميع العدادات التي لم يتم حفظها.
  Future<void> _retrySavingCounts() async {
    if (_isLoading ||
        _isResettingCategory ||
        _pendingSaveIds.isEmpty) {
      return;
    }

    final ids = _pendingSaveIds.toList();
    var allSaved = true;

    for (final id in ids) {
      final value = _counts[id] ?? 0;
      final version = _countVersions[id] ?? 0;

      await _saveCurrentCount(
        id,
        value,
        version,
      );

      if (_pendingSaveIds.contains(id)) {
        allSaved = false;
      }
    }

    if (!mounted) return;

    _showMessage(
      allSaved
          ? 'تم حفظ جميع العدادات بنجاح.'
          : 'ما زال هناك عداد أو أكثر لم يتم حفظه.',
    );
  }

  void _selectCategory(String? categoryId) {
    if (categoryId == null || _isResettingCategory) return;

    final exists = adhkarCategories.any(
      (category) => category.id == categoryId,
    );

    if (!exists) return;

    setState(() {
      _selectedCategoryId = categoryId;
    });
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
            textAlign: TextAlign.center,
          ),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  Widget _buildHeader(DhikrCategory category) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF523559), Color(0xFF2C1C34)],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Color(0x66E5C891)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            category.title,
            style: const TextStyle(
              color: Color(0xFFFFF9F0),
              fontSize: 21,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            'اختر الذكر، واقرأه، ثم اضغط على زر التسبيح لتسجيل العدد.',
            style: TextStyle(
              color: Color(0xFFE9DCE9),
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
        fillColor: const Color(0xFFFFFDFA),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: Color(0xFFEAE3E7),
          ),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 8,
        ),
      ),
      items: adhkarCategories
          .map(
            (category) => DropdownMenuItem<String>(
              value: category.id,
              child: Text(category.title),
            ),
          )
          .toList(growable: false),
      onChanged: _isResettingCategory
          ? null
          : _selectCategory,
    );
  }

  Widget _buildDhikrCard(DhikrItem item, int index) {
    final count = _countFor(item);
    final completed = _isCompleted(item);
    final fixed = item.hasFixedRepetitions;

    final progress = fixed && item.repetitions > 0
        ? (count / item.repetitions)
            .clamp(0.0, 1.0)
            .toDouble()
        : null;

    return Card(
      elevation: 1.0,
      margin: const EdgeInsets.only(bottom: 14),
      color: const Color(0xFFFFFDFA),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: completed
              ? const Color(0xFFE5C891)
              : const Color(0xFFEAE3E7),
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
                  const Icon(
                    Icons.check_circle,
                    color: const Color(0xFFB58A45),
                  ),
                IconButton(
                  tooltip: 'تصفير عداد هذا الذكر',
                  onPressed: count == 0 || _isResettingCategory
                      ? null
                      : () => _resetItem(item),
                  icon: const Icon(Icons.refresh_rounded),
                  color: const Color(0xFF847581),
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
                  color: Color(0xFF34233B),
                ),
              ),
            ),
            const SizedBox(height: 13),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFFF4EEF3),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.menu_book_outlined,
                        size: 16,
                        color: const Color(0xFF847581),
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        'المصدر:',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          item.source,
                          textAlign: TextAlign.start,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF847581),
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Text(
                        'العداد',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        fixed && item.repetitions > 0
                            ? '$count / ${item.repetitions}'
                            : '$count • عدد مفتوح',
                        style: const TextStyle(
                          color: _primaryGreen,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                  if (fixed && item.repetitions > 0) ...[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 7,
                        backgroundColor: const Color(0xFFE8DDE9),
                        valueColor:
                            const AlwaysStoppedAnimation<Color>(
                          _primaryGreen,
                        ),
                      ),
                    ),
                  ] else ...[
                    const SizedBox(height: 5),
                    const Text(
                      'لا يوجد عدد محدد في هذا العنصر؛ يمكنك الاستمرار دون حد.',
                      style: TextStyle(
                        fontSize: 11,
                        color: const Color(0xFF847581),
                      ),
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
                  disabledBackgroundColor:
                      const Color(0xFFE9E1E9),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                icon: Icon(
                  completed
                      ? Icons.check_rounded
                      : Icons.touch_app_rounded,
                ),
                label: Text(
                  completed
                      ? 'اكتمل العدد'
                      : 'تسبيح • اضغط للعد',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 42,
              color: const Color(0xFF847581),
            ),
            const SizedBox(height: 12),
            Text(
              _loadError ?? 'تعذر تحميل العدادات.',
              textAlign: TextAlign.center,
            ),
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

  Widget _buildContent() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          color: _primaryGreen,
        ),
      );
    }

    if (_loadError != null) {
      return _buildLoadError();
    }

    final category = _selectedCategory;

    if (category == null) {
      return const Center(
        child: Text('لا توجد أقسام أذكار متاحة حاليًا.'),
      );
    }

    if (category.items.isEmpty) {
      return Center(
        child: Text(
          'لا توجد أذكار في قسم ${category.title} حاليًا.',
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        _buildHeader(category),
        const SizedBox(height: 14),
        _buildCategorySelector(),
        const SizedBox(height: 16),

        if (_hasSaveError) ...[
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 8,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3E0),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'بعض العدادات لم تُحفظ بعد.',
                    style: TextStyle(fontSize: 13),
                  ),
                ),
                TextButton(
                  onPressed: _retrySavingCounts,
                  child: const Text('إعادة الحفظ'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],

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
              onPressed: _isResettingCategory
                  ? null
                  : _resetCategory,
              icon: const Icon(
                Icons.restart_alt_rounded,
                size: 19,
              ),
              label: const Text('تصفير القسم'),
              style: TextButton.styleFrom(
                foregroundColor: _primaryGreen,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        for (var index = 0;
            index < category.items.length;
            index++)
          _buildDhikrCard(
            category.items[index],
            index,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = PrayerThemeService.instance.palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pageBackground = isDark ? palette.darkBackground : palette.lightBackground;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
      backgroundColor: pageBackground,
      appBar: AppBar(
        title: const Text(
          'الأذكار',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        backgroundColor: palette.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        titleTextStyle: const TextStyle(
          color: Color(0xFFFFF9F0),
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
      body: _buildContent(),
      ),
    );
  }
}
