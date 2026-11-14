
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:adhan/adhan.dart';
import 'package:audioplayers/audioplayers.dart';

void main() {
  runApp(const PrayerAzanApp());
}

const Color mainGreen = Color(0xFF10533F);
const Color accentGreen = Color(0xFF146B50);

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
        colorScheme: ColorScheme.fromSeed(seedColor: accentGreen),
        scaffoldBackgroundColor: const Color(0xFFF5F7F4),
      ),
      home: const HomeScreen(),
    );
  }
}

// ======================================================
// HOME SCREEN
// ======================================================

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

  Timer? prayerTimer;
  String nextPrayerName = '';
  DateTime? nextPrayerTime;
  String remainingTime = '';

  @override
  void initState() {
    super.initState();
    updateNextPrayer();
    getCurrentLocation();

    prayerTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) {
        if (!mounted) return;
        setState(updateNextPrayer);
      },
    );
  }

  @override
  void dispose() {
    prayerTimer?.cancel();
    super.dispose();
  }

  PrayerTimes getPrayerTimes([DateTime? date]) {
    final selectedDate = date ?? DateTime.now();
    final params = CalculationMethod.egyptian.getParameters();
    params.madhab = Madhab.shafi;

    return PrayerTimes(
      coordinates,
      DateComponents.from(selectedDate),
      params,
    );
  }

  void updateNextPrayer() {
    final now = DateTime.now();
    final today = getPrayerTimes(now);

    final prayers = <Map<String, dynamic>>[
      {'name': 'الفجر', 'time': today.fajr},
      {'name': 'الظهر', 'time': today.dhuhr},
      {'name': 'العصر', 'time': today.asr},
      {'name': 'المغرب', 'time': today.maghrib},
      {'name': 'العشاء', 'time': today.isha},
    ];

    Map<String, dynamic>? next;

    for (final prayer in prayers) {
      final time = prayer['time'] as DateTime;
      if (time.isAfter(now)) {
        next = prayer;
        break;
      }
    }

    if (next == null) {
      final tomorrow = getPrayerTimes(
        now.add(const Duration(days: 1)),
      );
      next = {'name': 'الفجر', 'time': tomorrow.fajr};
    }

    nextPrayerName = next['name'] as String;
    nextPrayerTime = next['time'] as DateTime;

    final difference = nextPrayerTime!.difference(now);

    final hours = difference.inHours;
    final minutes = difference.inMinutes.remainder(60);
    final seconds = difference.inSeconds.remainder(60);

    remainingTime =
        '${hours.toString().padLeft(2, '0')}:'
        '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  String formatTime(DateTime time) {
    final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.hour >= 12 ? 'م' : 'ص';
    return '$hour:$minute $period';
  }

  Future<void> getCurrentLocation() async {
    if (isLoadingLocation) return;

    setState(() => isLoadingLocation = true);

    try {
      final serviceEnabled =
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
        throw Exception('لم يتم السماح باستخدام الموقع');
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      if (!mounted) return;

      setState(() {
        coordinates = Coordinates(
          position.latitude,
          position.longitude,
        );
        locationLabel = 'موقعك الحالي';
        isLoadingLocation = false;
        updateNextPrayer();
      });
    } catch (error) {
      if (!mounted) return;

      setState(() => isLoadingLocation = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تحديد الموقع: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: IndexedStack(
          index: selectedIndex,
          children: [
            buildHome(),
            const QuranScreen(),
            const AdhkarScreen(),
            const SectionScreen(
              title: 'الإعدادات',
              icon: Icons.settings,
            ),
          ],
        ),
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
              selectedIcon: Icon(Icons.menu_book),
              label: 'القرآن',
            ),
            NavigationDestination(
              icon: Icon(Icons.auto_awesome_outlined),
              selectedIcon: Icon(Icons.auto_awesome),
              label: 'الأذكار',
            ),
            NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon: Icon(Icons.settings),
              label: 'الإعدادات',
            ),
          ],
        ),
      ),
    );
  }

  Widget buildHome() {
    final prayerTimes = getPrayerTimes();

    final prayerList = <Map<String, dynamic>>[
      {'name': 'الفجر', 'time': prayerTimes.fajr, 'icon': Icons.wb_twilight},
      {'name': 'الشروق', 'time': prayerTimes.sunrise, 'icon': Icons.wb_sunny_outlined},
      {'name': 'الظهر', 'time': prayerTimes.dhuhr, 'icon': Icons.wb_sunny},
      {'name': 'العصر', 'time': prayerTimes.asr, 'icon': Icons.sunny},
      {'name': 'المغرب', 'time': prayerTimes.maghrib, 'icon': Icons.wb_twilight},
      {'name': 'العشاء', 'time': prayerTimes.isha, 'icon': Icons.nights_stay},
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'PRAYER AZAN',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: mainGreen,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: getCurrentLocation,
            icon: const Icon(Icons.my_location),
            tooltip: 'تحديث الموقع',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: getCurrentLocation,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: mainGreen,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(Icons.location_on, color: Colors.white),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          locationLabel,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      if (isLoadingLocation)
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'الصلاة القادمة',
                    style: TextStyle(color: Colors.white70, fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    nextPrayerName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    nextPrayerTime == null
                        ? '--:--'
                        : formatTime(nextPrayerTime!),
                    style: const TextStyle(
                      color: Color(0xFFE8D5A5),
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'الوقت المتبقي',
                    style: TextStyle(color: Colors.white70),
                  ),
                  Text(
                    remainingTime,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 27,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            const Text(
              'مواقيت الصلاة اليوم',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.bold,
                color: mainGreen,
              ),
            ),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: prayerList.length,
              gridDelegate:
                  const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 2.15,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
              ),
              itemBuilder: (context, index) {
                final prayer = prayerList[index];
                final time = prayer['time'] as DateTime;

                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE4EBE5)),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        prayer['icon'] as IconData,
                        color: accentGreen,
                        size: 25,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              prayer['name'] as String,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              formatTime(time),
                              style: const TextStyle(color: accentGreen),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 22),
            const Text(
              'الخدمات الإسلامية',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.bold,
                color: mainGreen,
              ),
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.45,
              children: [
                serviceCard('القرآن الكريم', Icons.menu_book,
                    () => openSection('القرآن الكريم')),
                serviceCard('الأذان', Icons.volume_up,
                    () => openSection('الأذان')),
                serviceCard('الأذكار والسبحة', Icons.auto_awesome,
                    () => openSection('الأذكار')),
                serviceCard('اتجاه القبلة', Icons.explore,
                    () => openSection('القبلة')),
                serviceCard('الأحاديث', Icons.library_books,
                    () => openSection('الأحاديث')),
                serviceCard('السبحة', Icons.touch_app,
                    () => openSection('السبحة')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget serviceCard(String title, IconData icon, VoidCallback onTap) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE4EBE5)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 35, color: accentGreen),
            const SizedBox(height: 9),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  void openSection(String section) {
    Widget page;

    switch (section) {
      case 'القرآن الكريم':
        page = const QuranScreen();
        break;
      case 'الأذان':
        page = const AdhanScreen();
        break;
      case 'الأذكار':
      case 'السبحة':
        page = const AdhkarScreen();
        break;
      case 'القبلة':
        page = QiblaScreen(coordinates: coordinates);
        break;
      case 'الأحاديث':
        page = const SectionScreen(
          title: 'الأحاديث',
          icon: Icons.library_books,
        );
        break;
      default:
        page = SectionScreen(title: section, icon: Icons.info_outline);
    }

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => page),
    );
  }
}

