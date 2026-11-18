
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HadithScreen extends StatefulWidget {
  const HadithScreen({super.key});

  @override
  State<HadithScreen> createState() => _HadithScreenState();
}

class _HadithScreenState extends State<HadithScreen> {
  // ألوان هوية PRAYER AZAN المطابقة للشاشة الرئيسية.
  static const Color mainGreen = Color(0xFF3A2543);
  static const Color lightGreen = Color(0xFFF0EAF2);
  static const Color _background = Color(0xFFF8F5EF);
  static const Color _purpleLight = Color(0xFF523559);
  static const Color _gold = Color(0xFFE5C891);
  static const Color _darkText = Color(0xFF34233B);
  static const Color _mutedText = Color(0xFF847581);
  static const Color _cardWhite = Color(0xFFFFFDFA);

  static const String _favoritesKey = 'hadith_favorites';
  static const String _favoritesV2Key = 'hadith_favorites_v2';

  final TextEditingController searchController =
      TextEditingController();

  String searchText = '';
  String selectedCategory = 'الكل';

  bool favoritesOnly = false;
  bool _favoritesLoading = true;
  bool _favoritesLoadFailed = false;
  bool _favoritesSaveFailed = false;

  Set<String> favorites = {};

  // تنظيم عمليات الحفظ حتى لا تكتب عملية قديمة فوق عملية أحدث.
  Future<void> _saveQueue = Future<void>.value();

  // الأحاديث مع معرف ثابت لكل حديث.
  final List<Map<String, String>> hadiths = [
    {
      'id': 'hadith_001',
      'text': 'إنما الأعمال بالنيات، وإنما لكل امرئ ما نوى.',
      'source': 'صحيح البخاري 1، وصحيح مسلم 1907',
      'category': 'الإيمان',
    },
    {
      'id': 'hadith_002',
      'text': 'لا يؤمن أحدكم حتى يحب لأخيه ما يحب لنفسه.',
      'source': 'صحيح البخاري 13، وصحيح مسلم 45',
      'category': 'الأخلاق',
    },
    {
      'id': 'hadith_003',
      'text':
          'من كان يؤمن بالله واليوم الآخر فليقل خيرًا أو ليصمت.',
      'source': 'صحيح البخاري 6018، وصحيح مسلم 47',
      'category': 'الأخلاق',
    },
    {
      'id': 'hadith_004',
      'text': 'الكلمة الطيبة صدقة.',
      'source': 'صحيح البخاري 2989، وصحيح مسلم 1009',
      'category': 'الأخلاق',
    },
    {
      'id': 'hadith_005',
      'text': 'الدين النصيحة.',
      'source': 'صحيح مسلم 55',
      'category': 'الإيمان',
    },
    {
      'id': 'hadith_006',
      'text': 'المسلم من سلم المسلمون من لسانه ويده.',
      'source': 'صحيح البخاري 10، وصحيح مسلم',
      'category': 'الأخلاق',
    },
    {
      'id': 'hadith_007',
      'text': 'يسروا ولا تعسروا، وبشروا ولا تنفروا.',
      'source':
          'صحيح البخاري 69، وصحيح مسلم 1734 بلفظ قريب',
      'category': 'الأخلاق',
    },
    {
      'id': 'hadith_008',
      'text': 'الطهور شطر الإيمان.',
      'source': 'صحيح مسلم 223',
      'category': 'العبادات',
    },
    {
      'id': 'hadith_009',
      'text': 'من لا يرحم لا يُرحم.',
      'source':
          'صحيح البخاري 6013، وصحيح مسلم 2319 بلفظ أطول',
      'category': 'الأخلاق',
    },
    {
      'id': 'hadith_010',
      'text': 'إن الله جميل يحب الجمال.',
      'source': 'صحيح مسلم 91',
      'category': 'الأخلاق',
    },
    {
      'id': 'hadith_011',
      'text': 'خيركم من تعلم القرآن وعلمه.',
      'source': 'صحيح البخاري 5027',
      'category': 'القرآن',
    },
    {
      'id': 'hadith_012',
      'text':
          'من سلك طريقًا يلتمس فيه علمًا سهل الله له به طريقًا إلى الجنة.',
      'source': 'صحيح مسلم 2699',
      'category': 'العلم',
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadFavorites();
  }

  // توحيد بعض أشكال الحروف العربية لتسهيل البحث.
  String _normalizeArabic(String value) {
    return value
        .trim()
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '')
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ٱ', 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي')
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  // تحميل المفضلة وترحيل البيانات القديمة دون حذفها.
  Future<void> _loadFavorites() async {
    if (!mounted) return;

    setState(() {
      _favoritesLoading = true;
      _favoritesLoadFailed = false;
    });

    try {
      final prefs = await SharedPreferences.getInstance();

      final savedV2 = prefs.getStringList(_favoritesV2Key);

      final validIds = hadiths
          .map((hadith) => hadith['id']!)
          .toSet();

      Set<String> loadedFavorites;

      if (savedV2 != null) {
        // استخدام المفضلة الجديدة بالمعرفات الثابتة.
        loadedFavorites = savedV2
            .where(validIds.contains)
            .toSet();
      } else {
        // ترحيل المفضلة القديمة التي كانت تحفظ نص الحديث.
        final oldFavorites =
            prefs.getStringList(_favoritesKey) ?? [];

        loadedFavorites = hadiths
            .where(
              (hadith) =>
                  oldFavorites.contains(hadith['text']),
            )
            .map((hadith) => hadith['id']!)
            .toSet();

        // لا نعتمد الترحيل إلا بعد نجاح حفظ الصيغة الجديدة.
        // نحتفظ بالمفتاح القديم ولا نحذفه.
        await prefs.setStringList(
          _favoritesV2Key,
          loadedFavorites.toList()..sort(),
        );
      }

      if (!mounted) return;

      setState(() {
        favorites = loadedFavorites;
        _favoritesLoading = false;
        _favoritesLoadFailed = false;
      });
    } catch (error) {
      debugPrint('Hadith favorites loading error: $error');

      if (!mounted) return;

      setState(() {
        _favoritesLoading = false;
        _favoritesLoadFailed = true;
      });
    }
  }

