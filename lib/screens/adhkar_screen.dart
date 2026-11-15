
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const Color _adhkarGreen = Color(0xFF10533F);

class AdhkarScreen extends StatefulWidget {
  const AdhkarScreen({super.key});

  @override
  State<AdhkarScreen> createState() => _AdhkarScreenState();
}

class _AdhkarScreenState extends State<AdhkarScreen> {
  int count = 0;
  int target = 33;

  String selectedCategory = 'أذكار الصباح';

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

  @override
  void initState() {
    super.initState();
    loadCount();
  }

  Future<void> loadCount() async {
    final prefs = await SharedPreferences.getInstance();

    if (!mounted) return;

    setState(() {
      count = prefs.getInt('tasbih_count') ?? 0;
    });
  }

  Future<void> saveCount() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('tasbih_count', count);
  }

  void increment() {
    setState(() {
      count++;
    });

    saveCount();
  }

  void reset() {
    setState(() {
      count = 0;
    });

    saveCount();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('الأذكار والسبحة'),
      ),
      body: ListView(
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
            onChanged: (value) {
              if (value == null) return;

              setState(() {
                selectedCategory = value;
              });
            },
          ),
          const SizedBox(height: 15),

          ...adhkar[selectedCategory]!.map(
            (text) => Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 19,
                    height: 1.8,
                  ),
                ),
              ),
            ),
          ),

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
                  const SizedBox(height: 15),
                  Text(
                    '$count',
                    style: const TextStyle(
                      fontSize: 48,
                      fontWeight: FontWeight.bold,
                      color: _adhkarGreen,
                    ),
                  ),
                  Text('الهدف: $target'),
                  const SizedBox(height: 15),
                  ElevatedButton(
                    onPressed: increment,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _adhkarGreen,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(150, 55),
                    ),
                    child: const Text(
                      'تسبيح',
                      style: TextStyle(fontSize: 20),
                    ),
                  ),
                  TextButton(
                    onPressed: reset,
                    child: const Text('إعادة التصفير'),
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
