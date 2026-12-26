
import 'dart:async';
import 'dart:convert';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import '../services/prayer_theme_service.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../services/app_language_service.dart';
import '../services/quran_audio_handler.dart';
import '../services/quran_download_service.dart';
import '../services/quran_reciters.dart';
import '../services/quran_mushaf_page_service.dart';
import 'quran_downloads_screen.dart';

// ============================================================
// القراء
// ============================================================

const Map<String, String> reciters = quranReciters;

// ============================================================
// الألوان
// ============================================================

Color get _quranPurple => PrayerThemeService.instance.primary;
Color get _quranGold => PrayerThemeService.instance.accent;
Color get _quranBackground => PrayerThemeService.instance.background;
Color get _quranCard => PrayerThemeService.instance.cardBackground;
Color get _quranSoftPurple => PrayerThemeService.instance.softPrimary;
Color get _quranSoftGold => PrayerThemeService.instance.softAccent;
Color get _quranText => PrayerThemeService.instance.primaryText;
Color get _quranSecondaryText => PrayerThemeService.instance.secondaryText;


// ============================================================
// Tafsir editions and reader
// ============================================================

class _TafsirEdition {
  final String identifier;
  final String name;

  const _TafsirEdition({
    required this.identifier,
    required this.name,
  });
}

class _QuranTafsir {
  static const String _baseUrl = 'https://api.alquran.cloud/v1';
  static const String _preferenceKey = 'quran_selected_tafsir';
  static List<_TafsirEdition>? _editions;
  static final Map<String, String> _cache = {};

  static Future<List<_TafsirEdition>> loadEditions() async {
    if (_editions != null) return _editions!;

    final uri = Uri.parse(
      '$_baseUrl/edition?format=text&language=ar&type=tafsir',
    );
    final response = await http.get(uri).timeout(
      const Duration(seconds: 20),
    );
    if (response.statusCode != 200) {
      throw Exception('تعذر تحميل قائمة كتب التفسير');
    }

    final decoded = jsonDecode(response.body);
    if (decoded['code'] != 200 || decoded['data'] is! List) {
      throw Exception('استجابة قائمة التفسير غير صالحة');
    }

    final editions = <_TafsirEdition>[];
    for (final item in decoded['data'] as List) {
      if (item is! Map) continue;
      final identifier = item['identifier']?.toString() ?? '';
      final name = item['name']?.toString() ?? '';
      if (identifier.isNotEmpty && name.isNotEmpty) {
        editions.add(_TafsirEdition(
          identifier: identifier,
          name: name,
        ));
      }
    }
    if (editions.isEmpty) {
      throw Exception('لم تتوفر كتب تفسير عربية من المصدر');
    }

    _editions = editions;
    return editions;
  }

  static Future<String> loadAyah({
    required int surah,
    required int ayah,
    required String edition,
  }) async {
    final key = '$edition:$surah:$ayah';
    final cached = _cache[key];
    if (cached != null) return cached;

    final uri = Uri.parse(
      '$_baseUrl/ayah/$surah:$ayah/$edition',
    );
    final response = await http.get(uri).timeout(
      const Duration(seconds: 25),
    );
    if (response.statusCode != 200) {
      throw Exception('تعذر تحميل تفسير الآية');
    }

    final decoded = jsonDecode(response.body);
    if (decoded['code'] != 200) {
      throw Exception('لم يرجع مصدر التفسير نصًا لهذه الآية');
    }
    final text = decoded['data']?['text']?.toString().trim() ?? '';
    if (text.isEmpty) {
      throw Exception('التفسير غير متاح لهذه الآية حاليًا');
    }

    _cache[key] = text;
    return text;
  }

