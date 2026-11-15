
import 'package:flutter/material.dart';

class HadithScreen extends StatelessWidget {
  const HadithScreen({super.key});

  static const Color mainGreen = Color(0xFF10533F);

  static const List<Map<String, String>> hadiths = [
    {
      'text':
          'إنما الأعمال بالنيات، وإنما لكل امرئ ما نوى.',
      'source': 'صحيح البخاري وصحيح مسلم',
    },
    {
      'text':
          'لا يؤمن أحدكم حتى يحب لأخيه ما يحب لنفسه.',
      'source': 'صحيح البخاري وصحيح مسلم',
    },
    {
      'text':
          'من كان يؤمن بالله واليوم الآخر فليقل خيرًا أو ليصمت.',
      'source': 'صحيح البخاري وصحيح مسلم',
    },
    {
      'text': 'الكلمة الطيبة صدقة.',
      'source': 'صحيح البخاري وصحيح مسلم',
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('الأحاديث النبوية'),
        backgroundColor: mainGreen,
        foregroundColor: Colors.white,
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: hadiths.length,
        itemBuilder: (context, index) {
          final hadith = hadiths[index];

          return Card(
            margin: const EdgeInsets.only(bottom: 16),
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.menu_book_rounded,
                        color: mainGreen,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'حديث رقم ${index + 1}',
                        style: const TextStyle(
                          color: mainGreen,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    hadith['text']!,
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    style: const TextStyle(
                      fontSize: 20,
                      height: 1.8,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    hadith['source']!,
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      color: Colors.grey,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
