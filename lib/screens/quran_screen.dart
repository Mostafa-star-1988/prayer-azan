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
  'عبد الباسط عبد الصمد': 'ar.abdulbasitmurattal',
};

// ======================================================
// ألوان المصحف
// ======================================================

const Color _quranPurple = Color(0xFF3A2543);
const Color _quranGold = Color(0xFFE5C891);
const Color _quranBackground = Color(0xFFF8F5EF);
const Color _quranCard = Color(0xFFFFFDFA);
const Color _quranSoftPurple = Color(0xFFEDE6EF);
const Color _quranSoftGold = Color(0xFFF3EBD9);

const String _bookmarkKey = 'quran_bookmark';
const String _lastReadingKey = 'quran_last_reading_position';
const String _fontSizeKey = 'quran_font_size';
const String _reciterKey = 'quran_selected_reciter';
const String _surahsCacheKey = 'quran_surahs_cache_v1';
const String _surahTextCachePrefix = 'quran_surah_text_v2_';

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
            Color(0xFF302039),
            _quranPurple,
            Color(0xFF634C69),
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
              color: _quranGold,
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
            color: _quranPurple,
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, color: _quranGold),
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
          style: const TextStyle(fontSize: 11),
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
        subtitle: Text('$englishName • $ayahCount آية'),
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
  // ======================================================
  // حالة شاشة المصحف
  // ======================================================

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

  final Map<int, GlobalKey> _ayahKeys = {};

  static const String _bookmarkKey = 'quran_bookmark_surah_';
  static const String _readingPositionKey = 'quran_reading_position_';

  String get savedPositionKey =>
      '$_readingPositionKey${widget.surahNumber}';

  String get bookmarkKey =>
      '$_bookmarkKey${widget.surahNumber}';

  bool get _isArabic => AppLanguageService.isArabic;

  // ======================================================
  // تهيئة القارئ
  // ======================================================

  @override
  void initState() {
    super.initState();
    _initializeReader();
  }

  Future<void> _initializeReader() async {
    await Future.wait([
      _loadFontSize(),
      _loadReciter(),
      loadSurah(),
    ]);
  }

  // ======================================================
  // تحميل حجم الخط
  // ======================================================

  Future<void> _loadFontSize() async {
    final prefs = await SharedPreferences.getInstance();
    final savedSize = prefs.getDouble(_fontSizeKey);

    if (!mounted) return;

    if (savedSize != null) {
      setState(() {
        fontSize = savedSize;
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

  // ======================================================
  // تحميل القارئ المختار
  // ======================================================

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
  // تحميل السورة: عرض النص العربي أولاً
  // ======================================================

  Future<bool> loadSurah() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final cacheKey =
          '$_surahTextCachePrefix${widget.surahNumber}';

      final cachedAyahs = prefs.getStringList(cacheKey);

      if (cachedAyahs != null && cachedAyahs.isNotEmpty) {
        final decodedAyahs = cachedAyahs
            .map((item) => jsonDecode(item) as Map<String, dynamic>)
            .toList();

        await _applyLoadedAyahs(decodedAyahs);

        unawaited(_refreshSurahInBackground());

        return true;
      }

      if (mounted) {
        setState(() {
          isLoading = true;
          errorMessage = null;
        });
      }

      final downloadedAyahs = await _downloadArabicAyahs();

      if (downloadedAyahs == null || downloadedAyahs.isEmpty) {
        throw Exception('لم يتم العثور على آيات السورة');
      }

      await _saveSurahCache(downloadedAyahs);

      await _applyLoadedAyahs(downloadedAyahs);

      unawaited(_loadTranslationInBackground());

      return true;
    } catch (e) {
      if (!mounted) return false;

      setState(() {
        isLoading = false;
        errorMessage =
            'تعذر تحميل السورة. تحقق من اتصال الإنترنت وحاول مرة أخرى.';
      });

      return false;
    }
  }

  // ======================================================
  // تنزيل النص العربي
  // ======================================================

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

    if (decoded['code'] != 200 ||
        decoded['data'] == null ||
        decoded['data']['ayahs'] == null) {
      throw Exception('Invalid Quran response');
    }

    final ayahs = decoded['data']['ayahs'] as List<dynamic>;

    if (ayahs.isEmpty) {
      throw Exception('Empty surah');
    }

    return ayahs;
  }

  // ======================================================
  // حفظ النص العربي محلياً
  // ======================================================

  Future<void> _saveSurahCache(List<dynamic> ayahs) async {
    final prefs = await SharedPreferences.getInstance();

    final cacheKey =
        '$_surahTextCachePrefix${widget.surahNumber}';

    final encodedAyahs = ayahs.map((ayah) {
      return jsonEncode(Map<String, dynamic>.from(ayah as Map));
    }).toList();

    await prefs.setStringList(cacheKey, encodedAyahs);
  }

  // ======================================================
  // تحديث السورة في الخلفية
  // ======================================================

  Future<void> _refreshSurahInBackground() async {
    try {
      final preferredAyahNumber = _currentVisibleAyah;

      final downloadedAyahs = await _downloadArabicAyahs();

      if (downloadedAyahs == null || downloadedAyahs.isEmpty) {
        return;
      }

      await _saveSurahCache(downloadedAyahs);

      if (!mounted) return;

      await _applyLoadedAyahs(
        downloadedAyahs,
        preservePosition: true,
        preferredAyahNumber: preferredAyahNumber,
      );

      unawaited(_loadTranslationInBackground());
    } catch (_) {
      // عند فشل الإنترنت نستمر باستخدام النسخة المحفوظة
    }
  }

  // ======================================================
  // تجهيز الآيات وعرضها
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

    final prefs = await SharedPreferences.getInstance();

    int initialAyahNumber = 1;

    if (preservePosition && preferredAyahNumber != null) {
      initialAyahNumber = preferredAyahNumber;
    } else if (widget.initialAyahNumber != null) {
      initialAyahNumber = widget.initialAyahNumber!;
    } else {
      final savedIndex = prefs.getInt(savedPositionKey);

      if (savedIndex != null && savedIndex >= 1) {
        initialAyahNumber = savedIndex;
      }
    }

    final initialIndex = (initialAyahNumber - 1)
        .clamp(0, newAyahs.length - 1)
        .toInt();

    final selectedAyah = newAyahs[initialIndex];

    final page = selectedAyah['page'];

    final savedBookmark = prefs.getInt(bookmarkKey);

    if (!mounted) return;

    setState(() {
      surahAyahs = newAyahs;
      currentAyahIndex = initialIndex;
      _currentVisibleAyah = initialAyahNumber;
      currentPage = page is int ? page : 1;
      isBookmarked = savedBookmark == initialAyahNumber;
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

    await saveReadingPosition(initialAyahNumber);

    if (!preservePosition) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;

        if (widget.initialAyahNumber != null) {
          _scrollToAyah(initialIndex);
        }
      });
    }
  }

  // ======================================================
  // تحميل الترجمة الإنجليزية في الخلفية
  // ======================================================

  Future<void> _loadTranslationInBackground() async {
    if (_isArabic || surahAyahs.isEmpty) return;

    try {
      final url = Uri.parse(
        'https://api.alquran.cloud/v1/surah/'
        '${widget.surahNumber}/en.sahih',
      );

      final response = await http.get(url).timeout(
        const Duration(seconds: 15),
      );

      if (response.statusCode != 200) return;

      final decoded = jsonDecode(response.body);

      if (decoded['code'] != 200 ||
          decoded['data'] == null ||
          decoded['data']['ayahs'] == null) {
        return;
      }

      final translationAyahs =
          decoded['data']['ayahs'] as List<dynamic>;

      final translations = <int, String>{};

      for (final item in translationAyahs) {
        final number = item['numberInSurah'];
        final text = item['text'];

        if (number is int && text is String) {
          translations[number] = text;
        }
      }

      if (!mounted) return;

      setState(() {
        surahAyahs = surahAyahs.map((ayah) {
          final updated = Map<String, dynamic>.from(ayah);
          final number = updated['numberInSurah'];

          if (number is int && translations.containsKey(number)) {
            updated['englishTranslation'] = translations[number];
          }

          return updated;
        }).toList();
      });
    } catch (_) {
      // عدم توفر الترجمة لا يمنع عرض القرآن
    }
  }

  // ======================================================
  // الحصول على رقم السورة
  // ======================================================

  int _getSurahNumber() {
    return widget.surahNumber;
  }

  // ======================================================
  // فصل البسملة عن بداية السورة للعرض فقط
  // ======================================================

  String _normalizeArabicForComparison(String value) {
    return value
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED]'), '')
        .replaceAll('ٱ', 'ا')
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  String _removeLeadingBismillah(String text) {
    if (widget.surahNumber == 1 || widget.surahNumber == 9) {
      return text;
    }

    const bismillah = 'بسم الله الرحمن الرحيم';

    final normalizedText = _normalizeArabicForComparison(text);
    final normalizedBismillah =
        _normalizeArabicForComparison(bismillah);

    if (!normalizedText.startsWith(normalizedBismillah)) {
      return text;
    }

    int originalIndex = 0;
    int matchedCharacters = 0;

    while (originalIndex < text.length &&
        matchedCharacters < normalizedBismillah.length) {
      final character = text[originalIndex];

      if (RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED]')
          .hasMatch(character)) {
        originalIndex++;
        continue;
      }

      if (character.trim().isEmpty) {
        originalIndex++;
        continue;
      }

      final normalizedCharacter =
          _normalizeArabicForComparison(character);

      if (normalizedCharacter.isEmpty) {
        originalIndex++;
        continue;
      }

      matchedCharacters += normalizedCharacter.length;
      originalIndex++;
    }

    while (originalIndex < text.length) {
      final character = text[originalIndex];

      if (RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED]')
              .hasMatch(character) ||
          character.trim().isEmpty) {
        originalIndex++;
      } else {
        break;
      }
    }

    return text.substring(originalIndex).trim();
  }

  // ======================================================
  // حفظ موضع القراءة
  // ======================================================

  Future<void> saveReadingPosition(int ayahNumber) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setInt(savedPositionKey, ayahNumber);

    // حفظ آخر موضع قراءة عام لاستخدامه من الشاشة الرئيسية
    final generalPosition = {
      'surahNumber': widget.surahNumber,
      'surahName': widget.surahName,
      'ayahNumber': ayahNumber,
      'page': currentPage,
    };

    await prefs.setString(
      _lastReadingKey,
      jsonEncode(generalPosition),
    );
  }

  // ======================================================
  // التمرير إلى آية محددة
  // ======================================================

  void _scrollToAyah(int index) {
    if (!mounted ||
        index < 0 ||
        index >= surahAyahs.length) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      final key = _ayahKeys[index];
      final context = key?.currentContext;

      if (context != null) {
        Scrollable.ensureVisible(
          context,
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeInOut,
          alignment: 0.25,
        );
      }
    });
  }

  // ======================================================
  // متابعة الآية الظاهرة أثناء التمرير
  // ======================================================

  void _onScrollChanged() {
    if (!mounted || surahAyahs.isEmpty) return;

    final screenHeight = MediaQuery.of(context).size.height;
    final targetPosition = screenHeight * 0.35;

    int? visibleIndex;
    double smallestDistance = double.infinity;

    for (int i = 0; i < surahAyahs.length; i++) {
      final key = _ayahKeys[i];
      final itemContext = key?.currentContext;

      if (itemContext == null) continue;

      final renderObject = itemContext.findRenderObject();

      if (renderObject is! RenderBox ||
          !renderObject.hasSize) {
        continue;
      }

      final position = renderObject.localToGlobal(Offset.zero).dy;
      final distance = (position - targetPosition).abs();

      if (position < screenHeight && distance < smallestDistance) {
        smallestDistance = distance;
        visibleIndex = i;
      }
    }

    if (visibleIndex == null) return;

    final ayahNumber =
        surahAyahs[visibleIndex]['numberInSurah'];

    if (ayahNumber is! int ||
        ayahNumber == _currentVisibleAyah) {
      return;
    }

    setState(() {
      _currentVisibleAyah = ayahNumber;
      currentAyahIndex = visibleIndex!;

      final page = surahAyahs[visibleIndex]['page'];
      if (page is int) {
        currentPage = page;
      }
    });

    saveReadingPosition(ayahNumber);
  }

  // ======================================================
  // الفهرس وقائمة السور
  // ======================================================

  void _showSurahIndex() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalContext) {
        return Container(
          height: MediaQuery.of(modalContext).size.height * 0.75,
          decoration: const BoxDecoration(
            color: _quranPurple,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(24),
            ),
          ),
          child: Column(
            children: [
              const SizedBox(height: 14),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white38,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'فهرس السور',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.builder(
                  itemCount: widget.surahs.length,
                  itemBuilder: (context, index) {
                    final surah = widget.surahs[index];

                    final number = surah['number'] as int;
                    final name = surah['name'] as String;

                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: _quranGold,
                        child: Text(
                          '$number',
                          style: const TextStyle(
                            color: _quranPurple,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      title: Text(
                        name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      selected: number == widget.surahNumber,
                      selectedTileColor: Colors.white12,
                      onTap: () {
                        Navigator.pop(modalContext);

                        if (number != widget.surahNumber) {
                          Navigator.of(this.context).pushReplacement(
                            MaterialPageRoute(
                              builder: (_) => QuranReaderScreen(
                                surahNumber: number,
                                surahName: name,
                                surahs: widget.surahs,
                              ),
                            ),
                          );
                        }
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ======================================================
  // حفظ العلامة المرجعية
  // ======================================================

  Future<void> _saveBookmark() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setInt(
      bookmarkKey,
      _currentVisibleAyah,
    );

    final bookmarkData = {
      'surahNumber': widget.surahNumber,
      'surahName': widget.surahName,
      'ayahNumber': _currentVisibleAyah,
      'page': currentPage,
    };

    await prefs.setString(
      _bookmarkKey,
      jsonEncode(bookmarkData),
    );

    if (!mounted) return;

    setState(() {
      isBookmarked = true;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تم حفظ العلامة المرجعية'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  Future<void> _removeBookmark() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.remove(bookmarkKey);
    await prefs.remove(_bookmarkKey);

    if (!mounted) return;

    setState(() {
      isBookmarked = false;
    });
  }

  // ======================================================
  // تشغيل آية
  // ======================================================

  Future<void> playAyah(int index) async {
    if (index < 0 || index >= surahAyahs.length) return;

    final ayah = surahAyahs[index];
    final ayahNumber = ayah['number'];

    if (ayahNumber == null) return;

    try {
      final url = Uri.parse(
        'https://api.alquran.cloud/v1/surah/'
        '${widget.surahNumber}/$selectedEdition',
      );

      final response = await http.get(url).timeout(
        const Duration(seconds: 15),
      );

      if (response.statusCode != 200) {
        throw Exception('تعذر تحميل الصوت');
      }

      final decoded = jsonDecode(response.body);

      if (decoded['code'] != 200 ||
          decoded['data'] == null ||
          decoded['data']['ayahs'] == null) {
        throw Exception('بيانات الصوت غير متاحة');
      }

      final audioAyahs =
          decoded['data']['ayahs'] as List<dynamic>;

      final audioAyah = audioAyahs.firstWhere(
        (item) =>
            item['numberInSurah'] == ayah['numberInSurah'],
        orElse: () => null,
      );

      if (audioAyah == null || audioAyah['audio'] == null) {
        throw Exception('رابط الصوت غير متاح لهذه الآية');
      }

      final audioUrl = audioAyah['audio'] as String;

      await QuranAudioHandler.instance.playFromUri(
        Uri.parse(audioUrl),
      );

      if (!mounted) return;

      setState(() {
        currentAyahIndex = index;
        _currentVisibleAyah =
            ayah['numberInSurah'] as int;
        isPlaying = true;
        isPaused = false;
      });

      _scrollToAyah(index);
      await saveReadingPosition(_currentVisibleAyah);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذر تشغيل التلاوة: $e'),
        ),
      );
    }
  }

  // ======================================================
  // تغيير القارئ
  // ======================================================

  Future<void> changeReciter(String name) async {
    if (!reciters.containsKey(name)) return;

    await _saveReciter(name);

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('تم اختيار القارئ: $name'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  // ======================================================
  // أرقام الآيات العربية
  // ======================================================

  String _toArabicNumbers(int number) {
    const arabicDigits = [
      '٠',
      '١',
      '٢',
      '٣',
      '٤',
      '٥',
      '٦',
      '٧',
      '٨',
      '٩',
    ];

    return number.toString().split('').map((digit) {
      return arabicDigits[int.parse(digit)];
    }).join();
  }

  // ======================================================
  // عرض ترجمة الآية
  // ======================================================

  Widget _buildTranslation(Map<String, dynamic> ayah) {
    if (_isArabic) {
      return const SizedBox.shrink();
    }

    final translation =
        ayah['englishTranslation'] as String?;

    if (translation == null || translation.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(
        top: 10,
        bottom: 8,
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Text(
          translation,
          textAlign: TextAlign.left,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 15,
            height: 1.6,
          ),
        ),
      ),
    );
  }

  // ======================================================
  // علامة رقم الآية المزخرفة
  // ======================================================

  Widget _buildAyahMarker(int number) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 5),
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: _quranGold,
          width: 1.5,
        ),
        color: _quranPurple,
        boxShadow: [
          BoxShadow(
            color: _quranGold.withOpacity(0.18),
            blurRadius: 5,
          ),
        ],
      ),
      child: Center(
        child: Text(
          _toArabicNumbers(number),
          style: const TextStyle(
            color: _quranGold,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  // ======================================================
  // بناء الآية
  // ======================================================

  Widget _buildPageAyah(int index) {
    final ayah = surahAyahs[index];

    final number = ayah['numberInSurah'] as int? ?? index + 1;

    final originalText = ayah['text'] as String? ?? '';

    final displayedText = index == 0
        ? _removeLeadingBismillah(originalText)
        : originalText;

    final isCurrent = _currentVisibleAyah == number;

    return Container(
      key: _ayahKeys[index],
      margin: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 8,
      ),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isCurrent
            ? _quranGold.withOpacity(0.13)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        border: isCurrent
            ? Border.all(
                color: _quranGold.withOpacity(0.7),
                width: 1,
              )
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Directionality(
            textDirection: TextDirection.rtl,
            child: Wrap(
              alignment: WrapAlignment.start,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  displayedText,
                  textAlign: TextAlign.justify,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: fontSize,
                    height: 2.0,
                    fontFamily: 'Uthmanic',
                  ),
                ),
                _buildAyahMarker(number),
              ],
            ),
          ),
          _buildTranslation(ayah),
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              tooltip: 'تشغيل الآية',
              onPressed: () => playAyah(index),
              icon: Icon(
                isCurrent && isPlaying
                    ? Icons.equalizer
                    : Icons.play_circle_outline,
                color: _quranGold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ======================================================
  // عنوان السورة
  // ======================================================

  Widget _buildSurahHeading() {
    final surah = widget.surahs.firstWhere(
      (item) =>
          item is Map && item['number'] == widget.surahNumber,
      orElse: () => {
        'name': widget.surahName,
      },
    );

    final surahTitle = surah is Map
        ? surah['name']?.toString() ?? widget.surahName
        : widget.surahName;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 20, 16, 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        border: Border.all(
          color: _quranGold,
          width: 1.2,
        ),
        borderRadius: BorderRadius.circular(16),
        color: Colors.white.withOpacity(0.04),
      ),
      child: Column(
        children: [
          Text(
            surahTitle,
            style: const TextStyle(
              color: _quranGold,
              fontSize: 25,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'عدد الآيات: ${surahAyahs.length}',
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  // ======================================================
  // البسملة المنفصلة
  // ======================================================

  Widget _buildBismillah() {
    if (widget.surahNumber == 1 ||
        widget.surahNumber == 9) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: 18,
      ),
      child: Center(
        child: Text(
          'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: TextStyle(
            color: _quranGold,
            fontSize: fontSize,
            height: 1.8,
            fontFamily: 'Uthmanic',
          ),
        ),
      ),
    );
  }

  // ======================================================
  // بناء المصحف المتصل
  // ======================================================

  Widget _buildContinuousReader() {
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.only(bottom: 30),
      itemCount: surahAyahs.length + 3,
      itemBuilder: (context, index) {
        if (index == 0) {
          return _buildSurahHeading();
        }

        if (index == 1) {
          return _buildBismillah();
        }

        if (index == surahAyahs.length + 2) {
          return const SizedBox(height: 30);
        }

        final ayahIndex = index - 2;

        return _buildPageAyah(ayahIndex);
      },
    );
  }

  // ======================================================
  // اختيار حجم الخط
  // ======================================================

  void _showFontSizeSettings() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _quranPurple,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'حجم خط المصحف',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'معاينة النص القرآني',
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      color: _quranGold,
                      fontSize: fontSize,
                      fontFamily: 'Uthmanic',
                    ),
                  ),
                  Slider(
                    value: fontSize.clamp(18, 48),
                    min: 18,
                    max: 48,
                    divisions: 30,
                    activeColor: _quranGold,
                    inactiveColor: Colors.white24,
                    label: fontSize.round().toString(),
                    onChanged: (value) {
                      setModalState(() {
                        fontSize = value;
                      });
                      setState(() {
                        fontSize = value;
                      });
                    },
                    onChangeEnd: (value) {
                      _saveFontSize(value);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () {
                      _saveFontSize(28);
                      setModalState(() {
                        fontSize = 28;
                      });
                    },
                    child: const Text(
                      'استعادة الحجم الافتراضي',
                      style: TextStyle(
                        color: _quranGold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ======================================================
  // قائمة القراء
  // ======================================================

  void _showReciterSelector() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _quranPurple,
      builder: (context) {
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.7,
            child: Column(
              children: [
                const Padding(
                  padding: EdgeInsets.all(18),
                  child: Text(
                    'اختيار القارئ',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Expanded(
                  child: ListView(
                    children: reciters.keys.map((name) {
                      final selected = name == selectedReciter;

                      return ListTile(
                        leading: Icon(
                          selected
                              ? Icons.radio_button_checked
                              : Icons.radio_button_off,
                          color: _quranGold,
                        ),
                        title: Text(
                          name,
                          style: TextStyle(
                            color: selected
                                ? _quranGold
                                : Colors.white,
                          ),
                        ),
                        onTap: () async {
                          await changeReciter(name);

                          if (context.mounted) {
                            Navigator.pop(context);
                          }
                        },
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ======================================================
  // شريط التحكم بالصوت
  // ======================================================

  Widget _buildAudioControls() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.18),
        border: Border(
          top: BorderSide(
            color: _quranGold.withOpacity(0.35),
          ),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          IconButton(
            tooltip: 'الآية السابقة',
            onPressed: currentAyahIndex > 0
                ? () => playAyah(currentAyahIndex - 1)
                : null,
            icon: const Icon(
              Icons.skip_previous,
              color: Colors.white,
            ),
          ),
          IconButton(
            tooltip: 'تشغيل الآية الحالية',
            onPressed: () => playAyah(currentAyahIndex),
            icon: const Icon(
              Icons.play_arrow,
              color: _quranGold,
              size: 30,
            ),
          ),
          IconButton(
            tooltip: 'إيقاف مؤقت',
            onPressed: () async {
              await QuranAudioHandler.instance.pause();

              if (!mounted) return;

              setState(() {
                isPlaying = false;
                isPaused = true;
              });
            },
            icon: const Icon(
              Icons.pause,
              color: Colors.white,
            ),
          ),
          IconButton(
            tooltip: 'إيقاف التلاوة',
            onPressed: () async {
              await QuranAudioHandler.instance.stop();

              if (!mounted) return;

              setState(() {
                isPlaying = false;
                isPaused = false;
              });
            },
            icon: const Icon(
              Icons.stop,
              color: Colors.white,
            ),
          ),
          IconButton(
            tooltip: 'الآية التالية',
            onPressed: currentAyahIndex < surahAyahs.length - 1
                ? () => playAyah(currentAyahIndex + 1)
                : null,
            icon: const Icon(
              Icons.skip_next,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  // ======================================================
  // مؤشر الصفحة والآية
  // ======================================================

  Widget _buildPageIndicator() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 8,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'الآية ${_toArabicNumbers(_currentVisibleAyah)}',
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 13,
            ),
          ),
          Text(
            'صفحة ${_toArabicNumbers(currentPage)}',
            style: const TextStyle(
              color: _quranGold,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  // ======================================================
  // واجهة المصحف الرئيسية
  // ======================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _quranPurple,
      appBar: AppBar(
        backgroundColor: _quranPurple,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          widget.surahName,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'فهرس السور',
            onPressed: _showSurahIndex,
            icon: const Icon(Icons.menu_book),
          ),
          IconButton(
            tooltip: 'اختيار القارئ',
            onPressed: _showReciterSelector,
            icon: const Icon(Icons.record_voice_over),
          ),
          IconButton(
            tooltip: 'حجم الخط',
            onPressed: _showFontSizeSettings,
            icon: const Icon(Icons.text_fields),
          ),
          IconButton(
            tooltip: 'العلامة المرجعية',
            onPressed: isBookmarked
                ? _removeBookmark
                : _saveBookmark,
            icon: Icon(
              isBookmarked
                  ? Icons.bookmark
                  : Icons.bookmark_border,
              color: _quranGold,
            ),
          ),
        ],
      ),
      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(
                color: _quranGold,
              ),
            )
          : errorMessage != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.wifi_off,
                          color: _quranGold,
                          size: 45,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          errorMessage!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                          ),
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
              : surahAyahs.isEmpty
                  ? const Center(
                      child: Text(
                        'لا توجد آيات لعرضها',
                        style: TextStyle(
                          color: Colors.white,
                        ),
                      ),
                    )
                  : Column(
                      children: [
                        _buildPageIndicator(),
                        Expanded(
                          child: NotificationListener<ScrollNotification>(
                            onNotification: (notification) {
                              if (notification is ScrollUpdateNotification ||
                                  notification is ScrollEndNotification) {
                                _onScrollChanged();
                              }
                              return false;
                            },
                            child: _buildContinuousReader(),
                          ),
                        ),
                        _buildAudioControls(),
                      ],
                    ),
    );
  }

  // ======================================================
  // تنظيف الموارد
  // ======================================================

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }
}
