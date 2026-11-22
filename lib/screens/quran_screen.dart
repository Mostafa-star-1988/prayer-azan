import 'dart:async';
import 'dart:convert';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../services/quran_audio_handler.dart';

const Color _quranPurple = Color(0xFF3A2543);
const Color _quranGold = Color(0xFFE5C891);
const Color _quranBackground = Color(0xFFF8F5EF);
const Color _quranCard = Color(0xFFFFFDFA);

const String _bookmarkKey = 'quran_bookmark';
const String _lastReadingKey = 'quran_last_reading_position';
const String _fontSizeKey = 'quran_font_size';

const int _totalMushafPages = 604;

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

      setState(() {
        if (value == null) {
          bookmark = null;
        } else {
          final decoded = jsonDecode(value);
          bookmark = decoded is Map
              ? Map<String, dynamic>.from(decoded)
              : null;
        }
      });
    } catch (e) {
      debugPrint('Bookmark loading error: $e');
    }
  }

  Future<void> loadLastReadingPosition() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final value = prefs.getString(_lastReadingKey);

      if (!mounted) return;

      setState(() {
        if (value == null) {
          lastReadingPosition = null;
        } else {
          final decoded = jsonDecode(value);
          lastReadingPosition = decoded is Map
              ? Map<String, dynamic>.from(decoded)
              : null;
        }
      });
    } catch (e) {
      debugPrint('Reading position loading error: $e');
    }
  }

  Future<bool> loadSurahs() async {
    if (!mounted) return false;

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

      if (!mounted) return false;

      setState(() {
        surahs = decoded['data'] as List<dynamic>;
        loading = false;
        error = null;
      });

      return true;
    } catch (e) {
      debugPrint('Surah list error: $e');

      if (!mounted) return false;

      setState(() {
        loading = false;
        error = 'تعذر تحميل السور. تحقق من اتصال الإنترنت.';
      });

      return false;
    }
  }

  void openSurah(
    int number,
    String name, {
    int? initialAyahNumber,
    int? initialPage,
  }) {
    if (number < 1 || number > 114) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => QuranReaderScreen(
          surahNumber: number,
          surahName: name,
          surahs: surahs,
          initialAyahNumber: initialAyahNumber,
          initialPage: initialPage,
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
    final ayah = position['ayahNumber'];
    final page = position['page'];

    if (number is int && name is String) {
      openSurah(
        number,
        name,
        initialAyahNumber: ayah is int ? ayah : 1,
        initialPage: page is int ? page : null,
      );
    }
  }

  void openBookmark() {
    final saved = bookmark;
    if (saved == null) return;

    final number = saved['surahNumber'];
    final name = saved['surahName'];
    final ayah = saved['ayahNumber'];
    final page = saved['page'];

    if (number is int && name is String) {
      openSurah(
        number,
        name,
        initialAyahNumber: ayah is int ? ayah : 1,
        initialPage: page is int ? page : null,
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
        leading: Icon(icon, color: _quranPurple, size: 30),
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

  Widget _buildSurahTile(dynamic surah) {
    if (surah is! Map) return const SizedBox.shrink();

    final number = surah['number'];
    final name = surah['name']?.toString() ?? '';

    return Card(
      color: _quranCard,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: _quranPurple,
          foregroundColor: Colors.white,
          child: Text('${number ?? ''}'),
        ),
        title: Text(
          name,
          style: const TextStyle(
            color: _quranPurple,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Text(
          '${surah['englishName'] ?? ''} • '
          '${surah['numberOfAyahs'] ?? ''} آية',
        ),
        trailing: const Icon(
          Icons.arrow_forward_ios,
          color: _quranGold,
        ),
        onTap: () {
          if (number is int && name.isNotEmpty) {
            openSurah(number, name);
          }
        },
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
                    if (lastReadingPosition != null)
                      _buildSavedPositionCard(
                        title: 'متابعة القراءة',
                        subtitle:
                            '${lastReadingPosition!['surahName'] ?? ''} • '
                            'الآية ${lastReadingPosition!['ayahNumber'] ?? ''} • '
                            'الصفحة ${lastReadingPosition!['page'] ?? ''}',
                        icon: Icons.menu_book,
                        onTap: continueReading,
                      ),
                    if (bookmark != null)
                      _buildSavedPositionCard(
                        title: 'العلامة المرجعية',
                        subtitle:
                            '${bookmark!['surahName'] ?? ''} • '
                            'الآية ${bookmark!['ayahNumber'] ?? ''} • '
                            'الصفحة ${bookmark!['page'] ?? ''}',
                        icon: Icons.bookmark,
                        color: const Color(0xFFF3EBD9),
                        onTap: openBookmark,
                      ),
                    const Padding(
                      padding: EdgeInsets.fromLTRB(14, 12, 14, 4),
                      child: Row(
                        children: [
                          Icon(Icons.menu_book, color: _quranPurple),
                          SizedBox(width: 8),
                          Text(
                            'فهرس سور القرآن الكريم',
                            style: TextStyle(
                              color: _quranPurple,
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        itemCount: surahs.length,
                        itemBuilder: (context, index) =>
                            _buildSurahTile(surahs[index]),
                      ),
                    ),
                  ],
                ),
    );
  }
}

// ======================================================
// شاشة قراءة المصحف
// ======================================================

class QuranReaderScreen extends StatefulWidget {
  final int surahNumber;
  final String surahName;
  final List<dynamic> surahs;
  final int? initialAyahNumber;
  final int? initialPage;

  const QuranReaderScreen({
    super.key,
    required this.surahNumber,
    required this.surahName,
    required this.surahs,
    this.initialAyahNumber,
    this.initialPage,
  });

  @override
  State<QuranReaderScreen> createState() =>
      _QuranReaderScreenState();
}

class _QuranReaderScreenState extends State<QuranReaderScreen> {
  late final QuranAudioHandler handler;
  late final PageController _pageController;

  List<dynamic> surahAyahs = [];

  bool loading = true;
  bool isLoadingAudio = false;
  bool isPlaying = false;
  bool isPaused = false;
  bool isCompleted = false;
  bool _ownsCurrentAudio = false;

  String? error;

  int currentPage = 1;
  int currentAyahIndex = -1;
  int? bookmarkedSurahNumber;
  int? bookmarkedAyahNumber;
  int? bookmarkedPage;

  double fontSize = 25;

  String edition = 'ar.alafasy';

  StreamSubscription<MediaItem?>? mediaItemSubscription;
  StreamSubscription<PlaybackState>? playbackSubscription;

  final Map<int, Future<List<dynamic>>> _pageCache = {};

  final Map<String, String> reciters = {
    'مشاري العفاسي': 'ar.alafasy',
    'محمود خليل الحصري': 'ar.husary',
    'محمود خليل الحصري - مجوّد': 'ar.husarymujawwad',
    'عبد الباسط عبد الصمد - مرتّل': 'ar.abdulbasitmurattal',
    'محمد صديق المنشاوي': 'ar.minshawi',
    'محمد صديق المنشاوي - مجوّد': 'ar.minshawimujawwad',
    'أبو بكر الشاطري': 'ar.shaatree',
    'سعد الغامدي': 'ar.ghamdi',
    'ماهر المعيقلي': 'ar.mahermuaiqly',
    'عبد الرحمن السديس': 'ar.abdurrahmaansudais',
    'سعود الشريم': 'ar.saoodshuraym',
    'فارس عباد': 'ar.faresabbad',
    'ياسر الدوسري': 'ar.yasseraldossari',
    'عبد الله بصفر': 'ar.abdullahbasfar',
    'أحمد العجمي': 'ar.ahmedajamy',
    'هاني الرفاعي': 'ar.hanirifai',
    'إبراهيم الأخضر': 'ar.ibrahimakhbar',
    'محمد أيوب': 'ar.muhammadayyoub',
    'محمد جبريل': 'ar.muhammadjibreel',
    'علي الحذيفي': 'ar.hudhaify',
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
    _pageController = PageController();

    mediaItemSubscription = handler.mediaItem.listen(_onMediaItemChanged);
    playbackSubscription =
        handler.playbackState.listen(_onPlaybackStateChanged);

    _loadFontSize();
    loadSurah();
  }

  Future<void> _loadFontSize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedSize = prefs.getDouble(_fontSizeKey) ?? 25;

      if (!mounted) return;

      setState(() {
        fontSize = savedSize.clamp(18.0, 34.0);
      });
    } catch (e) {
      debugPrint('Font size loading error: $e');
    }
  }

  Future<void> _saveFontSize(double value) async {
    final newSize = value.clamp(18.0, 34.0);

    setState(() {
      fontSize = newSize;
    });

    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_fontSizeKey, newSize);
  }

  // --------------------------------------------------
  // تحميل السورة وتحديد موضع البداية
  // --------------------------------------------------

  Future<bool> loadSurah() async {
    if (!mounted) return false;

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
          .timeout(const Duration(seconds: 25));

      if (response.statusCode != 200) {
        throw Exception('تعذر تحميل بيانات السورة');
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
      final requestedAyah = widget.initialAyahNumber;

      int initialIndex = 0;

      if (requestedAyah != null) {
        final found = loadedAyahs.indexWhere(
          (ayah) =>
              ayah is Map &&
              ayah['numberInSurah'] == requestedAyah,
        );

        if (found >= 0) initialIndex = found;
      } else if (loadedAyahs.isNotEmpty) {
        initialIndex = savedIndex
            .clamp(0, loadedAyahs.length - 1)
            .toInt();
      }

      int startPage = 1;

      if (loadedAyahs.isNotEmpty) {
        final ayah = loadedAyahs[initialIndex];

        if (ayah is Map && ayah['page'] is int) {
          startPage = ayah['page'] as int;
        }
      }

      if (widget.initialPage != null &&
          widget.initialPage! >= 1 &&
          widget.initialPage! <= _totalMushafPages) {
        startPage = widget.initialPage!;
      }

      Map<String, dynamic>? savedBookmark;
      final bookmarkValue = prefs.getString(_bookmarkKey);

      if (bookmarkValue != null) {
        try {
          final value = jsonDecode(bookmarkValue);
          if (value is Map) {
            savedBookmark = Map<String, dynamic>.from(value);
          }
        } catch (e) {
          debugPrint('Bookmark decode error: $e');
        }
      }

      if (!mounted) return false;

      setState(() {
        surahAyahs = loadedAyahs;
        currentAyahIndex =
            loadedAyahs.isEmpty ? -1 : initialIndex;
        currentPage = startPage;

        bookmarkedSurahNumber =
            savedBookmark?['surahNumber'] is int
                ? savedBookmark!['surahNumber'] as int
                : null;

        bookmarkedAyahNumber =
            savedBookmark?['ayahNumber'] is int
                ? savedBookmark!['ayahNumber'] as int
                : null;

        bookmarkedPage = savedBookmark?['page'] is int
            ? savedBookmark!['page'] as int
            : null;

        loading = false;
        error = null;
      });

      _pageCache.clear();

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_pageController.hasClients) return;
        _pageController.jumpToPage(startPage - 1);
      });

      if (loadedAyahs.isNotEmpty) {
        await saveReadingPositionFromSurahIndex(initialIndex);
      }

      return true;
    } catch (e) {
      debugPrint('Surah loading error: $e');

      if (!mounted) return false;

      setState(() {
        loading = false;
        error = 'تعذر تحميل السورة. تحقق من اتصال الإنترنت.';
      });

      return false;
    }
  }

  // --------------------------------------------------
  // تحميل صفحة المصحف برقمها الحقيقي
  // --------------------------------------------------

  Future<List<dynamic>> _loadPage(int page) {
    if (page < 1 || page > _totalMushafPages) {
      return Future.value([]);
    }

    if (_pageCache.containsKey(page)) {
      return _pageCache[page]!;
    }

    final future = _requestPage(page);
    _pageCache[page] = future;
    return future;
  }

  Future<List<dynamic>> _requestPage(int page) async {
    final response = await http
        .get(
          Uri.parse(
            'https://api.alquran.cloud/v1/page/$page/$edition',
          ),
        )
        .timeout(const Duration(seconds: 25));

    if (response.statusCode != 200) {
      throw Exception('تعذر تحميل الصفحة $page');
    }

    final decoded = jsonDecode(response.body);

    if (decoded is! Map ||
        decoded['data'] is! Map ||
        decoded['data']['ayahs'] is! List) {
      throw Exception('بيانات الصفحة غير صالحة');
    }

    return decoded['data']['ayahs'] as List<dynamic>;
  }

  // --------------------------------------------------
  // بيانات الآيات وحفظ القراءة
  // --------------------------------------------------

  int? _getSurahNumber(dynamic ayah) {
    if (ayah is! Map) return null;

    if (ayah['surah'] is Map &&
        ayah['surah']['number'] is int) {
      return ayah['surah']['number'] as int;
    }

    return widget.surahNumber;
  }

  String _getSurahName(dynamic ayah) {
    if (ayah is Map &&
        ayah['surah'] is Map &&
        ayah['surah']['name'] is String) {
      return ayah['surah']['name'] as String;
    }

    return widget.surahName;
  }

  Future<void> saveReadingPositionFromSurahIndex(int index) async {
    if (index < 0 || index >= surahAyahs.length) return;
    await saveReadingPosition(surahAyahs[index]);
  }

  Future<void> saveReadingPosition(dynamic ayah) async {
    if (ayah is! Map) return;

    final surahNumber = _getSurahNumber(ayah);
    final ayahNumber = ayah['numberInSurah'];
    final page = ayah['page'];

    if (surahNumber == null || ayahNumber is! int) return;

    final data = <String, dynamic>{
      'surahNumber': surahNumber,
      'surahName': _getSurahName(ayah),
      'ayahNumber': ayahNumber,
      'page': page is int ? page : currentPage,
    };

    try {
      final prefs = await SharedPreferences.getInstance();

      await prefs.setString(_lastReadingKey, jsonEncode(data));

      if (surahNumber == widget.surahNumber) {
        final index = surahAyahs.indexWhere(
          (item) =>
              item is Map &&
              item['numberInSurah'] == ayahNumber,
        );

        if (index >= 0) {
          await prefs.setInt(savedPositionKey, index);

          if (mounted && currentAyahIndex != index) {
            setState(() {
              currentAyahIndex = index;
            });
          }
        }
      }
    } catch (e) {
      debugPrint('Reading position save error: $e');
    }
  }

  // --------------------------------------------------
  // تقليب الصفحات
  // --------------------------------------------------

  void _goToPage(int page) {
    if (page < 1 || page > _totalMushafPages) return;
    if (!_pageController.hasClients) return;

    _pageController.animateToPage(
      page - 1,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOut,
    );
  }

  void _onPageChanged(int index) {
    final page = index + 1;

    setState(() {
      currentPage = page;
    });

    _loadPage(page).then((pageAyahs) {
      if (!mounted || pageAyahs.isEmpty) return;
      saveReadingPosition(pageAyahs.first);
    }).catchError((e) {
      debugPrint('Page loading error: $e');
    });
  }

  // --------------------------------------------------
  // فهرس السور
  // --------------------------------------------------

  Future<void> _openSurahIndex() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: _quranBackground,
      isScrollControlled: true,
      builder: (sheetContext) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: SafeArea(
            child: SizedBox(
              height: MediaQuery.of(sheetContext).size.height * 0.78,
              child: Column(
                children: [
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(Icons.menu_book, color: _quranPurple),
                        SizedBox(width: 8),
                        Text(
                          'فهرس سور القرآن الكريم',
                          style: TextStyle(
                            color: _quranPurple,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(),
                  Expanded(
                    child: ListView.builder(
                      itemCount: widget.surahs.length,
                      itemBuilder: (context, index) {
                        final surah = widget.surahs[index];
                        if (surah is! Map) {
                          return const SizedBox.shrink();
                        }

                        final number = surah['number'];
                        final name = surah['name']?.toString() ?? '';

                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: _quranPurple,
                            foregroundColor: Colors.white,
                            child: Text('$number'),
                          ),
                          title: Text(
                            name,
                            style: const TextStyle(
                              color: _quranPurple,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          subtitle: Text(
                            '${surah['englishName'] ?? ''} • '
                            '${surah['numberOfAyahs'] ?? ''} آية',
                          ),
                          onTap: () {
                            if (number is! int || name.isEmpty) return;

                            Navigator.pop(sheetContext);

                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                builder: (_) => QuranReaderScreen(
                                  surahNumber: number,
                                  surahName: name,
                                  surahs: widget.surahs,
                                  initialAyahNumber: 1,
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // --------------------------------------------------
  // العلامة المرجعية
  // --------------------------------------------------

  Future<void> saveBookmark(dynamic ayah) async {
    if (ayah is! Map) return;

    final surahNumber = _getSurahNumber(ayah);
    final ayahNumber = ayah['numberInSurah'];
    final page = ayah['page'];

    if (surahNumber == null || ayahNumber is! int) return;

    final data = <String, dynamic>{
      'surahNumber': surahNumber,
      'surahName': _getSurahName(ayah),
      'ayahNumber': ayahNumber,
      'page': page is int ? page : currentPage,
    };

    try {
      final prefs = await SharedPreferences.getInstance();

      await prefs.setString(_bookmarkKey, jsonEncode(data));
      await saveReadingPosition(ayah);

      if (!mounted) return;

      setState(() {
        bookmarkedSurahNumber = surahNumber;
        bookmarkedAyahNumber = ayahNumber;
        bookmarkedPage = page is int ? page : currentPage;
      });

      _showMessage(
        'تم حفظ العلامة المرجعية: ${_getSurahName(ayah)} - الآية $ayahNumber',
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
        bookmarkedSurahNumber = null;
        bookmarkedAyahNumber = null;
        bookmarkedPage = null;
      });

      _showMessage('تم حذف العلامة المرجعية');
    } catch (e) {
      debugPrint('Bookmark removal error: $e');
      _showMessage('تعذر حذف العلامة المرجعية');
    }
  }

  // --------------------------------------------------
  // تشغيل التلاوة
  // --------------------------------------------------

  Future<void> playAyah(dynamic pageAyah) async {
    if (!mounted || isLoadingAudio || pageAyah is! Map) return;

    final targetSurahNumber = _getSurahNumber(pageAyah);
    final targetAyahNumber = pageAyah['numberInSurah'];

    if (targetSurahNumber == null || targetAyahNumber is! int) {
      _showMessage('بيانات الآية غير مكتملة');
      return;
    }

    setState(() {
      isLoadingAudio = true;
      isCompleted = false;
      isPaused = false;
    });

    try {
      final response = await http
          .get(
            Uri.parse(
              'https://api.alquran.cloud/v1/surah/'
              '$targetSurahNumber/$edition',
            ),
          )
          .timeout(const Duration(seconds: 25));

      if (response.statusCode != 200) {
        throw Exception('تعذر تحميل صوت السورة');
      }

      final decoded = jsonDecode(response.body);

      if (decoded is! Map ||
          decoded['data'] is! Map ||
          decoded['data']['ayahs'] is! List) {
        throw Exception('بيانات صوت السورة غير صالحة');
      }

      final audioAyahs = decoded['data']['ayahs'] as List<dynamic>;

      final initialIndex = audioAyahs.indexWhere(
        (ayah) =>
            ayah is Map &&
            ayah['numberInSurah'] == targetAyahNumber,
      );

      if (initialIndex < 0) {
        throw Exception('لم يتم العثور على صوت الآية');
      }

      final items = <MediaItem>[];

      for (int i = 0; i < audioAyahs.length; i++) {
        final ayah = audioAyahs[i];

        if (ayah is! Map) {
          throw Exception('بيانات إحدى الآيات غير صالحة');
        }

        final audioUrl = ayah['audio'];

        if (audioUrl is! String || audioUrl.isEmpty) {
          throw Exception('رابط صوت إحدى الآيات غير متاح');
        }

        final page = ayah['page'];

        items.add(
          MediaItem(
            id: audioUrl,
            title:
                'الآية ${ayah['numberInSurah']} - ${_getSurahName(pageAyah)}',
            album: 'القرآن الكريم',
            artist: _reciterName,
            extras: {
              'ayahIndex': i,
              'surahNumber': targetSurahNumber,
              'page': page is int ? page : currentPage,
              'audio_type': 'quran',
            },
          ),
        );
      }

      await saveReadingPosition(pageAyah);

      if (!mounted) return;

      await handler.loadPlaylist(
        items: items,
        initialIndex: initialIndex,
        autoPlay: true,
      );

      if (!mounted) return;

      setState(() {
        _ownsCurrentAudio = true;
        isPlaying = true;
        isPaused = false;
      });
    } catch (e) {
      debugPrint('Quran playback error: $e');

      if (!mounted) return;

      setState(() {
        _ownsCurrentAudio = false;
        isPlaying = false;
        isPaused = false;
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

  void _onMediaItemChanged(MediaItem? item) {
    if (!mounted) return;

    final extras = item?.extras;

    final belongsToQuran =
        extras?['audio_type'] == 'quran' &&
        extras?['surahNumber'] is int;

    if (!belongsToQuran) {
      if (_ownsCurrentAudio) {
        setState(() {
          _ownsCurrentAudio = false;
          isPlaying = false;
          isPaused = false;
          isLoadingAudio = false;
        });
      }
      return;
    }

    final surahNumber = extras!['surahNumber'] as int;
    final ayahIndex = extras['ayahIndex'];
    final page = extras['page'];

    if (surahNumber == widget.surahNumber &&
        ayahIndex is int &&
        ayahIndex >= 0 &&
        ayahIndex < surahAyahs.length) {
      setState(() {
        _ownsCurrentAudio = true;
        currentAyahIndex = ayahIndex;
      });
    }

    if (page is int &&
        page >= 1 &&
        page <= _totalMushafPages &&
        page != currentPage) {
      _goToPage(page);
    }
  }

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

  Future<void> pauseRecitation() async {
    if (!_ownsCurrentAudio) return;

    try {
      await handler.pause();
    } catch (e) {
      debugPrint('Quran pause error: $e');
      _showMessage('تعذر إيقاف التلاوة مؤقتًا');
    }
  }

  Future<void> resumeRecitation() async {
    if (!_ownsCurrentAudio) return;

    try {
      await handler.play();
    } catch (e) {
      debugPrint('Quran resume error: $e');
      _showMessage('تعذر استكمال التلاوة');
    }
  }

  Future<void> stopRecitation() async {
    if (!_ownsCurrentAudio) return;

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
      _showMessage('تعذر إيقاف التلاوة');
    }
  }

  // --------------------------------------------------
  // تغيير القارئ
  // --------------------------------------------------

  Future<void> changeReciter(String? value) async {
    if (value == null ||
        value == edition ||
        isLoadingAudio ||
        loading) {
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
        loading = true;
      });

      _pageCache.clear();

      final loaded = await loadSurah();

      if (!mounted) return;

      if (!loaded) {
        setState(() {
          edition = previousEdition;
        });

        _pageCache.clear();
        await loadSurah();

        _showMessage('تعذر تحميل القارئ المختار');
        return;
      }

      if (previousIndex >= 0 &&
          previousIndex < surahAyahs.length) {
        await saveReadingPositionFromSurahIndex(previousIndex);

        if (wasPlaying) {
          await playAyah(surahAyahs[previousIndex]);
        }
      }
    } catch (e) {
      debugPrint('Reciter change error: $e');

      if (!mounted) return;

      setState(() {
        edition = previousEdition;
      });

      _pageCache.clear();
      await loadSurah();

      _showMessage('تعذر تغيير القارئ');
    }
  }

  // --------------------------------------------------
  // اختيار آية من الصفحة
  // --------------------------------------------------

  void _selectAyah(dynamic ayah) {
    if (ayah is! Map) return;

    final surahNumber = _getSurahNumber(ayah);
    final ayahNumber = ayah['numberInSurah'];

    if (surahNumber != widget.surahNumber ||
        ayahNumber is! int) {
      _showMessage(
        'هذه الآية من سورة ${_getSurahName(ayah)}',
      );
      return;
    }

    final index = surahAyahs.indexWhere(
      (item) =>
          item is Map &&
          item['numberInSurah'] == ayahNumber,
    );

    if (index < 0) return;

    setState(() {
      currentAyahIndex = index;
    });

    saveReadingPosition(ayah);
  }

  // --------------------------------------------------
  // عرض آيات الصفحة دون تمرير رأسي
  // --------------------------------------------------

  Widget _buildPageAyah(dynamic ayah, int index) {
    if (ayah is! Map) return const SizedBox.shrink();

    final surahNumber = _getSurahNumber(ayah);
    final ayahNumber = ayah['numberInSurah'];

    final isCurrent = surahNumber == widget.surahNumber &&
        index == currentAyahIndex;

    final isBookmarked =
        bookmarkedSurahNumber == surahNumber &&
        bookmarkedAyahNumber == ayahNumber;

    final text = ayah['text']?.toString() ?? '';

    return GestureDetector(
      onTap: () => _selectAyah(ayah),
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(vertical: 2),
        padding: const EdgeInsets.symmetric(
          horizontal: 5,
          vertical: 3,
        ),
        decoration: BoxDecoration(
          color: isCurrent
              ? _quranGold.withOpacity(0.20)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: isBookmarked
              ? Border.all(color: _quranGold, width: 1)
              : null,
        ),
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: text,
                style: TextStyle(
                  fontSize: fontSize,
                  height: 1.75,
                  color: _quranPurple,
                  fontWeight:
                      isCurrent ? FontWeight.bold : FontWeight.normal,
                ),
              ),
              TextSpan(
                text: '  ۝$ayahNumber  ',
                style: TextStyle(
                  fontSize: fontSize * 0.72,
                  color: _quranGold,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
        ),
      ),
    );
  }

  Widget _buildMushafPage(int pageNumber) {
    return FutureBuilder<List<dynamic>>(
      future: _loadPage(pageNumber),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: _quranPurple),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.wifi_off,
                  color: _quranPurple,
                  size: 35,
                ),
                const SizedBox(height: 12),
                const Text('تعذر تحميل الصفحة'),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _pageCache.remove(pageNumber);
                    });
                  },
                  child: const Text('إعادة المحاولة'),
                ),
              ],
            ),
          );
        }

        final pageAyahs = snapshot.data ?? [];

        if (pageAyahs.isEmpty) {
          return const Center(
            child: Text('لا توجد آيات في هذه الصفحة'),
          );
        }

        final firstAyah = pageAyahs.first;
        final firstSurahName = _getSurahName(firstAyah);
        final juz = firstAyah is Map ? firstAyah['juz'] ?? '' : '';

        return Container(
          margin: const EdgeInsets.fromLTRB(9, 8, 9, 8),
          decoration: BoxDecoration(
            color: _quranCard,
            border: Border.all(color: _quranGold, width: 1.2),
            borderRadius: BorderRadius.circular(8),
            boxShadow: [
              BoxShadow(
                color: _quranPurple.withOpacity(0.07),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: const BoxDecoration(
                  color: Color(0xFFF3EBD9),
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(7),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      firstSurahName,
                      style: const TextStyle(
                        color: _quranPurple,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'الجزء $juz',
                      style: const TextStyle(
                        color: _quranPurple,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),

              // FittedBox يضغط المحتوى عند الحاجة ليبقى داخل الصفحة.
              // لا يوجد SingleChildScrollView أو تمرير رأسي.
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return ClipRect(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.topCenter,
                        child: SizedBox(
                          width: constraints.maxWidth,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (int i = 0; i < pageAyahs.length; i++)
                                _buildPageAyah(pageAyahs[i], i),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: const BoxDecoration(
                  color: Color(0xFFF3EBD9),
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(7),
                  ),
                ),
                child: Text(
                  'صفحة $pageNumber',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: _quranPurple,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // --------------------------------------------------
  // التحكم في حجم الخط
  // --------------------------------------------------

  Widget _buildFontSizeControl() {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: _quranCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _quranGold),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'تصغير الخط',
            onPressed: fontSize > 18
                ? () => _saveFontSize(fontSize - 1)
                : null,
            icon: const Icon(
              Icons.remove_circle_outline,
              color: _quranPurple,
            ),
          ),
          const Text(
            'حجم الخط',
            style: TextStyle(
              color: _quranPurple,
              fontWeight: FontWeight.bold,
            ),
          ),
          Expanded(
            child: Slider(
              value: fontSize.clamp(18.0, 34.0),
              min: 18,
              max: 34,
              divisions: 16,
              activeColor: _quranPurple,
              inactiveColor: _quranGold,
              onChanged: (value) {
                setState(() {
                  fontSize = value;
                });
              },
              onChangeEnd: _saveFontSize,
            ),
          ),
          IconButton(
            tooltip: 'تكبير الخط',
            onPressed: fontSize < 34
                ? () => _saveFontSize(fontSize + 1)
                : null,
            icon: const Icon(
              Icons.add_circle_outline,
              color: _quranPurple,
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // رسالة للمستخدم
  // --------------------------------------------------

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
    _pageController.dispose();

    // لا نوقف الصوت عند مغادرة شاشة المصحف.
    super.dispose();
  }

  // --------------------------------------------------
  // الواجهة
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _quranBackground,
        appBar: AppBar(
          title: Text(widget.surahName),
          backgroundColor: _quranCard,
          foregroundColor: _quranPurple,
          centerTitle: true,
          actions: [
            IconButton(
              tooltip: 'فهرس السور',
              onPressed: _openSurahIndex,
              icon: const Icon(Icons.list_alt),
            ),
            if (bookmarkedSurahNumber != null)
              IconButton(
                tooltip: 'حذف العلامة المرجعية',
                onPressed: removeBookmark,
                icon: const Icon(Icons.bookmark_remove),
              ),
          ],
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
                            onPressed: loadSurah,
                            child: const Text('إعادة المحاولة'),
                          ),
                        ],
                      ),
                    ),
                  )
                : Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                        child: DropdownButtonFormField<String>(
                          value: edition,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: 'اختر القارئ',
                            labelStyle: const TextStyle(
                              color: _quranPurple,
                            ),
                            filled: true,
                            fillColor: _quranCard,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: _quranGold,
                              ),
                            ),
                          ),
                          items: reciters.entries.map((entry) {
                            return DropdownMenuItem<String>(
                              value: entry.value,
                              child: Text(entry.key),
                            );
                          }).toList(),
                          onChanged:
                              isLoadingAudio ? null : changeReciter,
                        ),
                      ),

                      _buildFontSizeControl(),

                      if (isLoadingAudio ||
                          isPlaying ||
                          isPaused ||
                          isCompleted)
                        Card(
                          margin: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 3,
                          ),
                          color: const Color(0xFFEDE6EF),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    isLoadingAudio
                                        ? 'جاري تحميل التلاوة...'
                                        : isPlaying
                                            ? 'التلاوة تعمل - $_reciterName'
                                            : isPaused
                                                ? 'التلاوة متوقفة مؤقتًا'
                                                : 'انتهت التلاوة',
                                    style: const TextStyle(
                                      color: _quranPurple,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                if (isLoadingAudio)
                                  const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: _quranPurple,
                                    ),
                                  )
                                else ...[
                                  IconButton(
                                    onPressed: isPlaying
                                        ? pauseRecitation
                                        : isPaused
                                            ? resumeRecitation
                                            : null,
                                    icon: Icon(
                                      isPlaying
                                          ? Icons.pause_circle
                                          : Icons.play_circle,
                                      color: _quranPurple,
                                      size: 30,
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: _ownsCurrentAudio
                                        ? stopRecitation
                                        : null,
                                    icon: const Icon(
                                      Icons.stop_circle,
                                      color: Colors.red,
                                      size: 28,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),

                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 2,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            IconButton(
                              tooltip: 'الصفحة التالية',
                              onPressed: currentPage < _totalMushafPages
                                  ? () => _goToPage(currentPage + 1)
                                  : null,
                              icon: const Icon(
                                Icons.arrow_forward_ios,
                                color: _quranPurple,
                              ),
                            ),
                            Text(
                              'صفحة $currentPage من $_totalMushafPages',
                              style: const TextStyle(
                                color: _quranPurple,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            IconButton(
                              tooltip: 'الصفحة السابقة',
                              onPressed: currentPage > 1
                                  ? () => _goToPage(currentPage - 1)
                                  : null,
                              icon: const Icon(
                                Icons.arrow_back_ios,
                                color: _quranPurple,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // تقليب أفقي فقط. لا يوجد تمرير رأسي للصفحة.
                      Expanded(
                        child: PageView.builder(
                          controller: _pageController,
                          itemCount: _totalMushafPages,
                          onPageChanged: _onPageChanged,
                          itemBuilder: (context, index) {
                            return _buildMushafPage(index + 1);
                          },
                        ),
                      ),

                      Container(
                        color: _quranCard,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            TextButton.icon(
                              onPressed: _openSurahIndex,
                              icon: const Icon(
                                Icons.menu_book,
                                color: _quranPurple,
                              ),
                              label: const Text(
                                'فهرس السور',
                                style: TextStyle(color: _quranPurple),
                              ),
                            ),
                            Text(
                              'صفحة $currentPage',
                              style: const TextStyle(
                                color: _quranPurple,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }
}
