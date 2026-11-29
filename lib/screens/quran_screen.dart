import 'dart:async';
import 'dart:convert';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../services/app_language_service.dart';
import '../services/quran_audio_handler.dart';

// ======================================================
// القراء
// ======================================================

const Map<String, String> reciters = {
  'مشاري العفاسي': 'ar.alafasy',
  'محمود خليل الحصري': 'ar.husary',
  'محمود خليل الحصري - مجود': 'ar.husarymujawwad',
  'عبد الباسط عبد الصمد': 'ar.abdulbasit',
  'عبد الباسط عبد الصمد - مرتل': 'ar.abdulbasitmurattal',
  'محمد صديق المنشاوي': 'ar.minshawi',
  'محمد صديق المنشاوي - مجود': 'ar.minshawimujawwad',
  'محمود علي البنا': 'ar.mahmoudalibrahim',
  'محمد أيوب': 'ar.muhammadayyoub',
  'سعود الشريم': 'ar.saoodshuraym',
  'عبد الرحمن السديس': 'ar.abdurrahmaansudais',
  'أبو بكر الشاطري': 'ar.shaatree',
  'فارس عباد': 'ar.faressabb',
  'ماهر المعيقلي': 'ar.mahermuaiqly',
  'هاني الرفاعي': 'ar.hanirifai',
  'علي جابر': 'ar.alijaber',
  'أحمد العجمي': 'ar.ahmedajamy',
};

// ======================================================
// ألوان المصحف
// ======================================================

const Color _quranPurple = Color(0xFF3A2543);
const Color _quranGold = Color(0xFFE5C891);
const Color _quranBackground = Color(0xFFF8F5EF);
const Color _quranCard = Color(0xFFFFFEFA);
const Color _quranSoftPurple = Color(0xFFF0EAF1);
const Color _quranSoftGold = Color(0xFFF5EBD8);
const Color _quranText = Color(0xFF34233B);
const Color _quranSecondaryText = Color(0xFF796D7D);

const String _bookmarkKey = 'quran_bookmark';
const String _lastReadingKey = 'quran_last_reading_position';
const String _fontSizeKey = 'quran_font_size';
const String _reciterKey = 'quran_selected_reciter';
const String _surahsCacheKey = 'quran_surahs_cache_v1';
const String _surahTextCachePrefix = 'quran_surah_text_v4_';

const int _totalMushafPages = 604;

