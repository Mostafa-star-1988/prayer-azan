
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/quran_audio_download_service.dart';
import '../services/quran_audio_handler.dart';
import '../services/quran_data_service.dart';

const Color _quranPurple = Color(0xFF3A2543);
const Color _quranGold = Color(0xFFE5C891);
const Color _quranBackground = Color(0xFFF8F5EF);
const Color _quranCard = Color(0xFFFFFDFA);

const String _bookmarkKey = 'quran_bookmark';
const String _lastReadingKey = 'quran_last_reading_position';

class QuranScreen extends StatefulWidget {
  const QuranScreen({super.key});

  @override
  State<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends State<QuranScreen> {
  final QuranDataService _quranDataService = QuranDataService.instance;

  List<dynamic> surahs = [];
  final Set<int> _cachedSurahNumbers = {};
  final Set<int> _downloadingSurahNumbers = {};

  bool loading = true;
  String? error;

  Map<String, dynamic>? bookmark;
  Map<String, dynamic>? lastReadingPosition;

  @override
  void initState() {
    super.initState();

    loadBookmark();
    loadLastReadingPosition();
    loadSurahs();
  }

  Future<void> loadBookmark() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final value = prefs.getString(_bookmarkKey);

      if (!mounted) return;

      if (value == null) {
        setState(() => bookmark = null);
        return;
      }

      final decoded = jsonDecode(value);

      setState(() {
        bookmark = decoded is Map
            ? Map<String, dynamic>.from(decoded)
            : null;
      });
    } catch (e) {
      debugPrint('Bookmark loading error: $e');

      if (mounted) {
        setState(() => bookmark = null);
      }
    }
  }

  Future<void> loadLastReadingPosition() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final value = prefs.getString(_lastReadingKey);

      if (!mounted) return;

      if (value == null) {
        setState(() => lastReadingPosition = null);
        return;
      }

      final decoded = jsonDecode(value);

      setState(() {
        lastReadingPosition = decoded is Map
            ? Map<String, dynamic>.from(decoded)
            : null;
      });
    } catch (e) {
      debugPrint('Reading position loading error: $e');

      if (mounted) {
        setState(() => lastReadingPosition = null);
      }
    }
  }

  Future<bool> loadSurahs() async {
    if (!mounted) return false;

    setState(() {
      loading = true;
      error = null;
    });

    try {
      final loadedSurahs = await _quranDataService.getSurahList();

      if (!mounted) return false;

      setState(() {
        surahs = loadedSurahs;
        loading = false;
        error = null;
      });
      await _refreshCachedSurahs();

      return true;
    } catch (e) {
      debugPrint('Surah list error: $e');

      if (!mounted) return false;

      setState(() {
        loading = false;
        error = 'تعذر تحميل السور: $e';
      });

      return false;
    }
  }

  Future<void> _refreshCachedSurahs() async {
    try {
      final cached = await _quranDataService.getCachedSurahNumbers();
      if (!mounted) return;
      setState(() {
        _cachedSurahNumbers
          ..clear()
          ..addAll(cached);
      });
    } catch (e) {
      debugPrint('Cached Quran list error: $e');
    }
  }

  Future<void> _downloadSurahText(int number) async {
    if (_cachedSurahNumbers.contains(number) ||
        _downloadingSurahNumbers.contains(number)) {
      return;
    }

    setState(() => _downloadingSurahNumbers.add(number));

    try {
      await _quranDataService.getSurahAyahs(number, 'ar.alafasy');
      if (!mounted) return;

      setState(() => _cachedSurahNumbers.add(number));

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم حفظ نص السورة للقراءة دون إنترنت'),
        ),
      );
    } catch (e) {
      debugPrint('Quran text download error: $e');
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذر حفظ السورة. تحقق من اتصال الإنترنت وحاول مجددًا.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _downloadingSurahNumbers.remove(number));
      }
    }
  }

  void openSurah(
    int number,
    String name, {
    int? initialAyahNumber,
  }) {
    if (number < 1 || number > 114) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => QuranReaderScreen(
          surahNumber: number,
          surahName: name,
          initialAyahNumber: initialAyahNumber,
        ),
      ),
    ).then((_) {
      if (!mounted) return;

      loadBookmark();
      loadLastReadingPosition();
    });
  }

  void continueReading() {
    final position = lastReadingPosition;
    if (position == null) return;

    final number = position['surahNumber'];
    final name = position['surahName'];
    final ayahNumber = position['ayahNumber'];

    if (number is int && name is String) {
      openSurah(
        number,
        name,
        initialAyahNumber:
            ayahNumber is int ? ayahNumber : 1,
      );
    }
  }

  void openBookmark() {
    final savedBookmark = bookmark;
    if (savedBookmark == null) return;

    final number = savedBookmark['surahNumber'];
    final name = savedBookmark['surahName'];
    final ayahNumber = savedBookmark['ayahNumber'];

    if (number is int && name is String) {
      openSurah(
        number,
        name,
        initialAyahNumber:
            ayahNumber is int ? ayahNumber : 1,
      );
    }
  }

  Widget _buildSavedPositionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
    Color? color,
  }) {
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      color: color ?? const Color(0xFFEDE6EF),
      child: ListTile(
        leading: Icon(
          icon,
          color: _quranPurple,
          size: 30,
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: _quranPurple,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Text(subtitle),
        trailing: const Icon(
          Icons.arrow_forward_ios,
          color: _quranPurple,
        ),
        onTap: onTap,
      ),
    );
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
                        Text(
                          error!,
                          textAlign: TextAlign.center,
                        ),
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
                    if (lastReadingPosition != null)
                      _buildSavedPositionCard(
                        title: 'متابعة القراءة',
                        subtitle:
                            '${lastReadingPosition!['surahName'] ?? ''} • '
                            'الآية ${lastReadingPosition!['ayahNumber'] ?? ''} • '
                            'الصفحة ${lastReadingPosition!['page'] ?? 'غير محددة'}',
                        icon: Icons.menu_book,
                        onTap: continueReading,
                      ),
                    if (bookmark != null)
                      _buildSavedPositionCard(
                        title: 'العلامة المرجعية',
                        subtitle:
                            '${bookmark!['surahName'] ?? ''} • '
                            'الآية ${bookmark!['ayahNumber'] ?? ''} • '
                            'الصفحة ${bookmark!['page'] ?? 'غير محددة'}',
                        icon: Icons.bookmark,
                        color: const Color(0xFFF3EBD9),
                        onTap: openBookmark,
                      ),
                    Expanded(
                      child: ListView.builder(
                        itemCount: surahs.length,
                        itemBuilder: (context, index) {
                          final surah = surahs[index];

                          if (surah is! Map) {
                            return const SizedBox.shrink();
                          }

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
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (surah['number'] is int)
                                    _downloadingSurahNumbers.contains(
                                      surah['number'] as int,
                                    )
                                        ? const SizedBox(
                                            width: 40,
                                            height: 40,
                                            child: Padding(
                                              padding: EdgeInsets.all(10),
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: _quranPurple,
                                              ),
                                            ),
                                          )
                                        : IconButton(
                                            tooltip: _cachedSurahNumbers.contains(
                                              surah['number'] as int,
                                            )
                                                ? 'نص السورة محفوظ دون إنترنت'
                                                : 'حفظ نص السورة دون إنترنت',
                                            onPressed: _cachedSurahNumbers.contains(
                                              surah['number'] as int,
                                            )
                                                ? null
                                                : () => _downloadSurahText(
                                                      surah['number'] as int,
                                                    ),
                                            icon: Icon(
                                              _cachedSurahNumbers.contains(
                                                surah['number'] as int,
                                              )
                                                  ? Icons.cloud_done
                                                  : Icons.download_for_offline_outlined,
                                              color: _quranPurple,
                                            ),
                                          ),
                                  const Icon(
                                    Icons.arrow_forward_ios,
                                    color: _quranGold,
                                  ),
                                ],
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
  final int? initialAyahNumber;

  const QuranReaderScreen({
    super.key,
    required this.surahNumber,
    required this.surahName,
    this.initialAyahNumber,
  });

  @override
  State<QuranReaderScreen> createState() =>
      _QuranReaderScreenState();
}

class _QuranReaderScreenState extends State<QuranReaderScreen> {
  late final QuranAudioHandler handler;
  final QuranAudioDownloadService _audioDownloadService =
      QuranAudioDownloadService.instance;

  List<dynamic> ayahs = [];
  File? _downloadedAudioFile;
  bool _isDownloadingSurahAudio = false;
  double? _audioDownloadProgress;

  bool loading = true;
  bool isLoadingAudio = false;
  bool isPlaying = false;
  bool isPaused = false;
  bool isCompleted = false;

  bool _restoringScroll = false;
  bool _ownsCurrentAudio = false;

  String? error;

  int currentAyahIndex = -1;
  int? bookmarkedAyahIndex;
  int? bookmarkedPage;

  String edition = 'ar.alafasy';
  static const String _savedReciterKey = 'quran_selected_reciter';

  StreamSubscription<MediaItem?>? mediaItemSubscription;
  StreamSubscription<PlaybackState>? playbackSubscription;

  final ScrollController _scrollController = ScrollController();
  final List<GlobalKey> _ayahKeys = [];

  Timer? _readingSaveDebounce;

  final Map<String, String> reciters = {
    'مشاري العفاسي': 'ar.alafasy',
    'محمود خليل الحصري': 'ar.husary',
    'عبد الباسط عبد الصمد': 'ar.abdulbasit',
  };

  String get savedPositionKey =>
      'quran_last_ayah_${widget.surahNumber}';

  String get _reciterName {
    return reciters.entries
        .firstWhere(
          (entry) => entry.value == edition,
          orElse: () => reciters.entries.first,
        )
        .key;
  }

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

    _initializeReader();
  }

  Future<void> _initializeReader() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedEdition = prefs.getString(_savedReciterKey);
      if (savedEdition != null &&
          reciters.values.contains(savedEdition) &&
          mounted) {
        setState(() => edition = savedEdition);
      }
    } catch (e) {
      debugPrint('Quran reciter preference load error: $e');
    }

    if (!mounted) return;
    await loadSurah();
    await _refreshDownloadedSurahAudio();
  }

  Future<void> _refreshDownloadedSurahAudio() async {
    try {
      final file = await _audioDownloadService.fileFor(
        surahNumber: widget.surahNumber,
        edition: edition,
      );
      final exists = await file.exists() && await file.length() > 0;
      if (!mounted) return;
      setState(() {
        _downloadedAudioFile = exists ? file : null;
      });
    } catch (e) {
      debugPrint('Downloaded Quran audio lookup error: $e');
    }
  }

  Future<void> _downloadCurrentSurahAudio() async {
    if (_isDownloadingSurahAudio) return;

    setState(() {
      _isDownloadingSurahAudio = true;
      _audioDownloadProgress = null;
    });

    try {
      final file = await _audioDownloadService.downloadSurah(
        surahNumber: widget.surahNumber,
        edition: edition,
        bitrate: 64,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _audioDownloadProgress =
                total == null || total <= 0 ? null : received / total;
          });
        },
      );

      if (!mounted) return;
      setState(() {
        _downloadedAudioFile = file;
        _audioDownloadProgress = 1;
      });
      _showMessage('تم تنزيل تلاوة السورة وحفظها على الجهاز');
    } catch (e) {
      debugPrint('Surah audio download error: $e');
      if (mounted) {
        _showMessage('تعذر تنزيل التلاوة. تحقق من الاتصال وحاول مجددًا.');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isDownloadingSurahAudio = false;
          _audioDownloadProgress = null;
        });
      }
    }
  }

  Future<void> _deleteDownloadedSurahAudio() async {
    final file = _downloadedAudioFile;
    if (file == null) return;

    try {
      final currentItem = handler.mediaItem.value;
      if (currentItem?.id == file.uri.toString()) {
        await handler.stopAllAudio();
      }

      await _audioDownloadService.deleteSurah(
        surahNumber: widget.surahNumber,
        edition: edition,
        bitrate: 64,
      );
      if (!mounted) return;
      setState(() => _downloadedAudioFile = null);
      _showMessage('تم حذف التلاوة المحفوظة من الجهاز');
    } catch (e) {
      debugPrint('Delete downloaded Quran audio error: $e');
      if (mounted) _showMessage('تعذر حذف ملف التلاوة');
    }
  }

  Future<void> _playDownloadedSurahAudio() async {
    final file = _downloadedAudioFile;
    if (file == null || !await file.exists() || isLoadingAudio) return;

    setState(() {
      isLoadingAudio = true;
      isCompleted = false;
      isPaused = false;
      currentAyahIndex = 0;
    });

    try {
      final item = MediaItem(
        id: file.uri.toString(),
        title: widget.surahName,
        album: 'القرآن الكريم - محفوظ دون إنترنت',
        artist: _reciterName,
        extras: {
          'audio_type': 'quran_surah',
          'surahNumber': widget.surahNumber,
          'ayahIndex': 0,
          'offline': true,
        },
      );

      await handler.loadPlaylist(
        items: [item],
        initialIndex: 0,
        autoPlay: true,
      );

      if (!mounted) return;
      setState(() => _ownsCurrentAudio = true);
    } catch (e) {
      debugPrint('Offline Quran playback error: $e');
      if (mounted) _showMessage('تعذر تشغيل التلاوة المحفوظة');
    } finally {
      if (mounted) setState(() => isLoadingAudio = false);
    }
  }

  // --------------------------------------------------
  // التحقق من أن المقطع الحالي تابع لهذه السورة
  // --------------------------------------------------

  void _onMediaItemChanged(MediaItem? item) {
    if (!mounted) return;

    final extras = item?.extras;

    final belongsToThisSurah =
        (extras?['audio_type'] == 'quran' ||
            extras?['audio_type'] == 'quran_surah') &&
        extras?['surahNumber'] == widget.surahNumber &&
        extras?['ayahIndex'] is int;

    if (!belongsToThisSurah) {
      if (_ownsCurrentAudio ||
          isPlaying ||
          isPaused ||
          isLoadingAudio) {
        setState(() {
          _ownsCurrentAudio = false;
          isPlaying = false;
          isPaused = false;
          isLoadingAudio = false;
          isCompleted = false;
        });
      }

      return;
    }

    final index = extras!['ayahIndex'] as int;

    if (index < 0 || index >= ayahs.length) return;

    setState(() {
      _ownsCurrentAudio = true;
      currentAyahIndex = index;
    });

    unawaited(saveReadingPosition(index));
  }

  // --------------------------------------------------
  // استقبال حالة تشغيل السورة الحالية فقط
  // --------------------------------------------------

  void _onPlaybackStateChanged(PlaybackState state) {
    if (!mounted || !_ownsCurrentAudio) return;

    final processing = state.processingState;

    setState(() {
      isPlaying = state.playing;

      isPaused = !state.playing &&
          processing == AudioProcessingState.ready;

      isCompleted =
          processing == AudioProcessingState.completed;

      isLoadingAudio =
          processing == AudioProcessingState.loading ||
          processing == AudioProcessingState.buffering;
    });
  }

  // --------------------------------------------------
  // تحميل السورة
  // --------------------------------------------------

  Future<bool> loadSurah() async {
    if (!mounted) return false;

    setState(() {
      loading = true;
      error = null;
    });

    try {
      final loadedAyahs = await _quranDataService.getSurahAyahs(
        widget.surahNumber,
        edition,
      );

      final prefs = await SharedPreferences.getInstance();

      final savedIndex =
          prefs.getInt(savedPositionKey) ?? 0;

      int? savedBookmarkIndex;
      int? savedPage;

      final bookmarkValue =
          prefs.getString(_bookmarkKey);

      if (bookmarkValue != null) {
        try {
          final savedBookmark = jsonDecode(bookmarkValue);

          if (savedBookmark is Map &&
              savedBookmark['surahNumber'] ==
                  widget.surahNumber) {
            final ayahNumber =
                savedBookmark['ayahNumber'];

            savedPage = savedBookmark['page'] is int
                ? savedBookmark['page'] as int
                : null;

            if (ayahNumber is int) {
              final foundIndex = loadedAyahs.indexWhere(
                (ayah) =>
                    ayah is Map &&
                    ayah['numberInSurah'] == ayahNumber,
              );

              if (foundIndex >= 0) {
                savedBookmarkIndex = foundIndex;
              }
            }
          }
        } catch (e) {
          debugPrint('Invalid bookmark data: $e');
        }
      }

      int initialIndex = 0;

      if (widget.initialAyahNumber != null) {
        final requestedIndex = loadedAyahs.indexWhere(
          (ayah) =>
              ayah is Map &&
              ayah['numberInSurah'] ==
                  widget.initialAyahNumber,
        );

        if (requestedIndex >= 0) {
          initialIndex = requestedIndex;
        }
      } else if (loadedAyahs.isNotEmpty) {
        initialIndex = savedIndex
            .clamp(0, loadedAyahs.length - 1)
            .toInt();
      }

      if (!mounted) return false;

      setState(() {
        ayahs = loadedAyahs;
        bookmarkedAyahIndex = savedBookmarkIndex;
        bookmarkedPage = savedPage;

        currentAyahIndex =
            loadedAyahs.isEmpty ? -1 : initialIndex;

        _ayahKeys
          ..clear()
          ..addAll(
            List.generate(
              loadedAyahs.length,
              (_) => GlobalKey(),
            ),
          );

        loading = false;
        error = null;
      });

      if (loadedAyahs.isNotEmpty) {
        _restoreReadingPosition(initialIndex);
      }

      return true;
    } catch (e) {
      debugPrint('Surah loading error: $e');

      if (!mounted) return false;

      setState(() {
        loading = false;
        error = 'تعذر تحميل السورة: $e';
      });

      return false;
    }
  }

  // --------------------------------------------------
  // استعادة موضع القراءة
  // --------------------------------------------------

  Future<void> _restoreReadingPosition(int index) async {
    if (index < 0 || index >= _ayahKeys.length) return;

    _restoringScroll = true;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || index >= _ayahKeys.length) return;

      final targetContext = _ayahKeys[index].currentContext;

      if (targetContext != null) {
        await Scrollable.ensureVisible(
          targetContext,
          duration: const Duration(milliseconds: 450),
          alignment: 0.12,
          curve: Curves.easeInOut,
        );
      }

      if (!mounted) return;

      _restoringScroll = false;
    });
  }

  // --------------------------------------------------
  // حفظ موضع القراءة
  // --------------------------------------------------

  Future<void> saveReadingPosition(int index) async {
    if (index < 0 || index >= ayahs.length) return;

    final ayah = ayahs[index];

    if (ayah is! Map) return;

    final ayahNumber = ayah['numberInSurah'];
    final page = ayah['page'];

    final positionData = <String, dynamic>{
      'surahNumber': widget.surahNumber,
      'surahName': widget.surahName,
      'ayahNumber': ayahNumber is int
          ? ayahNumber
          : index + 1,
      'page': page is int ? page : null,
    };

    try {
      final prefs = await SharedPreferences.getInstance();

      await prefs.setInt(savedPositionKey, index);

      await prefs.setString(
        _lastReadingKey,
        jsonEncode(positionData),
      );

      if (!mounted) return;

      if (currentAyahIndex != index) {
        setState(() {
          currentAyahIndex = index;
        });
      }
    } catch (e) {
      debugPrint('Reading position save error: $e');
    }
  }

  void _scheduleVisiblePositionSave() {
    if (_restoringScroll || loading || ayahs.isEmpty) return;

    _readingSaveDebounce?.cancel();

    _readingSaveDebounce = Timer(
      const Duration(milliseconds: 350),
      _saveVisibleReadingPosition,
    );
  }

  Future<void> _saveVisibleReadingPosition() async {
    if (!mounted || _restoringScroll || _ayahKeys.isEmpty) {
      return;
    }

    final screenHeight = MediaQuery.of(context).size.height;

    int? firstVisibleIndex;
    double? firstVisibleTop;

    for (int i = 0; i < _ayahKeys.length; i++) {
      final itemContext = _ayahKeys[i].currentContext;

      if (itemContext == null) continue;

      final renderObject = itemContext.findRenderObject();

      if (renderObject is! RenderBox ||
          !renderObject.hasSize) {
        continue;
      }

      final position = renderObject.localToGlobal(
        Offset.zero,
      );

      final top = position.dy;
      final bottom = top + renderObject.size.height;

      final isVisible =
          bottom > 150 && top < screenHeight - 80;

      if (!isVisible) continue;

      if (firstVisibleTop == null || top < firstVisibleTop) {
        firstVisibleTop = top;
        firstVisibleIndex = i;
      }
    }

    if (firstVisibleIndex != null) {
      await saveReadingPosition(firstVisibleIndex);
    }
  }

  // --------------------------------------------------
  // حفظ العلامة المرجعية
  // --------------------------------------------------

  Future<void> saveBookmark(int index) async {
    if (index < 0 || index >= ayahs.length) return;

    final ayah = ayahs[index];

    if (ayah is! Map) return;

    final ayahNumber = ayah['numberInSurah'];
    final page = ayah['page'];

    final bookmarkData = <String, dynamic>{
      'surahNumber': widget.surahNumber,
      'surahName': widget.surahName,
      'ayahNumber': ayahNumber is int
          ? ayahNumber
          : index + 1,
      'page': page is int ? page : null,
    };

    try {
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
        'تم حفظ العلامة المرجعية عند الآية '
        '${ayahNumber ?? index + 1}',
      );
    } catch (e) {
      debugPrint('Bookmark save error: $e');
      _showMessage('تعذر حفظ العلامة المرجعية');
    }
  }

  Future<void> removeBookmark() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      await prefs.remove(_bookmarkKey);

      if (!mounted) return;

      setState(() {
        bookmarkedAyahIndex = null;
        bookmarkedPage = null;
      });

      _showMessage('تم حذف العلامة المرجعية');
    } catch (e) {
      debugPrint('Bookmark removal error: $e');
      _showMessage('تعذر حذف العلامة المرجعية');
    }
  }

  // --------------------------------------------------
  // تشغيل تلاوة السورة
  // --------------------------------------------------

  Future<void> playAyahAt(int index) async {
    if (!mounted ||
        loading ||
        index < 0 ||
        index >= ayahs.length ||
        isLoadingAudio) {
      return;
    }

    setState(() {
      currentAyahIndex = index;
      isLoadingAudio = true;
      isCompleted = false;
      isPaused = false;
    });

    try {
      final items = <MediaItem>[];

      for (int i = 0; i < ayahs.length; i++) {
        final ayah = ayahs[i];

        if (ayah is! Map) {
          throw Exception('بيانات إحدى الآيات غير صالحة');
        }

        final audioUrl = ayah['audio'];

        if (audioUrl is! String || audioUrl.isEmpty) {
          throw Exception('رابط صوت إحدى الآيات غير متاح');
        }

        final ayahNumber =
            ayah['numberInSurah'] ?? i + 1;

        items.add(
          MediaItem(
            id: audioUrl,
            title: 'الآية $ayahNumber - ${widget.surahName}',
            album: 'القرآن الكريم',
            artist: _reciterName,
            extras: {
              'ayahIndex': i,
              'surahNumber': widget.surahNumber,
              'audio_type': 'quran',
            },
          ),
        );
      }

      await saveReadingPosition(index);

      if (!mounted) return;

      await handler.loadPlaylist(
        items: items,
        initialIndex: index,
        autoPlay: true,
      );

      if (!mounted) return;

      // تأكيد ملكية الشاشة للصوت بعد تحميل قائمة القرآن.
      setState(() {
        _ownsCurrentAudio = true;
      });
    } catch (e) {
      debugPrint('Quran playback error: $e');

      if (!mounted) return;

      setState(() {
        _ownsCurrentAudio = false;
        isPlaying = false;
        isPaused = false;
        isCompleted = false;
      });

      _showMessage('تعذر تشغيل التلاوة: $e');
    } finally {
      if (mounted) {
        setState(() {
          isLoadingAudio = false;
        });
      }
    }
  }

  // --------------------------------------------------
  // إيقاف مؤقت واستكمال
  // --------------------------------------------------

  Future<void> pauseRecitation() async {
    if (!_ownsCurrentAudio) return;

    try {
      await handler.pause();
    } catch (e) {
      debugPrint('Quran pause error: $e');

      if (mounted) {
        _showMessage('تعذر إيقاف التلاوة مؤقتًا');
      }
    }
  }

  Future<void> resumeRecitation() async {
    if (!_ownsCurrentAudio) return;

    try {
      await handler.play();
    } catch (e) {
      debugPrint('Quran resume error: $e');

      if (mounted) {
        _showMessage('تعذر استكمال التلاوة');
      }
    }
  }

  Future<void> stopRecitation() async {
    final currentType = handler.mediaItem.value?.extras?['audio_type'];
    final isQuranTrack =
        currentType == 'quran' || currentType == 'quran_surah';

    // Don't let a stale ownership flag block the visible Stop action.
    // Still protect audio owned by another screen (for example Adhan).
    if (!_ownsCurrentAudio && !isQuranTrack) return;

    try {
      await handler.stopAllAudio();

      if (!mounted) return;

      setState(() {
        _ownsCurrentAudio = false;
        isPlaying = false;
        isPaused = false;
        isCompleted = false;
        isLoadingAudio = false;
      });
    } catch (e) {
      debugPrint('Quran stop error: $e');

      if (mounted) {
        _showMessage('تعذر إيقاف التلاوة');
      }
    }
  }

  // --------------------------------------------------
  // تغيير القارئ مع الحفاظ على موضع القراءة
  // --------------------------------------------------

  Future<void> changeReciter(String? value) async {
    if (value == null ||
        isLoadingAudio ||
        loading ||
        value == edition) {
      return;
    }

    final previousEdition = edition;
    final previousIndex = currentAyahIndex;
    final wasPlaying = _ownsCurrentAudio && isPlaying;

    try {
      if (_ownsCurrentAudio) {
        await handler.stopAllAudio();
      }

      if (!mounted) return;

      setState(() {
        edition = value;
        _ownsCurrentAudio = false;
        isPlaying = false;
        isPaused = false;
        isCompleted = false;
        isLoadingAudio = false;
      });

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_savedReciterKey, value);

      final loaded = await loadSurah();
      await _refreshDownloadedSurahAudio();

      if (!mounted) return;

      if (!loaded) {
        setState(() {
          edition = previousEdition;
        });

        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_savedReciterKey, previousEdition);
        } catch (preferenceError) {
          debugPrint('Quran reciter preference rollback error: $preferenceError');
        }

        // إعادة تحميل القارئ السابق حتى تبقى البيانات متوافقة.
        await loadSurah();
        await _refreshDownloadedSurahAudio();

        _showMessage('تعذر تحميل القارئ المختار');
        return;
      }

      if (previousIndex >= 0 && previousIndex < ayahs.length) {
        await saveReadingPosition(previousIndex);

        _restoreReadingPosition(previousIndex);

        if (wasPlaying) {
          await playAyahAt(previousIndex);
        }
      }
    } catch (e) {
      debugPrint('Reciter change error: $e');

      if (!mounted) return;

      setState(() {
        edition = previousEdition;
      });

      await loadSurah();

      _showMessage('تعذر تغيير القارئ');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
  }

  @override
  void dispose() {
    _readingSaveDebounce?.cancel();

    mediaItemSubscription?.cancel();
    playbackSubscription?.cancel();

    _scrollController.dispose();

    // لا نوقف المشغل عند مغادرة الشاشة.
    // قد يكون الصوت مستمراً في الخلفية.
    super.dispose();
  }

  // --------------------------------------------------
  // واجهة قارئ القرآن
  // --------------------------------------------------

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
              tooltip: 'حذف العلامة المرجعية',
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

          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: Card(
              color: const Color(0xFFF3EBD9),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'تلاوة السورة دون إنترنت',
                            style: TextStyle(
                              color: _quranPurple,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        if (_isDownloadingSurahAudio)
                          const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: _quranPurple,
                            ),
                          )
                        else if (_downloadedAudioFile != null)
                          IconButton(
                            tooltip: 'حذف التلاوة المحفوظة',
                            onPressed: _deleteDownloadedSurahAudio,
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.red,
                            ),
                          )
                        else
                          IconButton(
                            tooltip: 'تنزيل السورة للاستماع دون إنترنت',
                            onPressed: loading || isLoadingAudio
                                ? null
                                : _downloadCurrentSurahAudio,
                            icon: const Icon(
                              Icons.download_for_offline,
                              color: _quranPurple,
                            ),
                          ),
                      ],
                    ),
                    if (_isDownloadingSurahAudio)
                      LinearProgressIndicator(
                        value: _audioDownloadProgress,
                        color: _quranPurple,
                        backgroundColor: Colors.white,
                      ),
                    if (_downloadedAudioFile != null)
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'التلاوة محفوظة على هذا الجهاز',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: isLoadingAudio
                                ? null
                                : _playDownloadedSurahAudio,
                            icon: const Icon(Icons.play_arrow),
                            label: const Text('تشغيل'),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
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
                                      : () => playAyahAt(
                                            currentAyahIndex,
                                          ),
                              icon: Icon(
                                isPlaying
                                    ? Icons.pause_circle
                                    : Icons.play_circle,
                                size: 38,
                                color: _quranPurple,
                              ),
                            ),
                            IconButton(
                              onPressed: _ownsCurrentAudio
                                  ? stopRecitation
                                  : null,
                              icon: const Icon(
                                Icons.stop_circle,
                                size: 38,
                                color: Colors.red,
                              ),
                            ),
                            IconButton(
                              tooltip: 'حفظ العلامة المرجعية',
                              onPressed: () {
                                saveBookmark(currentAyahIndex);
                              },
                              icon: Icon(
                                bookmarkedAyahIndex ==
                                        currentAyahIndex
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
                              Text(
                                error!,
                                textAlign: TextAlign.center,
                              ),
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
                        : NotificationListener<ScrollNotification>(
                            onNotification: (notification) {
                              if (notification
                                      is ScrollUpdateNotification ||
                                  notification
                                      is ScrollEndNotification) {
                                _scheduleVisiblePositionSave();
                              }

                              return false;
                            },
                            child: ListView.builder(
                              controller: _scrollController,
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
                                  key: _ayahKeys[index],
                                  color: isCurrent
                                      ? const Color(0xFFEDE6EF)
                                      : _quranCard,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(12),
                                    onTap: () {
                                      saveReadingPosition(index);
                                    },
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
                                                    : 'حفظ العلامة المرجعية',
                                                onPressed: () {
                                                  saveBookmark(index);
                                                },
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
                                                    : () {
                                                        playAyahAt(index);
                                                      },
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
                                  ),
                                );
                              },
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}
