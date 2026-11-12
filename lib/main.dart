import 'package:geolocator/geolocator.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:adhan/adhan.dart';
import 'package:audioplayers/audioplayers.dart';

void main() {
  runApp(const PrayerAzanApp());
}

class PrayerAzanApp extends StatelessWidget {
  const PrayerAzanApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'PRAYER AZAN',
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Roboto',
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF146B50),
        ),
        scaffoldBackgroundColor: const Color(0xFFF5F7F4),
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int selectedIndex = 0;

  Coordinates coordinates = Coordinates(30.0444, 31.2357);

String locationLabel = 'القاهرة - مصر';
bool isLoadingLocation = false;

@override
void initState() {
  super.initState();
  getCurrentLocation();
}

Future<void> getCurrentLocation() async {
  setState(() => isLoadingLocation = true);

  try {
    bool serviceEnabled =
        await Geolocator.isLocationServiceEnabled();

    if (!serviceEnabled) {
      throw Exception('خدمة الموقع غير مفعلة');
    }

    LocationPermission permission =
        await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception('إذن الوصول للموقع غير متاح');
    }

    final position = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );

    if (!mounted) return;

    setState(() {
      coordinates = Coordinates(
        position.latitude,
        position.longitude,
      );

      locationLabel = 'تم تحديد موقعك تلقائياً';
      isLoadingLocation = false;
    });
  } catch (e) {
    if (!mounted) return;

    setState(() {
      locationLabel = 'القاهرة - مصر (الموقع الافتراضي)';
      isLoadingLocation = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('تعذر تحديد الموقع: $e')),
    );
  }
}

  PrayerTimes getPrayerTimes() {
    final params = CalculationMethod.egyptian.getParameters();
    params.madhab = Madhab.shafi;

    return PrayerTimes.today(coordinates, params);
  }

  String formatTime(DateTime time) {
    final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.hour >= 12 ? 'م' : 'ص';

    return '$hour:$minute $period';
  }

  String getNextPrayer(PrayerTimes prayers) {
    final now = DateTime.now();

    final prayerList = [
      {'name': 'الفجر', 'time': prayers.fajr},
      {'name': 'الظهر', 'time': prayers.dhuhr},
      {'name': 'العصر', 'time': prayers.asr},
      {'name': 'المغرب', 'time': prayers.maghrib},
      {'name': 'العشاء', 'time': prayers.isha},
    ];

    for (final prayer in prayerList) {
      final time = prayer['time'] as DateTime;
      if (time.isAfter(now)) {
        return prayer['name'] as String;
      }
    }

    return 'الفجر';
  }

  @override
  Widget build(BuildContext context) {
    final prayers = getPrayerTimes();

    final pages = [
      buildHome(prayers),
      const QuranScreen(),
      const AdhkarScreen(),
      const SectionScreen(title: 'الإعدادات', icon: Icons.settings),
    ];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: SafeArea(child: pages[selectedIndex]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: selectedIndex,
          onDestinationSelected: (index) {
            setState(() => selectedIndex = index);
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'الرئيسية',
            ),
            NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              label: 'القرآن',
            ),
            NavigationDestination(
              icon: Icon(Icons.favorite_border),
              label: 'الأذكار',
            ),
            NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              label: 'الإعدادات',
            ),
          ],
        ),
      ),
    );
  }

  Widget buildHome(PrayerTimes prayers) {
    final prayerItems = [
      {'name': 'الفجر', 'time': prayers.fajr, 'icon': Icons.nightlight_round},
      {'name': 'الشروق', 'time': prayers.sunrise, 'icon': Icons.wb_sunny_outlined},
      {'name': 'الظهر', 'time': prayers.dhuhr, 'icon': Icons.wb_sunny},
      {'name': 'العصر', 'time': prayers.asr, 'icon': Icons.sunny_snowing},
      {'name': 'المغرب', 'time': prayers.maghrib, 'icon': Icons.wb_twilight},
      {'name': 'العشاء', 'time': prayers.isha, 'icon': Icons.dark_mode},
    ];

    
return CustomScrollView(
  slivers: [
    SliverToBoxAdapter(
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        decoration: const BoxDecoration(
          color: Color(0xFF10533F),
          borderRadius: BorderRadius.vertical(
            bottom: Radius.circular(30),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.mosque,
                  color: Color(0xFFE8D5A5),
                  size: 30,
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'PRAYER AZAN',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () {
                    setState(() => selectedIndex = 3);
                  },
                  icon: const Icon(
                    Icons.settings,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Center(
              child: Column(
                children: [
                  const Text(
                    'السلام عليكم',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 27,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    locationLabel,
                    style: const TextStyle(
                      color: Color(0xFFD5E8DE),
                      fontSize: 15,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: isLoadingLocation
                        ? null
                        : getCurrentLocation,
                    icon: isLoadingLocation
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(
                            Icons.my_location,
                            color: Colors.white,
                          ),
                    label: const Text(
                      'تحديث الموقع',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 25),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white24),
              ),
              child: Column(
                children: [
                  Text(
                    getNextPrayer(prayers),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 29,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'نسأل الله أن يتقبل صلاتكم',
                    style: TextStyle(
                      color: Color(0xFFD5E8DE),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),

   

    
    SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 24, 18, 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'مواقيت الصلاة',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              'اليوم',
              style: TextStyle(
                color: Colors.green.shade800,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    ),

        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          sliver: SliverGrid(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final prayer = prayerItems[index];

                return Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(
                      color: const Color(0xFFE6EDE7),
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        prayer['icon'] as IconData,
                        color: const Color(0xFF167453),
                        size: 27,
                      ),
                      const SizedBox(height: 9),
                      Text(
                        prayer['name'] as String,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        formatTime(prayer['time'] as DateTime),
                        style: const TextStyle(
                          fontSize: 14,
                          color: Color(0xFF66736A),
                        ),
                      ),
                    ],
                  ),
                );
              },
              childCount: prayerItems.length,
            ),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.05,
            ),
          ),
        ),

        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 25, 18, 12),
            child: const Text(
              'الخدمات الإسلامية',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),

        SliverPadding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 25),
          sliver: SliverGrid(
            delegate: SliverChildListDelegate([
              serviceCard(
                'القرآن الكريم',
                'المصحف والتلاوات',
                Icons.menu_book,
                () => openSection('القرآن الكريم', Icons.menu_book),
              ),
              serviceCard(
                'الأذان',
                'أصوات المؤذنين',
                Icons.volume_up,
                () => openSection('الأذان', Icons.volume_up),
              ),
              serviceCard(
                'الأذكار',
                'أذكار المسلم',
                Icons.favorite,
                () => openSection('الأذكار', Icons.favorite),
              ),
              serviceCard(
                'الأحاديث',
                'السنة النبوية',
                Icons.auto_stories,
                () => openSection('الأحاديث', Icons.auto_stories),
              ),
              serviceCard(
                'القبلة',
                'اتجاه الكعبة',
                Icons.explore,
                () => openSection('القبلة', Icons.explore),
              ),
              serviceCard(
                'السبحة',
                'عداد التسبيح',
                Icons.countertops,
                () => openSection('السبحة', Icons.countertops),
              ),
            ]),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.55,
            ),
          ),
        ),
      ],
    );
  }

  Widget serviceCard(
    String title,
    String subtitle,
    IconData icon,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(17),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(
            color: const Color(0xFFE6EDE7),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 43,
              height: 43,
              decoration: BoxDecoration(
                color: const Color(0xFFE8F3EC),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                icon,
                color: const Color(0xFF146B50),
                size: 24,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: Colors.grey,
                      fontSize: 11,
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




  void openSection(String title, IconData icon) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) {
          if (title == 'الأذان') {
            return const AdhanScreen();
          }
          if (title == 'القرآن الكريم') {
            return const QuranScreen();
          }
          if (title == 'الأذكار' || title == 'السبحة') {
            return const AdhkarScreen();
          }

          return SectionScreen(
            title: title,
            icon: icon,
          );
        },
      ),
    );
  }
}