// ======================================================
// QIBLA
// ======================================================

class QiblaScreen extends StatelessWidget {
  final Coordinates coordinates;

  const QiblaScreen({super.key, required this.coordinates});

  double get qiblaDirection {
    const kaabaLat = 21.4225;
    const kaabaLon = 39.8262;

    final lat1 = coordinates.latitude * pi / 180;
    final lat2 = kaabaLat * pi / 180;
    final deltaLon = (kaabaLon - coordinates.longitude) * pi / 180;

    final y = sin(deltaLon);
    final x = cos(lat1) * tan(lat2) - sin(lat1) * cos(deltaLon);

    return (atan2(y, x) * 180 / pi + 360) % 360;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('اتجاه القبلة')),
      body: Center(
        child: StreamBuilder<CompassEvent>(
          stream: FlutterCompass.events,
          builder: (context, snapshot) {
            final heading = snapshot.data?.heading;

            if (heading == null) {
              return const Text('البوصلة غير متاحة على هذا الجهاز');
            }

            final direction = (qiblaDirection - heading) * pi / 180;

            return Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  'اتجاه القبلة',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 30),
                Transform.rotate(
                  angle: -heading * pi / 180,
                  child: const Icon(
                    Icons.navigation,
                    size: 150,
                    color: mainGreen,
                  ),
                ),
                const SizedBox(height: 30),
                Text(
                  '${qiblaDirection.toStringAsFixed(1)}°',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                Transform.rotate(
                  angle: direction,
                  child: const Icon(
                    Icons.explore,
                    size: 70,
                    color: accentGreen,
                  ),
                ),
                const SizedBox(height: 12),
                const Text('حرّك الهاتف حتى يشير السهم إلى القبلة'),
              ],
            );
          },
        ),
      ),
    );
  }
}

