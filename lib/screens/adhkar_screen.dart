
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

  int get currentCount {
    return counts[_currentKey] ?? 0;
  }

  final Map<String, int> counts = {};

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

  Future<void> loadCounts() async {
    final prefs = await SharedPreferences.getInstance();

    final loadedCounts = <String, int>{};

    for (final category in adhkar.keys) {
      for (int i = 0; i < adhkar[category]!.length; i++) {
        final key = '${category}_$i';
        loadedCounts[key] = prefs.getInt('dhikr_$key') ?? 0;
      }
    }

    if (!mounted) return;

    setState(() {
      counts.addAll(loadedCounts);
      loading = false;
    });
  }

  Future<void> saveCurrentCount() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setInt(
      'dhikr_$_currentKey',
      currentCount,
    );
  }

  Future<void> increment() async {
    if (loading) return;

    final newCount = currentCount + 1;

    setState(() {
      counts[_currentKey] = newCount;
    });

    await saveCurrentCount();

    if (newCount == target && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('أحسنت! وصلت إلى العدد المستهدف'),
        ),
      );
    }
  }

  Future<void> reset() async {
    setState(() {
      counts[_currentKey] = 0;
    });

    await saveCurrentCount();
  }

  Future<void> changeTarget() async {
    final controller = TextEditingController(
      text: target.toString(),
    );

    final newTarget = await showDialog<int>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('تغيير هدف التسبيح'),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'العدد المطلوب',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              onPressed: () {
                final value = int.tryParse(controller.text);

                if (value != null && value > 0) {
                  Navigator.pop(context, value);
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

  void changeCategory(String? value) {
    if (value == null) return;

    setState(() {
      selectedCategory = value;
      selectedIndex = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final currentList = adhkar[selectedCategory]!;

    return Scaffold(
      appBar: AppBar(
        title: const Text('الأذكار والسبحة'),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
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

                ...List.generate(currentList.length, (index) {
                  final isSelected = selectedIndex == index;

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
                        'عدد التسبيحات: ${counts['${selectedCategory}_$index'] ?? 0}',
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
                            style: TextStyle(fontSize: 22),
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