// =========================
// القرآن الكريم
// يعتمد عرض النص على Al Quran Cloud API
// ويحتاج اتصالاً بالإنترنت لجلب السور والتلاوات.
// =========================

class QuranScreen extends StatefulWidget {
  const QuranScreen({super.key});

  @override
  State<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends State<QuranScreen> {
  late Future<List<dynamic>> surahsFuture;
  String searchText = '';

  @override
  void initState() {
    super.initState();
    surahsFuture = loadSurahs();
  }

  Future<List<dynamic>> loadSurahs() async {
    final response = await http.get(
      Uri.parse('https://api.alquran.cloud/v1/surah'),
    );
    if (response.statusCode != 200) {
      throw Exception('تعذر تحميل فهرس القرآن');
    }
    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    return decoded['data'] as List<dynamic>;
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('القرآن الكريم'),
          backgroundColor: const Color(0xFF10533F),
          foregroundColor: Colors.white,
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: TextField(
                textDirection: TextDirection.rtl,
                decoration: InputDecoration(
                  hintText: 'ابحث باسم السورة أو رقمها',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(15),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: (value) {
                  setState(() => searchText = value.trim());
                },
              ),
            ),
            Expanded(
              child: FutureBuilder<List<dynamic>>(
                future: surahsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return _QuranError(
                      message: 'تعذر تحميل السور. تأكد من اتصال الإنترنت.',
                      onRetry: () {
                        setState(() => surahsFuture = loadSurahs());
                      },
                    );
                  }

                  final surahs = snapshot.data ?? [];
                  final filtered = surahs.where((item) {
                    final surah = item as Map<String, dynamic>;
                    final name = (surah['name'] ?? '').toString();
                    final number = (surah['number'] ?? '').toString();
                    return name.contains(searchText) ||
                        number.contains(searchText);
                  }).toList();

                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: 7),
                    itemBuilder: (context, index) {
                      final surah =
                          filtered[index] as Map<String, dynamic>;
                      final number = surah['number'] as int;
                      return Card(
                        elevation: 0,
                        color: Colors.white,
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: const Color(0xFFE8F3EC),
                            child: Text(
                              '$number',
                              style: const TextStyle(
                                color: Color(0xFF146B50),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          title: Text(
                            surah['name'].toString(),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          subtitle: Text(
                            '${surah['numberOfAyahs']} آية • '
                            '${surah['revelationType'] == 'Meccan' ? 'مكية' : 'مدنية'}',
                          ),
                          trailing: const Icon(
                            Icons.arrow_back_ios_new,
                            size: 17,
                          ),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => QuranReaderScreen(
                                  surahNumber: number,
                                  surahName: surah['name'].toString(),
                                ),
                              ),
                            );
                          },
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
    );
  }
}

class QuranReaderScreen extends StatefulWidget {
  final int surahNumber;
  final String surahName;

  const QuranReaderScreen({
    super.key,
    required this.surahNumber,
    required this.surahName,
  });

  @override
  State<QuranReaderScreen> createState() => _QuranReaderScreenState();
}

class _QuranReaderScreenState extends State<QuranReaderScreen> {
  late Future<List<dynamic>> ayahsFuture;
  late final AudioPlayer player;
  bool isPlaying = false;
  String selectedReciter = 'ar.husary';

  final Map<String, String> reciters = const {
    'محمود خليل الحصري': 'ar.husary',
    'عبد الباسط عبد الصمد': 'ar.abdulbasitmurattal',
    'مشاري العفاسي': 'ar.alafasy',
  };

  @override
  void initState() {
    super.initState();
    player = AudioPlayer();
    ayahsFuture = loadAyahs();
    player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => isPlaying = false);
    });
  }

  Future<List<dynamic>> loadAyahs() async {
    final response = await http.get(
      Uri.parse(
        'https://api.alquran.cloud/v1/surah/${widget.surahNumber}/quran-uthmani',
      ),
    );
    if (response.statusCode != 200) {
      throw Exception('تعذر تحميل آيات السورة');
    }
    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final data = decoded['data'] as Map<String, dynamic>;
    return data['ayahs'] as List<dynamic>;
  }

  Future<void> playSurah() async {
    try {
      await player.stop();
      final url = 'https://cdn.islamic.network/quran/audio-surah/128/'
          '$selectedReciter/${widget.surahNumber}.mp3';
      await player.play(UrlSource(url));
      if (mounted) setState(() => isPlaying = true);
    } catch (error) {
      if (!mounted) return;
      setState(() => isPlaying = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تشغيل التلاوة: $error')),
      );
    }
  }

  Future<void> stopSurah() async {
    await player.stop();
    if (mounted) setState(() => isPlaying = false);
  }

  @override
  void dispose() {
    player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.surahName),
          backgroundColor: const Color(0xFF10533F),
          foregroundColor: Colors.white,
        ),
        body: Column(
          children: [
            Container(
              width: double.infinity,
              margin: const EdgeInsets.all(12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F3EC),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Column(
                children: [
                  const Text(
                    'رواية حفص عن عاصم',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF10533F),
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: selectedReciter,
                    decoration: const InputDecoration(
                      labelText: 'اختر القارئ',
                      border: OutlineInputBorder(),
                      filled: true,
                      fillColor: Colors.white,
                    ),
                    items: reciters.entries.map((entry) {
                      return DropdownMenuItem<String>(
                        value: entry.value,
                        child: Text(entry.key),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => selectedReciter = value);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF10533F),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: isPlaying ? stopSurah : playSurah,
                      icon: Icon(
                        isPlaying ? Icons.stop : Icons.play_arrow,
                      ),
                      label: Text(
                        isPlaying ? 'إيقاف التلاوة' : 'استمع إلى السورة كاملة',
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: FutureBuilder<List<dynamic>>(
                future: ayahsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return _QuranError(
                      message: 'تعذر تحميل نص السورة.',
                      onRetry: () {
                        setState(() => ayahsFuture = loadAyahs());
                      },
                    );
                  }
                  final ayahs = snapshot.data ?? [];
                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(18, 5, 18, 25),
                    itemCount: ayahs.length,
                    itemBuilder: (context, index) {
                      final ayah = ayahs[index] as Map<String, dynamic>;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(15),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: const Color(0xFFE6EDE7),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              ayah['text'].toString(),
                              textAlign: TextAlign.justify,
                              style: const TextStyle(
                                fontSize: 23,
                                height: 2.0,
                                color: Color(0xFF26352D),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: CircleAvatar(
                                radius: 15,
                                backgroundColor:
                                    const Color(0xFFE8F3EC),
                                child: Text(
                                  '${ayah['numberInSurah']}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF10533F),
                                  ),
                                ),
                              ),
                            ),
                          ],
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
    );
  }
}

class _QuranError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _QuranError({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off, size: 45, color: Colors.grey),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: onRetry,
              child: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      ),
    );
  }
}

