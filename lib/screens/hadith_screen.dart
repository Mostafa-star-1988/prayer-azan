
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HadithScreen extends StatefulWidget {
  const HadithScreen({super.key});

  @override
  State<HadithScreen> createState() => _HadithScreenState();
}

class _HadithScreenState extends State<HadithScreen> {
  static const Color mainGreen = Color(0xFF10533F);

  final TextEditingController searchController =
      TextEditingController();

  String searchText = '';
  String selectedCategory = 'الكل';
  bool favoritesOnly = false;

  Set<String> favorites = {};

  final List<Map<String, String>> hadiths = [
    {
      'text': 'إنما الأعمال بالنيات، وإنما لكل امرئ ما نوى.',
      'source': 'صحيح البخاري وصحيح مسلم',
      'category': 'الإيمان',
    },
    {
      'text': 'لا يؤمن أحدكم حتى يحب لأخيه ما يحب لنفسه.',
      'source': 'صحيح البخاري وصحيح مسلم',
      'category': 'الأخلاق',
    },
    {
      'text':
          'من كان يؤمن بالله واليوم الآخر فليقل خيرًا أو ليصمت.',
      'source': 'صحيح البخاري وصحيح مسلم',
      'category': 'الأخلاق',
    },
    {
      'text': 'الكلمة الطيبة صدقة.',
      'source': 'صحيح البخاري وصحيح مسلم',
      'category': 'الأخلاق',
    },
    {
      'text': 'الدين النصيحة.',
      'source': 'صحيح مسلم',
      'category': 'الإيمان',
    },
    {
      'text':
          'المسلم من سلم المسلمون من لسانه ويده.',
      'source': 'صحيح البخاري وصحيح مسلم',
      'category': 'الأخلاق',
    },
    {
      'text':
          'يسروا ولا تعسروا، وبشروا ولا تنفروا.',
      'source': 'صحيح البخاري وصحيح مسلم',
      'category': 'الأخلاق',
    },
    {
      'text':
          'الطهور شطر الإيمان.',
      'source': 'صحيح مسلم',
      'category': 'العبادات',
    },
    {
      'text':
          'من لا يرحم لا يُرحم.',
      'source': 'صحيح البخاري وصحيح مسلم',
      'category': 'الأخلاق',
    },
    {
      'text':
          'إن الله جميل يحب الجمال.',
      'source': 'صحيح مسلم',
      'category': 'الأخلاق',
    },
    {
      'text':
          'خيركم من تعلم القرآن وعلمه.',
      'source': 'صحيح البخاري',
      'category': 'القرآن',
    },
    {
      'text':
          'من سلك طريقًا يلتمس فيه علمًا سهل الله له به طريقًا إلى الجنة.',
      'source': 'صحيح مسلم',
      'category': 'العلم',
    },
  ];

  @override
  void initState() {
    super.initState();
    loadFavorites();
  }

  Future<void> loadFavorites() async {
    final prefs = await SharedPreferences.getInstance();

    if (!mounted) return;

    setState(() {
      favorites = prefs.getStringList('hadith_favorites')?.toSet() ?? {};
    });
  }

  Future<void> toggleFavorite(String text) async {
    setState(() {
      if (favorites.contains(text)) {
        favorites.remove(text);
      } else {
        favorites.add(text);
      }
    });

    final prefs = await SharedPreferences.getInstance();

    await prefs.setStringList(
      'hadith_favorites',
      favorites.toList(),
    );
  }

  List<String> get categories {
    return [
      'الكل',
      ...hadiths.map((h) => h['category']!).toSet(),
    ];
  }

  List<Map<String, String>> get filteredHadiths {
    return hadiths.where((hadith) {
      final matchesSearch =
          hadith['text']!.contains(searchText) ||
          hadith['source']!.contains(searchText);

      final matchesCategory =
          selectedCategory == 'الكل' ||
          hadith['category'] == selectedCategory;

      final matchesFavorite =
          !favoritesOnly ||
          favorites.contains(hadith['text']);

      return matchesSearch &&
          matchesCategory &&
          matchesFavorite;
    }).toList();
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
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: Text(category),
                    selected: selected,
                    selectedColor: const Color(0xFFE7F1EB),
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
            child: displayedHadiths.isEmpty
                ? const Center(
                    child: Text(
                      'لا توجد أحاديث مطابقة للبحث',
                      style: TextStyle(fontSize: 16),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: displayedHadiths.length,
                    itemBuilder: (context, index) {
                      final hadith = displayedHadiths[index];
                      final text = hadith['text']!;
                      final isFavorite = favorites.contains(text);

                      return Card(
                        margin: const EdgeInsets.only(bottom: 16),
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
                                    tooltip: 'إضافة للمفضلة',
                                    icon: Icon(
                                      isFavorite
                                          ? Icons.favorite
                                          : Icons.favorite_border,
                                      color: isFavorite
                                          ? Colors.red
                                          : Colors.grey,
                                    ),
                                    onPressed: () =>
                                        toggleFavorite(text),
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
