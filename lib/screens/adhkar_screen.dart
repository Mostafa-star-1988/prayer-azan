
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const Color _adhkarGreen = Color(0xFF10533F);

class AdhkarScreen extends StatefulWidget {
  const AdhkarScreen({super.key});

  @override
  State<AdhkarScreen> createState() => _AdhkarScreenState();
}

class _AdhkarScreenState extends State<AdhkarScreen> {
  String selectedCategory = 'أذكار الصباح';

  int selectedIndex = 0;
  int target = 33;

  bool loading = true;
  String? error;

  // تنظيم عمليات الحفظ حتى لا تتداخل عند الضغط السريع.
  Future<void> _saveQueue = Future<void>.value();

  final Map<String, List<String>> adhkar = {
    'أذكار الصباح': [
      'أصبحنا وأصبح الملك لله والحمد لله',
      'اللهم بك أصبحنا وبك أمسينا وبك نحيا وبك نموت وإليك النشور',
      'سبحان الله وبحمده',
      'أستغفر الله العظيم وأتوب إليه',
    ],
    'أذكار المساء': [
      'أمسينا وأمسى الملك لله والحمد لله',
      'اللهم بك أمسينا وبك أصبحنا وبك نحيا وبك نموت وإليك المصير',
      'سبحان الله وبحمده',
      'أستغفر الله العظيم وأتوب إليه',
    ],
    'أذكار بعد الصلاة': [
      'أستغفر الله',
      'اللهم أنت السلام ومنك السلام تباركت يا ذا الجلال والإكرام',
      'سبحان الله',
      'الحمد لله',
      'الله أكبر',
    ],
    'أذكار النوم': [
      'باسمك اللهم أموت وأحيا',
      'اللهم قني عذابك يوم تبعث عبادك',
    ],
  };

  final Map<String, int> counts = {};

  int get currentCount {
    return counts[_currentKey] ?? 0;
  }

  String get _currentKey {
    return '${selectedCategory}_$selectedIndex';
  }

  String get _currentDhikr {
    return adhkar[selectedCategory]![selectedIndex];
  }

  @override
  void initState() {
    super.initState();
    loadCounts();
  }

  // تحميل العدادات المحفوظة.
  Future<void> loadCounts() async {
    if (!mounted) return;

    setState(() {
      loading = true;
      error = null;
    });

    try {
      final prefs = await SharedPreferences.getInstance();

      final loadedCounts = <String, int>{};

      for (final category in adhkar.keys) {
        for (int i = 0; i < adhkar[category]!.length; i++) {
          final key = '${category}_$i';

          loadedCounts[key] =
              prefs.getInt('dhikr_$key') ?? 0;
        }
      }

      if (!mounted) return;

      setState(() {
        counts
          ..clear()
          ..addAll(loadedCounts);

        loading = false;
        error = null;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        loading = false;
        error = 'تعذر تحميل العدادات: $e';
      });
    }
  }

  // حفظ قيمة العداد مع ترتيب عمليات الحفظ.
  Future<void> _saveCount(String key, int value) async {
    _saveQueue = _saveQueue.then((_) async {
      final prefs = await SharedPreferences.getInstance();

      await prefs.setInt('dhikr_$key', value);
    }).catchError((Object e) {
      if (mounted) {
        _showMessage('تعذر حفظ العداد: $e');
      }
    });

    await _saveQueue;
  }

  // زيادة العداد.
  Future<void> increment() async {
    if (loading || error != null) return;

    final key = _currentKey;
    final newCount = currentCount + 1;

    setState(() {
      counts[key] = newCount;
    });

    await _saveCount(key, newCount);

    if (newCount == target && mounted) {
      _showMessage('أحسنت! وصلت إلى العدد المستهدف');
    }
  }

  // تصفير العداد الحالي.
  Future<void> reset() async {
    if (loading || error != null) return;

    final key = _currentKey;

    setState(() {
      counts[key] = 0;
    });

    await _saveCount(key, 0);
  }