  // حفظ نسخة ثابتة من المفضلة بترتيب متسلسل.
  Future<void> _persistFavorites() async {
    final snapshot = favorites.toList()..sort();

    final operation = _saveQueue.then((_) async {
      final prefs = await SharedPreferences.getInstance();

      await prefs.setStringList(
        _favoritesV2Key,
        snapshot,
      );
    });

    _saveQueue = operation.then((_) {
      if (mounted) {
        setState(() {
          _favoritesSaveFailed = false;
        });
      }
    }).catchError((Object error) {
      debugPrint('Hadith favorites saving error: $error');

      if (mounted) {
        setState(() {
          _favoritesSaveFailed = true;
        });

        _showMessage(
          'تعذر حفظ المفضلة. تحقق من مساحة التخزين وحاول مرة أخرى.',
        );
      }
    });

    await _saveQueue;
  }

  // إعادة محاولة حفظ الحالة الحالية للمفضلة.
  Future<void> _retrySavingFavorites() async {
    if (_favoritesLoading) return;
    await _persistFavorites();
  }

  // إضافة حديث للمفضلة أو إزالته.
  Future<void> toggleFavorite(String id) async {
    if (_favoritesLoading || _favoritesLoadFailed) return;

    final exists = hadiths.any(
      (hadith) => hadith['id'] == id,
    );

    if (!exists) return;

    setState(() {
      if (favorites.contains(id)) {
        favorites.remove(id);
      } else {
        favorites.add(id);
      }
    });

    await _persistFavorites();
  }

  // قائمة التصنيفات.
  List<String> get categories {
    final uniqueCategories = hadiths
        .map((hadith) => hadith['category']!)
        .toSet()
        .toList();

    return ['الكل', ...uniqueCategories];
  }

  // تصفية الأحاديث حسب البحث والتصنيف والمفضلة.
  List<Map<String, String>> get filteredHadiths {
    final query = _normalizeArabic(searchText);

    return hadiths.where((hadith) {
      final text = _normalizeArabic(hadith['text']!);
      final source = _normalizeArabic(hadith['source']!);
      final category = _normalizeArabic(hadith['category']!);
      final id = hadith['id']!;

      final matchesSearch = query.isEmpty ||
          text.contains(query) ||
          source.contains(query) ||
          category.contains(query);

      final matchesCategory =
          selectedCategory == 'الكل' ||
          hadith['category'] == selectedCategory;

      final matchesFavorite =
          !favoritesOnly || favorites.contains(id);

      return matchesSearch &&
          matchesCategory &&
          matchesFavorite;
    }).toList();
  }

