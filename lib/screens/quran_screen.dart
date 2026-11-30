
import 'dart:async';
import 'dart:convert';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  'سعود الشريم': 'ar.shuraim',
  'عبد الرحمن السديس': 'ar.sudais',
  'أبو بكر الشاطري': 'ar.shaatree',
  'فارس عباد': 'ar.faressabb',
  'ماهر المعيقلي': 'ar.mahermuaiqly',
  'هاني الرفاعي': 'ar.hanirifai',
  'علي جابر': 'ar.alijaber',
  'أحمد العجمي': 'ar.ajamy',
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
const String _surahTextCachePrefix = 'quran_surah_text_v5_';

const int _totalMushafPages = 604;
const int _totalQuranAyahs = 6236;

// ======================================================
// تحميل بيانات القرآن من الملفات المحلية
// ======================================================

class _LocalQuranData {
  static Future<List<String>>? _linesFuture;
  static Future<List<Map<String, dynamic>>>? _surahsFuture;
  static Future<List<Map<String, dynamic>>>? _pagesFuture;

  static Future<List<String>> loadLines() {
    return _linesFuture ??= _loadLines();
  }

  static Future<List<String>> _loadLines() async {
    final raw = await rootBundle.loadString(
      'assets/data/quran-uthmani.txt',
    );

    final lines = raw
        .replaceFirst('\uFEFF', '')
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty && !line.startsWith('#'))
        .toList();

    if (lines.length != _totalQuranAyahs) {
      throw FormatException(
        'عدد آيات ملف القرآن غير صحيح. '
        'المطلوب $_totalQuranAyahs آية، '
        'والموجود ${lines.length} آية.',
      );
    }

