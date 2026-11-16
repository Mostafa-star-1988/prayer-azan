
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:audio_service/audio_service.dart';

import '../services/quran_audio_handler.dart';

const Color _quranPurple = Color(0xFF3A2543);
const Color _quranGold = Color(0xFFE5C891);
const Color _quranBackground = Color(0xFFF8F5EF);
const Color _quranCard = Color(0xFFFFFDFA);

const String _bookmarkKey = 'quran_bookmark';

class QuranScreen extends StatefulWidget {
  const QuranScreen({super.key});

  @override
  State<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends State<QuranScreen> {
  List<dynamic> surahs = [];
  bool loading = true;
  String? error;
  Map<String, dynamic>? bookmark;

  @override
  void initState() {
    super.initState();
    loadBookmark();
    loadSurahs();
  }

  Future<void> loadBookmark() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getString(_bookmarkKey);

    if (!mounted) return;

    if (value != null) {
      try {
        final decoded = jsonDecode(value);
        if (decoded is Map<String, dynamic>) {
          setState(() => bookmark = decoded);
        }
      } catch (_) {
        setState(() => bookmark = null);
      }
    }
  }

  Future<void> loadSurahs() async {
    if (!mounted) return;

    setState(() {
      loading = true;
      error = null;
    });

    try {
      final response = await http
          .get(Uri.parse('https://api.alquran.cloud/v1/surah'))
          .timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        throw Exception('تعذر تحميل قائمة السور');
      }

      final decoded = jsonDecode(response.body);

      if (decoded is! Map || decoded['data'] is! List) {
        throw Exception('بيانات السور غير صالحة');
      }

      if (!mounted) return;

      setState(() {
        surahs = decoded['data'] as List<dynamic>;
        loading = false;
        error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        error = 'تعذر تحميل السور: $e';
      });
    }
  }

  void openSurah(int number, String name) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => QuranReaderScreen(
          surahNumber: number,
          surahName: name,
        ),
      ),
    ).then((_) => loadBookmark());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _quranBackground,
      appBar: AppBar(
        title: const Text('القرآن الكريم'),
        backgroundColor: _quranCard,
        foregroundColor: _quranPurple,
        centerTitle: true,
      ),
      body: loading
          ? const Center(
              child: CircularProgressIndicator(color: _quranPurple),
            )
          : error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(error!, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: loadSurahs,
                          child: const Text('إعادة المحاولة'),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    if (bookmark != null)
                      Card(
                        margin: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                        color: const Color(0xFFEDE6EF),
                        child: ListTile(
                          leading: const Icon(
                            Icons.bookmark,
                            color: _quranPurple,
                            size: 30,
                          ),
                          title: const Text(
                            'متابعة القراءة من موضع الحفظ',
                            style: TextStyle(
                              color: _quranPurple,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          subtitle: Text(
                            '${bookmark!['surahName'] ?? ''} • '
                            'الآية ${bookmark!['ayahNumber'] ?? ''} • '
                            'الصفحة ${bookmark!['page'] ?? 'غير محددة'}',
                          ),
                          trailing: const Icon(
                            Icons.arrow_forward_ios,
                            color: _quranPurple,
                          ),
                          onTap: () {
                            final number = bookmark!['surahNumber'];
                            final name = bookmark!['surahName'];

                            if (number is int && name is String) {
                              openSurah(number, name);
                            }
                          },
                        ),
                      ),
                    Expanded(
                      child: ListView.builder(
                        itemCount: surahs.length,
                        itemBuilder: (context, index) {
                          final surah = surahs[index];

                          return Card(
                            color: _quranCard,
                            margin: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 5,
                            ),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: _quranPurple,
                                foregroundColor: Colors.white,
                                child: Text('${surah['number']}'),
                              ),
                              title: Text(
                                surah['name']?.toString() ?? '',
                                style: const TextStyle(
                                  color: _quranPurple,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Text(
                                '${surah['englishName']} • '
                                '${surah['numberOfAyahs']} آية',
                              ),
                              trailing: const Icon(
                                Icons.arrow_forward_ios,
                                color: _quranGold,
                              ),
                              onTap: () {
                                final number = surah['number'];
                                final name = surah['name'];

                                if (number is int && name is String) {
                                  openSurah(number, name);
                                }
                              },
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

class QuranReaderScreen extends StatefulWidget {
  final int surahNumber;
  final String surahName;

  const QuranReaderScreen({
    super.key,
    required this.surahNumber,
    required this.surahName,
  });

  @override
  State<QuranReaderScreen> createState() => _QuranReaderScreenState();
}

class _QuranReaderScreenState extends State<QuranReaderScreen> {
  late final QuranAudioHandler handler;

  List<dynamic> ayahs = [];

  bool loading = true;
  bool isLoadingAudio = false;
  bool isPlaying = false;
  bool isPaused = false;
  bool isCompleted = false;

  String? error;

  int currentAyahIndex = -1;
  int? bookmarkedAyahIndex;
  int? bookmarkedPage;

  String edition = 'ar.alafasy';

  StreamSubscription<MediaItem?>? mediaItemSubscription;
  StreamSubscription<PlaybackState>? playbackSubscription;

  final Map<String, String> reciters = {
    'مشاري العفاسي': 'ar.alafasy',
    'محمود خليل الحصري': 'ar.husary',
    'عبد الباسط عبد الصمد': 'ar.abdulbasitmurattal',
  };

  String get savedPositionKey =>
      'quran_last_ayah_${widget.surahNumber}';

  @override
  void initState() {
    super.initState();

    handler = QuranAudioHandler.instance;

    mediaItemSubscription = handler.mediaItem.listen(
      _onMediaItemChanged,
    );

    playbackSubscription = handler.playbackState.listen(
      _onPlaybackStateChanged,
    );

    loadSurah();
  }

  void _onMediaItemChanged(MediaItem? item) {
    if (!mounted || item == null) return;

    final index = item.extras?['ayahIndex'];

    if (index is! int || index < 0 || index >= ayahs.length) {
      return;
    }

    setState(() {
      currentAyahIndex = index;
    });

    unawaited(saveReadingPosition(index));
  }

  void _onPlaybackStateChanged(PlaybackState state) {
    if (!mounted) return;

    final processing = state.processingState;

    setState(() {
      isPlaying = state.playing;
      isPaused = !state.playing &&
          processing == AudioProcessingState.ready;
      isCompleted = processing == AudioProcessingState.completed;
      isLoadingAudio =
          processing == AudioProcessingState.loading ||
          processing == AudioProcessingState.buffering;
    });
  }

  Future<void> loadSurah() async {
    if (!mounted) return;

    setState(() {
      loading = true;
      error = null;
    });

    try {
      final response = await http
          .get(
            Uri.parse(
              'https://api.alquran.cloud/v1/surah/'
              '${widget.surahNumber}/$edition',
            ),
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        throw Exception('تعذر تحميل السورة');
      }

      final decoded = jsonDecode(response.body);

      if (decoded is! Map ||
          decoded['data'] is! Map ||
          decoded['data']['ayahs'] is! List) {
        throw Exception('بيانات السورة غير صالحة');
      }

      final loadedAyahs = decoded['data']['ayahs'] as List<dynamic>;

      final prefs = await SharedPreferences.getInstance();
      final savedIndex = prefs.getInt(savedPositionKey) ?? 0;

      final bookmarkValue = prefs.getString(_bookmarkKey);
      int? savedBookmarkIndex;
      int? savedPage;

      if (bookmarkValue != null) {
        try {
          final savedBookmark = jsonDecode(bookmarkValue);

          if (savedBookmark is Map &&
              savedBookmark['surahNumber'] == widget.surahNumber) {
            final ayahNumber = savedBookmark['ayahNumber'];
            savedPage = savedBookmark['page'] is int
                ? savedBookmark['page'] as int
                : null;

            if (ayahNumber is int) {
              final foundIndex = loadedAyahs.indexWhere(
                (ayah) =>
                    ayah is Map && ayah['numberInSurah'] == ayahNumber,
              );

              if (foundIndex >= 0) {
                savedBookmarkIndex = foundIndex;
              }
            }
          }
        } catch (_) {
          // تجاهل بيانات الحفظ غير الصالحة.
        }
      }

      if (!mounted) return;

      setState(() {
        ayahs = loadedAyahs;

        bookmarkedAyahIndex = savedBookmarkIndex;
        bookmarkedPage = savedPage;

        currentAyahIndex = loadedAyahs.isEmpty
            ? -1
            : (savedBookmarkIndex ?? savedIndex)
                .clamp(0, loadedAyahs.length - 1)
                .toInt();

        loading = false;
        error = null;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        loading = false;
        error = 'تعذر تحميل السورة: $e';
      });
    }
  }

  Future<void> saveReadingPosition(int index) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(savedPositionKey, index);
  }

  Future<void> saveBookmark(int index) async {
    if (index < 0 || index >= ayahs.length) return;

    final ayah = ayahs[index];
    if (ayah is! Map) return;

    final ayahNumber = ayah['numberInSurah'];
    final page = ayah['page'];

    final bookmarkData = <String, dynamic>{
      'surahNumber': widget.surahNumber,
      'surahName': widget.surahName,
      'ayahNumber': ayahNumber is int ? ayahNumber : index + 1,
      'page': page is int ? page : null,
    };

    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(
      _bookmarkKey,
      jsonEncode(bookmarkData),
    );

    await saveReadingPosition(index);

    if (!mounted) return;

    setState(() {
      bookmarkedAyahIndex = index;
      bookmarkedPage = page is int ? page : null;
      currentAyahIndex = index;
    });

    _showMessage(
      'تم حفظ موضعك عند الآية ${ayahNumber ?? index + 1}'
      '${page is int ? ' - الصفحة $page' : ''}',
    );
  }

  Future<void> removeBookmark() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_bookmarkKey);

    if (!mounted) return;

    setState(() {
      bookmarkedAyahIndex = null;
      bookmarkedPage = null;
    });

    _showMessage('تم حذف علامة الحفظ');
  }

  Future<void> playAyahAt(int index) async {
    if (!mounted ||
        index < 0 ||
        index >= ayahs.length ||
        isLoadingAudio) {
      return;
    }

    try {
      final List<MediaItem> items = [];

      for (int i = 0; i < ayahs.length; i++) {
        final ayah = ayahs[i];

        if (ayah is! Map) {
          throw Exception('بيانات إحدى الآيات غير صالحة');
        }

        final audioUrl = ayah['audio'];

        if (audioUrl is! String || audioUrl.isEmpty) {
          throw Exception('رابط صوت إحدى الآيات غير متاح');
        }

        final ayahNumber = ayah['numberInSurah'] ?? i + 1;

        items.add(
          MediaItem(
            id: audioUrl,
            title: 'الآية $ayahNumber - ${widget.surahName}',
            album: 'القرآن الكريم',
            artist: _reciterName,
            extras: {
              'ayahIndex': i,
              'surahNumber': widget.surahNumber,
            },
          ),
        );
      }

      setState(() {
        currentAyahIndex = index;
        isLoadingAudio = true;
        isCompleted = false;
      });

      await saveReadingPosition(index);

      await handler.loadPlaylist(
        items: items,
        initialIndex: index,
        autoPlay: true,
      );
    } catch (e) {
      if (!mounted) return;
      _showMessage('تعذر تشغيل التلاوة: $e');
    } finally {
      if (mounted) {
        setState(() {
          isLoadingAudio = false;
        });
      }
    }
  }

  String get _reciterName {
    return reciters.entries
        .firstWhere(
          (entry) => entry.value == edition,
          orElse: () => reciters.entries.first,
        )
        .key;
  }

  Future<void> pauseRecitation() async {
    try {
      await handler.pause();
    } catch (_) {
      if (mounted) _showMessage('تعذر إيقاف التلاوة مؤقتًا');
    }
  }

  Future<void> resumeRecitation() async {
    try {
      await handler.play();
    } catch (_) {
      if (mounted) _showMessage('تعذر استكمال التلاوة');
    }
  }

  Future<void> stopRecitation() async {
    try {
      await handler.stop();

      if (!mounted) return;

      setState(() {
        isPlaying = false;
        isPaused = false;
        isCompleted = false;
        isLoadingAudio = false;
      });
    } catch (_) {
      if (mounted) _showMessage('تعذر إيقاف التلاوة');
    }
  }

  Future<void> changeReciter(String? value) async {
    if (value == null ||
        isLoadingAudio ||
        loading ||
        value == edition) {
      return;
    }

    try {
      await handler.stop();

      if (!mounted) return;

      setState(() {
        edition = value;
        isPlaying = false;
        isPaused = false;
        isCompleted = false;
      });

      await loadSurah();
    } catch (_) {
      if (mounted) _showMessage('تعذر تغيير القارئ');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  void dispose() {
    mediaItemSubscription?.cancel();
    playbackSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _quranBackground,
      appBar: AppBar(
        title: Text(widget.surahName),
        backgroundColor: _quranCard,
        foregroundColor: _quranPurple,
        centerTitle: true,
        actions: [
          if (bookmarkedAyahIndex != null)
            IconButton(
              tooltip: 'حذف علامة الحفظ',
              onPressed: removeBookmark,
              icon: const Icon(
                Icons.bookmark_remove,
                color: _quranPurple,
              ),
            ),
        ],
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
              onChanged:
                  (isLoadingAudio || loading) ? null : changeReciter,
            ),
          ),

          if (currentAyahIndex >= 0 &&
              currentAyahIndex < ayahs.length)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Card(
                color: const Color(0xFFEDE6EF),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      Text(
                        'الآية '
                        '${ayahs[currentAyahIndex]['numberInSurah']}'
                        '${ayahs[currentAyahIndex]['page'] is int
                            ? ' • الصفحة ${ayahs[currentAyahIndex]['page']}'
                            : ''}',
                        style: const TextStyle(
                          color: _quranPurple,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (isLoadingAudio)
                        const CircularProgressIndicator(
                          color: _quranPurple,
                        )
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
                                color: _quranPurple,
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
                            IconButton(
                              tooltip: 'حفظ موضع القراءة',
                              onPressed: () => saveBookmark(currentAyahIndex),
                              icon: Icon(
                                bookmarkedAyahIndex == currentAyahIndex
                                    ? Icons.bookmark
                                    : Icons.bookmark_border,
                                size: 34,
                                color: _quranGold,
                              ),
                            ),
                          ],
                        ),
                      Text(
                        isPlaying
                            ? 'التلاوة تعمل'
                            : isPaused
                                ? 'التلاوة متوقفة مؤقتًا'
                                : isCompleted
                                    ? 'انتهت تلاوة السورة'
                                    : 'يمكنك استكمال القراءة من هذا الموضع',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),

          Expanded(
            child: loading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: _quranPurple,
                    ),
                  )
                : error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(error!, textAlign: TextAlign.center),
                              const SizedBox(height: 16),
                              ElevatedButton(
                                onPressed: loadSurah,
                                child: const Text('إعادة المحاولة'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ayahs.isEmpty
                        ? const Center(
                            child: Text('لا توجد آيات لعرضها'),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(12),
                            itemCount: ayahs.length,
                            itemBuilder: (context, index) {
                              final ayah = ayahs[index];

                              if (ayah is! Map) {
                                return const SizedBox.shrink();
                              }

                              final isCurrent =
                                  index == currentAyahIndex;
                              final isBookmarked =
                                  index == bookmarkedAyahIndex;

                              final page = ayah['page'];

                              return Card(
                                color: isCurrent
                                    ? const Color(0xFFEDE6EF)
                                    : _quranCard,
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Text(
                                        ayah['text']?.toString() ?? '',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          fontSize: 23,
                                          height: 2,
                                          color: _quranPurple,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              'آية ${ayah['numberInSurah']}'
                                              '${page is int
                                                  ? ' • صفحة $page'
                                                  : ''}',
                                            ),
                                          ),
                                          IconButton(
                                            tooltip: isBookmarked
                                                ? 'الموضع المحفوظ'
                                                : 'حفظ موضع القراءة',
                                            onPressed: () => saveBookmark(index),
                                            icon: Icon(
                                              isBookmarked
                                                  ? Icons.bookmark
                                                  : Icons.bookmark_border,
                                              color: _quranGold,
                                              size: 28,
                                            ),
                                          ),
                                          IconButton(
                                            onPressed: isLoadingAudio
                                                ? null
                                                : () => playAyahAt(index),
                                            icon: Icon(
                                              isCurrent && isPlaying
                                                  ? Icons.graphic_eq
                                                  : Icons.play_circle_fill,
                                              color: _quranPurple,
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
