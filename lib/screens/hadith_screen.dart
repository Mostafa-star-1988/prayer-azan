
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

  Set<String> favorites = {};

  // تنظيم عمليات حفظ المفضلة.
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

  // تحميل المفضلة وترحيل البيانات القديمة.
  Future<void> _loadFavorites() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final savedV2 = prefs.getStringList(_favoritesV2Key);

      Set<String> loadedFavorites;

      if (savedV2 != null) {
        // استخدام المفضلة الجديدة بالمعرفات الثابتة.
        final validIds = hadiths
            .map((hadith) => hadith['id']!)
            .toSet();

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

        // حفظ البيانات بالصيغة الجديدة.
        if (oldFavorites.isNotEmpty) {
          await prefs.setStringList(
            _favoritesV2Key,
            loadedFavorites.toList(),
          );
        }
      }

      if (!mounted) return;

      setState(() {
        favorites = loadedFavorites;
        _favoritesLoading = false;
      });
    } catch (error) {
      debugPrint('Hadith favorites loading error: $error');

      if (!mounted) return;

      setState(() {
        _favoritesLoading = false;
      });

      _showMessage('تعذر تحميل المفضلة. يمكنك المحاولة مرة أخرى.');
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

    _saveQueue = operation.catchError((Object error) {
      debugPrint('Hadith favorites saving error: $error');

      if (mounted) {
        _showMessage('تعذر حفظ المفضلة.');
      }
    });

    await _saveQueue;
  }

  // إضافة حديث للمفضلة أو إزالته.
  Future<void> toggleFavorite(String id) async {
    if (_favoritesLoading) return;

    if (!hadiths.any((hadith) => hadith['id'] == id)) {
      return;
    }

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
    return hadiths.where((hadith) {
      final text = hadith['text']!;
      final source = hadith['source']!;
      final category = hadith['category']!;
      final id = hadith['id']!;

      final query = searchText.trim();

      final matchesSearch =
          query.isEmpty ||
          text.contains(query) ||
          source.contains(query) ||
          category.contains(query);

      final matchesCategory =
          selectedCategory == 'الكل' ||
          category == selectedCategory;

      final matchesFavorite =
          !favoritesOnly || favorites.contains(id);

      return matchesSearch &&
          matchesCategory &&
          matchesFavorite;
    }).toList();
  }

  // إعادة محاولة تحميل المفضلة.
  Future<void> _retryLoadingFavorites() async {
    setState(() {
      _favoritesLoading = true;
    });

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
                  onPressed: () {
                    searchController.clear();

                    setState(() {
                      searchText = '';
                    });
                  },
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onChanged: (value) {
                setState(() {
                  searchText = value.trim();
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

          Expanded(
            child: _favoritesLoading
                ? const Center(
                    child: CircularProgressIndicator(),
                  )
                : displayedHadiths.isEmpty
                    ? Center(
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
                                favoritesOnly && favorites.isEmpty
                                    ? 'لم تضف أي أحاديث للمفضلة بعد.'
                                    : 'لا توجد أحاديث مطابقة للبحث.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextButton(
                                onPressed: _retryLoadingFavorites,
                                child: const Text('إعادة تحميل المفضلة'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: displayedHadiths.length,
                        itemBuilder: (context, index) {
                          final hadith = displayedHadiths[index];

                          final id = hadith['id']!;
                          final text = hadith['text']!;
                          final isFavorite = favorites.contains(id);

                          return Card(
                            margin: const EdgeInsets.only(
                              bottom: 16,
                            ),
                            elevation: 2,
                            child: Padding(
                              padding: const EdgeInsets.all(18),
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.stretch,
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
                                          color: isFavorite
                                              ? Colors.red
                                              : Colors.grey,
                                        ),
                                        onPressed: () {
                                          unawaited(
                                            toggleFavorite(id),
                                          );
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
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