  static Future<void> show({
    required BuildContext context,
    required int surah,
    required int ayah,
    required String surahName,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    var editions = <_TafsirEdition>[];
    var selected = prefs.getString(_preferenceKey);
    String? tafsir;
    String? error;
    var loadingEditions = true;
    var loadingTafsir = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _quranCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          Future<void> loadSelected() async {
            if (selected == null || selected!.isEmpty) return;
            setSheetState(() {
              loadingTafsir = true;
              error = null;
              tafsir = null;
            });
            try {
              final result = await loadAyah(
                surah: surah,
                ayah: ayah,
                edition: selected!,
              );
              if (!sheetContext.mounted) return;
              setSheetState(() {
                tafsir = result;
                loadingTafsir = false;
              });
            } catch (e) {
              if (!sheetContext.mounted) return;
              setSheetState(() {
                error = e.toString().replaceFirst('Exception: ', '');
                loadingTafsir = false;
              });
            }
          }

          Future<void> initialize() async {
            try {
              final result = await loadEditions();
              if (!sheetContext.mounted) return;
              editions = result;
              if (!editions.any((item) => item.identifier == selected)) {
                selected = editions.first.identifier;
              }
              await prefs.setString(_preferenceKey, selected!);
              setSheetState(() {
                loadingEditions = false;
              });
              await loadSelected();
            } catch (e) {
              if (!sheetContext.mounted) return;
              setSheetState(() {
                loadingEditions = false;
                error = e.toString().replaceFirst('Exception: ', '');
              });
            }
          }

          if (loadingEditions && editions.isEmpty) {
            // Start loading once for this sheet; the future is guarded by this flag.
            loadingEditions = false;
            Future.microtask(initialize);
          }

          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                18, 18, 18, 18 + MediaQuery.of(context).viewInsets.bottom,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.78,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'تفسير $surahName • الآية $ayah',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _quranPurple,
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (editions.isNotEmpty)
                      DropdownButtonFormField<String>(
                        value: selected,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'كتاب التفسير',
                          border: OutlineInputBorder(),
                        ),
                        items: editions.map((item) =>
                          DropdownMenuItem<String>(
                            value: item.identifier,
                            child: Text(item.name,
                              textDirection: TextDirection.rtl,
                              overflow: TextOverflow.ellipsis),
                          ),
                        ).toList(),
                        onChanged: (value) async {
                          if (value == null) return;
                          selected = value;
                          await prefs.setString(_preferenceKey, value);
                          await loadSelected();
                        },
                      ),
                    const SizedBox(height: 14),
                    if (loadingEditions || loadingTafsir)
                      Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(
                          child: CircularProgressIndicator(color: _quranPurple),
                        ),
                      )
                    else if (error != null)
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(error!, textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.redAccent)),
                      )
                    else if (tafsir != null)
                      Flexible(
                        child: SingleChildScrollView(
                          child: SelectableText(
                            tafsir!,
                            textDirection: TextDirection.rtl,
                            textAlign: TextAlign.justify,
                            style: TextStyle(
                              color: _quranText,
                              fontSize: 16,
                              height: 1.9,
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                    Text(
                      'المصدر: Al Quran Cloud. يلزم اتصال بالإنترنت لتحميل التفسير لأول مرة.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _quranSecondaryText,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ============================================================
// مفاتيح الحفظ
// ============================================================

const String _bookmarkKey = 'quran_bookmark';
const String _lastReadingKey = 'quran_last_reading_position';
const String _fontSizeKey = 'quran_font_size';
const String _reciterKey = 'quran_selected_reciter';

const int _totalMushafPages = 604;
const int _totalQuranAyahs = 6236;

// ============================================================
// نموذج السورة
// ============================================================

class _SurahInfo {
  final int number;
  final int ayahCount;
  final int start;
  final String arabicName;
  final String transliteration;
  final String englishName;
  final String revelationType;

  const _SurahInfo({
    required this.number,
    required this.ayahCount,
    required this.start,
    required this.arabicName,
    required this.transliteration,
    required this.englishName,
    required this.revelationType,
  });

  Map<String, dynamic> toJson() => {
        'number': number,
        'ayahCount': ayahCount,
        'start': start,
        'arabicName': arabicName,
        'transliteration': transliteration,
        'englishName': englishName,
        'revelationType': revelationType,
      };

  factory _SurahInfo.fromJson(Map<String, dynamic> json) {
    return _SurahInfo(
      number: json['number'] as int,
      ayahCount: json['ayahCount'] as int,
      start: json['start'] as int,
      arabicName: json['arabicName'] as String,
      transliteration: json['transliteration'] as String,
      englishName: json['englishName'] as String,
      revelationType: json['revelationType'] as String,
    );
  }
}

// ============================================================
// نموذج الآية
// ============================================================

class _AyahInfo {
  final int number;
  final int surahNumber;
  final int numberInSurah;
  final String text;
  final int page;

  const _AyahInfo({
    required this.number,
    required this.surahNumber,
    required this.numberInSurah,
    required this.text,
    required this.page,
  });
}

// ============================================================
// بيانات القرآن المحلية
// ============================================================

class _LocalQuranData {
  static Future<List<String>>? _linesFuture;
  static Future<List<_SurahInfo>>? _surahsFuture;
  static Future<List<Map<String, int>>>? _pagesFuture;

  static Future<List<String>> loadLines() {
    return _linesFuture ??= _loadLines();
  }

  static Future<List<_SurahInfo>> loadSurahs() {
    return _surahsFuture ??= _loadSurahs();
  }

  static Future<List<Map<String, int>>> loadPages() {
    return _pagesFuture ??= _loadPages();
  }

  static Future<List<String>> _loadLines() async {
    final data = await DefaultAssetBundle.of(
      _assetContext!,
    ).loadString('assets/data/quran-uthmani.txt');

    final cleaned = data.replaceFirst('\uFEFF', '');

    final lines = cleaned
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .where((line) =>
            line.isNotEmpty &&
            !line.startsWith('#'))
        .toList();

    if (lines.length < _totalQuranAyahs) {
      throw Exception(
        'ملف القرآن المحلي غير مكتمل. عدد الآيات الموجود: ${lines.length}',
      );
    }

    return lines;
  }

  static BuildContext? _assetContext;

  static void setContext(BuildContext context) {
    _assetContext = context;
  }

  static Future<List<_SurahInfo>> _loadSurahs() async {
    final context = _assetContext;

    if (context == null) {
      throw Exception('لم يتم تهيئة بيانات القرآن');
    }

    final xml = await DefaultAssetBundle.of(context)
        .loadString('assets/data/quran-data.xml');

    final result = <_SurahInfo>[];

    final matches = RegExp(
      r'<sura\b([^>]*)/?>',
      caseSensitive: false,
    ).allMatches(xml);

    for (final match in matches) {
      final attributes = match.group(1) ?? '';

      String getAttribute(String name) {
        final found = RegExp(
          '$name\\s*=\\s*"([^"]*)"',
          caseSensitive: false,
        ).firstMatch(attributes);

        return found?.group(1) ?? '';
      }

      final number = int.tryParse(getAttribute('index'));
      final count = int.tryParse(getAttribute('ayas'));
      final start = int.tryParse(getAttribute('start'));

      if (number == null ||
          count == null ||
          start == null) {
        continue;
      }

      result.add(
        _SurahInfo(
          number: number,
          ayahCount: count,
          start: start,
          arabicName: getAttribute('name'),
          transliteration: getAttribute('tname'),
          englishName: getAttribute('ename'),
          revelationType: getAttribute('type'),
        ),
      );
    }

    result.sort((a, b) => a.number.compareTo(b.number));

    if (result.length != 114) {
      throw Exception(
        'تعذر تحميل بيانات السور كاملة. العدد: ${result.length}',
      );
    }

    return result;
  }

  static Future<List<Map<String, int>>> _loadPages() async {
    final context = _assetContext;

    if (context == null) {
      throw Exception('لم يتم تهيئة بيانات الصفحات');
    }

    final xml = await DefaultAssetBundle.of(context)
        .loadString('assets/data/quran-data.xml');

    final result = <Map<String, int>>[];

    final matches = RegExp(
      r'<page\b([^>]*)/?>',
      caseSensitive: false,
    ).allMatches(xml);

    for (final match in matches) {
      final attributes = match.group(1) ?? '';

      int? getNumber(String name) {
        final found = RegExp(
          '$name\\s*=\\s*"([^"]*)"',
          caseSensitive: false,
        ).firstMatch(attributes);

        return int.tryParse(found?.group(1) ?? '');
      }

      final page = getNumber('index');
      final surah = getNumber('sura');
      final ayah = getNumber('aya');

      if (page == null || surah == null || ayah == null) {
        continue;
      }

      result.add({
        'page': page,
        'surah': surah,
        'ayah': ayah,
      });
    }

    result.sort((a, b) {
      return a['page']!.compareTo(b['page']!);
    });

    return result;
  }

  static Future<List<_AyahInfo>> loadSurahAyahs(
    _SurahInfo surah,
  ) async {
    final lines = await loadLines();
    final pages = await loadPages();

    if (surah.start < 0 ||
        surah.start + surah.ayahCount > lines.length) {
      throw Exception(
        'بيانات سورة ${surah.arabicName} غير صحيحة',
      );
    }

    final result = <_AyahInfo>[];

    int currentPage = 1;

    for (final marker in pages) {
      if (marker['surah']! < surah.number ||
          (marker['surah'] == surah.number &&
              marker['ayah']! <= 1)) {
        currentPage = marker['page']!;
      }
    }

    for (int i = 0; i < surah.ayahCount; i++) {
      final globalIndex = surah.start + i;
      final ayahNumber = i + 1;

      for (final marker in pages) {
        final markerSurah = marker['surah']!;
        final markerAyah = marker['ayah']!;

        if (markerSurah == surah.number &&
            markerAyah == ayahNumber) {
          currentPage = marker['page']!;
          break;
        }
      }

      result.add(
        _AyahInfo(
          number: globalIndex + 1,
          surahNumber: surah.number,
          numberInSurah: ayahNumber,
          text: lines[globalIndex],
          page: currentPage,
        ),
      );
    }

    return result;
  }
}

// ============================================================
// شاشة قائمة السور
// ============================================================

class QuranScreen extends StatefulWidget {
  const QuranScreen({super.key});

  @override
  State<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends State<QuranScreen> {
  List<_SurahInfo> _surahs = [];
  bool _loading = true;
  String? _error;

  Map<String, dynamic>? _bookmark;
  Map<String, dynamic>? _lastReading;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      _LocalQuranData.setContext(context);

      final results = await Future.wait([
        _LocalQuranData.loadSurahs(),
        _loadSavedData(),
      ]);

      if (!mounted) return;

      setState(() {
        _surahs = results[0] as List<_SurahInfo>;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _loadSavedData() async {
    final prefs = await SharedPreferences.getInstance();

    final bookmarkString = prefs.getString(_bookmarkKey);
    final lastString = prefs.getString(_lastReadingKey);

    if (bookmarkString != null) {
      try {
        _bookmark = jsonDecode(bookmarkString)
            as Map<String, dynamic>;
      } catch (_) {}
    }

    if (lastString != null) {
      try {
        _lastReading = jsonDecode(lastString)
            as Map<String, dynamic>;
      } catch (_) {}
    }
  }

  Future<void> _openImageMushaf({int initialPage = 1}) async {
    try {
      final markers = await _LocalQuranData.loadPages();
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => QuranImageMushafScreen(
            surahs: _surahs,
            pageMarkers: markers,
            initialPage: initialPage,
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر فتح المصحف المصوّر: $error')),
      );
    }
  }

  void _openSurah(
    _SurahInfo surah, {
    int initialAyah = 1,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => QuranReaderScreen(
          surahNumber: surah.number,
          surahName: surah.arabicName,
          surahs: _surahs,
          initialAyahNumber: initialAyah,
        ),
      ),
    );
  }

  void _openSavedPosition(
    Map<String, dynamic>? data,
  ) {
    if (data == null || _surahs.isEmpty) return;

    final number = int.tryParse(
      '${data['surahNumber'] ?? ''}',
    );

    final ayah = int.tryParse(
      '${data['ayahNumber'] ?? 1}',
    );

    if (number == null ||
        number < 1 ||
        number > _surahs.length) {
      return;
    }

    _openSurah(
      _surahs[number - 1],
      initialAyah: ayah ?? 1,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = PrayerThemeService.instance.palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pageBackground = isDark ? palette.darkBackground : palette.lightBackground;
    return Scaffold(
      backgroundColor: pageBackground,
      appBar: AppBar(
        backgroundColor: palette.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: Text(
          'القرآن الكريم',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: _loading
          ? Center(
              child: CircularProgressIndicator(
                color: palette.primary,
              ),
            )
          : _error != null
              ? _buildError()
              : _buildContent(),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline,
              color: Colors.redAccent,
              size: 42,
            ),
            const SizedBox(height: 12),
            Text(
              'تعذر تحميل بيانات المصحف',
              style: TextStyle(
                color: _quranText,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _error ?? '',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _quranSecondaryText,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  _loading = true;
                  _error = null;
                });
                _loadData();
              },
              child: Text('إعادة المحاولة'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    return Column(
      children: [
        _buildTopBanner(),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              Text(
                'السور',
                style: TextStyle(
                  color: _quranPurple,
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              Text(
                '${_surahs.length} سورة',
                style: TextStyle(
                  color: _quranSecondaryText,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
            itemCount: _surahs.length,
            itemBuilder: (context, index) {
              final surah = _surahs[index];

              return _buildSurahTile(surah);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildTopBanner() {
    return Container(
      margin: const EdgeInsets.all(14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _quranPurple,
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          colors: [
            _quranPurple,
            Color(0xFF60436A),
          ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
      ),
      child: Column(
        children: [
          Text(
            'وَلَقَدْ يَسَّرْنَا الْقُرْآنَ لِلذِّكْرِ فَهَلْ مِن مُّدَّكِرٍ',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _quranGold,
              fontSize: 18,
              height: 1.8,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'المصحف الشريف',
            style: TextStyle(
              color: Colors.white,
              fontSize: 21,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '114 سورة  •  604 صفحة',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _savedButton(
                  title: 'المصحف المصوّر',
                  icon: Icons.auto_stories,
                  onTap: () => _openImageMushaf(),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _savedButton(
                  title: 'متابعة القراءة',
                  icon: Icons.menu_book,
                  onTap: () => _openSavedPosition(
                    _lastReading,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _savedButton(
                  title: 'العلامة المرجعية',
                  icon: Icons.bookmark,
                  onTap: () => _openSavedPosition(
                    _bookmark,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _savedButton({
    required String title,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(
          vertical: 11,
          horizontal: 8,
        ),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          border: Border.all(
            color: _quranGold.withValues(alpha: 0.6),
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon, color: _quranGold),
            const SizedBox(height: 5),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSurahTile(_SurahInfo surah) {
    final isMeccan = surah.revelationType
        .toLowerCase()
        .contains('meccan');

    return Card(
      color: _quranCard,
      elevation: 0,
      margin: const EdgeInsets.symmetric(
        vertical: 4,
        horizontal: 2,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: _quranGold.withValues(alpha: 0.35),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _openSurah(surah),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 11,
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _quranSoftPurple,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${surah.number}',
                  style: TextStyle(
                    color: _quranPurple,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      surah.arabicName,
                      style: TextStyle(
                        color: _quranText,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${surah.ayahCount} آية  •  ${isMeccan ? 'مكية' : 'مدنية'}',
                      style: TextStyle(
                        color: _quranSecondaryText,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios,
                size: 15,
                color: _quranGold,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// شاشة قراءة القرآن
// ============================================================

class QuranReaderScreen extends StatefulWidget {
  final int surahNumber;
  final String surahName;
  final List<_SurahInfo> surahs;
  final int initialAyahNumber;
  final int? initialPage;

  const QuranReaderScreen({
    super.key,
    required this.surahNumber,
    required this.surahName,
    required this.surahs,
    this.initialAyahNumber = 1,
    this.initialPage,
  });

  @override
  State<QuranReaderScreen> createState() =>
      _QuranReaderScreenState();
}

class _QuranReaderScreenState
    extends State<QuranReaderScreen> {
  final ScrollController _scrollController =
      ScrollController();

  List<_AyahInfo> _ayahs = [];
  final Map<int, GlobalKey> _ayahKeys = {};
  int? _currentMushafPage;
  int? _lastAutoScrollPage;

  bool _loading = true;
  bool _showTranslation = false;
  bool _translationLoading = false;
  bool _playing = false;
  bool _loadingAudio = false;
  bool _disposed = false;

  String? _error;
  String? _bookmark;

  String _selectedReciter = 'مشاري العفاسي';

  double _fontSize = 28;

  int _selectedAyah = 1;
  int _playingAyah = 0;

  List<String> _translations = [];

  StreamSubscription<PlaybackState>? _playbackSubscription;
  StreamSubscription<MediaItem?>? _mediaSubscription;

  @override
  void initState() {
    super.initState();

    _selectedAyah = widget.initialAyahNumber;

    _showTranslation = !AppLanguageService.isArabic;

    _loadPreferences();
    _loadAyahs();
    _listenToAudio();
  }

  @override
  void dispose() {
    _disposed = true;

    _playbackSubscription?.cancel();
    _mediaSubscription?.cancel();

    _scrollController.dispose();

    super.dispose();
  }

  // ----------------------------------------------------------
  // إعدادات المستخدم
  // ----------------------------------------------------------

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();

    if (!mounted) return;

    setState(() {
      _fontSize = (prefs.getDouble(_fontSizeKey) ?? 28)
          .clamp(20.0, 42.0)
          .toDouble();

      final savedReciter = prefs.getString(_reciterKey);

      if (savedReciter != null &&
          reciters.containsKey(savedReciter)) {
        _selectedReciter = savedReciter;
      }
    });
  }

  Future<void> _saveFontSize() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setDouble(_fontSizeKey, _fontSize);
  }

  Future<void> _saveReciter() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(
      _reciterKey,
      _selectedReciter,
    );
  }

  // ----------------------------------------------------------
  // تحميل الآيات
  // ----------------------------------------------------------

  Future<void> _loadAyahs() async {
    try {
      _LocalQuranData.setContext(context);

      final surah = await _findSurah();

      if (surah == null) {
        throw Exception('لم يتم العثور على بيانات السورة');
      }

      final loaded = await _LocalQuranData.loadSurahAyahs(
        surah,
      );

      if (!mounted) return;

      setState(() {
        _ayahs = loaded;
        _ayahKeys
          ..clear()
          ..addEntries(
            loaded.map(
              (ayah) => MapEntry(ayah.numberInSurah, GlobalKey()),
            ),
          );
        _loading = false;
      });

      _saveLastReading();

      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToInitialAyah();
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<_SurahInfo?> _findSurah() async {
    final all = await _LocalQuranData.loadSurahs();

    for (final surah in all) {
      if (surah.number == widget.surahNumber) {
        return surah;
      }
    }

    return null;
  }

  void _scrollToInitialAyah() {
    if (!_scrollController.hasClients ||
        _ayahs.isEmpty) {
      return;
    }

    final target = (_selectedAyah - 1)
        .clamp(0, _ayahs.length - 1)
        .toInt();

    final offset = (target * 115.0)
        .clamp(
          0.0,
          _scrollController.position.maxScrollExtent,
        )
        .toDouble();

    _scrollController.jumpTo(offset);
  }

  // ----------------------------------------------------------
  // حفظ موضع القراءة
  // ----------------------------------------------------------

  Future<void> _saveLastReading() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(
      _lastReadingKey,
      jsonEncode({
        'surahNumber': widget.surahNumber,
        'ayahNumber': _selectedAyah,
      }),
    );
  }

  Future<void> _saveBookmark() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(
      _bookmarkKey,
      jsonEncode({
        'surahNumber': widget.surahNumber,
        'ayahNumber': _selectedAyah,
      }),
    );

    if (!mounted) return;

    setState(() {
      _bookmark = '$_selectedAyah';
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تم حفظ العلامة المرجعية'),
      ),
    );
  }

  // ----------------------------------------------------------
  // معالجة البسملة
  // ----------------------------------------------------------

  String _normalizeArabic(String value) {
    return value
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '')
        .replaceAll('ـ', '')
        .replaceAll('ٱ', 'ا')
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  bool _isBismillahWord(String word) {
    final normalized = _normalizeArabic(word);

    return normalized == 'بسم' ||
        normalized == 'الله' ||
        normalized == 'الرحمن' ||
        normalized == 'الرحيم';
  }

  String _removeLeadingBismillah(String text) {
    // سورة الفاتحة لها بسملة ضمن آياتها.
    // سورة التوبة لا تبدأ بالبسملة.
    if (widget.surahNumber == 1 ||
        widget.surahNumber == 9) {
      return text;
    }

    final words = text.trim().split(RegExp(r'\s+'));

    if (words.length < 5) {
      return text;
    }

    final firstFour = words.take(4).toList();

    if (firstFour.every(_isBismillahWord)) {
      return words.skip(4).join(' ').trim();
    }

    return text;
  }

  bool _shouldShowSeparateBismillah() {
    return widget.surahNumber != 1 &&
        widget.surahNumber != 9;
  }

  Widget _buildBismillah() {
    if (!_shouldShowSeparateBismillah()) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      padding: const EdgeInsets.symmetric(
        vertical: 16,
        horizontal: 10,
      ),
      decoration: BoxDecoration(
        color: _quranSoftGold,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: _quranGold.withValues(alpha: 0.7),
        ),
      ),
      child: Text(
        'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
        textAlign: TextAlign.center,
        textDirection: TextDirection.rtl,
        style: TextStyle(
          color: _quranPurple,
          fontSize: 25,
          height: 1.9,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // ----------------------------------------------------------
  // الترجمة الإنجليزية
  // ----------------------------------------------------------

  Future<void> _loadTranslation() async {
    if (_translationLoading || _translations.isNotEmpty) {
      return;
    }

    setState(() {
      _translationLoading = true;
    });

    try {
      final uri = Uri.parse(
        'https://api.alquran.cloud/v1/surah/${widget.surahNumber}/en.sahih',
      );

      final response = await http
          .get(uri)
          .timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        throw Exception('فشل تحميل الترجمة');
      }

      final decoded = jsonDecode(response.body);
      final data = decoded['data'];
      final ayahs = data['ayahs'] as List;

      final translations = ayahs
          .map<String>((item) => '${item['text'] ?? ''}')
          .toList();

      if (!mounted) return;

      setState(() {
        _translations = translations;
        _translationLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _translationLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذر تحميل الترجمة الإنجليزية'),
        ),
      );
    }
  }

  Future<void> _toggleTranslation() async {
    if (!_showTranslation) {
      setState(() {
        _showTranslation = true;
      });

      await _loadTranslation();
    } else {
      setState(() {
        _showTranslation = false;
      });
    }
  }

  // ----------------------------------------------------------
  // ربط المصحف بمشغل الصوت
  // ----------------------------------------------------------

  void _listenToAudio() {
    try {
      final handler = QuranAudioHandler.instance;

      _playbackSubscription =
          handler.playbackState.listen((state) {
        if (!mounted) return;

        setState(() {
          _playing = state.playing;
        });
      });

      _mediaSubscription =
          handler.mediaItem.listen((item) {
        if (!mounted || item == null) return;

        final extras = item.extras;

        if (extras == null ||
            extras['audio_type'] != 'quran') {
          return;
        }

        final surah = extras['surahNumber'];
        final ayah = extras['ayahNumber'];

        if (surah == widget.surahNumber && ayah is int) {
          final matches = _ayahs.where((entry) => entry.numberInSurah == ayah);
          if (matches.isEmpty) return;
          final ayahInfo = matches.first;

          setState(() {
            _playingAyah = ayah;
            _selectedAyah = ayah;
            _currentMushafPage = ayahInfo.page;
          });

          _scrollToPlayingAyah(ayahInfo);
          unawaited(_saveLastReading());
        }
      });
    } catch (e) {
      debugPrint('Quran audio listener error: $e');
    }
  }

  void _scrollToPlayingAyah(_AyahInfo ayah) {
    if (_disposed || !mounted || _ayahs.isEmpty) return;

    final pageChanged = _lastAutoScrollPage != null &&
        _lastAutoScrollPage != ayah.page;
    _lastAutoScrollPage = ayah.page;
    final target = pageChanged
        ? _ayahs.firstWhere(
            (item) => item.page == ayah.page,
            orElse: () => ayah,
          )
        : ayah;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _disposed) return;
      final targetContext = _ayahKeys[target.numberInSurah]?.currentContext;
      if (targetContext == null) return;

      Scrollable.ensureVisible(
        targetContext,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeInOutCubic,
        alignment: pageChanged ? 0.02 : 0.38,
        alignmentPolicy: ScrollPositionAlignmentPolicy.explicit,
      );
    });
  }

  Future<void> _playSurah({
    int startAyah = 1,
  }) async {
    if (_loadingAudio || _ayahs.isEmpty) return;

    setState(() {
      _loadingAudio = true;
    });

    try {
      final edition = reciters[_selectedReciter];

      if (edition == null) {
        throw Exception('القارئ غير متاح');
      }

      final downloadService = QuranDownloadService.instance;
      final localItems = <MediaItem>[];
      var allAyahsAvailableOffline = true;

      for (final ayah in _ayahs) {
        if (ayah.numberInSurah < startAyah) continue;
        final localPath = await downloadService.getDownloadedAyahPath(
          edition: edition,
          surahNumber: widget.surahNumber,
          ayahNumber: ayah.numberInSurah,
        );
        if (localPath == null) {
          allAyahsAvailableOffline = false;
          break;
        }
        localItems.add(
          MediaItem(
            id: Uri.file(localPath).toString(),
            title: '${widget.surahName} - الآية ${ayah.numberInSurah}',
            artist: _selectedReciter,
            album: 'القرآن الكريم',
            extras: {
              'audio_type': 'quran',
              'surahNumber': widget.surahNumber,
              'ayahNumber': ayah.numberInSurah,
              'offline': true,
            },
          ),
        );
      }

      final items = <MediaItem>[];
      if (allAyahsAvailableOffline && localItems.isNotEmpty) {
        items.addAll(localItems);
      } else {
        final uri = Uri.parse(
          'https://api.alquran.cloud/v1/surah/${widget.surahNumber}/$edition',
        );
        final response = await http
            .get(uri)
            .timeout(const Duration(seconds: 25));

        if (response.statusCode != 200) {
          throw Exception(
            'هذه السورة غير مكتملة التنزيل، ويلزم اتصال بالإنترنت لإكمال التشغيل.',
          );
        }

        final decoded = jsonDecode(response.body);
        if (decoded['code'] != 200) {
          throw Exception('خدمة التلاوة لم تستجب');
        }

        final audioAyahs = decoded['data']['ayahs'] as List;
        if (audioAyahs.isEmpty) {
          throw Exception('لا توجد ملفات صوتية لهذه السورة');
        }

        for (final item in audioAyahs) {
          final ayahNumber = item['numberInSurah'];
          if (ayahNumber is! int || ayahNumber < startAyah) continue;

          final audioUrl = item['audio']?.toString();
          if (audioUrl == null || audioUrl.isEmpty) continue;

          final audioUri = Uri.tryParse(audioUrl);
          if (audioUri == null ||
              (audioUri.scheme != 'https' && audioUri.scheme != 'http')) {
            continue;
          }

          final localPath = await downloadService.getDownloadedAyahPath(
            edition: edition,
            surahNumber: widget.surahNumber,
            ayahNumber: ayahNumber,
          );

          items.add(
            MediaItem(
              id: localPath != null
                  ? Uri.file(localPath).toString()
                  : audioUri.toString(),
              title: '${widget.surahName} - الآية $ayahNumber',
              artist: _selectedReciter,
              album: 'القرآن الكريم',
              extras: {
                'audio_type': 'quran',
                'surahNumber': widget.surahNumber,
                'ayahNumber': ayahNumber,
                'offline': localPath != null,
              },
            ),
          );
        }
      }

      if (items.isEmpty) {
        throw Exception('لم يتم العثور على روابط صوتية صالحة');
      }

      final startIndex = 0;

      await QuranAudioHandler.instance.loadPlaylist(
        items: items,
        initialIndex: startIndex,
        autoPlay: true,
      );

      if (!mounted) return;

      setState(() {
        _playing = true;
        _playingAyah = startAyah;
        _selectedAyah = startAyah;
      });

      _saveLastReading();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذر تشغيل التلاوة: $e'),
          duration: const Duration(seconds: 5),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _loadingAudio = false;
        });
      }
    }
  }

  Future<void> _playSelectedAyah() async {
    final edition = reciters[_selectedReciter];
    if (edition != null) {
      final localPath = await QuranDownloadService.instance.getDownloadedAyahPath(
        edition: edition,
        surahNumber: widget.surahNumber,
        ayahNumber: _selectedAyah,
      );
      if (localPath != null) {
        try {
          await QuranAudioHandler.instance.loadPlaylist(
            items: [
              MediaItem(
                id: Uri.file(localPath).toString(),
                title: '${widget.surahName} - الآية $_selectedAyah',
                artist: _selectedReciter,
                album: 'القرآن الكريم',
                extras: {
                  'audio_type': 'quran',
                  'surahNumber': widget.surahNumber,
                  'ayahNumber': _selectedAyah,
                  'offline': true,
                },
              ),
            ],
            initialIndex: 0,
            autoPlay: true,
          );
          if (!mounted) return;
          setState(() {
            _playing = true;
            _playingAyah = _selectedAyah;
          });
          return;
        } catch (error) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('تعذر تشغيل الآية المحمّلة: $error')),
          );
          return;
        }
      }
    }
    await _playSurah(startAyah: _selectedAyah);
  }

  Future<void> _stopAudio() async {
    try {
      await QuranAudioHandler.instance.stopAllAudio();

      if (!mounted) return;

      setState(() {
        _playing = false;
        _playingAyah = 0;
        _currentMushafPage = null;
        _lastAutoScrollPage = null;
      });
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذر إيقاف الصوت: $e'),
        ),
      );
    }
  }

  // ----------------------------------------------------------
  // اختيار الآية
  // ----------------------------------------------------------

  Future<void> _downloadAyahOffline(_AyahInfo ayah) async {
    final edition = reciters[_selectedReciter];
    if (edition == null) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('جارٍ تنزيل الآية ${ayah.numberInSurah}...')),
    );

    try {
      await QuranDownloadService.instance.downloadAyah(
        surahNumber: widget.surahNumber,
        ayahNumber: ayah.numberInSurah,
        edition: edition,
        onProgress: (_) {},
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم حفظ الآية ${ayah.numberInSurah} للاستماع دون إنترنت')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تنزيل الآية: $error')),
      );
    }
  }

  void _selectAyah(int number) {
    if (number < 1 || number > _ayahs.length) return;

    setState(() {
      _selectedAyah = number;
    });

    _saveLastReading();
  }

  // ----------------------------------------------------------
  // تغيير حجم الخط
  // ----------------------------------------------------------

  void _changeFontSize(double amount) {
    setState(() {
      _fontSize = (_fontSize + amount)
          .clamp(20.0, 42.0)
          .toDouble();
    });

    _saveFontSize();
  }

  // ----------------------------------------------------------
  // اختيار القارئ
  // ----------------------------------------------------------

  Future<void> _openImageMushaf() async {
    final markers = await _LocalQuranData.loadPages();
    if (!mounted) return;
    var page = _currentMushafPage ?? _ayahs.first.page;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => QuranImageMushafScreen(
          surahs: widget.surahs,
          pageMarkers: markers,
          initialPage: page,
        ),
      ),
    );
  }

  Future<void> _openDownloads() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => QuranDownloadsScreen(
          surahs: widget.surahs,
          initialReciter: _selectedReciter,
        ),
      ),
    );
  }

  Future<void> _chooseReciter() async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: _quranCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(22),
        ),
      ),
      builder: (context) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: EdgeInsets.all(18),
                child: Text(
                  'اختر القارئ',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _quranPurple,
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              ...reciters.keys.map((name) {
                final selected = name == _selectedReciter;

                return ListTile(
                  title: Text(
                    name,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: selected
                          ? _quranPurple
                          : _quranText,
                      fontWeight: selected
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                  trailing: selected
                      ? Icon(
                          Icons.check_circle,
                          color: _quranGold,
                        )
                      : Icon(
                          Icons.person_outline,
                          color: _quranSecondaryText,
                        ),
                  onTap: () {
                    Navigator.pop(context, name);
                  },
                );
              }),
            ],
          ),
        );
      },
    );

    if (selected == null || !mounted) return;

    if (_playing) {
      await _stopAudio();
    }

    setState(() {
      _selectedReciter = selected;
    });

    await _saveReciter();
  }

  // ----------------------------------------------------------
  // الانتقال بين السور
  // ----------------------------------------------------------

  Future<void> _openAdjacentSurah(int direction) async {
    final targetNumber = widget.surahNumber + direction;

    if (targetNumber < 1 || targetNumber > 114) {
      return;
    }

    final all = await _LocalQuranData.loadSurahs();

    _SurahInfo? target;

    for (final surah in all) {
      if (surah.number == targetNumber) {
        target = surah;
        break;
      }
    }

    if (target == null || !mounted) return;

    if (_playing) {
      await _stopAudio();
    }

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => QuranReaderScreen(
          surahNumber: target!.number,
          surahName: target.arabicName,
          surahs: all,
          initialAyahNumber: 1,
        ),
      ),
    );
  }

  // ----------------------------------------------------------
  // رأس السورة
  // ----------------------------------------------------------

  Widget _buildSurahHeader() {
    final isMeccan = _ayahs.isNotEmpty;

    return Container(
      margin: const EdgeInsets.all(14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _quranPurple,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _quranGold,
          width: 1.2,
        ),
      ),
      child: Column(
        children: [
          Icon(
            Icons.auto_awesome,
            color: _quranGold,
            size: 24,
          ),
          const SizedBox(height: 8),
          Text(
            widget.surahName,
            style: TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            '${_ayahs.length} آية',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 12),
          Divider(color: _quranGold),
          Text(
            'القرآن الكريم',
            style: TextStyle(
              color: _quranGold,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------
  // رقم الآية
  // ----------------------------------------------------------

  Widget _buildAyahNumber(int number) {
    return Container(
      width: 35,
      height: 35,
      alignment: Alignment.center,
      margin: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(
        color: _quranSoftGold,
        shape: BoxShape.circle,
        border: Border.all(
          color: _quranGold,
          width: 1.3,
        ),
      ),
      child: Text(
        '$number',
        style: TextStyle(
          color: _quranPurple,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  // ----------------------------------------------------------
  // الترجمة أسفل الآية
  // ----------------------------------------------------------

  Widget _buildTranslation(int index) {
    if (!_showTranslation) {
      return const SizedBox.shrink();
    }

    if (_translationLoading) {
      return Padding(
        padding: EdgeInsets.all(8),
        child: LinearProgressIndicator(
          color: _quranGold,
        ),
      );
    }

    if (index >= _translations.length) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(
        top: 10,
        left: 8,
        right: 8,
        bottom: 5,
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Text(
          _translations[index],
          textAlign: TextAlign.left,
          style: TextStyle(
            color: _quranSecondaryText,
            fontSize: 14,
            height: 1.7,
          ),
        ),
      ),
    );
  }

  // ----------------------------------------------------------
  // بطاقة الآية
  // ----------------------------------------------------------

  Widget _buildAyahCard(
    _AyahInfo ayah,
    int index,
  ) {
    final selected = _selectedAyah == ayah.numberInSurah;
    final playing = _playingAyah == ayah.numberInSurah;

    final displayedText = _removeLeadingBismillah(
      ayah.text,
    );

    return GestureDetector(
      key: _ayahKeys[ayah.numberInSurah],
      onTap: () {
        _selectAyah(ayah.numberInSurah);
      },
      onLongPress: () {
        _selectAyah(ayah.numberInSurah);
        _saveBookmark();
      },
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 5,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 15,
        ),
        decoration: BoxDecoration(
          color: playing
              ? _quranSoftGold
              : selected
                  ? _quranSoftPurple
                  : _quranCard,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: playing
                ? _quranGold
                : selected
                    ? _quranPurple.withValues(alpha: 0.35)
                    : _quranGold.withValues(alpha: 0.25),
            width: playing ? 1.5 : 0.8,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildAyahNumber(
                  ayah.numberInSurah,
                ),
                Expanded(
                  child: Text(
                    displayedText,
                    textDirection: TextDirection.rtl,
                    textAlign: TextAlign.justify,
                    style: TextStyle(
                      color: _quranText,
                      fontSize: _fontSize,
                      height: 2.05,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            _buildTranslation(index),
            if (selected || playing)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (playing)
                      Icon(
                        Icons.volume_up,
                        color: _quranPurple,
                        size: 18,
                      ),
                    const SizedBox(width: 8),
                    Text(
                      playing ? 'تتم التلاوة الآن' : 'الآية المحددة',
                      style: TextStyle(
                        color: _quranPurple,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'تنزيل الآية للاستماع دون إنترنت',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _downloadAyahOffline(ayah),
                      icon: Icon(
                        Icons.download_for_offline,
                        color: _quranPurple,
                        size: 20,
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

  // ----------------------------------------------------------
  // شريط أدوات المصحف
  // ----------------------------------------------------------

  Widget _buildToolbar() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: _quranCard,
        border: Border(
          bottom: BorderSide(
            color: _quranGold,
            width: 0.6,
          ),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            IconButton(
              tooltip: 'تصغير الخط',
              onPressed: () => _changeFontSize(-2),
              icon: Icon(
                Icons.text_decrease,
                color: _quranPurple,
              ),
            ),
            IconButton(
              tooltip: 'تكبير الخط',
              onPressed: () => _changeFontSize(2),
              icon: Icon(
                Icons.text_increase,
                color: _quranPurple,
              ),
            ),
            IconButton(
              tooltip: 'حفظ العلامة المرجعية',
              onPressed: _saveBookmark,
              icon: Icon(
                Icons.bookmark_add_outlined,
                color: _quranPurple,
              ),
            ),
            IconButton(
              tooltip: 'الترجمة الإنجليزية',
              onPressed: _toggleTranslation,
              icon: Icon(
                Icons.translate,
                color: _showTranslation
                    ? _quranGold
                    : _quranPurple,
              ),
            ),
            IconButton(
              tooltip: 'تفسير الآية المحددة',
              onPressed: () => _QuranTafsir.show(
                context: context,
                surah: widget.surahNumber,
                ayah: _selectedAyah,
                surahName: widget.surahName,
              ),
              icon: Icon(
                Icons.menu_book_rounded,
                color: _quranPurple,
              ),
            ),
            const SizedBox(width: 5),
            OutlinedButton.icon(
              onPressed: _chooseReciter,
              icon: Icon(
                Icons.record_voice_over,
                size: 17,
              ),
              label: Text(
                _selectedReciter,
                style: TextStyle(fontSize: 12),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: _quranPurple,
                side: BorderSide(
                  color: _quranGold,
                ),
              ),
            ),
            const SizedBox(width: 6),
            OutlinedButton.icon(
              onPressed: _openImageMushaf,
              icon: Icon(Icons.auto_stories, size: 17),
              label: Text('مصحف مصوّر'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _quranPurple,
                side: BorderSide(color: _quranGold),
              ),
            ),
            const SizedBox(width: 6),
            OutlinedButton.icon(
              onPressed: _openDownloads,
              icon: Icon(Icons.download_for_offline, size: 17),
              label: Text('التنزيلات'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _quranPurple,
                side: BorderSide(color: _quranGold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ----------------------------------------------------------
  // أزرار تشغيل الصوت
  // ----------------------------------------------------------

  Widget _buildAudioControls() {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: _quranSoftPurple,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: _quranGold.withValues(alpha: 0.6),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _loadingAudio
                  ? 'جارٍ تجهيز التلاوة...'
                  : _playing
                      ? 'التلاوة قيد التشغيل'
                      : 'القارئ: $_selectedReciter',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: _quranPurple,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          IconButton(
            tooltip: 'تشغيل من الآية المحددة',
            onPressed: _loadingAudio
                ? null
                : _playSelectedAyah,
            icon: _loadingAudio
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: _quranPurple,
                    ),
                  )
                : Icon(
                    Icons.play_circle_fill,
                    color: _quranPurple,
                    size: 31,
                  ),
          ),
          IconButton(
            tooltip: 'إيقاف التلاوة',
            onPressed: _stopAudio,
            icon: Icon(
              Icons.stop_circle,
              color: Colors.redAccent,
              size: 30,
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------
  // التنقل بين السور
  // ----------------------------------------------------------

  Widget _buildNavigation() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: widget.surahNumber > 1
                  ? () => _openAdjacentSurah(-1)
                  : null,
              icon: Icon(Icons.arrow_back),
              label: Text('السورة السابقة'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _quranPurple,
                side: BorderSide(
                  color: _quranGold,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: ElevatedButton.icon(
              onPressed: widget.surahNumber < 114
                  ? () => _openAdjacentSurah(1)
                  : null,
              icon: Icon(Icons.arrow_forward),
              label: Text('السورة التالية'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _quranPurple,
                foregroundColor: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------
  // بناء الصفحة
  // ----------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _quranBackground,
      appBar: AppBar(
        backgroundColor: _quranPurple,
        foregroundColor: Colors.white,
        centerTitle: true,
        title: Text(
          widget.surahName,
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'حفظ موضع القراءة',
            onPressed: _saveLastReading,
            icon: Icon(Icons.bookmark_outline),
          ),
        ],
      ),
      body: _loading
          ? Center(
              child: CircularProgressIndicator(
                color: _quranPurple,
              ),
            )
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      'تعذر تحميل السورة:\n$_error',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _quranText,
                      ),
                    ),
                  ),
                )
              : Column(
                  children: [
                    _buildToolbar(),
                    _buildAudioControls(),
                    Expanded(
                      child: ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.only(
                          bottom: 12,
                        ),
                        itemCount: _ayahs.length + 2,
                        itemBuilder: (context, index) {
                          if (index == 0) {
                            return _buildSurahHeader();
                          }

                          if (index == 1) {
                            return _buildBismillah();
                          }

                          final ayahIndex = index - 2;

                          if (ayahIndex >= _ayahs.length) {
                            return const SizedBox.shrink();
                          }

                          return _buildAyahCard(
                            _ayahs[ayahIndex],
                            ayahIndex,
                          );
                        },
                      ),
                    ),
                    _buildNavigation(),
                  ],
                ),
    );
  }
}


/// Reader for the authentic Madani Mushaf page artwork.
/// Pages are cached in app-private storage and rendered as vector SVG.
class QuranImageMushafScreen extends StatefulWidget {
  final List<_SurahInfo> surahs;
  final List<Map<String, int>> pageMarkers;
  final int initialPage;

  const QuranImageMushafScreen({
    super.key,
    required this.surahs,
    required this.pageMarkers,
    this.initialPage = 1,
  });

  @override
  State<QuranImageMushafScreen> createState() => _QuranImageMushafScreenState();
}

class _QuranImageMushafScreenState extends State<QuranImageMushafScreen> {
  static const _bookmarkKey = 'quran_image_bookmark_page';
  static const _lastPageKey = 'quran_image_last_page';
  static const _imageReciterPreferenceKey = 'quran_image_mushaf_reciter';
  static const _purple = Color(0xFF3A2543);
  static const _gold = Color(0xFFE5C891);
  static const _paper = Color(0xFFF8F5EF);

  int _page = 1;
  int _activeSurah = 1;
  int _activeAyah = 1;
  bool _loading = true;
  bool _downloadingAll = false;
  int _downloadedPages = 0;
  String? _error;
  String? _svg;
  String? _baseSvg;
  String _reciter = 'مشاري العفاسي';
  String? _translation;
  List<_AyahInfo> _pageAyahs = [];
  bool _showTranslation = false;
  // SVG Mushaf pages are vector-based, so a modest default zoom enlarges
  // the script without reducing sharpness on high-density screens.
  double _zoom = 1.15;
  StreamSubscription<MediaItem?>? _mediaSubscription;
  StreamSubscription<PlaybackState>? _playbackSubscription;
  bool _playing = false;
  bool _loadingAudio = false;

  Map<String, int>? get _marker {
    for (final item in widget.pageMarkers) {
      if (item['page'] == _page) return item;
    }
    return null;
  }

  Map<String, int>? _markerForAyah(int surah, int ayah) {
    Map<String, int>? result;
    for (final item in widget.pageMarkers) {
      if (item['surah'] == surah && item['ayah']! <= ayah) {
        if (result == null || item['page']! > result['page']!) {
          result = item;
        }
      }
    }
    return result;
  }

  _SurahInfo get _surah => widget.surahs[_activeSurah - 1];

  @override
  void initState() {
    super.initState();
    _page = widget.initialPage.clamp(1, 604).toInt();
    _listenToAudio();
    _initializeReader();
  }

  @override
  void dispose() {
    _mediaSubscription?.cancel();
    _playbackSubscription?.cancel();
    super.dispose();
  }

  Future<void> _initializeReader() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final savedReciter = prefs.getString(_imageReciterPreferenceKey);
    final savedPage = prefs.getInt(_lastPageKey);
    setState(() {
      if (savedReciter != null && reciters.containsKey(savedReciter)) {
        _reciter = savedReciter;
      }
      if (widget.initialPage == 1 && savedPage != null) {
        _page = savedPage.clamp(1, 604).toInt();
        _activeSurah = prefs.getInt('${_lastPageKey}_surah') ?? 1;
        _activeAyah = prefs.getInt('${_lastPageKey}_ayah') ?? 1;
      }
    });
    // Load the final intended page only once. This avoids downloading page 1
    // and then immediately downloading the saved page as a second request.
    await _loadPage();
  }

  void _listenToAudio() {
    final handler = QuranAudioHandler.instance;
    _playbackSubscription = handler.playbackState.listen((state) {
      if (mounted) setState(() => _playing = state.playing);
    });
    _mediaSubscription = handler.mediaItem.listen((item) {
      if (!mounted || item?.extras == null) return;
      final extras = item!.extras!;
      if (extras['audio_type'] != 'quran') return;
      final surah = extras['surahNumber'];
      final ayah = extras['ayahNumber'];
      if (surah is! int || ayah is! int) return;
      final target = widget.pageMarkers.where((m) =>
          m['surah'] == surah && m['ayah']! <= ayah).toList();
      if (target.isEmpty) return;
      target.sort((a, b) => b['page']!.compareTo(a['page']!));
      final page = target.first['page']!;
      final pageChanged = page != _page;
      setState(() {
        _activeSurah = surah;
        _activeAyah = ayah;
        _page = page;
        if (!pageChanged && _baseSvg != null) {
          unawaited(_refreshCurrentAyahHighlight(surah, ayah));
        }
      });
      if (pageChanged) unawaited(_loadPage());
    });
  }

  Future<void> _loadPage() async {
    final requestedPage = _page;
    setState(() {
      _loading = true;
      _error = null;
      _translation = null;
    });

    try {
      final service = QuranMushafPageService.instance;
      final svg = await service.getPageSvg(requestedPage);
      if (!mounted || requestedPage != _page) return;

      final marker = _marker;
      final activeMarker = _markerForAyah(_activeSurah, _activeAyah);
      final activeBelongsToPage = activeMarker?['page'] == requestedPage;
      final targetSurah = activeBelongsToPage
          ? _activeSurah
          : (marker?['surah'] ?? _activeSurah);
      final targetAyah = activeBelongsToPage
          ? _activeAyah
          : (marker?['ayah'] ?? _activeAyah);

      final highlightedSvg = await service.getHighlightedPageSvg(
        requestedPage, targetSurah, targetAyah,
      );
      if (!mounted || requestedPage != _page) return;

      setState(() {
        _activeSurah = targetSurah;
        _activeAyah = targetAyah;
        _baseSvg = svg;
        _svg = highlightedSvg;
        _loading = false;
        _error = null;
      });

      unawaited(_saveImageReadingPosition(requestedPage, targetSurah, targetAyah));
      unawaited(_loadPageAyahMetadata(requestedPage));
      unawaited(service.prefetchPage(requestedPage - 1));
      unawaited(service.prefetchPage(requestedPage + 1));
    } catch (error) {
      if (!mounted || requestedPage != _page) return;
      List<_AyahInfo> fallbackAyahs = const <_AyahInfo>[];
      try {
        fallbackAyahs = await _loadAyahsForPage(requestedPage);
      } catch (_) {}
      if (!mounted || requestedPage != _page) return;
      setState(() {
        _pageAyahs = fallbackAyahs;
        _error = error.toString();
        _loading = false;
      });
    }
  }

  Future<void> _saveImageReadingPosition(int page, int surah, int ayah) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_lastPageKey, page);
    await prefs.setInt('${_lastPageKey}_surah', surah);
    await prefs.setInt('${_lastPageKey}_ayah', ayah);
  }

  Future<void> _loadPageAyahMetadata(int page) async {
    try {
      final ayahs = await _loadAyahsForPage(page);
      if (!mounted || page != _page) return;
      setState(() => _pageAyahs = ayahs);
    } catch (_) {
      // Keep the Mushaf artwork readable if ayah metadata is unavailable.
    }
  }

  Future<List<_AyahInfo>> _loadAyahsForPage(int page) async {
    final markerIndex = widget.pageMarkers.indexWhere((item) => item['page'] == page);
    if (markerIndex < 0) return [];
    final first = widget.pageMarkers[markerIndex];
    final startSurah = widget.surahs.firstWhere((s) => s.number == first['surah']);
    final startGlobal = startSurah.start + first['ayah']! - 1;
    var endGlobal = 6236;
    if (markerIndex + 1 < widget.pageMarkers.length) {
      final next = widget.pageMarkers[markerIndex + 1];
      final nextSurah = widget.surahs.firstWhere((s) => s.number == next['surah']);
      endGlobal = nextSurah.start + next['ayah']! - 1;
    }
    final lines = await _LocalQuranData.loadLines();
    final result = <_AyahInfo>[];
    for (var global = startGlobal; global < endGlobal && global < lines.length; global++) {
      _SurahInfo? surah;
      for (final candidate in widget.surahs) {
        if (global >= candidate.start && global < candidate.start + candidate.ayahCount) {
          surah = candidate;
          break;
        }
      }
      if (surah == null) continue;
      final numberInSurah = global - surah.start + 1;
      result.add(_AyahInfo(
        number: global + 1,
        surahNumber: surah.number,
        numberInSurah: numberInSurah,
        text: lines[global],
        page: page,
      ));
    }
    return result;
  }

  Future<void> _selectPageAyah(_AyahInfo ayah) async {
    setState(() {
      _activeSurah = ayah.surahNumber;
      _activeAyah = ayah.numberInSurah;
      _showTranslation = false;
    });
    await _loadPage();
  }

  Future<String> _highlightAyah(String svg, int surah, int ayah) async {
    try {
      return await QuranMushafPageService.instance.getHighlightedPageSvg(
        _page, surah, ayah,
      );
    } catch (_) {
      return svg;
    }
  }

  /* Legacy marker-highlighting implementation retained for reference.
  String _legacyHighlightAyah(String svg, int surah, int ayah) {
    // Match the transparent ayah overlay regardless of SVG attribute order.
    final pathPattern = RegExp(r'<path\b[^>]*>', caseSensitive: false);

    String? readAttribute(String tag, String name) {
      final pattern = RegExp(
        r'\b' + RegExp.escape(name) + r'\s*=\s*"([^"]*)"',
        caseSensitive: false,
      );
      final match = pattern.firstMatch(tag);
      return match?.group(1);
    }

    return svg.replaceAllMapped(pathPattern, (match) {
      final tag = match.group(0)!;
      final classes = readAttribute(tag, 'class') ?? '';
      final pathSurah = readAttribute(tag, 'surah') ??
          readAttribute(tag, 'data-surah') ??
          readAttribute(tag, 'sura');
      final pathAyah = readAttribute(tag, 'ayah') ??
          readAttribute(tag, 'data-ayah') ??
          readAttribute(tag, 'aya');

      if (!classes.toLowerCase().contains('ayahpolygon') ||
          int.tryParse(pathSurah ?? '') != surah ||
          int.tryParse(pathAyah ?? '') != ayah) {
        return tag;
      }

      var highlighted = tag;
      final fillPattern = RegExp(r'\bfill\s*=\s*"[^"]*"', caseSensitive: false);
      if (fillPattern.hasMatch(highlighted)) {
        highlighted = highlighted.replaceFirst(fillPattern, 'fill="#E5C891"');
      } else {
        highlighted = highlighted.replaceFirst('>', ' fill="#E5C891">');
      }

      final opacityPattern = RegExp(
        r'\bfill-opacity\s*=\s*"[^"]*"',
        caseSensitive: false,
      );
      if (opacityPattern.hasMatch(highlighted)) {
        highlighted = highlighted.replaceFirst(
          opacityPattern,
          'fill-opacity="0.48"',
        );
      } else {
        highlighted = highlighted.replaceFirst('>', ' fill-opacity="0.48">');
      }
      return highlighted;
    });
  }
  */

  Future<void> _refreshCurrentAyahHighlight(int surah, int ayah) async {
    final base = _baseSvg;
    final page = _page;
    if (base == null) return;
    try {
      final highlighted = await QuranMushafPageService.instance
          .getHighlightedPageSvg(page, surah, ayah);
      if (!mounted || page != _page) return;
      setState(() => _svg = highlighted);
    } catch (_) {}
  }

  void _handlePageSwipe(DragEndDetails details) {
    if (_zoom > 1.2 || _loading) return;
    final velocity = details.primaryVelocity ?? 0;
    if (velocity.abs() < 260) return;
    // RTL reading: swipe left to advance, right to go back.
    unawaited(_changePage(velocity < 0 ? 1 : -1));
  }

  Future<void> _changePage(int delta) async {
    final next = (_page + delta).clamp(1, 604).toInt();
    if (next == _page) return;
    final marker = widget.pageMarkers.firstWhere(
      (item) => item['page'] == next,
      orElse: () => widget.pageMarkers.first,
    );
    setState(() {
      _page = next;
      _activeSurah = marker['surah']!;
      _activeAyah = marker['ayah']!;
      _showTranslation = false;
    });
    await _loadPage();
  }

  Future<void> _goToPage() async {
    final controller = TextEditingController(text: '$_page');
    final value = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('الانتقال إلى صفحة'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(hintText: 'من 1 إلى 604'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text('إلغاء')),
          FilledButton(
            onPressed: () {
              final page = int.tryParse(controller.text);
              if (page != null && page >= 1 && page <= 604) {
                Navigator.pop(context, page);
              }
            },
            child: Text('انتقال'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null || !mounted) return;
    final marker = widget.pageMarkers.firstWhere(
      (item) => item['page'] == value,
      orElse: () => widget.pageMarkers.first,
    );
    setState(() {
      _page = value;
      _activeSurah = marker['surah']!;
      _activeAyah = marker['ayah']!;
    });
    await _loadPage();
  }

  Future<void> _chooseSurah() async {
    final number = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(title: Text('اختر السورة', textAlign: TextAlign.center)),
            ...widget.surahs.map((surah) => ListTile(
              title: Text(surah.arabicName, textAlign: TextAlign.right),
              subtitle: Text('${surah.ayahCount} آية'),
              onTap: () => Navigator.pop(context, surah.number),
            )),
          ],
        ),
      ),
    );
    if (number == null || !mounted) return;
    final marker = widget.pageMarkers.firstWhere(
      (m) => m['surah'] == number && m['ayah'] == 1,
      orElse: () => widget.pageMarkers.firstWhere((m) => m['surah'] == number),
    );
    setState(() {
      _page = marker['page']!;
      _activeSurah = number;
      _activeAyah = 1;
    });
    await _loadPage();
  }

  Future<void> _saveBookmark() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_bookmarkKey, _page);
    await prefs.setInt('${_bookmarkKey}_surah', _activeSurah);
    await prefs.setInt('${_bookmarkKey}_ayah', _activeAyah);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم حفظ علامة المصحف المصوّر')),
    );
  }

  Future<void> _openBookmark() async {
    final prefs = await SharedPreferences.getInstance();
    final page = prefs.getInt(_bookmarkKey);
    if (page == null || !mounted) return;
    setState(() {
      _page = page.clamp(1, 604).toInt();
      _activeSurah = prefs.getInt('${_bookmarkKey}_surah') ?? 1;
      _activeAyah = prefs.getInt('${_bookmarkKey}_ayah') ?? 1;
    });
    await _loadPage();
  }

  Future<void> _chooseReciter() async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(title: Text('اختر القارئ', textAlign: TextAlign.center)),
            ...reciters.keys.map((name) => ListTile(
              title: Text(name, textAlign: TextAlign.right),
              trailing: name == _reciter ? Icon(Icons.check, color: _gold) : null,
              onTap: () => Navigator.pop(context, name),
            )),
          ],
        ),
      ),
    );
    if (chosen == null || !mounted) return;
    await _stopAudio();
    setState(() => _reciter = chosen);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_imageReciterPreferenceKey, chosen);
  }

  Future<void> _playAyah() async {
    if (_loadingAudio) return;
    setState(() => _loadingAudio = true);
    try {
      final edition = reciters[_reciter]!;
      final surah = _surah;
      final items = <MediaItem>[];
      final local = QuranDownloadService.instance;
      final allLocal = <String>[];
      for (var ayah = _activeAyah; ayah <= surah.ayahCount; ayah++) {
        final path = await local.getDownloadedAyahPath(
          edition: edition,
          surahNumber: _activeSurah,
          ayahNumber: ayah,
        );
        if (path == null) {
          allLocal.clear();
          break;
        }
        allLocal.add(path);
      }
      if (allLocal.isNotEmpty) {
        for (var i = 0; i < allLocal.length; i++) {
          final ayah = _activeAyah + i;
          items.add(MediaItem(
            id: Uri.file(allLocal[i]).toString(),
            title: '${surah.arabicName} - الآية $ayah',
            artist: _reciter,
            album: 'القرآن الكريم',
            extras: {'audio_type': 'quran', 'surahNumber': _activeSurah, 'ayahNumber': ayah, 'offline': true},
          ));
        }
      } else {
        final uri = Uri.parse('https://api.alquran.cloud/v1/surah/$_activeSurah/$edition');
        final response = await http.get(uri).timeout(const Duration(seconds: 25));
        if (response.statusCode != 200) throw Exception('تعذر جلب التلاوة');
        final decoded = jsonDecode(response.body);
        if (decoded['code'] != 200) throw Exception('استجابة صوت غير صالحة');
        for (final raw in decoded['data']['ayahs'] as List) {
          final ayah = raw['numberInSurah'];
          if (ayah is! int || ayah < _activeAyah) continue;
          final url = raw['audio']?.toString();
          if (url == null || url.isEmpty) continue;
          final localPath = await local.getDownloadedAyahPath(
            edition: edition, surahNumber: _activeSurah, ayahNumber: ayah);
          items.add(MediaItem(
            id: localPath == null ? url : Uri.file(localPath).toString(),
            title: '${surah.arabicName} - الآية $ayah',
            artist: _reciter,
            album: 'القرآن الكريم',
            extras: {'audio_type': 'quran', 'surahNumber': _activeSurah, 'ayahNumber': ayah, 'offline': localPath != null},
          ));
        }
      }
      if (items.isEmpty) throw Exception('لا توجد آيات للتشغيل');
      await QuranAudioHandler.instance.loadPlaylist(
        items: items, initialIndex: 0, autoPlay: true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر تشغيل القارئ: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingAudio = false);
    }
  }

  Future<void> _stopAudio() async {
    await QuranAudioHandler.instance.stopAllAudio();
  }

  Future<void> _toggleTranslation() async {
    if (_showTranslation) {
      setState(() => _showTranslation = false);
      return;
    }
    setState(() => _showTranslation = true);
    try {
      final uri = Uri.parse(
        'https://api.alquran.cloud/v1/ayah/$_activeSurah:$_activeAyah/en.sahih',
      );
      final response = await http.get(uri).timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) throw Exception();
      final data = jsonDecode(response.body)['data'];
      if (!mounted) return;
      setState(() => _translation = data['text']?.toString());
    } catch (_) {
      if (!mounted) return;
      setState(() => _translation = 'تعذر تحميل الترجمة. تحقق من اتصال الإنترنت.');
    }
  }

  Future<void> _downloadAllPages() async {
    setState(() {
      _downloadingAll = true;
      _downloadedPages = 0;
    });
    try {
      await QuranMushafPageService.instance.downloadAllPages(
        onProgress: (completed, total) {
          if (mounted) setState(() => _downloadedPages = completed);
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('اكتمل تنزيل صفحات المصحف المصوّر')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر تنزيل الصفحات: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _downloadingAll = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final marker = _marker;
    final pageAyah = marker?['ayah'] ?? _activeAyah;
    return Scaffold(
      backgroundColor: const Color(0xFFF1EEE7),
      body: SafeArea(child: Column(children: [
        Container(
          padding: const EdgeInsets.fromLTRB(13, 7, 13, 13),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight, end: Alignment.bottomLeft,
              colors: [Color(0xFF21172A), Color(0xFF49334F)]),
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(25))),
          child: Column(children: [
            Row(children: [
              _headerIconButton(icon: Icons.arrow_back_rounded,
                tooltip: 'رجوع', onTap: () => Navigator.maybePop(context)),
              const Spacer(),
              const Column(children: [
                Text('المصحف الشريف', style: TextStyle(color: Colors.white,
                  fontSize: 18, fontWeight: FontWeight.w800)),
                SizedBox(height: 2),
                Text('رواية حفص عن عاصم', style: TextStyle(
                  color: Color(0xFFD8CBDC), fontSize: 10)),
              ]),
              const Spacer(),
              PopupMenuButton<String>(
                tooltip: 'المزيد',
                icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
                onSelected: (v) {
                  if (v == 'page') _goToPage();
                  if (v == 'surah') _chooseSurah();
                  if (v == 'verify') _downloadAllPages();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'page', child: Text('الانتقال إلى صفحة')),
                  PopupMenuItem(value: 'surah', child: Text('اختيار السورة')),
                  PopupMenuItem(value: 'verify', child: Text('التحقق من الصفحات')),
                ]),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _headerStat(label: 'السورة الحالية',
                value: _surah.arabicName, icon: Icons.auto_stories_rounded)),
              const SizedBox(width: 7),
              Expanded(child: _headerStat(label: 'رقم الصفحة',
                value: '$_page من 604', icon: Icons.menu_book_rounded)),
              const SizedBox(width: 7),
              Expanded(child: _headerStat(label: 'الآية',
                value: '$_activeAyah',
                icon: Icons.format_list_numbered_rounded)),
            ]),
            const SizedBox(height: 11),
            ClipRRect(borderRadius: BorderRadius.circular(20),
              child: LinearProgressIndicator(value: _page / 604,
                minHeight: 3,
                backgroundColor: Colors.white.withValues(alpha: .16),
                valueColor: const AlwaysStoppedAnimation<Color>(
                  Color(0xFFE8C987)))),
          ]),
        ),

        Padding(
          padding: const EdgeInsets.fromLTRB(13, 10, 13, 4),
          child: InkWell(
            onTap: _loadingAudio ? null : _chooseReciter,
            borderRadius: BorderRadius.circular(15),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
              decoration: BoxDecoration(color: const Color(0xFFFFFEFB),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: const Color(0xFFE5DCCB))),
              child: Row(children: [
                const Icon(Icons.graphic_eq_rounded,
                  color: Color(0xFF80633F), size: 19),
                const SizedBox(width: 9),
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('القارئ المختار', style: TextStyle(
                      color: Color(0xFF8A8178), fontSize: 9)),
                    Text(_reciter, maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Color(0xFF33253A),
                        fontSize: 12, fontWeight: FontWeight.w700)),
                  ])),
                const Text('تغيير القارئ', style: TextStyle(
                  color: Color(0xFF80633F), fontSize: 10,
                  fontWeight: FontWeight.w700)),
                const Icon(Icons.chevron_left_rounded,
                  color: Color(0xFF80633F), size: 18),
              ]),
            ),
          ),
        ),

        if (_downloadingAll)
          Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(children: [
              LinearProgressIndicator(value: _downloadedPages / 604,
                color: _gold),
              Text('فحص الصفحات $_downloadedPages / 604',
                style: const TextStyle(fontSize: 10)),
            ])),

        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 7, 12, 7),
            child: _loading && _svg == null
                ? const Center(
                    child: CircularProgressIndicator(
                      color: Color(0xFF49334F),
                    ),
                  )
                : _error != null && _svg == null
                    ? _buildMushafFallback()
                    : _buildMushafPageView(),
          ),
        ),

        if (_showTranslation)
          Container(width: double.infinity,
            margin: const EdgeInsets.fromLTRB(13, 0, 13, 7),
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(color: const Color(0xFFFFFEFB),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE4D8C4))),
            child: Text(_translation ??
              'ترجمة الآية $_activeAyah من سورة ${_surah.arabicName}',
              textAlign: TextAlign.center, textDirection: TextDirection.rtl,
              style: const TextStyle(color: Color(0xFF392A40),
                height: 1.6, fontSize: 12))),

        if (_pageAyahs.isNotEmpty)
          SizedBox(height: 38, child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 13),
            scrollDirection: Axis.horizontal, itemCount: _pageAyahs.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (context, i) {
              final ayah = _pageAyahs[i];
              final selected = ayah.surahNumber == _activeSurah &&
                  ayah.numberInSurah == _activeAyah;
              return ChoiceChip(
                selected: selected,
                label: Text('${widget.surahs[ayah.surahNumber - 1].arabicName} • ${ayah.numberInSurah}'),
                selectedColor: const Color(0xFFE9D9B4),
                backgroundColor: const Color(0xFFFFFEFB),
                side: BorderSide(color: selected
                  ? const Color(0xFFB58D55) : const Color(0xFFE3DACA)),
                labelStyle: const TextStyle(
                  color: Color(0xFF392A40), fontSize: 10),
                onSelected: (_) => _selectPageAyah(ayah));
            })),

        Container(
          margin: const EdgeInsets.fromLTRB(12, 7, 12, 9),
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 7),
          decoration: BoxDecoration(color: const Color(0xFF2B2032),
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [BoxShadow(color: Color(0x1F21172A),
              blurRadius: 14, offset: Offset(0, 5))]),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              _consoleIcon(icon: Icons.bookmark_add_outlined,
                tooltip: 'حفظ العلامة', onTap: _saveBookmark),
              _consoleIcon(icon: Icons.bookmark_rounded,
                tooltip: 'فتح العلامة', onTap: _openBookmark),
              _consoleIcon(icon: Icons.remove_rounded,
                tooltip: 'تصغير الصفحة', onTap: () => setState(() =>
                  _zoom = (_zoom - .15).clamp(.9, 3.0).toDouble())),
              _consoleIcon(icon: Icons.add_rounded,
                tooltip: 'تكبير الصفحة', onTap: () => setState(() =>
                  _zoom = (_zoom + .15).clamp(.9, 3.0).toDouble())),
              _consoleIcon(icon: Icons.translate_rounded,
                tooltip: 'الترجمة', active: _showTranslation,
                onTap: _toggleTranslation),
              _consoleIcon(icon: Icons.menu_book_rounded,
                tooltip: 'التفسير', onTap: () => _QuranTafsir.show(
                  context: context, surah: _activeSurah, ayah: _activeAyah,
                  surahName: _surah.arabicName)),
            ]),
            const Divider(height: 1, color: Color(0x35FFFFFF)),
            Row(children: [
              IconButton(tooltip: 'الصفحة السابقة',
                onPressed: _page > 1 ? () => _changePage(-1) : null,
                icon: const Icon(Icons.chevron_right_rounded,
                  color: Color(0xFFE8C987), size: 27)),
              Expanded(child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('${_surah.arabicName} • الآية $pageAyah',
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white,
                    fontSize: 11, fontWeight: FontWeight.w700)),
                Text('صفحة $_page من 604',
                  style: const TextStyle(color: Color(0xFFCFC2D2),
                    fontSize: 9)),
              ])),
              IconButton(tooltip: 'تشغيل التلاوة',
                onPressed: _loadingAudio ? null : _playAyah,
                icon: Icon(_loadingAudio ? Icons.hourglass_top_rounded
                  : (_playing ? Icons.equalizer_rounded
                    : Icons.play_circle_fill_rounded),
                  color: const Color(0xFFE8C987), size: 31)),
              IconButton(tooltip: 'إيقاف التلاوة', onPressed: _stopAudio,
                icon: const Icon(Icons.stop_circle_outlined,
                  color: Color(0xFFD8CBDC), size: 25)),
              IconButton(tooltip: 'الصفحة التالية',
                onPressed: _page < 604 ? () => _changePage(1) : null,
                icon: const Icon(Icons.chevron_left_rounded,
                  color: Color(0xFFE8C987), size: 27)),
            ]),
          ]),
        ),
      ])),
    );
  }

  Widget _buildMushafPageView() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragEnd: _handlePageSwipe,
      child: Stack(
        children: [
          Positioned.fill(
            child: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFEFC),
                borderRadius: BorderRadius.circular(19),
                border: Border.all(color: const Color(0xFFD8C9A9)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x180F0A12),
                    blurRadius: 17,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: Container(
                  color: const Color(0xFFFFFEFA),
                  alignment: Alignment.center,
                  child: InteractiveViewer(
                    minScale: .9,
                    maxScale: 4,
                    boundaryMargin: const EdgeInsets.all(24),
                    child: Transform.scale(
                      scale: _zoom,
                      child: SvgPicture.string(
                        _svg!,
                        key: ValueKey('mushaf-page-$_page'),
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 12,
            right: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                color: const Color(0xE82B2030),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '$_page / 604',
                style: const TextStyle(
                  color: Color(0xFFF0D9A7),
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          if (_loading)
            const Positioned(
              top: 12,
              left: 12,
              child: SizedBox(
                width: 17,
                height: 17,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Color(0xFFB18A52),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _headerIconButton({
    required IconData icon, required String tooltip,
    required VoidCallback onTap,
  }) => IconButton(
    tooltip: tooltip, onPressed: onTap,
    style: IconButton.styleFrom(
      backgroundColor: Colors.white.withValues(alpha: .10),
      foregroundColor: Colors.white),
    icon: Icon(icon, size: 19));

  Widget _headerStat({
    required String label, required String value, required IconData icon,
  }) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 8),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .09),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Colors.white.withValues(alpha: .08))),
    child: Row(children: [
      Icon(icon, color: const Color(0xFFE8C987), size: 14),
      const SizedBox(width: 5),
      Expanded(child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Color(0xFFCCBFCE), fontSize: 8)),
          const SizedBox(height: 2),
          Text(value, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white,
              fontSize: 10, fontWeight: FontWeight.w800)),
        ])),
    ]));

  Widget _consoleIcon({
    required IconData icon, required String tooltip,
    required VoidCallback onTap, bool active = false,
  }) => Expanded(child: IconButton(
    tooltip: tooltip, onPressed: onTap,
    style: IconButton.styleFrom(
      backgroundColor: active
        ? const Color(0xFFE8C987).withValues(alpha: .17)
        : Colors.transparent,
      foregroundColor: active
        ? const Color(0xFFE8C987) : const Color(0xFFE6DFE9),
      padding: const EdgeInsets.all(7)),
    icon: Icon(icon, size: 19)));

  Widget _buildMushafFallback() {
    if (_pageAyahs.isEmpty) {
      return Center(child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text('تعذر فتح صفحة المصحف أو بيانات آياتها.\n${_error ?? ''}',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Color(0xFF49334F), height: 1.6))));
    }
    return Container(
      decoration: BoxDecoration(color: const Color(0xFFFFFEFC),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: const Color(0xFFD8C9A9))),
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
        children: [
          const Text('عرض نصّي للصفحة', textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF49334F),
              fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 14),
          Text(_pageAyahs.map((ayah) {
            final selected = ayah.surahNumber == _activeSurah &&
                ayah.numberInSurah == _activeAyah;
            return selected ? '【${ayah.text} ۞】' : '${ayah.text} ۞';
          }).join('  '),
            textAlign: TextAlign.justify, textDirection: TextDirection.rtl,
            style: const TextStyle(color: Color(0xFF34233B),
              fontSize: 23, height: 2)),
          const SizedBox(height: 12),
          const Text('تعذر تحميل صورة الصفحة؛ يمكنك متابعة القراءة بالنص.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF887D89), fontSize: 10)),
        ]));
  }

  Widget _readerInfoTile({required IconData icon,
    required String label, required String value}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(11)),
      child: Row(children: [
        Icon(icon, color: _gold, size: 16),
        const SizedBox(width: 4),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(
              color: Colors.white60, fontSize: 9)),
            Text(value, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(color: Colors.white,
                fontSize: 11, fontWeight: FontWeight.bold)),
          ])),
      ]),
    );
  }

  Widget _readerTool({required IconData icon, required String label,
    required VoidCallback onTap, bool active = false}) {
    return InkWell(onTap: onTap, borderRadius: BorderRadius.circular(11),
      child: Padding(padding: const EdgeInsets.symmetric(
        horizontal: 6, vertical: 4),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 20,
            color: active ? const Color(0xFFB28A45) : _purple),
          const SizedBox(height: 3),
          Text(label, style: TextStyle(fontSize: 9, color: _purple,
            fontWeight: active ? FontWeight.bold : FontWeight.normal)),
        ])));
  }

}
