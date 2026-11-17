
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HadithScreen extends StatefulWidget {
  const HadithScreen({super.key});

  @override
  State<HadithScreen> createState() => _HadithScreenState();
}

class _HadithScreenState extends State<HadithScreen> {
  static const Color mainGreen = Color(0xFF10533F);
  static const Color lightGreen = Color(0xFFE7F1EB);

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
      'id': 'hadith_013',
      'text': 'لا ضرر ولا ضرار.',
      'source': 'سنن ابن ماجه 2340؛ وله شواهد، وصححه عدد من أهل العلم',
      'category': 'الأخلاق',
    },
    {
      'id': 'hadith_014',
      'text': 'الراحمون يرحمهم الرحمن، ارحموا من في الأرض يرحمكم من في السماء.',
      'source': 'سنن الترمذي 1924؛ قال الترمذي: حسن صحيح',
      'category': 'الأخلاق',
    },
    {
      'id': 'hadith_015',
      'text': 'اتق الله حيثما كنت، وأتبع السيئة الحسنة تمحها، وخالق الناس بخلق حسن.',
      'source': 'سنن الترمذي 1987؛ قال الترمذي: حسن',
      'category': 'الأخلاق',
    },
    {
      'id': 'hadith_016',
      'text': 'من كان في حاجة أخيه كان الله في حاجته.',
      'source': 'صحيح البخاري 2442، وصحيح مسلم 2580 بلفظ الحديث المطوّل',
      'category': 'التعاون',
    },
    {
      'id': 'hadith_017',
      'text': 'من غشنا فليس منا.',
      'source': 'صحيح مسلم 102',
      'category': 'الأخلاق',
    },
    {
      'id': 'hadith_018',
      'text': 'تبسمك في وجه أخيك لك صدقة.',
      'source': 'سنن الترمذي 1956؛ قال الترمذي: حسن غريب',
      'category': 'الأخلاق',
    },
    {
      'id': 'hadith_019',
      'text': 'إن الله كتب الإحسان على كل شيء.',
      'source': 'صحيح مسلم 1955',
      'category': 'الأخلاق',
    },
    {
      'id': 'hadith_020',
      'text': 'من يرد الله به خيرًا يفقهه في الدين.',
      'source': 'صحيح البخاري 71، وصحيح مسلم 1037',
      'category': 'العلم',
    },
    {
      'id': 'hadith_021',
      'text': 'خيركم خيركم لأهله، وأنا خيركم لأهلي.',
      'source': 'سنن الترمذي 3895؛ قال الترمذي: حسن غريب صحيح',
      'category': 'الأسرة',
    },
    {
      'id': 'hadith_022',
      'text': 'أحب الأعمال إلى الله أدومها وإن قل.',
      'source': 'صحيح البخاري 6464، وصحيح مسلم 783',
      'category': 'العبادات',
    },
    {
      'id': 'hadith_023',
      'text': 'يسروا ولا تعسروا، وسكنوا ولا تنفروا.',
      'source': 'صحيح البخاري 69؛ اللفظ المشهور: وبشروا ولا تنفروا',
      'category': 'الأخلاق',
    },
    {
      'id': 'hadith_024',
      'text': 'من صلى علي صلاة صلى الله عليه بها عشرًا.',
      'source': 'صحيح مسلم 408',
      'category': 'الذكر',
    },
    {
      'id': 'hadith_025',
      'text': 'الدعاء هو العبادة.',
      'source': 'سنن الترمذي 2969، وأبو داود 1479؛ حديث حسن صحيح',
      'category': 'العبادات',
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
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              size: 48,
              color: Colors.redAccent,
            ),
            const SizedBox(height: 12),
            const Text(
              'تعذر تحميل المفضلة المحفوظة.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _retryLoadingFavorites,
              icon: const Icon(Icons.refresh),
              label: const Text('إعادة المحاولة'),
              style: ElevatedButton.styleFrom(
                backgroundColor: mainGreen,
                foregroundColor: Colors.white,
              ),
            ),
          ],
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
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.menu_book_outlined,
              size: 42,
              color: Colors.grey,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16),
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

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.menu_book_rounded,
                  color: mainGreen,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    hadith['category']!,
                    style: const TextStyle(
                      color: mainGreen,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: isFavorite
                      ? 'إزالة من المفضلة'
                      : 'إضافة للمفضلة',
                  icon: Icon(
                    isFavorite
                        ? Icons.favorite
                        : Icons.favorite_border,
                    color: isFavorite ? Colors.red : Colors.grey,
                  ),
                  onPressed: _favoritesLoading ||
                          _favoritesLoadFailed
                      ? null
                      : () {
                          unawaited(toggleFavorite(id));
                        },
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: const TextStyle(
                fontSize: 20,
                height: 1.8,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'المصدر: ${hadith['source']}',
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: Colors.grey,
                fontSize: 13,
              ),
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('الأحاديث النبوية'),
        backgroundColor: mainGreen,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'المفضلة',
            icon: Icon(
              favoritesOnly
                  ? Icons.favorite
                  : Icons.favorite_border,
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
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: searchController,
              textDirection: TextDirection.rtl,
              decoration: InputDecoration(
                hintText: 'ابحث عن حديث...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  tooltip: 'مسح البحث',
                  icon: const Icon(Icons.clear),
                  onPressed: _clearSearch,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onChanged: (value) {
                setState(() {
                  searchText = value;
                });
              },
            ),
          ),
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: categories.map((category) {
                final selected = selectedCategory == category;

                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                  ),
                  child: ChoiceChip(
                    label: Text(category),
                    selected: selected,
                    selectedColor: lightGreen,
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
          const SizedBox(height: 8),

          if (_favoritesSaveFailed)
            Material(
              color: const Color(0xFFFFF3E0),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'تعذر حفظ آخر تعديل للمفضلة.',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                    TextButton(
                      onPressed: _retrySavingFavorites,
                      child: const Text('إعادة الحفظ'),
                    ),
                  ],
                ),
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
                            padding: const EdgeInsets.all(16),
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
    );
  }
}