// =========================
// الأذكار والسبحة الإلكترونية
// الأذكار متاحة داخل التطبيق دون اتصال.
// =========================

class AdhkarScreen extends StatefulWidget {
  const AdhkarScreen({super.key});

  @override
  State<AdhkarScreen> createState() => _AdhkarScreenState();
}

class _AdhkarScreenState extends State<AdhkarScreen> {
  int tasbihCount = 0;
  int selectedTab = 0;
  final Map<String, int> counts = {};

  final List<Map<String, dynamic>> morning = const [
    {
      'text': 'أَصْبَحْنَا وَأَصْبَحَ الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ',
      'repeat': 1,
    },
    {
      'text': 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ',
      'repeat': 100,
    },
    {
      'text': 'أَسْتَغْفِرُ اللَّهَ وَأَتُوبُ إِلَيْهِ',
      'repeat': 100,
    },
    {
      'text': 'اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ',
      'repeat': 10,
    },
  ];

  final List<Map<String, dynamic>> evening = const [
    {
      'text': 'أَمْسَيْنَا وَأَمْسَى الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ',
      'repeat': 1,
    },
    {
      'text': 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ',
      'repeat': 100,
    },
    {
      'text': 'أَعُوذُ بِكَلِمَاتِ اللَّهِ التَّامَّاتِ مِنْ شَرِّ مَا خَلَقَ',
      'repeat': 3,
    },
    {
      'text': 'اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ',
      'repeat': 10,
    },
  ];

