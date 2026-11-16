
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/adhkar_data.dart';

const Color _adhkarGreen = Color(0xFF10533F);
const Color _adhkarLightGreen = Color(0xFFE7F1EB);

class AdhkarScreen extends StatefulWidget {
  const AdhkarScreen({super.key});

  @override
  State<AdhkarScreen> createState() => _AdhkarScreenState();
}

class _AdhkarScreenState extends State<AdhkarScreen> {
  int selectedCategoryIndex = 0;

  bool loading = true;
  String? error;

  final Map<String, int> counts = {};

  // تنظيم عمليات الحفظ لمنع تعارض الكتابة السريعة.
  Future<void> _saveQueue = Future<void>.value();

  AdhkarCategory get currentCategory =>
      adhkarCategories[selectedCategoryIndex];

  @override
  void initState() {
    super.initState();
    _loadCounts();
  }

  // --------------------------------------------------
  // تحميل العدادات المحفوظة
  // --------------------------------------------------

  Future<void> _loadCounts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final loaded = <String, int>{};

      for (final category in adhkarCategories) {
        for (final item in category.items) {
          final savedCount =
              prefs.getInt('dhikr_${item.id}') ?? 0;

          // منع القيم السالبة أو تجاوز العدد المطلوب.
          final safeCount = savedCount.clamp(
            0,
            item.repetitions,
          );

          loaded[item.id] = safeCount;
        }
      }

      if (!mounted) return;