  // تغيير هدف التسبيح.
  Future<void> changeTarget() async {
    if (loading) return;

    final controller = TextEditingController(
      text: target.toString(),
    );

    final newTarget = await showDialog<int>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('تغيير هدف التسبيح'),
          content: TextField(
            controller: controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'العدد المطلوب',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              onPressed: () {
                final value = int.tryParse(controller.text);

                if (value != null && value > 0) {
                  Navigator.pop(dialogContext, value);
                }
              },
              child: const Text('حفظ'),
            ),
          ],
        );
      },
    );

    controller.dispose();

    if (newTarget != null && mounted) {
      setState(() {
        target = newTarget;
      });
    }
  }

  // تغيير قسم الأذكار.
  void changeCategory(String? value) {
    if (value == null || loading) return;

    setState(() {
      selectedCategory = value;
      selectedIndex = 0;
    });
  }

  // عرض رسالة للمستخدم.
  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentList = adhkar[selectedCategory]!;

    return Scaffold(
      appBar: AppBar(
        title: const Text('الأذكار والسبحة'),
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
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          error!,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: loadCounts,
                          child: const Text('إعادة المحاولة'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    // اختيار قسم الأذكار.
                    DropdownButtonFormField<String>(
                      value: selectedCategory,
                      decoration: const InputDecoration(
                        labelText: 'اختر قسم الأذكار',
                        border: OutlineInputBorder(),
                      ),
                      items: adhkar.keys.map((category) {
                        return DropdownMenuItem<String>(
                          value: category,
                          child: Text(category),
                        );
                      }).toList(),
                      onChanged: changeCategory,
                    ),

                    const SizedBox(height: 20),

                    const Text(
                      'اختر الذكر',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 10),

                    // قائمة الأذكار.
                    ...List.generate(currentList.length, (index) {
                      final isSelected = selectedIndex == index;

                      final key = '${selectedCategory}_$index';

                      return Card(
                        color: isSelected
                            ? const Color(0xFFE7F1EB)
                            : null,
                        child: ListTile(
                          title: Text(
                            currentList[index],
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 17,
                              height: 1.7,
                            ),
                          ),
                          subtitle: Text(
                            'عدد التسبيحات: ${counts[key] ?? 0}',
                            textAlign: TextAlign.center,
                          ),
                          trailing: isSelected
                              ? const Icon(
                                  Icons.check_circle,
                                  color: _adhkarGreen,
                                )
                              : null,
                          onTap: () {
                            setState(() {
                              selectedIndex = index;
                            });
                          },
                        ),
                      );
                    }),

                    const SizedBox(height: 20),

                    // السبحة الإلكترونية.
                    Card(
                      color: const Color(0xFFE7F1EB),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            const Text(
                              'السبحة الإلكترونية',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: _adhkarGreen,
                              ),
                            ),

                            const SizedBox(height: 12),

                            Text(
                              _currentDhikr,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 19,
                                height: 1.8,
                              ),
                            ),

                            const SizedBox(height: 18),

                            Text(
                              '$currentCount',
                              style: const TextStyle(
                                fontSize: 52,
                                fontWeight: FontWeight.bold,
                                color: _adhkarGreen,
                              ),
                            ),

                            Text('الهدف: $target'),

                            const SizedBox(height: 12),

                            LinearProgressIndicator(
                              value: (currentCount / target)
                                  .clamp(0.0, 1.0)
                                  .toDouble(),
                              backgroundColor: Colors.white,
                              color: _adhkarGreen,
                              minHeight: 9,
                              borderRadius: BorderRadius.circular(10),
                            ),

                            const SizedBox(height: 20),

                            // زر التسبيح.
                            ElevatedButton(
                              onPressed: increment,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _adhkarGreen,
                                foregroundColor: Colors.white,
                                minimumSize: const Size(
                                  double.infinity,
                                  60,
                                ),
                              ),
                              child: const Text(
                                'تسبيح',
                                style: TextStyle(
                                  fontSize: 22,
                                ),
                              ),
                            ),

                            const SizedBox(height: 8),

                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 12,
                              children: [
                                TextButton.icon(
                                  onPressed: reset,
                                  icon: const Icon(Icons.refresh),
                                  label: const Text('تصفير العداد'),
                                ),
                                TextButton.icon(
                                  onPressed: changeTarget,
                                  icon: const Icon(Icons.flag),
                                  label: const Text('تغيير الهدف'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }
}