  final List<Map<String, dynamic>> afterPrayer = const [
    {
      'text': 'أَسْتَغْفِرُ اللَّهَ',
      'repeat': 3,
    },
    {
      'text': 'اللَّهُمَّ أَنْتَ السَّلَامُ وَمِنْكَ السَّلَامُ، تَبَارَكْتَ يَا ذَا الْجَلَالِ وَالْإِكْرَامِ',
      'repeat': 1,
    },
    {
      'text': 'سُبْحَانَ اللَّهِ',
      'repeat': 33,
    },
    {
      'text': 'الْحَمْدُ لِلَّهِ',
      'repeat': 33,
    },
    {
      'text': 'اللَّهُ أَكْبَرُ',
      'repeat': 33,
    },
  ];

  final List<Map<String, dynamic>> sleep = const [
    {
      'text': 'بِاسْمِكَ اللَّهُمَّ أَمُوتُ وَأَحْيَا',
      'repeat': 1,
    },
    {
      'text': 'سُبْحَانَ اللَّهِ',
      'repeat': 33,
    },
    {
      'text': 'الْحَمْدُ لِلَّهِ',
      'repeat': 33,
    },
    {
      'text': 'اللَّهُ أَكْبَرُ',
      'repeat': 34,
    },
  ];

  List<Map<String, dynamic>> get currentAzkar {
    switch (selectedTab) {
      case 0:
        return morning;
      case 1:
        return evening;
      case 2:
        return afterPrayer;
      default:
        return sleep;
    }
  }