// ======================================================
// الشاشة الرئيسية للقرآن الكريم
// ======================================================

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
    _loadSavedData();
    unawaited(_loadSurahsSmartly());
  }

  Future<void> _loadSavedData() async {
    await Future.wait([
      loadBookmark(),
      loadLastReadingPosition(),
    ]);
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

  Future<void> _loadSurahsSmartly() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedValue = prefs.getString(_surahsCacheKey);

      if (cachedValue != null && cachedValue.isNotEmpty) {
        try {
          final decoded = jsonDecode(cachedValue);

          if (decoded is List && decoded.length == 114) {
            if (!mounted) return;

            setState(() {
              surahs = List<dynamic>.from(decoded);
              loading = false;
              error = null;
            });

            unawaited(_refreshSurahsInBackground());
            return;
          }
        } catch (e) {
          debugPrint('Surahs cache decoding error: $e');
        }
      }

      await _downloadSurahs(showLoading: true);
    } catch (e) {
      debugPrint('Surahs cache loading error: $e');

      if (!mounted) return;
      await _downloadSurahs(showLoading: true);
    }
  }

  Future<void> _refreshSurahsInBackground() async {
    await _downloadSurahs(showLoading: false);
  }

  Future<bool> _downloadSurahs({
    required bool showLoading,
  }) async {
    if (!mounted) return false;

    if (showLoading && surahs.isEmpty) {
      setState(() {
        loading = true;
        error = null;
      });
    }

    try {
      final response = await http
          .get(Uri.parse('https://api.alquran.cloud/v1/surah'))
          .timeout(const Duration(seconds: 12));

      if (response.statusCode != 200) {
        throw Exception('تعذر تحميل قائمة السور');
      }

      final decoded = jsonDecode(response.body);

      if (decoded is! Map || decoded['data'] is! List) {
        throw Exception('بيانات السور غير صالحة');
      }

      final downloadedSurahs =
          List<dynamic>.from(decoded['data'] as List);

      if (downloadedSurahs.length != 114) {
        throw Exception('قائمة السور غير مكتملة');
      }

      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _surahsCacheKey,
          jsonEncode(downloadedSurahs),
        );
      } catch (e) {
        debugPrint('Surahs cache saving error: $e');
      }

      if (!mounted) return false;

      setState(() {
        surahs = downloadedSurahs;
        loading = false;
        error = null;
      });

      return true;
    } catch (e) {
      debugPrint('Surah list error: $e');

      if (!mounted) return false;

      setState(() {
        loading = false;
        if (surahs.isEmpty) {
          error = 'تعذر تحميل السور. تحقق من اتصال الإنترنت.';
        } else {
          error = null;
        }
      });

      return false;
    }
  }

  Future<bool> loadSurahs() async {
    if (!mounted) return false;

    setState(() {
      error = null;
      if (surahs.isEmpty) loading = true;
    });

    return _downloadSurahs(showLoading: true);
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
      if (mounted) _loadSavedData();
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

  Widget _sectionTitle(String title, {String? trailing}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(17, 17, 17, 10),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 23,
            decoration: BoxDecoration(
              color: _quranGold,
              borderRadius: BorderRadius.circular(5),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: _quranPurple,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          if (trailing != null)
            Text(
              trailing,
              style: TextStyle(
                color: _quranPurple.withOpacity(0.6),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(14, 13, 14, 5),
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 19),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFF668477),
            _quranPurple,
            Color(0xFF91A697),
          ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: _quranGold, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: _quranPurple.withOpacity(0.16),
            blurRadius: 13,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          const Icon(
            Icons.menu_book_rounded,
            color: _quranGold,
            size: 49,
          ),
          const SizedBox(height: 11),
          const Text(
            'القرآن الكريم',
            style: TextStyle(
              color: Colors.white,
              fontSize: 25,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'نورٌ لقلبك وطمأنينةٌ لروحك',
            style: TextStyle(
              color: Color(0xFFFFE9B8),
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 15),
          Text(
            '${surahs.length} سورة • $_totalMushafPages صفحة',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSavedPositionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
    Color? color,
    String? actionText,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
      decoration: BoxDecoration(
        color: color ?? _quranCard,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: _quranGold.withOpacity(0.8)),
      ),
      child: ListTile(
        onTap: onTap,
        leading: Container(
          width: 45,
          height: 45,
          decoration: BoxDecoration(
            color: _quranSoftPurple,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: _quranGold.withOpacity(0.6)),
          ),
          child: Icon(icon, color: _quranPurple),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: _quranPurple,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Text(
          '$subtitle${actionText == null ? '' : '\n$actionText'}',
          style: const TextStyle(
            fontSize: 11,
            color: _quranSecondaryText,
          ),
        ),
        trailing: const Icon(
          Icons.arrow_forward_ios_rounded,
          color: _quranGold,
          size: 17,
        ),
      ),
    );
  }

  Widget _buildSurahTile(dynamic surah) {
    if (surah is! Map) return const SizedBox.shrink();

    final number = surah['number'];
    final name = surah['name']?.toString() ?? '';
    final englishName = surah['englishName']?.toString() ?? '';
    final isMeccan = surah['revelationType'] == 'Meccan';
    final ayahCount = surah['numberOfAyahs'] ?? '';

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: _quranCard,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: _quranGold.withOpacity(0.45)),
      ),
      child: ListTile(
        onTap: () {
          if (number is int && name.isNotEmpty) {
            openSurah(number, name);
          }
        },
        leading: CircleAvatar(
          backgroundColor: _quranSoftPurple,
          foregroundColor: _quranPurple,
          child: Text('$number'),
        ),
        title: Text(
          name,
          style: const TextStyle(
            color: _quranPurple,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Text(
          '$englishName • $ayahCount آية',
          style: const TextStyle(color: _quranSecondaryText),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isMeccan
                  ? Icons.location_on_outlined
                  : Icons.location_city_outlined,
              color: _quranGold,
              size: 19,
            ),
            Text(
              isMeccan ? 'مكية' : 'مدنية',
              style: const TextStyle(
                color: _quranPurple,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoading() {
    return const Center(
      child: CircularProgressIndicator(color: _quranPurple),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.wifi_off_rounded,
              color: _quranPurple,
              size: 45,
            ),
            const SizedBox(height: 15),
            Text(
              error ?? 'حدث خطأ أثناء تحميل البيانات',
              textAlign: TextAlign.center,
              style: const TextStyle(color: _quranText),
            ),
            const SizedBox(height: 17),
            ElevatedButton.icon(
              onPressed: () => loadSurahs(),
              icon: const Icon(Icons.refresh),
              label: const Text('إعادة المحاولة'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _quranPurple,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _quranBackground,
        appBar: AppBar(
          title: const Text(
            'القرآن الكريم',
            style: TextStyle(
              color: _quranPurple,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
          backgroundColor: _quranCard,
          foregroundColor: _quranPurple,
          centerTitle: true,
          elevation: 0,
        ),
        body: loading && surahs.isEmpty
            ? _buildLoading()
            : error != null && surahs.isEmpty
                ? _buildError()
                : RefreshIndicator(
                    color: _quranPurple,
                    onRefresh: () async {
                      await loadSurahs();
                    },
                    child: ListView(
                      padding: const EdgeInsets.only(bottom: 22),
                      children: [
                        _buildHeader(),
                        if (lastReadingPosition != null)
                          _buildSavedPositionCard(
                            title: 'متابعة القراءة',
                            subtitle:
                                '${lastReadingPosition!['surahName'] ?? ''}'
                                ' • الآية ${lastReadingPosition!['ayahNumber'] ?? ''}'
                                ' • الصفحة ${lastReadingPosition!['page'] ?? ''}',
                            icon: Icons.menu_book_rounded,
                            actionText: 'اضغط لاستكمال القراءة',
                            onTap: continueReading,
                          ),
                        if (bookmark != null)
                          _buildSavedPositionCard(
                            title: 'العلامة المرجعية',
                            subtitle:
                                '${bookmark!['surahName'] ?? ''}'
                                ' • الآية ${bookmark!['ayahNumber'] ?? ''}'
                                ' • الصفحة ${bookmark!['page'] ?? ''}',
                            icon: Icons.bookmark_rounded,
                            color: _quranSoftGold,
                            actionText: 'الانتقال إلى الموضع المحفوظ',
                            onTap: openBookmark,
                          ),
                        _sectionTitle(
                          'فهرس سور القرآن الكريم',
                          trailing: '${surahs.length} سورة',
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 0, 14, 7),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: _quranSoftPurple,
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: const Row(
                              children: [
                                Icon(
                                  Icons.touch_app_outlined,
                                  color: _quranPurple,
                                ),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'اختر السورة لفتح المصحف والقراءة بالتمرير الرأسي',
                                    style: TextStyle(
                                      color: _quranPurple,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        ...surahs.map(_buildSurahTile),
                      ],
                    ),
                  ),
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
  final ScrollController _scrollController = ScrollController();

  List<Map<String, dynamic>> surahAyahs = [];

  bool isLoading = true;
  String? errorMessage;

  int currentAyahIndex = 0;
  int _currentVisibleAyah = 1;
  int currentPage = 1;

  double fontSize = 28;

  String selectedReciter = 'مشاري العفاسي';
  String selectedEdition = 'ar.alafasy';

  bool isPlaying = false;
  bool isPaused = false;
  bool isBookmarked = false;

  bool _isProgrammaticScroll = false;
  bool _audioSubscriptionsReady = false;

  StreamSubscription<MediaItem?>? _mediaItemSubscription;
  StreamSubscription<PlaybackState>? _playbackStateSubscription;

  final Map<int, GlobalKey> _ayahKeys = {};

  static const String _bookmarkKey = 'quran_bookmark_surah_';
  static const String _readingPositionKey = 'quran_reading_position_';

  String get savedPositionKey =>
      '$_readingPositionKey${widget.surahNumber}';

  String get bookmarkKey =>
      '$_bookmarkKey${widget.surahNumber}';

  bool get _isArabic => AppLanguageService.isArabic;

  @override
  void initState() {
    super.initState();

    _listenToAudioHandler();
    _initializeReader();
  }

  void _listenToAudioHandler() {
    if (_audioSubscriptionsReady) return;
    _audioSubscriptionsReady = true;

    final handler = QuranAudioHandler.instance;

    _mediaItemSubscription = handler.mediaItem.listen(
      _onMediaItemChanged,
      onError: (Object error) {
        debugPrint('Quran media item stream error: $error');
      },
    );

    _playbackStateSubscription = handler.playbackState.listen(
      (state) {
        if (!mounted) return;

        final audioType =
            handler.mediaItem.value?.extras?['audio_type'];

        if (audioType != 'quran') return;

        setState(() {
          isPlaying = state.playing;
          isPaused = !state.playing &&
              state.processingState != AudioProcessingState.idle &&
              state.processingState != AudioProcessingState.completed;
        });
      },
      onError: (Object error) {
        debugPrint('Quran playback state error: $error');
      },
    );
  }

  void _onMediaItemChanged(MediaItem? item) {
    if (!mounted || item == null) return;

    final extras = item.extras;
    if (extras == null || extras['audio_type'] != 'quran') {
      return;
    }

    final surahNumber = extras['surahNumber'];
    final ayahNumber = extras['ayahNumber'];

    if (surahNumber != widget.surahNumber ||
        ayahNumber is! int ||
        ayahNumber < 1 ||
        ayahNumber > surahAyahs.length) {
      return;
    }

    final index = ayahNumber - 1;
    final ayah = surahAyahs[index];
    final page = ayah['page'];

    setState(() {
      currentAyahIndex = index;
      _currentVisibleAyah = ayahNumber;

      if (page is int) {
        currentPage = page;
      }

      isPlaying = QuranAudioHandler.instance.player.playing;
      isPaused = false;
    });

    _scrollToAyah(index);
    unawaited(saveReadingPosition(ayahNumber));
  }

  Future<void> _initializeReader() async {
    await Future.wait([
      _loadFontSize(),
      _loadReciter(),
      loadSurah(),
    ]);
  }

  Future<void> _loadFontSize() async {
    final prefs = await SharedPreferences.getInstance();
    final savedSize = prefs.getDouble(_fontSizeKey);

    if (!mounted) return;

    if (savedSize != null) {
      setState(() {
        fontSize = savedSize.clamp(18.0, 48.0);
      });
    }
  }

  Future<void> _saveFontSize(double value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_fontSizeKey, value);

    if (!mounted) return;

    setState(() {
      fontSize = value;
    });
  }

  Future<void> _loadReciter() async {
    final prefs = await SharedPreferences.getInstance();
    final savedReciter = prefs.getString(_reciterKey);

    if (!mounted) return;

    if (savedReciter != null && reciters.containsKey(savedReciter)) {
      setState(() {
        selectedReciter = savedReciter;
        selectedEdition = reciters[savedReciter]!;
      });
    }
  }

  Future<void> _saveReciter(String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_reciterKey, name);

    if (!mounted) return;

    setState(() {
      selectedReciter = name;
      selectedEdition = reciters[name]!;
    });
  }

  // ======================================================
  // تحميل السورة
  // ======================================================

  Future<bool> loadSurah() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final cacheKey =
          '$_surahTextCachePrefix${widget.surahNumber}';

      final cachedAyahs = prefs.getStringList(cacheKey);

      if (cachedAyahs != null && cachedAyahs.isNotEmpty) {
        try {
          final decodedAyahs = cachedAyahs
              .map((item) =>
                  Map<String, dynamic>.from(jsonDecode(item) as Map))
              .toList();

          if (_isValidAyahList(decodedAyahs)) {
            await _applyLoadedAyahs(decodedAyahs);
            unawaited(_refreshSurahInBackground());

            if (!_isArabic) {
              unawaited(_loadTranslationInBackground());
            }

            return true;
          }
        } catch (e) {
          debugPrint('Invalid Quran cache: $e');
        }

        await prefs.remove(cacheKey);
      }

      if (mounted) {
        setState(() {
          isLoading = true;
          errorMessage = null;
        });
      }

      final downloadedAyahs = await _downloadArabicAyahs();

      if (downloadedAyahs == null ||
          !_isValidAyahList(downloadedAyahs)) {
        throw Exception('بيانات السورة غير مكتملة');
      }

      await _saveSurahCache(downloadedAyahs);
      await _applyLoadedAyahs(downloadedAyahs);

      if (!_isArabic) {
        unawaited(_loadTranslationInBackground());
      }

      return true;
    } catch (e) {
      debugPrint('Quran loading error: $e');

      if (!mounted) return false;

      setState(() {
        isLoading = false;
        errorMessage =
            'تعذر تحميل السورة. تحقق من اتصال الإنترنت وحاول مرة أخرى.';
      });

      return false;
    }
  }

  Future<List<dynamic>?> _downloadArabicAyahs() async {
    final url = Uri.parse(
      'https://api.alquran.cloud/v1/surah/'
      '${widget.surahNumber}/quran-uthmani',
    );

    final response = await http.get(url).timeout(
      const Duration(seconds: 12),
    );

    if (response.statusCode != 200) {
      throw Exception('Arabic Quran request failed');
    }

    final decoded = jsonDecode(response.body);

    if (decoded is! Map ||
        decoded['code'] != 200 ||
        decoded['data'] == null ||
        decoded['data']['ayahs'] == null) {
      throw Exception('Invalid Quran response');
    }

    final ayahs = decoded['data']['ayahs'] as List<dynamic>;

    if (!_isValidAyahList(ayahs)) {
      throw Exception('Invalid or incomplete ayah list');
    }

    return ayahs;
  }

  bool _isValidAyahList(List<dynamic> ayahs) {
    if (ayahs.isEmpty) return false;

    final first = ayahs.first;

    if (first is! Map ||
        first['numberInSurah'] != 1 ||
        first['text'] is! String) {
      return false;
    }

    final metadata = widget.surahs.where((item) {
      return item is Map && item['number'] == widget.surahNumber;
    }).toList();

    if (metadata.isNotEmpty && metadata.first is Map) {
      final expected =
          (metadata.first as Map)['numberOfAyahs'];

      if (expected is int && ayahs.length != expected) {
        return false;
      }
    }

    return true;
  }

  Future<void> _saveSurahCache(List<dynamic> ayahs) async {
    final prefs = await SharedPreferences.getInstance();

    final cacheKey =
        '$_surahTextCachePrefix${widget.surahNumber}';

    final encodedAyahs = ayahs.map((ayah) {
      return jsonEncode(Map<String, dynamic>.from(ayah as Map));
    }).toList();

    await prefs.setStringList(cacheKey, encodedAyahs);
  }

  Future<void> _refreshSurahInBackground() async {
    try {
      final preferredAyahNumber = _currentVisibleAyah;
      final downloadedAyahs = await _downloadArabicAyahs();

      if (downloadedAyahs == null ||
          !_isValidAyahList(downloadedAyahs)) {
        return;
      }

      await _saveSurahCache(downloadedAyahs);

      if (!mounted) return;

      await _applyLoadedAyahs(
        downloadedAyahs,
        preservePosition: true,
        preferredAyahNumber: preferredAyahNumber,
      );

      if (!_isArabic) {
        unawaited(_loadTranslationInBackground());
      }
    } catch (e) {
      debugPrint('Background Quran refresh error: $e');
    }
  }

  // ======================================================
  // تجهيز الآيات
  // ======================================================

  Future<void> _applyLoadedAyahs(
    List<dynamic> sourceAyahs, {
    bool preservePosition = false,
    int? preferredAyahNumber,
  }) async {
    final oldTranslations = <int, String>{};

    for (final ayah in surahAyahs) {
      final number = ayah['numberInSurah'];
      final translation = ayah['englishTranslation'];

      if (number is int &&
          translation is String &&
          translation.isNotEmpty) {
        oldTranslations[number] = translation;
      }
    }

    final newAyahs = sourceAyahs.map((source) {
      final ayah = Map<String, dynamic>.from(source as Map);
      final number = ayah['numberInSurah'];

      if (number is int && oldTranslations.containsKey(number)) {
        ayah['englishTranslation'] = oldTranslations[number];
      }

      return ayah;
    }).toList();

    if (newAyahs.isEmpty) return;

    final prefs = await SharedPreferences.getInstance();

    int requestedAyah = 1;

    if (preservePosition && preferredAyahNumber != null) {
      requestedAyah = preferredAyahNumber;
    } else if (widget.initialAyahNumber != null) {
      requestedAyah = widget.initialAyahNumber!;
    } else {
      final savedIndex = prefs.getInt(savedPositionKey);

      if (savedIndex != null && savedIndex >= 1) {
        requestedAyah = savedIndex;
      }
    }

    final initialIndex = (requestedAyah - 1)
        .clamp(0, newAyahs.length - 1)
        .toInt();

    final actualAyahNumber = initialIndex + 1;
    final selectedAyah = newAyahs[initialIndex];
    final page = selectedAyah['page'];
    final savedBookmark = prefs.getInt(bookmarkKey);

    if (!mounted) return;

    setState(() {
      surahAyahs = newAyahs;
      currentAyahIndex = initialIndex;
      _currentVisibleAyah = actualAyahNumber;
      currentPage = page is int ? page : 1;
      isBookmarked = savedBookmark == actualAyahNumber;
      isLoading = false;
      errorMessage = null;
    });

    _ayahKeys
      ..clear()
      ..addEntries(
        List.generate(
          newAyahs.length,
          (index) => MapEntry(index, GlobalKey()),
        ),
      );

    await saveReadingPosition(actualAyahNumber);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      if (widget.initialAyahNumber != null ||
          widget.initialPage != null) {
        _scrollToAyah(initialIndex);
      }
    });
  }