  // إعادة محاولة تحميل المفضلة عند حدوث خطأ فقط.
  Future<void> _retryLoadingFavorites() async {
    if (_favoritesLoading) return;
    await _loadFavorites();
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  void _clearSearch() {
    searchController.clear();

    setState(() {
      searchText = '';
    });
  }

  Widget _buildLoadError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: _cardWhite,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFEAE3E7)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 62,
                height: 62,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEEEE),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(
                  Icons.error_outline_rounded,
                  size: 32,
                  color: Colors.redAccent,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'تعذر تحميل المفضلة المحفوظة.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _darkText,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _retryLoadingFavorites,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('إعادة المحاولة'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: mainGreen,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyResults() {
    String message;

    if (favoritesOnly && favorites.isEmpty) {
      message = 'لم تضف أي أحاديث للمفضلة بعد.';
    } else if (favoritesOnly) {
      message = 'لا توجد أحاديث مفضلة تطابق البحث أو التصنيف.';
    } else {
      message = 'لا توجد أحاديث مطابقة للبحث.';
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: lightGreen,
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Icon(
                Icons.menu_book_rounded,
                size: 38,
                color: mainGreen,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _darkText,
                fontSize: 15,
                height: 1.6,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (searchText.isNotEmpty ||
                selectedCategory != 'الكل') ...[
              const SizedBox(height: 12),
              TextButton(
                onPressed: () {
                  searchController.clear();
                  setState(() {
                    searchText = '';
                    selectedCategory = 'الكل';
                  });
                },
                style: TextButton.styleFrom(
                  foregroundColor: mainGreen,
                ),
                child: const Text('مسح عوامل التصفية'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHadithCard(Map<String, String> hadith) {
    final id = hadith['id']!;
    final text = hadith['text']!;
    final isFavorite = favorites.contains(id);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: _cardWhite,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFEAE3E7)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF3A2543).withValues(alpha: 0.045),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: lightGreen,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(
                    Icons.menu_book_rounded,
                    color: mainGreen,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    hadith['category']!,
                    style: const TextStyle(
                      color: mainGreen,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: isFavorite
                      ? 'إزالة من المفضلة'
                      : 'إضافة للمفضلة',
                  onPressed: _favoritesLoading || _favoritesLoadFailed
                      ? null
                      : () {
                          unawaited(toggleFavorite(id));
                        },
                  icon: Icon(
                    isFavorite
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: isFavorite ? Colors.redAccent : _mutedText,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 13),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 17,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFFF8F5EF),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                text,
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: const TextStyle(
                  color: _darkText,
                  fontSize: 20,
                  height: 1.9,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.menu_book_outlined,
                  size: 16,
                  color: _gold,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    'المصدر: ${hadith['source']}',
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      color: _mutedText,
                      fontSize: 12,
                      height: 1.6,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final displayedHadiths = filteredHadiths;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _background,
        appBar: AppBar(
          elevation: 0,
          centerTitle: true,
          backgroundColor: mainGreen,
          foregroundColor: const Color(0xFFFFF9F0),
          title: Column(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Text(
                'الأحاديث النبوية',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'من هدي النبي ﷺ',
                style: TextStyle(
                  color: _gold,
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'المفضلة',
              icon: Icon(
                favoritesOnly
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                color: favoritesOnly ? _gold : const Color(0xFFFFF9F0),
              ),
              onPressed: () {
                setState(() {
                  favoritesOnly = !favoritesOnly;
                });
              },
            ),
          ],
        ),
        body: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
              decoration: const BoxDecoration(
                color: mainGreen,
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(26),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'اقرأ وتدبّر من السنة النبوية',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFFFFF9F0),
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: searchController,
                    textDirection: TextDirection.rtl,
                    style: const TextStyle(color: _darkText),
                    decoration: InputDecoration(
                      hintText: 'ابحث عن حديث...',
                      hintStyle: const TextStyle(color: _mutedText),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: mainGreen,
                      ),
                      suffixIcon: IconButton(
                        tooltip: 'مسح البحث',
                        icon: const Icon(
                          Icons.close_rounded,
                          color: _mutedText,
                        ),
                        onPressed: _clearSearch,
                      ),
                      filled: true,
                      fillColor: _cardWhite,
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: 13,
                        horizontal: 14,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(
                          color: _gold,
                          width: 1.4,
                        ),
                      ),
                    ),
                    onChanged: (value) {
                      setState(() {
                        searchText = value;
                      });
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 13),
            SizedBox(
              height: 43,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                children: categories.map((category) {
                  final selected = selectedCategory == category;

                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Text(category),
                      selected: selected,
                      showCheckmark: false,
                      backgroundColor: _cardWhite,
                      selectedColor: mainGreen,
                      labelStyle: TextStyle(
                        color: selected ? _gold : _darkText,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                      shape: StadiumBorder(
                        side: BorderSide(
                          color: selected
                              ? mainGreen
                              : const Color(0xFFEAE3E7),
                        ),
                      ),
                      onSelected: (_) {
                        setState(() {
                          selectedCategory = category;
                        });
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 7),
            if (_favoritesSaveFailed)
              Container(
                margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF3E0),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: const Color(0xFFEAD7B9)),
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'تعذر حفظ آخر تعديل للمفضلة.',
                        style: TextStyle(
                          color: _darkText,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _retrySavingFavorites,
                      style: TextButton.styleFrom(
                        foregroundColor: mainGreen,
                      ),
                      child: const Text('إعادة الحفظ'),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: _favoritesLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: mainGreen,
                      ),
                    )
                  : _favoritesLoadFailed
                      ? _buildLoadError()
                      : displayedHadiths.isEmpty
                          ? _buildEmptyResults()
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                12,
                                16,
                                24,
                              ),
                              itemCount: displayedHadiths.length,
                              itemBuilder: (context, index) {
                                return _buildHadithCard(
                                  displayedHadiths[index],
                                );
                              },
                            ),
            ),
          ],
        ),
      ),
    );
  }
}