  String get currentTitle {
    const titles = ['أذكار الصباح', 'أذكار المساء', 'بعد الصلاة', 'أذكار النوم'];
    return titles[selectedTab];
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('الأذكار والسبحة'),
          backgroundColor: const Color(0xFF10533F),
          foregroundColor: Colors.white,
        ),
        body: ListView(
          padding: const EdgeInsets.all(15),
          children: [
            Container(
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                color: const Color(0xFF10533F),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                children: [
                  const Text(
                    'السبحة الإلكترونية',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '$tasbihCount',
                    style: const TextStyle(
                      color: Color(0xFFE8D5A5),
                      fontSize: 43,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFE8D5A5),
                          foregroundColor: const Color(0xFF10533F),
                        ),
                        onPressed: () {
                          setState(() => tasbihCount++);
                        },
                        icon: const Icon(Icons.add),
                        label: const Text('تسبيح'),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white70),
                        ),
                        onPressed: () {
                          setState(() => tasbihCount = 0);
                        },
                        icon: const Icon(Icons.refresh),
                        label: const Text('تصفير'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'اختر قسم الأذكار',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: List.generate(4, (index) {
                const labels = ['الصباح', 'المساء', 'بعد الصلاة', 'النوم'];
                return ChoiceChip(
                  label: Text(labels[index]),
                  selected: selectedTab == index,
                  selectedColor: const Color(0xFFD6EBDD),
                  onSelected: (_) {
                    setState(() => selectedTab = index);
                  },
                );
              }),
            ),
            const SizedBox(height: 12),
            Text(
              currentTitle,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF10533F),
              ),
            ),
            const SizedBox(height: 8),
            ...currentAzkar.map((zekr) {
              final text = zekr['text'] as String;
              final target = zekr['repeat'] as int;
              final current = counts[text] ?? 0;
              final done = current >= target;
              return Card(
                elevation: 0,
                color: Colors.white,
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        text,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 19,
                          height: 1.8,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('التكرار: $current / $target'),
                          TextButton.icon(
                            onPressed: () {
                              setState(() => counts[text] = 0);
                            },
                            icon: const Icon(Icons.refresh, size: 17),
                            label: const Text('إعادة'),
                          ),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: done
                                  ? Colors.grey
                                  : const Color(0xFF146B50),
                              foregroundColor: Colors.white,
                            ),
                            onPressed: done
                                ? null
                                : () {
                                    setState(() {
                                      counts[text] = current + 1;
                                    });
                                  },
                            child: Text(done ? 'اكتمل' : 'تسبيح'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

// يجب أن يكون هذا الكلاس خارج HomeScreen

class SectionScreen extends StatelessWidget {
  final String title;
  final IconData icon;

  const SectionScreen({
    super.key,
    required this.title,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(title),
          backgroundColor: const Color(0xFF10533F),
          foregroundColor: Colors.white,
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 75,
                color: const Color(0xFF146B50),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'سيتم تجهيز هذه الخدمة في المرحلة القادمة',
                style: TextStyle(color: Colors.grey),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AdhanScreen extends StatefulWidget {
  const AdhanScreen({super.key});

  @override
  State<AdhanScreen> createState() => _AdhanScreenState();
}

class _AdhanScreenState extends State<AdhanScreen> {
  int selectedVoice = 0;
  late final AudioPlayer _audioPlayer;
  bool isPlaying = false;

  final List<Map<String, String>> voices = [
    {
      'name': 'الأذان المصري - محمد رفعت (الأول)',
      'description': 'التسجيل الأول',
      'file': 'adhan_mohamed_refaat1.mp3',
    },
    {
      'name': 'الأذان المصري - محمد رفعت (الثاني)',
      'description': 'التسجيل الثاني',
      'file': 'adhan_mohamed_refaat2.mp3',
    },
  ];

  @override
  void initState() {
    super.initState();
    _audioPlayer = AudioPlayer();

    _audioPlayer.onPlayerComplete.listen((event) {
      if (mounted) {
        setState(() => isPlaying = false);
      }
    });
  }

  Future<void> playSelectedVoice() async {
    try {
      await _audioPlayer.stop();

      final file = voices[selectedVoice]['file']!;

      await _audioPlayer.play(
        AssetSource('audio/$file'),
      );

      if (mounted) {
        setState(() => isPlaying = true);
      }
    } catch (e) {
      if (!mounted) return;

      setState(() => isPlaying = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تشغيل الأذان: $e')),
      );
    }
  }

  Future<void> stopAdhan() async {
    await _audioPlayer.stop();

    if (mounted) {
      setState(() => isPlaying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('الأذان واختيار المؤذن'),
          backgroundColor: const Color(0xFF10533F),
          foregroundColor: Colors.white,
        ),
        body: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            const Text(
              'اختر صوت الأذان المفضل لديك',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 20),
            ...List.generate(voices.length, (index) {
              final voice = voices[index];

              return Card(
                child: RadioListTile<int>(
                  value: index,
                  groupValue: selectedVoice,
                  title: Text(voice['name']!),
                  subtitle: Text(voice['description']!),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => selectedVoice = value);
                    }
                  },
                ),
              );
            }),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: isPlaying ? stopAdhan : playSelectedVoice,
              icon: Icon(
                isPlaying ? Icons.stop : Icons.play_arrow,
              ),
              label: Text(
                isPlaying ? 'إيقاف الأذان' : 'تشغيل الأذان',
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }
}
