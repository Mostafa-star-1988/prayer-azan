
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:audioplayers/audioplayers.dart';

const Color _quranGreen = Color(0xFF10533F);

class QuranScreen extends StatefulWidget {
  const QuranScreen({super.key});

  @override
  State<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends State<QuranScreen> {
  List<dynamic> surahs = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    loadSurahs();
  }

  Future<void> loadSurahs() async {
    try {
      final response = await http.get(
        Uri.parse('https://api.alquran.cloud/v1/surah'),
      );

      if (response.statusCode != 200) {
        throw Exception('تعذر تحميل قائمة السور');
      }

      final data = jsonDecode(response.body);

      if (!mounted) return;

      setState(() {
        surahs = data['data'] as List<dynamic>;
        loading = false;
        error = null;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        loading = false;
        error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('القرآن الكريم'),
      ),
      body: loading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : error != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(error!),
                      ElevatedButton(
                        onPressed: () {
                          setState(() => loading = true);
                          loadSurahs();
                        },
                        child: const Text('إعادة المحاولة'),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  itemCount: surahs.length,
                  itemBuilder: (context, index) {
                    final surah = surahs[index];

                    return Card(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: _quranGreen,
                          foregroundColor: Colors.white,
                          child: Text('${surah['number']}'),
                        ),
                        title: Text(
                          surah['name'],
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Text(
                          '${surah['englishName']} • '
                          '${surah['numberOfAyahs']} آية',
                        ),
                        trailing: const Icon(
                          Icons.arrow_forward_ios,
                        ),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => QuranReaderScreen(
                                surahNumber: surah['number'] as int,
                                surahName: surah['name'] as String,
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
    );
  }
}

class QuranReaderScreen extends StatefulWidget {
  final int surahNumber;
  final String surahName;

  const QuranReaderScreen({
    super.key,
    required this.surahNumber,
    required this.surahName,
  });

  @override
  State<QuranReaderScreen> createState() =>
      _QuranReaderScreenState();
}

class _QuranReaderScreenState extends State<QuranReaderScreen> {
  final AudioPlayer player = AudioPlayer();

  List<dynamic> ayahs = [];
  bool loading = true;
  String? error;

  String edition = 'ar.alafasy';

  final Map<String, String> reciters = {
    'مشاري العفاسي': 'ar.alafasy',
    'محمود خليل الحصري': 'ar.husary',
    'عبد الباسط عبد الصمد': 'ar.abdulbasitmurattal',
  };

  @override
  void initState() {
    super.initState();
    loadSurah();
  }

  Future<void> loadSurah() async {
    setState(() {
      loading = true;
      error = null;
    });

    try {
      final response = await http.get(
        Uri.parse(
          'https://api.alquran.cloud/v1/surah/'
          '${widget.surahNumber}/$edition',
        ),
      );

      if (response.statusCode != 200) {
        throw Exception('تعذر تحميل السورة');
      }

      final data = jsonDecode(response.body);

      if (!mounted) return;

      setState(() {
        ayahs = data['data']['ayahs'] as List<dynamic>;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        loading = false;
        error = e.toString();
      });
    }
  }

  Future<void> playAyah(String url) async {
    try {
      await player.stop();
      await player.play(UrlSource(url));
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذر تشغيل التلاوة: $e'),
        ),
      );
    }
  }

  @override
  void dispose() {
    player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.surahName),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: DropdownButtonFormField<String>(
              value: edition,
              decoration: const InputDecoration(
                labelText: 'اختر القارئ',
                border: OutlineInputBorder(),
              ),
              items: reciters.entries.map((entry) {
                return DropdownMenuItem<String>(
                  value: entry.value,
                  child: Text(entry.key),
                );
              }).toList(),
              onChanged: (value) {
                if (value == null) return;

                setState(() => edition = value);
                loadSurah();
              },
            ),
          ),
          Expanded(
            child: loading
                ? const Center(
                    child: CircularProgressIndicator(),
                  )
                : error != null
                    ? Center(
                        child: Text(error!),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: ayahs.length,
                        itemBuilder: (context, index) {
                          final ayah = ayahs[index];

                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    ayah['text'] as String,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 23,
                                      height: 2,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'آية ${ayah['numberInSurah']}',
                                      ),
                                      IconButton(
                                        onPressed: () {
                                          final audio = ayah['audio'];

                                          if (audio is String) {
                                            playAyah(audio);
                                          }
                                        },
                                        icon: const Icon(
                                          Icons.play_circle_fill,
                                          color: _quranGreen,
                                          size: 32,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
