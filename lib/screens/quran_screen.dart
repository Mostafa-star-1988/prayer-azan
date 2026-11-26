
import 'dart:async';
import 'dart:convert';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../services/app_language_service.dart';
import '../services/quran_audio_handler.dart';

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
    loadSurahs();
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
      _loadSavedData();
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
      child: Stack(
        children: [
          Positioned(
            left: -8,
            top: -13,
            child: Icon(
              Icons.auto_stories_rounded,
              size: 100,
              color: Colors.white.withOpacity(0.055),
            ),
          ),
          Column(
            children: [
              Container(
                width: 61,
                height: 61,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _quranGold.withOpacity(0.13),
                  border: Border.all(
                    color: _quranGold.withOpacity(0.8),
                    width: 1.3,
                  ),
                ),
                child: const Icon(
                  Icons.menu_book_rounded,
                  color: _quranGold,
                  size: 34,
                ),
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
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 15),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 17,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.09),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(
                    color: _quranGold.withOpacity(0.45),
                  ),
                ),
                child: Text(
                  '${surahs.length} سورة • 604 صفحة',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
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
        boxShadow: [
          BoxShadow(
            color: _quranPurple.withOpacity(0.045),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(17),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 49,
                  height: 49,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [_quranPurple, Color(0xFF654D6C)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: _quranGold, size: 26),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: _quranPurple,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: Colors.black54,
                          fontSize: 11,
                        ),
                      ),
                      if (actionText != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          actionText,
                          style: const TextStyle(
                            color: _quranPurple,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: _quranGold,
                  size: 17,
                ),
              ],
            ),
          ),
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
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: () {
            if (number is int && name.isNotEmpty) {
              openSurah(number, name);
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 43,
                  height: 43,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Transform.rotate(
                        angle: 0.785398,
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: _quranSoftPurple,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: _quranGold.withOpacity(0.8),
                            ),
                          ),
                        ),
                      ),
                      Text(
                        '$number',
                        style: const TextStyle(
                          color: _quranPurple,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          color: _quranPurple,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$englishName • $ayahCount آية',
                        style: const TextStyle(
                          color: Colors.black54,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  children: [
                    Icon(
                      isMeccan
                          ? Icons.location_on_outlined
                          : Icons.location_city_outlined,
                      color: _quranGold,
                      size: 19,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isMeccan ? 'مكية' : 'مدنية',
                      style: const TextStyle(
                        color: _quranPurple,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 7),
                const Icon(
                  Icons.chevron_left_rounded,
                  color: _quranGold,
                  size: 26,
                ),
              ],
            ),
          ),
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
              style: const TextStyle(
                color: _quranPurple,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 17),
            ElevatedButton.icon(
              onPressed: loadSurahs,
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
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Container(
              height: 1,
              color: _quranGold.withOpacity(0.7),
            ),
          ),
        ),
        body: loading
            ? _buildLoading()
            : error != null
                ? _buildError()
                : RefreshIndicator(
                    color: _quranPurple,
                    onRefresh: loadSurahs,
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
                            padding: const EdgeInsets.symmetric(
                              horizontal: 13,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              color: _quranSoftPurple,
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: const Row(
                              children: [
                                Icon(
                                  Icons.touch_app_outlined,
                                  color: _quranPurple,
                                  size: 19,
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
  State<QuranReaderScreen> createState() => _QuranReaderScreenState();
}

class _QuranReaderScreenState extends State<QuranReaderScreen> {
  late final QuranAudioHandler handler;
  late final ScrollController _scrollController;

  final List<GlobalKey> _ayahKeys = [];

  Timer? _readingSaveTimer;

  StreamSubscription<MediaItem?>? mediaItemSubscription;
  StreamSubscription<PlaybackState>? playbackSubscription;

  List<dynamic> surahAyahs = [];

  bool loading = true;
  bool isLoadingAudio = false;
  bool isPlaying = false;
  bool isPaused = false;
  bool isCompleted = false;
  bool _ownsCurrentAudio = false;
  bool _isProgrammaticScroll = false;

  String? error;

  int currentPage = 1;
  int currentAyahIndex = -1;

  dynamic _currentVisibleAyah;

  int? bookmarkedSurahNumber;
  int? bookmarkedAyahNumber;
  int? bookmarkedPage;

  double fontSize = 25;

  String edition = 'ar.alafasy';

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

  bool get _isArabic => AppLanguageService.isArabic;

  @override
  void initState() {
    super.initState();

    handler = QuranAudioHandler.instance;

    _scrollController = ScrollController();
    _scrollController.addListener(_onReaderScroll);

    mediaItemSubscription =
        handler.mediaItem.listen(_onMediaItemChanged);

    playbackSubscription =
        handler.playbackState.listen(_onPlaybackStateChanged);

    AppLanguageService.localeNotifier.addListener(_onLanguageChanged);

    _initializeReader();
  }

  void _onLanguageChanged() {
    if (!mounted) return;

    // النص العربي والترجمة محمّلان مسبقاً.
    // تغيير اللغة يغيّر طريقة العرض فقط ولا يغيّر النص القرآني.
    setState(() {});
  }

  Future<void> _initializeReader() async {
    await _loadFontSize();
    await _loadReciter();
    await loadSurah();
  }

  Future<void> _loadFontSize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedSize = prefs.getDouble(_fontSizeKey) ?? 25;

      if (!mounted) return;

      setState(() {
        fontSize = savedSize.clamp(18.0, 38.0).toDouble();
      });
    } catch (e) {
      debugPrint('Font size loading error: $e');
    }
  }

  Future<void> _loadReciter() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedEdition = prefs.getString(_reciterKey);

      if (savedEdition == null ||
          !reciters.values.contains(savedEdition)) {
        return;
      }

      if (!mounted) return;

      setState(() {
        edition = savedEdition;
      });
    } catch (e) {
      debugPrint('Reciter loading error: $e');
    }
  }

  Future<void> _saveReciter(String value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_reciterKey, value);
    } catch (e) {
      debugPrint('Reciter saving error: $e');
    }
  }

  Future<void> _saveFontSize(double value) async {
    final newSize = value.clamp(18.0, 38.0).toDouble();

    if (!mounted) return;

    setState(() {
      fontSize = newSize;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_fontSizeKey, newSize);
    } catch (e) {
      debugPrint('Font size saving error: $e');
    }
  }

  // ====================================================
  // تحميل القرآن العربي والترجمة بصورة مستقلة عن القارئ
  // ====================================================

  Future<bool> loadSurah() async {
    if (!mounted) return false;

    setState(() {
      loading = true;
      error = null;
    });

    try {
      // تحميل النص القرآني العربي بالتشكيل.
      // هذا المصدر ثابت ولا يتغير عند تغيير القارئ.
      final arabicResponse = await http
          .get(
            Uri.parse(
              'https://api.alquran.cloud/v1/surah/'
              '${widget.surahNumber}/quran-uthmani',
            ),
          )
          .timeout(const Duration(seconds: 25));

      if (arabicResponse.statusCode != 200) {
        throw Exception('تعذر تحميل النص القرآني العربي');
      }

      final arabicDecoded = jsonDecode(arabicResponse.body);

      if (arabicDecoded is! Map ||
          arabicDecoded['data'] is! Map ||
          arabicDecoded['data']['ayahs'] is! List) {
        throw Exception('بيانات الآيات العربية غير صالحة');
      }

      final loadedAyahs = List<dynamic>.from(
        arabicDecoded['data']['ayahs'] as List,
      );

      if (loadedAyahs.isEmpty) {
        throw Exception('السورة لا تحتوي على آيات');
      }

      // تحميل ترجمة المعاني الإنجليزية بصورة مستقلة.
      // إذا فشل تحميل الترجمة، يظل المصحف العربي متاحاً.
      List<dynamic> translatedAyahs = [];

      try {
        final translationResponse = await http
            .get(
              Uri.parse(
                'https://api.alquran.cloud/v1/surah/'
                '${widget.surahNumber}/en.sahih',
              ),
            )
            .timeout(const Duration(seconds: 25));

        if (translationResponse.statusCode == 200) {
          final translationDecoded =
              jsonDecode(translationResponse.body);

          if (translationDecoded is Map &&
              translationDecoded['data'] is Map &&
              translationDecoded['data']['ayahs'] is List) {
            translatedAyahs =
                translationDecoded['data']['ayahs'] as List<dynamic>;
          }
        }
      } catch (translationError) {
        debugPrint(
          'Translation loading error: $translationError',
        );
      }

      // ربط الترجمة برقم الآية داخل السورة.
      final Map<int, String> translations = {};

      for (final translatedAyah in translatedAyahs) {
        if (translatedAyah is Map &&
            translatedAyah['numberInSurah'] is int) {
          final number =
              translatedAyah['numberInSurah'] as int;

          translations[number] =
              translatedAyah['text']?.toString() ?? '';
        }
      }

      // إضافة الترجمة إلى بيانات العرض فقط.
      // لا نغير النص العربي الأصلي.
      for (final ayah in loadedAyahs) {
        if (ayah is Map && ayah['numberInSurah'] is int) {
          final number = ayah['numberInSurah'] as int;

          ayah['englishTranslation'] =
              translations[number] ?? '';
        }
      }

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

        if (found >= 0) {
          initialIndex = found;
        }
      } else {
        initialIndex = savedIndex
            .clamp(0, loadedAyahs.length - 1)
            .toInt();
      }

      final initialAyah = loadedAyahs[initialIndex];

      int startPage = 1;

      if (initialAyah is Map && initialAyah['page'] is int) {
        startPage = initialAyah['page'] as int;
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
        currentAyahIndex = initialIndex;
        _currentVisibleAyah = initialAyah;
        currentPage = startPage;

        bookmarkedSurahNumber =
            savedBookmark?['surahNumber'] is int
                ? savedBookmark!['surahNumber'] as int
                : null;

        bookmarkedAyahNumber =
            savedBookmark?['ayahNumber'] is int
                ? savedBookmark!['ayahNumber'] as int
                : null;

        bookmarkedPage =
            savedBookmark?['page'] is int
                ? savedBookmark!['page'] as int
                : null;

        loading = false;
        error = null;
      });

      _ayahKeys
        ..clear()
        ..addAll(
          List.generate(
            loadedAyahs.length,
            (_) => GlobalKey(),
          ),
        );

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _scrollToAyahIndex(initialIndex, animate: false);
      });

      await saveReadingPosition(initialAyah);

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

  int? _getSurahNumber(dynamic ayah) {
    if (ayah is! Map) return null;

    final surah = ayah['surah'];

    if (surah is Map && surah['number'] is int) {
      return surah['number'] as int;
    }

    return widget.surahNumber;
  }

  String _getSurahName(dynamic ayah) {
    if (ayah is! Map) return widget.surahName;

    final surah = ayah['surah'];

    if (surah is Map && surah['name'] is String) {
      return surah['name'] as String;
    }

    for (final item in widget.surahs) {
      if (item is Map &&
          item['number'] == widget.surahNumber) {
        return item['name']?.toString() ?? widget.surahName;
      }
    }

    return widget.surahName;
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

      await prefs.setString(
        _lastReadingKey,
        jsonEncode(data),
      );

      if (surahNumber == widget.surahNumber) {
        final index = surahAyahs.indexWhere(
          (item) =>
              item is Map &&
              item['numberInSurah'] == ayahNumber,
        );

        if (index >= 0) {
          await prefs.setInt(savedPositionKey, index);
        }
      }
    } catch (e) {
      debugPrint('Reading position save error: $e');
    }
  }

  void _scrollToAyahIndex(
    int index, {
    bool animate = true,
  }) {
    if (index < 0 || index >= _ayahKeys.length) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      final targetContext = _ayahKeys[index].currentContext;
      if (targetContext == null) return;

      _isProgrammaticScroll = true;

      Scrollable.ensureVisible(
        targetContext,
        alignment: 0.20,
        duration: animate
            ? const Duration(milliseconds: 450)
            : Duration.zero,
        curve: Curves.easeInOut,
      ).whenComplete(() {
        if (mounted) {
          _isProgrammaticScroll = false;
        }
      });
    });
  }

  void _onReaderScroll() {
    if (_isProgrammaticScroll ||
        !mounted ||
        _ayahKeys.isEmpty) {
      return;
    }

    _readingSaveTimer?.cancel();

    _readingSaveTimer = Timer(
      const Duration(milliseconds: 400),
      () {
        if (!mounted) return;

        final screenHeight = MediaQuery.of(context).size.height;

        for (int i = 0; i < _ayahKeys.length; i++) {
          final ayahContext = _ayahKeys[i].currentContext;
          if (ayahContext == null) continue;

          final renderObject = ayahContext.findRenderObject();

          if (renderObject is! RenderBox ||
              !renderObject.hasSize) {
            continue;
          }

          final top = renderObject.localToGlobal(Offset.zero).dy;
          final bottom = top + renderObject.size.height;

          if (bottom > kToolbarHeight + 70 &&
              top < screenHeight - 100) {
            final ayah = surahAyahs[i];

            if (ayah is Map) {
              final page = ayah['page'];

              setState(() {
                currentAyahIndex = i;
                _currentVisibleAyah = ayah;

                if (page is int) {
                  currentPage = page;
                }
              });

              saveReadingPosition(ayah);
            }

            break;
          }
        }
      },
    );
  }

  Future<void> _openSurahIndex() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: _quranBackground,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      builder: (sheetContext) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: SafeArea(
            child: SizedBox(
              height: MediaQuery.of(sheetContext).size.height * 0.82,
              child: Column(
                children: [
                  Container(
                    width: 43,
                    height: 5,
                    margin: const EdgeInsets.only(top: 11),
                    decoration: BoxDecoration(
                      color: _quranGold,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.fromLTRB(15, 15, 15, 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _quranPurple,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.menu_book_rounded,
                          color: _quranGold,
                          size: 25,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'فهرس سور القرآن الكريم',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      itemCount: widget.surahs.length,
                      itemBuilder: (context, index) {
                        final surah = widget.surahs[index];

                        if (surah is! Map) {
                          return const SizedBox.shrink();
                        }

                        final number = surah['number'];
                        final name =
                            surah['name']?.toString() ?? '';

                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: _quranPurple,
                            foregroundColor: _quranGold,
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
                          trailing: const Icon(
                            Icons.chevron_left,
                            color: _quranGold,
                          ),
                          onTap: () {
                            if (number is! int || name.isEmpty) {
                              return;
                            }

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

      await prefs.setString(
        _bookmarkKey,
        jsonEncode(data),
      );

      await saveReadingPosition(ayah);

      if (!mounted) return;

      setState(() {
        bookmarkedSurahNumber = surahNumber;
        bookmarkedAyahNumber = ayahNumber;
        bookmarkedPage = page is int ? page : currentPage;
      });

      _showMessage(
        'تم حفظ العلامة المرجعية: '
        '${_getSurahName(ayah)} - الآية $ayahNumber',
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

  // ====================================================
  // تشغيل التلاوة
  // ====================================================

  Future<void> playAyah(dynamic targetAyah) async {
    if (!mounted || isLoadingAudio || targetAyah is! Map) {
      return;
    }

    final targetSurahNumber = _getSurahNumber(targetAyah);
    final targetAyahNumber = targetAyah['numberInSurah'];

    if (targetSurahNumber == null ||
        targetAyahNumber is! int) {
      _showMessage('بيانات الآية غير مكتملة');
      return;
    }

    setState(() {
      isLoadingAudio = true;
      isCompleted = false;
      isPaused = false;
    });

    try {
      // صوت القارئ يُحمّل من الإصدار الخاص بالقارئ المختار.
      // لا نستخدم نص هذا الإصدار لعرض الآيات.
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

      final audioAyahs =
          decoded['data']['ayahs'] as List<dynamic>;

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
                'الآية ${ayah['numberInSurah']} - ${widget.surahName}',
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

      await saveReadingPosition(targetAyah);

      if (!mounted) return;

      setState(() {
        _ownsCurrentAudio = true;
      });

      await handler.loadPlaylist(
        items: items,
        initialIndex: initialIndex,
        autoPlay: true,
      );

      if (!mounted) return;

      setState(() {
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

    if (surahNumber != widget.surahNumber ||
        ayahIndex is! int ||
        ayahIndex < 0 ||
        ayahIndex >= surahAyahs.length) {
      return;
    }

    final ayah = surahAyahs[ayahIndex];

    if (ayah is! Map) return;

    setState(() {
      _ownsCurrentAudio = true;
      currentAyahIndex = ayahIndex;
      _currentVisibleAyah = ayah;

      if (page is int) {
        currentPage = page;
      } else if (ayah['page'] is int) {
        currentPage = ayah['page'] as int;
      }
    });

    _scrollToAyahIndex(ayahIndex);
    saveReadingPosition(ayah);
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
      });

      await _saveReciter(value);

      // إعادة تحميل بيانات العرض العربية والترجمة.
      // لا يتغير مصدر النص بسبب تغيير القارئ.
      final loaded = await loadSurah();

      if (!mounted) return;

      if (!loaded) {
        setState(() {
          edition = previousEdition;
        });

        await _saveReciter(previousEdition);
        await loadSurah();

        _showMessage('تعذر تحميل القارئ المختار');
        return;
      }

      if (previousIndex >= 0 &&
          previousIndex < surahAyahs.length) {
        final selectedAyah = surahAyahs[previousIndex];

        await saveReadingPosition(selectedAyah);

        if (wasPlaying) {
          await playAyah(selectedAyah);
        }
      }
    } catch (e) {
      debugPrint('Reciter change error: $e');

      if (!mounted) return;

      setState(() {
        edition = previousEdition;
      });

      await _saveReciter(previousEdition);
      await loadSurah();

      _showMessage('تعذر تغيير القارئ');
    }
  }

  void _selectAyah(dynamic ayah) {
    if (ayah is! Map) return;

    final ayahNumber = ayah['numberInSurah'];

    if (ayahNumber is! int) {
      _showMessage('تعذر تحديد بيانات هذه الآية');
      return;
    }

    final index = surahAyahs.indexWhere(
      (item) =>
          item is Map &&
          item['numberInSurah'] == ayahNumber,
    );

    setState(() {
      _currentVisibleAyah = ayah;

      if (index >= 0) {
        currentAyahIndex = index;
      }

      if (ayah['page'] is int) {
        currentPage = ayah['page'] as int;
      }
    });

    saveReadingPosition(ayah);
  }

  // ====================================================
  // أرقام الآيات والزخرفة
  // ====================================================

  String _toArabicDigits(int number) {
    const digits = [
      '٠', '١', '٢', '٣', '٤',
      '٥', '٦', '٧', '٨', '٩',
    ];

    return number.toString().replaceAllMapped(
      RegExp(r'[0-9]'),
      (match) => digits[int.parse(match.group(0)!)],
    );
  }

  Widget _buildAyahNumberMarker(int ayahNumber) {
    final markerSize =
        (fontSize * 1.48).clamp(34.0, 44.0).toDouble();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: SizedBox(
        width: markerSize,
        height: markerSize,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(
              Icons.stars_rounded,
              size: markerSize,
              color: const Color(0xFFB18A42),
            ),
            Icon(
              Icons.stars_rounded,
              size: markerSize * 0.82,
              color: _quranPurple,
            ),
            Text(
              _toArabicDigits(ayahNumber),
              textDirection: TextDirection.rtl,
              style: TextStyle(
                color: _quranGold,
                fontSize:
                    (fontSize * 0.48).clamp(12.0, 17.0).toDouble(),
                fontWeight: FontWeight.w900,
                height: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ====================================================
  // الترجمة الإنجليزية
  // ====================================================

  Widget _buildEnglishTranslation(String translation) {
    if (translation.trim().isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 9, bottom: 3),
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: _quranSoftPurple.withOpacity(0.65),
        borderRadius: BorderRadius.circular(10),
        border: Border(
          left: BorderSide(
            color: _quranGold.withOpacity(0.9),
            width: 3,
          ),
        ),
      ),
      child: Text(
        translation,
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.left,
        style: TextStyle(
          color: _quranPurple.withOpacity(0.92),
          fontSize: (fontSize * 0.57).clamp(13.0, 21.0).toDouble(),
          height: 1.65,
          fontWeight: FontWeight.w400,
        ),
      ),
    );
  }

  // ====================================================
  // عرض الآية العربية والترجمة
  // ====================================================

  Widget _buildPageAyah(dynamic ayah, int index) {
    if (ayah is! Map) {
      return const SizedBox.shrink();
    }

    final ayahNumber = ayah['numberInSurah'];

    if (ayahNumber is! int) {
      return const SizedBox.shrink();
    }

    final isCurrent = index == currentAyahIndex;

    final isBookmarked =
        bookmarkedSurahNumber == widget.surahNumber &&
        bookmarkedAyahNumber == ayahNumber;

    final arabicText = ayah['text']?.toString() ?? '';

    final englishTranslation =
        ayah['englishTranslation']?.toString() ?? '';

    final showTranslation = !_isArabic &&
        englishTranslation.trim().isNotEmpty;

    return KeyedSubtree(
      key: _ayahKeys[index],
      child: GestureDetector(
        onTap: () => _selectAyah(ayah),
        onLongPress: () => _showAyahActions(ayah),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          width: double.infinity,
          margin: const EdgeInsets.symmetric(vertical: 3),
          padding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            color: isCurrent
                ? _quranGold.withOpacity(0.30)
                : isBookmarked
                    ? _quranSoftGold.withOpacity(0.75)
                    : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: isCurrent
                ? Border.all(
                    color: _quranGold,
                    width: 1.3,
                  )
                : isBookmarked
                    ? Border.all(
                        color: _quranGold,
                        width: 1,
                      )
                    : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: arabicText,
                      style: TextStyle(
                        fontSize: fontSize,
                        height: 1.95,
                        color: _quranPurple,
                        fontWeight: isCurrent
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: _buildAyahNumberMarker(ayahNumber),
                    ),
                  ],
                ),
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
              ),
              if (showTranslation)
                _buildEnglishTranslation(englishTranslation),
            ],
          ),
        ),
      ),
    );
  }

  void _showAyahActions(dynamic ayah) {
    if (ayah is! Map) return;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _quranCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(22),
        ),
      ),
      builder: (sheetContext) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 42,
                    height: 5,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: _quranGold,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(
                      Icons.bookmark_add_outlined,
                      color: _quranPurple,
                    ),
                    title: const Text(
                      'حفظ علامة مرجعية عند هذه الآية',
                    ),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      saveBookmark(ayah);
                    },
                  ),
                  ListTile(
                    leading: const Icon(
                      Icons.play_circle_outline,
                      color: _quranPurple,
                    ),
                    title: const Text(
                      'تشغيل التلاوة من هذه الآية',
                    ),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      playAyah(ayah);
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ====================================================
  // عنوان السورة والبسملة
  // ====================================================

  Widget _buildSurahHeading() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(3, 5, 3, 12),
      padding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 15,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_quranPurple, Color(0xFF654D6C)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _quranGold,
          width: 1.1,
        ),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.auto_stories_rounded,
            color: _quranGold,
            size: 25,
          ),
          const SizedBox(height: 7),
          Text(
            widget.surahName,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 21,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${surahAyahs.length} آية',
            style: const TextStyle(
              color: _quranGold,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBismillah() {
    if (widget.surahNumber == 1 ||
        widget.surahNumber == 9) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(
        top: 8,
        bottom: 14,
      ),
      child: Text(
        'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
        textAlign: TextAlign.center,
        textDirection: TextDirection.rtl,
        style: TextStyle(
          color: _quranPurple,
          fontSize: fontSize,
          height: 2,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // ====================================================
  // المصحف بالتمرير الرأسي
  // ====================================================

  Widget _buildContinuousReader() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(8, 5, 8, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFDF8),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _quranGold,
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: _quranPurple.withOpacity(0.08),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.fromLTRB(13, 8, 13, 28),
        itemCount: surahAyahs.length + 3,
        itemBuilder: (context, index) {
          if (index == 0) {
            return _buildSurahHeading();
          }

          if (index == 1) {
            return _buildBismillah();
          }

          if (index == surahAyahs.length + 2) {
            return Container(
              margin: const EdgeInsets.only(top: 18),
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: _quranSoftGold,
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Text(
                'صَدَقَ اللَّهُ الْعَظِيمُ',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _quranPurple,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            );
          }

          final ayahIndex = index - 2;

          return _buildPageAyah(
            surahAyahs[ayahIndex],
            ayahIndex,
          );
        },
      ),
    );
  }

  // ====================================================
  // إعدادات الخط
  // ====================================================

  Widget _buildFontButton() {
    return IconButton(
      tooltip: 'إعدادات الخط',
      onPressed: _showFontSettings,
      icon: const Icon(
        Icons.text_fields_rounded,
        color: _quranPurple,
      ),
    );
  }

  Future<void> _showFontSettings() async {
    double temporarySize = fontSize;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, updateDialog) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: AlertDialog(
                backgroundColor: _quranCard,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                title: const Text(
                  'إعدادات خط المصحف',
                  style: TextStyle(
                    color: _quranPurple,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: _quranSoftGold,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _quranPurple,
                          fontSize: temporarySize,
                          height: 1.8,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'حجم الخط: ${temporarySize.round()}',
                      style: const TextStyle(
                        color: _quranPurple,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Slider(
                      value: temporarySize,
                      min: 18,
                      max: 38,
                      divisions: 20,
                      activeColor: _quranPurple,
                      inactiveColor: _quranGold,
                      onChanged: (value) {
                        updateDialog(() {
                          temporarySize = value;
                        });
                      },
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () {
                      Navigator.pop(dialogContext);
                    },
                    child: const Text(
                      'إلغاء',
                      style: TextStyle(color: Colors.grey),
                    ),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _quranPurple,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () async {
                      await _saveFontSize(temporarySize);

                      if (dialogContext.mounted) {
                        Navigator.pop(dialogContext);
                      }
                    },
                    child: const Text('حفظ'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ====================================================
  // اختيار القارئ
  // ====================================================

  Widget _buildReciterSelector() {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 5),
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: _quranCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _quranGold.withOpacity(0.9),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.headphones_rounded,
            color: _quranPurple,
            size: 23,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: edition,
                isExpanded: true,
                hint: const Text('اختر القارئ'),
                items: reciters.entries.map((entry) {
                  return DropdownMenuItem<String>(
                    value: entry.value,
                    child: Text(
                      entry.key,
                      style: const TextStyle(
                        color: _quranPurple,
                        fontSize: 13,
                      ),
                    ),
                  );
                }).toList(),
                onChanged: isLoadingAudio
                    ? null
                    : changeReciter,
              ),
            ),
          ),
          _buildFontButton(),
        ],
      ),
    );
  }

  // ====================================================
  // شريط حالة التلاوة
  // ====================================================

  Widget _buildAudioStatus() {
    if (!isLoadingAudio &&
        !isPlaying &&
        !isPaused &&
        !isCompleted) {
      return const SizedBox.shrink();
    }

    final statusText = isLoadingAudio
        ? 'جاري تحميل التلاوة...'
        : isPlaying
            ? 'التلاوة تعمل - $_reciterName'
            : isPaused
                ? 'التلاوة متوقفة مؤقتًا'
                : 'انتهت التلاوة';

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 3, 12, 5),
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: _quranSoftPurple,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: _quranGold.withOpacity(0.6),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.graphic_eq_rounded,
            color: _quranPurple,
            size: 22,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              statusText,
              style: const TextStyle(
                color: _quranPurple,
                fontSize: 11,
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
              visualDensity: VisualDensity.compact,
              onPressed: isPlaying
                  ? pauseRecitation
                  : isPaused
                      ? resumeRecitation
                      : null,
              icon: Icon(
                isPlaying
                    ? Icons.pause_circle_filled
                    : Icons.play_circle_fill,
                color: _quranPurple,
                size: 29,
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed:
                  _ownsCurrentAudio ? stopRecitation : null,
              icon: const Icon(
                Icons.stop_circle,
                color: Colors.red,
                size: 27,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPageIndicator() {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 3,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 17,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              color: _quranPurple,
              borderRadius: BorderRadius.circular(25),
              border: Border.all(color: _quranGold),
            ),
            child: Text(
              'صفحة $currentPage من $_totalMushafPages',
              style: const TextStyle(
                color: _quranGold,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  void dispose() {
    AppLanguageService.localeNotifier.removeListener(
      _onLanguageChanged,
    );

    mediaItemSubscription?.cancel();
    playbackSubscription?.cancel();

    _readingSaveTimer?.cancel();

    _scrollController.removeListener(_onReaderScroll);
    _scrollController.dispose();

    // لا نوقف التلاوة عند الخروج من شاشة المصحف.
    super.dispose();
  }

  // ====================================================
  // واجهة شاشة قراءة المصحف
  // ====================================================

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _quranBackground,
        appBar: AppBar(
          title: Text(
            widget.surahName,
            style: const TextStyle(
              color: _quranPurple,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
          backgroundColor: _quranCard,
          foregroundColor: _quranPurple,
          centerTitle: true,
          elevation: 0,
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Container(
              height: 1,
              color: _quranGold.withOpacity(0.7),
            ),
          ),
          actions: [
            IconButton(
              tooltip: 'فهرس السور',
              onPressed: _openSurahIndex,
              icon: const Icon(Icons.list_alt_rounded),
            ),
            if (bookmarkedSurahNumber != null)
              IconButton(
                tooltip: 'حذف العلامة المرجعية',
                onPressed: removeBookmark,
                icon: const Icon(
                  Icons.bookmark_remove_rounded,
                ),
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
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.wifi_off_rounded,
                            size: 43,
                            color: _quranPurple,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            error!,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: loadSurah,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _quranPurple,
                              foregroundColor: Colors.white,
                            ),
                            child: const Text('إعادة المحاولة'),
                          ),
                        ],
                      ),
                    ),
                  )
                : Column(
                    children: [
                      _buildReciterSelector(),
                      _buildAudioStatus(),
                      _buildPageIndicator(),
                      Expanded(
                        child: _buildContinuousReader(),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          color: _quranCard,
                          border: Border(
                            top: BorderSide(
                              color: _quranGold.withOpacity(0.8),
                            ),
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextButton.icon(
                                onPressed: _openSurahIndex,
                                icon: const Icon(
                                  Icons.menu_book_rounded,
                                  color: _quranPurple,
                                ),
                                label: const Text(
                                  'فهرس السور',
                                  style: TextStyle(
                                    color: _quranPurple,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 27,
                              color: _quranGold.withOpacity(0.7),
                            ),
                            Expanded(
                              child: TextButton.icon(
                                onPressed: () {
                                  final ayah = _currentVisibleAyah;

                                  if (ayah is Map) {
                                    saveBookmark(ayah);
                                  } else {
                                    _showMessage(
                                      'اضغط على الآية لتحديد موضع الحفظ',
                                    );
                                  }
                                },
                                icon: const Icon(
                                  Icons.bookmark_add_outlined,
                                  color: _quranPurple,
                                ),
                                label: const Text(
                                  'حفظ الموضع',
                                  style: TextStyle(
                                    color: _quranPurple,
                                    fontSize: 12,
                                  ),
                                ),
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