      setState(() {
        counts
          ..clear()
          ..addAll(loaded);

        loading = false;
        error = null;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        loading = false;
        error = 'تعذر تحميل الأذكار: $e';
      });
    }
  }

  // --------------------------------------------------
  // حفظ مجموعة عدادات بترتيب ثابت
  // --------------------------------------------------

  Future<void> _saveCounts(
    Map<String, int> values,
  ) async {
    final operation = _saveQueue.then((_) async {
      final prefs = await SharedPreferences.getInstance();

      for (final entry in values.entries) {
        await prefs.setInt(
          'dhikr_${entry.key}',
          entry.value,
        );
      }
    });

    _saveQueue = operation.catchError((Object e) {
      if (mounted) {
        _showMessage('تعذر حفظ العدادات: $e');
      }
    });

    await _saveQueue;
  }

  Future<void> _saveCount(String id, int value) async {
    await _saveCounts({
      id: value,
    });
  }

  // --------------------------------------------------
  // زيادة العداد
  // --------------------------------------------------

  Future<void> _increment(DhikrItem item) async {
    if (loading || error != null) return;

    final oldCount = counts[item.id] ?? 0;

    // لا نسمح بزيادة العداد بعد إكمال الذكر.
    if (oldCount >= item.repetitions) return;

    final newCount = (oldCount + 1).clamp(
      0,
      item.repetitions,
    );

    setState(() {
      counts[item.id] = newCount;
    });

    await _saveCount(item.id, newCount);

    if (!mounted) return;

    if (oldCount < item.repetitions &&
        newCount == item.repetitions) {
      _showMessage('أحسنت! أتممت ${item.title}');
    }
  }

  // --------------------------------------------------
  // تصفير ذكر واحد
  // --------------------------------------------------

  Future<void> _reset(DhikrItem item) async {
    if (loading || error != null) return;

    setState(() {
      counts[item.id] = 0;
    });

    await _saveCount(item.id, 0);
  }

  // --------------------------------------------------
  // تصفير القسم بالكامل
  // --------------------------------------------------

  Future<void> _resetCategory() async {
    if (loading || error != null) return;

    final category = currentCategory;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('تصفير القسم'),
          content: Text(
            'هل تريد تصفير جميع عدادات قسم ${category.title}؟',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('تصفير'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    final resetValues = <String, int>{};

    for (final item in category.items) {
      resetValues[item.id] = 0;
    }

    setState(() {
      for (final entry in resetValues.entries) {
        counts[entry.key] = 0;
      }
    });

    await _saveCounts(resetValues);
  }

  // --------------------------------------------------
  // رسائل التطبيق
  // --------------------------------------------------

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  // --------------------------------------------------
  // حساب تقدم الذكر
  // --------------------------------------------------

  double _progress(DhikrItem item) {
    if (item.repetitions <= 0) return 0;

    final count = counts[item.id] ?? 0;

    return (count / item.repetitions)
        .clamp(0.0, 1.0)
        .toDouble();
  }

  // --------------------------------------------------
  // واجهة الشاشة الرئيسية
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('الأذكار والسبحة'),
        actions: [
          if (!loading && error == null)
            IconButton(
              tooltip: 'تصفير القسم',
              onPressed: _resetCategory,
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
      body: loading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          error!,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: () {
                            setState(() {
                              loading = true;
                              error = null;
                            });

                            _loadCounts();
                          },
                          child: const Text('إعادة المحاولة'),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    _buildCategorySelector(),
                    Expanded(
                      child: _buildDhikrList(),
                    ),
                  ],
                ),
    );
  }

  // --------------------------------------------------
  // اختيار قسم الأذكار
  // --------------------------------------------------

  Widget _buildCategorySelector() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: DropdownButtonFormField<int>(
        value: selectedCategoryIndex,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'اختر قسم الأذكار',
          border: OutlineInputBorder(),
        ),
        items: List.generate(
          adhkarCategories.length,
          (index) {
            return DropdownMenuItem<int>(
              value: index,
              child: Text(
                adhkarCategories[index].title,
              ),
            );
          },
        ),
        onChanged: (value) {
          if (value == null) return;

          setState(() {
            selectedCategoryIndex = value;
          });
        },
      ),
    );
  }

  // --------------------------------------------------
  // قائمة الأذكار
  // --------------------------------------------------

  Widget _buildDhikrList() {
    final items = currentCategory.items;

    final completed = items.where((item) {
      return (counts[item.id] ?? 0) >= item.repetitions;
    }).length;

    final categoryProgress = items.isEmpty
        ? 0.0
        : completed / items.length;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: _adhkarLightGreen,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Text(
                  currentCategory.title,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                    color: _adhkarGreen,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'تم إكمال $completed من ${items.length} أذكار',
                  style: const TextStyle(
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 12),
                LinearProgressIndicator(
                  value: categoryProgress,
                  color: _adhkarGreen,
                  backgroundColor: Colors.white,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(10),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        ...items.map(_buildDhikrCard),
      ],
    );
  }

  // --------------------------------------------------
  // بطاقة الذكر
  // --------------------------------------------------

  Widget _buildDhikrCard(DhikrItem item) {
    final count = counts[item.id] ?? 0;
    final done = count >= item.repetitions;

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    item.title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: _adhkarGreen,
                    ),
                  ),
                ),
                if (done)
                  const Icon(
                    Icons.check_circle,
                    color: _adhkarGreen,
                  ),
              ],
            ),
            const SizedBox(height: 14),
            SelectableText(
              item.text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 19,
                height: 2,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'المصدر: ${item.source}',
              textAlign: TextAlign.start,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade700,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'التكرار',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '$count / ${item.repetitions}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: _adhkarGreen,
                    fontSize: 17,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: _progress(item),
              color: _adhkarGreen,
              backgroundColor: _adhkarLightGreen,
              minHeight: 7,
              borderRadius: BorderRadius.circular(10),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: done
                        ? null
                        : () => _increment(item),
                    icon: const Icon(Icons.add),
                    label: const Text('تسبيح'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _adhkarGreen,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor:
                          _adhkarLightGreen,
                      disabledForegroundColor: _adhkarGreen,
                      minimumSize: const Size(0, 48),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'إعادة العداد',
                  onPressed: () => _reset(item),
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