// ======================================================
// QURAN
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

  @override
  void initState() {
    super.initState();
    loadSurahs();
  }

  Future<void> loadSurahs() async {
    try {
      final response = await http.get(
        Uri.parse('https://api.alquran.cloud/v1/surah'),
      );

      if (response.statusCode != 200) {
        throw Exception('تعذر تحميل قائمة السور');
      }

      final data = jsonDecode(response.body);
      if (!mounted) return;

      setState(() {
        surahs = data['data'] as List<dynamic>;
        loading = false;
        error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('القرآن الكريم')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(error!),
                      ElevatedButton(
                        onPressed: () {
                          setState(() => loading = true);
                          loadSurahs();
                        },
                        child: const Text('إعادة المحاولة'),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  itemCount: surahs.length,
                  itemBuilder: (context, index) {
                    final surah = surahs[index];

                    return Card(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: mainGreen,
                          foregroundColor: Colors.white,
                          child: Text('${surah['number']}'),
                        ),
                        title: Text(
                          surah['name'],
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Text(
                          '${surah['englishName']} • ${surah['numberOfAyahs']} آية',
                        ),
                        trailing: const Icon(Icons.arrow_forward_ios),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => QuranReaderScreen(
                                surahNumber: surah['number'] as int,
                                surahName: surah['name'] as String,
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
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
  final AudioPlayer player = AudioPlayer();

  List<dynamic> ayahs = [];
  bool loading = true;
  String? error;
  String edition = 'ar.alafasy';

  final Map<String, String> reciters = {
    'مشاري العفاسي': 'ar.alafasy',
    'محمود خليل الحصري': 'ar.husary',
    'عبد الباسط عبد الصمد': 'ar.abdulbasitmurattal',
  };

  @override
  void initState() {
    super.initState();
    loadSurah();
  }

  Future<void> loadSurah() async {
    setState(() {
      loading = true;
      error = null;
    });

    try {
      final response = await http.get(
        Uri.parse(
          'https://api.alquran.cloud/v1/surah/${widget.surahNumber}/$edition',
        ),
      );

      if (response.statusCode != 200) {
        throw Exception('تعذر تحميل السورة');
      }

      final data = jsonDecode(response.body);

      if (!mounted) return;

      setState(() {
        ayahs = data['data']['ayahs'] as List<dynamic>;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        error = e.toString();
      });
    }
  }

  Future<void> playAyah(String url) async {
    try {
      await player.stop();
      await player.play(UrlSource(url));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تشغيل التلاوة: $e')),
      );
    }
  }

  @override
  void dispose() {
    player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.surahName)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: DropdownButtonFormField<String>(
              value: edition,
              decoration: const InputDecoration(
                labelText: 'اختر القارئ',
                border: OutlineInputBorder(),
              ),
              items: reciters.entries.map((entry) {
                return DropdownMenuItem(
                  value: entry.value,
                  child: Text(entry.key),
                );
              }).toList(),
              onChanged: (value) {
                if (value == null) return;
                setState(() => edition = value);
                loadSurah();
              },
            ),
          ),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : error != null
                    ? Center(child: Text(error!))
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: ayahs.length,
                        itemBuilder: (context, index) {
                          final ayah = ayahs[index];

                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    ayah['text'] as String,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 23,
                                      height: 2,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text('آية ${ayah['numberInSurah']}'),
                                      IconButton(
                                        onPressed: () {
                                          final audio = ayah['audio'];
                                          if (audio is String) {
                                            playAyah(audio);
                                          }
                                        },
                                        icon: const Icon(
                                          Icons.play_circle_fill,
                                          color: mainGreen,
                                          size: 32,
                                        ),
                                      ),
                                    ],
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

// ======================================================
// ADHKAR AND TASBIH
// ======================================================

class AdhkarScreen extends StatefulWidget {
  const AdhkarScreen({super.key});

  @override
  State<AdhkarScreen> createState() => _AdhkarScreenState();
}

class _AdhkarScreenState extends State<AdhkarScreen> {
  int count = 0;
  int target = 33;

  String selectedCategory = 'أذكار الصباح';

  final Map<String, List<String>> adhkar = {
    'أذكار الصباح': [
      'أصبحنا وأصبح الملك لله والحمد لله',
      'اللهم بك أصبحنا وبك أمسينا وبك نحيا وبك نموت وإليك النشور',
      'سبحان الله وبحمده',
      'أستغفر الله العظيم وأتوب إليه',
    ],
    'أذكار المساء': [
      'أمسينا وأمسى الملك لله والحمد لله',
      'اللهم بك أمسينا وبك أصبحنا وبك نحيا وبك نموت وإليك المصير',
      'سبحان الله وبحمده',
      'أستغفر الله العظيم وأتوب إليه',
    ],
    'أذكار بعد الصلاة': [
      'أستغفر الله',
      'اللهم أنت السلام ومنك السلام تباركت يا ذا الجلال والإكرام',
      'سبحان الله',
      'الحمد لله',
      'الله أكبر',
    ],
    'أذكار النوم': [
      'باسمك اللهم أموت وأحيا',
      'اللهم قني عذابك يوم تبعث عبادك',
    ],
  };

  @override
  void initState() {
    super.initState();
    loadCount();
  }

  Future<void> loadCount() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => count = prefs.getInt('tasbih_count') ?? 0);
  }

  Future<void> saveCount() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('tasbih_count', count);
  }

  void increment() {
    setState(() => count++);
    saveCount();
  }

  void reset() {
    setState(() => count = 0);
    saveCount();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الأذكار والسبحة')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<String>(
            value: selectedCategory,
            decoration: const InputDecoration(
              labelText: 'اختر قسم الأذكار',
              border: OutlineInputBorder(),
            ),
            items: adhkar.keys.map((category) {
              return DropdownMenuItem(
                value: category,
                child: Text(category),
              );
            }).toList(),
            onChanged: (value) {
              if (value == null) return;
              setState(() => selectedCategory = value);
            },
          ),
          const SizedBox(height: 15),
          ...adhkar[selectedCategory]!.map(
            (text) => Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 19, height: 1.8),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Card(
            color: const Color(0xFFE7F1EB),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const Text(
                    'السبحة الإلكترونية',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: mainGreen,
                    ),
                  ),
                  const SizedBox(height: 15),
                  Text(
                    '$count',
                    style: const TextStyle(
                      fontSize: 48,
                      fontWeight: FontWeight.bold,
                      color: mainGreen,
                    ),
                  ),
                  Text('الهدف: $target'),
                  const SizedBox(height: 15),
                  ElevatedButton(
                    onPressed: increment,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: mainGreen,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(150, 55),
                    ),
                    child: const Text(
                      'تسبيح',
                      style: TextStyle(fontSize: 20),
                    ),
                  ),
                  TextButton(
                    onPressed: reset,
                    child: const Text('إعادة التصفير'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ======================================================
// ADHAN AUDIO
// ======================================================

class AdhanScreen extends StatefulWidget {
  const AdhanScreen({super.key});

  @override
  State<AdhanScreen> createState() => _AdhanScreenState();
}

class _AdhanScreenState extends State<AdhanScreen> {
  final AudioPlayer audioPlayer = AudioPlayer();

  int selectedVoice = 0;
  bool isPlaying = false;

  final List<Map<String, String>> voices = [
    {
      'name': 'الأذان المصري الأول',
      'file': 'adhan_mohamed_refaat1.mp3',
    },
    {
      'name': 'الأذان المصري الثاني',
      'file': 'adhan_mohamed_refaat2.mp3',
    },
  ];

  Future<void> playAdhan() async {
    try {
      await audioPlayer.stop();

      await audioPlayer.play(
        AssetSource('audio/${voices[selectedVoice]['file']}'),
      );

      if (!mounted) return;
      setState(() => isPlaying = true);

      audioPlayer.onPlayerComplete.listen((_) {
        if (mounted) {
          setState(() => isPlaying = false);
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => isPlaying = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تشغيل الأذان: $e')),
      );
    }
  }

  Future<void> stopAdhan() async {
    await audioPlayer.stop();
    if (!mounted) return;
    setState(() => isPlaying = false);
  }

  @override
  void dispose() {
    audioPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الأذان')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Icon(
            Icons.mosque,
            size: 90,
            color: mainGreen,
          ),
          const SizedBox(height: 15),
          const Text(
            'اختر صوت الأذان',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 20),
          ...List.generate(voices.length, (index) {
            return Card(
              child: RadioListTile<int>(
                value: index,
                groupValue: selectedVoice,
                title: Text(voices[index]['name']!),
                activeColor: mainGreen,
                onChanged: (value) async {
                  if (value == null) return;
                  await stopAdhan();
                  setState(() => selectedVoice = value);
                },
              ),
            );
          }),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: isPlaying ? stopAdhan : playAdhan,
            icon: Icon(isPlaying ? Icons.stop : Icons.play_arrow),
            label: Text(isPlaying ? 'إيقاف الأذان' : 'تشغيل الأذان'),
            style: ElevatedButton.styleFrom(
              backgroundColor: mainGreen,
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 55),
            ),
          ),
        ],
      ),
    );
  }
}

// ======================================================
// GENERAL SECTION
// ======================================================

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
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 80, color: mainGreen),
            const SizedBox(height: 15),
            Text(
              title,
              style: const TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            const Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'هذا القسم يحتاج إلى إضافة محتوى ومصدر موثوق قبل تفعيله.',
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