    return lines;
  }

  static Future<List<Map<String, dynamic>>> loadSurahs() {
    return _surahsFuture ??= _loadSurahs();
  }

  static Future<List<Map<String, dynamic>>> _loadSurahs() async {
    final raw = await rootBundle.loadString(
      'assets/data/quran-data.xml',
    );

    final matches = RegExp(
      r'<sura\b([^>]*)/?>',
      caseSensitive: false,
    ).allMatches(raw);

    final result = <Map<String, dynamic>>[];

    for (final match in matches) {
      final attributes = _parseAttributes(match.group(1) ?? '');

      final number = int.tryParse(attributes['index'] ?? '');
      final ayahCount = int.tryParse(attributes['ayas'] ?? '');
      final start = int.tryParse(attributes['start'] ?? '');

      if (number == null || ayahCount == null || start == null) {
        continue;
      }

      final arabicName = attributes['name'] ?? '';
      final transliteration = attributes['tname'] ?? '';
      final englishName = attributes['ename'] ?? '';
      final type = (attributes['type'] ?? '').toLowerCase();

      result.add({
        'number': number,
        'name': arabicName,
        'englishName': englishName,
        'englishNameTranslation': transliteration,
        'revelationType': type.contains('medinan') ||
                type.contains('madinan') ||
                type.contains('مدنية')
            ? 'Medinan'
            : 'Meccan',
        'numberOfAyahs': ayahCount,
        '_start': start,
      });
    }

    result.sort(
      (a, b) => (a['number'] as int).compareTo(b['number'] as int),
    );

    if (result.length != 114) {
      throw FormatException(
        'ملف بيانات السور غير مكتمل. '
        'المطلوب 114 سورة والموجود ${result.length}.',
      );
    }

    return result;
  }

  static Future<List<Map<String, dynamic>>> _loadPageMarkers() async {
    final raw = await rootBundle.loadString(
      'assets/data/quran-data.xml',
    );

    final matches = RegExp(
      r'<page\b([^>]*)/?>',
      caseSensitive: false,
    ).allMatches(raw);

    final result = <Map<String, dynamic>>[];

    for (final match in matches) {
      final attributes = _parseAttributes(match.group(1) ?? '');

      final page = int.tryParse(attributes['index'] ?? '');
      final surah = int.tryParse(attributes['sura'] ?? '');
      final ayah = int.tryParse(attributes['aya'] ?? '');

      if (page == null || surah == null || ayah == null) {
        continue;
      }

      result.add({
        'page': page,
        'surah': surah,
        'ayah': ayah,
      });
    }

    result.sort(
      (a, b) => (a['page'] as int).compareTo(b['page'] as int),
    );

    if (result.isEmpty) {
      throw const FormatException(
        'لم يتم العثور على بيانات صفحات المصحف في ملف XML.',
      );
    }

    return result;
  }

  static Map<String, String> _parseAttributes(String source) {
    final result = <String, String>{};

    final matches = RegExp(
      r'([\w-]+)\s*=\s*"([^"]*)"',
    ).allMatches(source);

    for (final match in matches) {
      result[match.group(1)!] = match.group(2)!;
    }

    return result;
  }

  static Future<List<Map<String, dynamic>>> loadSurahAyahs(
    int surahNumber,
  ) async {
    if (surahNumber < 1 || surahNumber > 114) {
      throw ArgumentError('رقم السورة غير صحيح');
    }

    final results = await Future.wait([
      loadLines(),
      loadSurahs(),
      _loadPageMarkers(),
    ]);

    final lines = results[0] as List<String>;
    final surahs = results[1] as List<Map<String, dynamic>>;
    final pageMarkers = results[2] as List<Map<String, dynamic>>;

    final surah = surahs.firstWhere(
      (item) => item['number'] == surahNumber,
    );

    final start = surah['_start'] as int;
    final count = surah['numberOfAyahs'] as int;

    final firstLineIndex = start;
    final lastLineIndex = firstLineIndex + count;

    if (firstLineIndex < 0 || lastLineIndex > lines.length) {
      throw FormatException(
        'موضع سورة ${surah['name']} غير صحيح في ملف القرآن.',
      );
    }

    final pageByAyah = <int, int>{};

    int currentPage = 1;
    int markerIndex = 0;

    for (var localIndex = 0; localIndex < count; localIndex++) {
      final globalIndex = firstLineIndex + localIndex;
      final ayahNumber = localIndex + 1;

      while (markerIndex < pageMarkers.length) {
        final marker = pageMarkers[markerIndex];

        final markerSurah = marker['surah'] as int;
        final markerAyah = marker['ayah'] as int;

        final markerSurahData = surahs.firstWhere(
          (item) => item['number'] == markerSurah,
          orElse: () => <String, dynamic>{},
        );

        if (markerSurahData.isEmpty) {
          markerIndex++;
          continue;
        }

        final markerStart = markerSurahData['_start'] as int;
        final markerGlobalIndex = markerStart + markerAyah - 1;

        if (markerGlobalIndex > globalIndex) {
          break;
        }

        currentPage = marker['page'] as int;
        markerIndex++;
      }

      pageByAyah[ayahNumber] = currentPage;
    }

    final ayahs = <Map<String, dynamic>>[];

    for (var i = 0; i < count; i++) {
      final ayahNumber = i + 1;

      ayahs.add({
        'number': firstLineIndex + i + 1,
        'numberInSurah': ayahNumber,
        'text': lines[firstLineIndex + i],
        'surah': surahNumber,
        'page': pageByAyah[ayahNumber] ?? 1,
      });
    }

    if (ayahs.length != count) {
      throw FormatException(
        'عدد آيات سورة ${surah['name']} غير مكتمل.',
      );
    }

    return ayahs;
  }
}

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
    unawaited(loadSurahs());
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

  Future<bool> loadSurahs() async {
    if (!mounted) return false;

    setState(() {
      loading = true;
      error = null;
    });

    try {
      final localSurahs = await _LocalQuranData.loadSurahs();

      if (!mounted) return false;

      setState(() {
        surahs = localSurahs;
        loading = false;
        error = null;
      });

      return true;
    } catch (e) {
      debugPrint('Local surah list error: $e');

      if (!mounted) return false;

      setState(() {
        loading = false;
        error = 'تعذر قراءة بيانات السور من الملفات المحلية: $e';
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
              Icons.error_outline_rounded,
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
// شاشة قارئ القرآن الكريم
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

  List<Map<String, dynamic>> ayahs = [];
  Map<int, String> translations = {};

  bool loading = true;
  bool translationLoading = false;
  bool translationEnabled = false;

  String? error;

  double fontSize = 28;

  int selectedAyah = 1;
  int currentPage = 1;

  String selectedReciter = 'مشاري العفاسي';

  int? bookmarkedAyah;

  bool _initialPositionApplied = false;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();

    selectedAyah = widget.initialAyahNumber ?? 1;
    currentPage = widget.initialPage ?? 1;

    _loadPreferences();
    _loadSurah();
  }

  @override
  void dispose() {
    _disposed = true;
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final savedFontSize = prefs.getDouble(_fontSizeKey);
      final savedReciter = prefs.getString(_reciterKey);
      final savedBookmark = prefs.getString(_bookmarkKey);

      int? savedAyah;

      if (savedBookmark != null) {
        try {
          final decoded = jsonDecode(savedBookmark);

          if (decoded is Map &&
              decoded['surahNumber'] == widget.surahNumber) {
            final value = decoded['ayahNumber'];

            if (value is int) {
              savedAyah = value;
            }
          }
        } catch (_) {}
      }

      if (!mounted) return;

      setState(() {
        if (savedFontSize != null) {
          fontSize = savedFontSize.clamp(20.0, 42.0);
        }

        if (savedReciter != null &&
            reciters.containsKey(savedReciter)) {
          selectedReciter = savedReciter;
        }

        bookmarkedAyah = savedAyah;
      });
    } catch (e) {
      debugPrint('Quran preferences error: $e');
    }
  }

  Future<void> _loadSurah() async {
    if (!mounted) return;

    setState(() {
      loading = true;
      error = null;
    });

    try {
      final result = await _LocalQuranData.loadSurahAyahs(
        widget.surahNumber,
      );

      if (!mounted) return;

      setState(() {
        ayahs = result;
        loading = false;
      });

      _saveReadingPosition();

      if (translationEnabled) {
        _loadTranslationInBackground();
      }

      WidgetsBinding.instance.addPostFrameCallback((_) {
        _applyInitialPosition();
      });
    } catch (e) {
      debugPrint('Quran reader loading error: $e');

      if (!mounted) return;

      setState(() {
        loading = false;
        error = 'تعذر تحميل آيات السورة: $e';
      });
    }
  }

  // ====================================================
  // تنظيف النص للمقارنة فقط
  // لا يتم تعديل النص القرآني المعروض
  // ====================================================

  String _normalizeArabic(String value) {
    return value
        .replaceAll(
          RegExp(
            r'[\u064B-\u065F\u0670\u06D6-\u06ED]',
          ),
          '',
        )
        .replaceAll('ٱ', 'ا')
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  // ====================================================
  // إزالة البسملة من بداية الآية الأولى فقط
  // مع الاحتفاظ بالحروف المقطعة مثل الٓمٓ
  // ====================================================

  String _removeLeadingBismillah(String text) {
    if (widget.surahNumber == 1 ||
        widget.surahNumber == 9) {
      return text;
    }

    final normalized = _normalizeArabic(text);

    const normalizedBismillah =
        'بسم الله الرحمن الرحيم';

    if (!normalized.startsWith(normalizedBismillah)) {
      return text;
    }

    // نحدد نهاية الكلمات الأربع في النص الأصلي،
    // وليس في النص المنظف، حتى لا نفقد التشكيل.
    var wordCount = 0;
    var index = 0;
    var insideWord = false;

    while (index < text.length && wordCount < 4) {
      final character = text[index];
      final isWhitespace = RegExp(r'\s').hasMatch(character);

      if (!isWhitespace && !insideWord) {
        wordCount++;
        insideWord = true;
      } else if (isWhitespace) {
        insideWord = false;
      }

      index++;
    }

    // تجاوز المسافات بعد البسملة.
    while (index < text.length &&
        RegExp(r'\s').hasMatch(text[index])) {
      index++;
    }

    final remaining = text.substring(index).trim();

    return remaining.isEmpty ? text : remaining;
  }

  String _displayAyahText(int index) {
    if (index < 0 || index >= ayahs.length) {
      return '';
    }

    final originalText = ayahs[index]['text']?.toString() ?? '';

    if (index == 0) {
      return _removeLeadingBismillah(originalText);
    }

    return originalText;
  }

  // ====================================================
  // البسملة المستقلة
  // ====================================================

  Widget _buildBismillah() {
    if (widget.surahNumber == 1 ||
        widget.surahNumber == 9) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 17, 12, 17),
      child: Center(
        child: Text(
          'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: TextStyle(
            fontFamily: 'Uthmanic',
            color: _quranPurple,
            fontSize: fontSize,
            height: 1.8,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  // ====================================================
  // حفظ موضع القراءة
  // ====================================================

  Future<void> _saveReadingPosition() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final position = {
        'surahNumber': widget.surahNumber,
        'surahName': widget.surahName,
        'ayahNumber': selectedAyah,
        'page': currentPage,
      };

      await prefs.setString(
        _lastReadingKey,
        jsonEncode(position),
      );
    } catch (e) {
      debugPrint('Save reading position error: $e');
    }
  }

  Future<void> _saveBookmark() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final bookmark = {
        'surahNumber': widget.surahNumber,
        'surahName': widget.surahName,
        'ayahNumber': selectedAyah,
        'page': currentPage,
      };

      await prefs.setString(
        _bookmarkKey,
        jsonEncode(bookmark),
      );

      if (!mounted) return;

      setState(() {
        bookmarkedAyah = selectedAyah;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم حفظ العلامة المرجعية'),
          backgroundColor: _quranPurple,
        ),
      );
    } catch (e) {
      debugPrint('Save bookmark error: $e');
    }
  }

  Future<void> _saveFontSize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_fontSizeKey, fontSize);
    } catch (e) {
      debugPrint('Save font size error: $e');
    }
  }

  // ====================================================
  // تحديد الآية الحالية
  // ====================================================

  void _selectAyah(int index) {
    if (index < 0 || index >= ayahs.length) return;

    final ayah = ayahs[index];

    setState(() {
      selectedAyah = ayah['numberInSurah'] as int;
      currentPage = ayah['page'] as int? ?? currentPage;
    });

    _saveReadingPosition();
  }

  void _applyInitialPosition() {
    if (_initialPositionApplied ||
        !_scrollController.hasClients ||
        ayahs.isEmpty) {
      return;
    }

    _initialPositionApplied = true;

    final requested = widget.initialAyahNumber ?? 1;

    final target = (requested - 1).clamp(
      0,
      ayahs.length - 1,
    );

    final estimatedOffset = target * 135.0;

    final maxExtent = _scrollController.position.maxScrollExtent;

    _scrollController.jumpTo(
      estimatedOffset.clamp(0.0, maxExtent),
    );

    _selectAyah(target);
  }

  // ====================================================
  // الترجمة الإنجليزية
  // ====================================================

  Future<void> _loadTranslationInBackground() async {
    if (translationLoading || ayahs.isEmpty) return;

    setState(() {
      translationLoading = true;
    });

    try {
      final uri = Uri.parse(
        'https://api.alquran.cloud/v1/surah/'
        '${widget.surahNumber}/en.sahih',
      );

      final response = await http
          .get(uri)
          .timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        throw Exception('Translation request failed');
      }

      final decoded = jsonDecode(response.body);

      final data = decoded['data'];
      final list = data is Map ? data['ayahs'] : null;

      final loaded = <int, String>{};

      if (list is List) {
        for (var i = 0; i < list.length; i++) {
          final item = list[i];

          if (item is Map) {
            final text = item['text']?.toString();

            if (text != null) {
              loaded[i + 1] = text;
            }
          }
        }
      }

      if (!mounted) return;

      setState(() {
        translations = loaded;
        translationLoading = false;
      });
    } catch (e) {
      debugPrint('Translation loading error: $e');

      if (!mounted) return;

      setState(() {
        translationLoading = false;
      });
    }
  }

  void _toggleTranslation() {
    setState(() {
      translationEnabled = !translationEnabled;
    });

    if (translationEnabled && translations.isEmpty) {
      _loadTranslationInBackground();
    }
  }

  // ====================================================
  // الانتقال بين السور
  // ====================================================

  void _showSurahIndex() {
    Navigator.pop(context);
  }

  void _openAdjacentSurah(int direction) {
    final nextNumber = widget.surahNumber + direction;

    if (nextNumber < 1 || nextNumber > 114) return;

    final nextSurah = widget.surahs.firstWhere(
      (item) =>
          item is Map && item['number'] == nextNumber,
      orElse: () => null,
    );

    if (nextSurah is! Map) return;

    final name = nextSurah['name']?.toString() ?? '';

    if (name.isEmpty) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => QuranReaderScreen(
          surahNumber: nextNumber,
          surahName: name,
          surahs: widget.surahs,
          initialAyahNumber: 1,
        ),
      ),
    );
  }

  // ====================================================
  // أدوات التحكم
  // ====================================================

  void _increaseFont() {
    setState(() {
      fontSize = (fontSize + 1).clamp(20.0, 42.0);
    });

    _saveFontSize();
  }

  void _decreaseFont() {
    setState(() {
      fontSize = (fontSize - 1).clamp(20.0, 42.0);
    });

    _saveFontSize();
  }

  Future<void> _stopAudio() async {
    try {
      await QuranAudioHandler.instance.stopAllAudio();
    } catch (e) {
      debugPrint('Stop Quran audio error: $e');
    }
  }

  // ====================================================
  // عنوان السورة
  // ====================================================

  Widget _buildSurahHeader() {
    final surah = widget.surahs.firstWhere(
      (item) =>
          item is Map &&
          item['number'] == widget.surahNumber,
      orElse: () => <String, dynamic>{},
    );

    final revelation = surah is Map
        ? surah['revelationType']?.toString() ?? ''
        : '';

    final ayahCount = surah is Map
        ? surah['numberOfAyahs']?.toString() ?? ''
        : '';

    return Container(
      margin: const EdgeInsets.fromLTRB(13, 13, 13, 5),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            _quranPurple,
            Color(0xFF60476A),
          ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _quranGold,
          width: 1.2,
        ),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.auto_awesome,
            color: _quranGold,
            size: 25,
          ),
          const SizedBox(height: 7),
          Text(
            'سُورَةُ ${widget.surahName}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 25,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '$revelation • $ayahCount آية',
            style: const TextStyle(
              color: Color(0xFFFFE9B8),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 13),
          Container(
            width: 75,
            height: 1,
            color: _quranGold,
          ),
          const SizedBox(height: 10),
          const Text(
            'القرآن الكريم',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  // ====================================================
  // علامة رقم الآية
  // ====================================================

  Widget _buildAyahNumber(int number) {
    return Container(
      width: 37,
      height: 37,
      margin: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: _quranSoftGold,
        border: Border.all(
          color: _quranGold,
          width: 1.3,
        ),
      ),
      child: Center(
        child: Text(
          number.toString(),
          style: const TextStyle(
            color: _quranPurple,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  // ====================================================
  // ترجمة الآية
  // ====================================================

  Widget _buildTranslation(int ayahNumber) {
    if (!translationEnabled) {
      return const SizedBox.shrink();
    }

    final translation = translations[ayahNumber];

    if (translation == null) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          translationLoading
              ? 'جارٍ تحميل الترجمة...'
              : 'الترجمة غير متاحة حاليًا',
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.left,
          style: const TextStyle(
            color: _quranSecondaryText,
            fontSize: 11,
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 3),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Text(
          translation,
          textAlign: TextAlign.left,
          style: const TextStyle(
            color: _quranSecondaryText,
            fontSize: 13,
            height: 1.7,
          ),
        ),
      ),
    );
  }

  // ====================================================
  // عرض الآية
  // ====================================================

  Widget _buildPageAyah(int index) {
    if (index < 0 || index >= ayahs.length) {
      return const SizedBox.shrink();
    }

    final ayah = ayahs[index];

    final ayahNumber =
        ayah['numberInSurah'] as int? ?? index + 1;

    final page = ayah['page'] as int? ?? 1;

    final displayedText = _displayAyahText(index);

    if (displayedText.trim().isEmpty) {
      return const SizedBox.shrink();
    }

    final isSelected = selectedAyah == ayahNumber;
    final isBookmarked = bookmarkedAyah == ayahNumber;

    return GestureDetector(
      onTap: () => _selectAyah(index),
      onLongPress: () {
        _selectAyah(index);
        _saveBookmark();
      },
      child: Container(
        margin: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 5,
        ),
        padding: const EdgeInsets.fromLTRB(12, 13, 12, 13),
        decoration: BoxDecoration(
          color: isSelected
              ? _quranSoftPurple
              : _quranCard,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: isBookmarked
                ? _quranGold
                : isSelected
                    ? _quranPurple.withOpacity(0.35)
                    : _quranGold.withOpacity(0.35),
            width: isBookmarked ? 1.7 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _buildAyahNumber(ayahNumber),
                const Spacer(),
                Text(
                  'صفحة $page',
                  style: const TextStyle(
                    color: _quranSecondaryText,
                    fontSize: 10,
                  ),
                ),
                if (isBookmarked) ...[
                  const SizedBox(width: 7),
                  const Icon(
                    Icons.bookmark,
                    color: _quranGold,
                    size: 19,
                  ),
                ],
                IconButton(
                  tooltip: 'حفظ علامة مرجعية',
                  onPressed: () {
                    _selectAyah(index);
                    _saveBookmark();
                  },
                  icon: Icon(
                    isBookmarked
                        ? Icons.bookmark
                        : Icons.bookmark_border,
                    color: _quranPurple,
                    size: 21,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
            Directionality(
              textDirection: TextDirection.rtl,
              child: Text(
                displayedText,
                textAlign: TextAlign.justify,
                style: TextStyle(
                  fontFamily: 'Uthmanic',
                  color: _quranText,
                  fontSize: fontSize,
                  height: 2.05,
                ),
              ),
            ),
            _buildTranslation(ayahNumber),
          ],
        ),
      ),
    );
  }

  // ====================================================
  // شريط أدوات المصحف
  // ====================================================

  Widget _buildToolbar() {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 5),
      padding: const EdgeInsets.symmetric(
        horizontal: 7,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: _quranCard,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: _quranGold.withOpacity(0.65),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'تصغير الخط',
            onPressed: _decreaseFont,
            icon: const Icon(
              Icons.remove,
              color: _quranPurple,
            ),
          ),
          Text(
            fontSize.toInt().toString(),
            style: const TextStyle(
              color: _quranPurple,
              fontWeight: FontWeight.bold,
            ),
          ),
          IconButton(
            tooltip: 'تكبير الخط',
            onPressed: _increaseFont,
            icon: const Icon(
              Icons.add,
              color: _quranPurple,
            ),
          ),
          const Spacer(),
          IconButton(
            tooltip: translationEnabled
                ? 'إخفاء الترجمة'
                : 'إظهار الترجمة الإنجليزية',
            onPressed: _toggleTranslation,
            icon: Icon(
              Icons.translate,
              color: translationEnabled
                  ? _quranGold
                  : _quranPurple,
            ),
          ),
          IconButton(
            tooltip: 'حفظ موضع القراءة',
            onPressed: _saveBookmark,
            icon: const Icon(
              Icons.bookmark_add_outlined,
              color: _quranPurple,
            ),
          ),
          IconButton(
            tooltip: 'إيقاف الصوت',
            onPressed: _stopAudio,
            icon: const Icon(
              Icons.stop_circle_outlined,
              color: _quranPurple,
            ),
          ),
        ],
      ),
    );
  }

  // ====================================================
  // شريط التنقل بين السور
  // ====================================================

  Widget _buildNavigation() {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 13),
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: _quranSoftPurple,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: _quranGold.withOpacity(0.65),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextButton.icon(
              onPressed: widget.surahNumber > 1
                  ? () => _openAdjacentSurah(-1)
                  : null,
              icon: const Icon(Icons.arrow_forward),
              label: const Text('السورة السابقة'),
              style: TextButton.styleFrom(
                foregroundColor: _quranPurple,
              ),
            ),
          ),
          Container(
            width: 1,
            height: 28,
            color: _quranGold,
          ),
          Expanded(
            child: TextButton.icon(
              onPressed: widget.surahNumber < 114
                  ? () => _openAdjacentSurah(1)
                  : null,
              icon: const Icon(Icons.arrow_back),
              label: const Text('السورة التالية'),
              style: TextButton.styleFrom(
                foregroundColor: _quranPurple,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ====================================================
  // شاشة الخطأ
  // ====================================================

  Widget _buildReaderError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.menu_book_outlined,
              color: _quranPurple,
              size: 48,
            ),
            const SizedBox(height: 15),
            Text(
              error ?? 'تعذر تحميل السورة',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _quranText,
              ),
            ),
            const SizedBox(height: 15),
            ElevatedButton.icon(
              onPressed: _loadSurah,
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

  // ====================================================
  // واجهة قارئ القرآن
  // ====================================================

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _quranBackground,
        appBar: AppBar(
          backgroundColor: _quranCard,
          foregroundColor: _quranPurple,
          elevation: 0,
          centerTitle: true,
          title: Text(
            widget.surahName,
            style: const TextStyle(
              color: _quranPurple,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
          leading: IconButton(
            tooltip: 'فهرس السور',
            onPressed: _showSurahIndex,
            icon: const Icon(Icons.arrow_forward),
          ),
          actions: [
            IconButton(
              tooltip: 'إيقاف الصوت',
              onPressed: _stopAudio,
              icon: const Icon(Icons.stop_circle_outlined),
            ),
          ],
        ),
        body: loading
            ? const Center(
                child: CircularProgressIndicator(
                  color: _quranPurple,
                ),
              )
            : error != null
                ? _buildReaderError()
                : Column(
                    children: [
                      _buildToolbar(),
                      Expanded(
                        child: ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.only(
                            bottom: 15,
                          ),
                          itemCount: ayahs.length + 2,
                          itemBuilder: (context, index) {
                            if (index == 0) {
                              return _buildSurahHeader();
                            }

                            if (index == 1) {
                              return _buildBismillah();
                            }

                            return _buildPageAyah(index - 2);
                          },
                        ),
                      ),
                      _buildNavigation(),
                    ],
                  ),
      ),
    );
  }
}
