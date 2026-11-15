
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
          ? const Center(child: CircularProgressIndicator())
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
                        trailing: const Icon(Icons.arrow_forward_ios),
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
  bool isLoadingAudio = false;
  String? error;

  int currentAyahIndex = -1;
  PlayerState playerState = PlayerState.stopped;

  String edition = 'ar.alafasy';

  StreamSubscription<void>? completionSubscription;
  StreamSubscription<PlayerState>? stateSubscription;

  final Map<String, String> reciters = {
    'مشاري العفاسي': 'ar.alafasy',
    'محمود خليل الحصري': 'ar.husary',
    'عبد الباسط عبد الصمد': 'ar.abdulbasitmurattal',
  };

  bool get isPlaying => playerState == PlayerState.playing;
  bool get isPaused => playerState == PlayerState.paused;

  String get savedPositionKey =>
      'quran_last_ayah_${widget.surahNumber}';

  @override
  void initState() {
    super.initState();

    completionSubscription =
        player.onPlayerComplete.listen((_) {
      playNextAyah();
    });

    stateSubscription =
        player.onPlayerStateChanged.listen((state) {
      if (!mounted) return;

      setState(() {
        playerState = state;
      });
    });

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
      final loadedAyahs = data['data']['ayahs'] as List<dynamic>;

      final prefs = await SharedPreferences.getInstance();
      final savedIndex = prefs.getInt(savedPositionKey) ?? 0;

      if (!mounted) return;

      setState(() {
        ayahs = loadedAyahs;
        currentAyahIndex = loadedAyahs.isEmpty
            ? -1
            : savedIndex.clamp(0, loadedAyahs.length - 1);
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

  Future<void> saveReadingPosition(int index) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setInt(savedPositionKey, index);
  }

  Future<void> playAyahAt(int index) async {
    if (index < 0 || index >= ayahs.length || isLoadingAudio) {
      return;
    }

    final ayah = ayahs[index];
    final audioUrl = ayah['audio'];

    if (audioUrl is! String || audioUrl.isEmpty) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('رابط التلاوة غير متاح لهذه الآية'),
        ),
      );
      return;
    }

    setState(() {
      isLoadingAudio = true;
      currentAyahIndex = index;
    });

    try {
      await player.stop();
      await saveReadingPosition(index);
      await player.play(UrlSource(audioUrl));
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذر تشغيل التلاوة: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isLoadingAudio = false;
        });
      }
    }
  }

  Future<void> playNextAyah() async {
    if (!mounted || ayahs.isEmpty) return;

    final nextIndex = currentAyahIndex + 1;

    if (nextIndex < ayahs.length) {
      await playAyahAt(nextIndex);
    } else {
      setState(() {
        playerState = PlayerState.completed;
      });
    }
  }

  Future<void> pauseRecitation() async {
    await player.pause();
  }

  Future<void> resumeRecitation() async {
    await player.resume();
  }

  Future<void> stopRecitation() async {
    await player.stop();

    if (!mounted) return;

    setState(() {
      playerState = PlayerState.stopped;
    });
  }

  Future<void> changeReciter(String? value) async {
    if (value == null || isLoadingAudio) return;

    await player.stop();

    if (!mounted) return;

    setState(() {
      edition = value;
      playerState = PlayerState.stopped;
      currentAyahIndex = -1;
    });

    await loadSurah();
  }

  @override
  void dispose() {
    completionSubscription?.cancel();
    stateSubscription?.cancel();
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
              onChanged: isLoadingAudio ? null : changeReciter,
            ),
          ),

          if (currentAyahIndex >= 0 && ayahs.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Card(
                color: const Color(0xFFEAF3EF),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      Text(
                        'الآية ${ayahs[currentAyahIndex]['numberInSurah']}',
                        style: const TextStyle(
                          color: _quranGreen,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (isLoadingAudio)
                        const CircularProgressIndicator()
                      else
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              onPressed: isPlaying
                                  ? pauseRecitation
                                  : isPaused
                                      ? resumeRecitation
                                      : () => playAyahAt(currentAyahIndex),
                              icon: Icon(
                                isPlaying
                                    ? Icons.pause_circle
                                    : Icons.play_circle,
                                size: 38,
                                color: _quranGreen,
                              ),
                            ),
                            IconButton(
                              onPressed: stopRecitation,
                              icon: const Icon(
                                Icons.stop_circle,
                                size: 38,
                                color: Colors.red,
                              ),
                            ),
                          ],
                        ),
                      Text(
                        isPlaying
                            ? 'التلاوة تعمل'
                            : isPaused
                                ? 'التلاوة متوقفة مؤقتًا'
                                : 'يمكنك استكمال القراءة من هذا الموضع',
                      ),
                    ],
                  ),
                ),
              ),
            ),

          Expanded(
            child: loading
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
                              onPressed: loadSurah,
                              child: const Text('إعادة المحاولة'),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: ayahs.length,
                        itemBuilder: (context, index) {
                          final ayah = ayahs[index];
                          final isCurrent = index == currentAyahIndex;

                          return Card(
                            color: isCurrent
                                ? const Color(0xFFEAF3EF)
                                : null,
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
                                        onPressed: isLoadingAudio
                                            ? null
                                            : () => playAyahAt(index),
                                        icon: Icon(
                                          isCurrent && isPlaying
                                              ? Icons.graphic_eq
                                              : Icons.play_circle_fill,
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
