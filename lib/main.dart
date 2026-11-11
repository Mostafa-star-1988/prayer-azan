
import 'package:flutter/material.dart';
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

  final Coordinates coordinates =
      Coordinates(30.0444, 31.2357);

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
      const SectionScreen(title: 'القرآن الكريم', icon: Icons.menu_book),
      const SectionScreen(title: 'الأذكار', icon: Icons.favorite),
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
                const Center(
                  child: Column(
                    children: [
                      Text(
                        'السلام عليكم',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 27,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 7),
                      Text(
                        'القاهرة - مصر',
                        style: TextStyle(
                          color: Color(0xFFD5E8DE),
                          fontSize: 15,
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
                    border: Border.all(
                      color: Colors.white24,
                    ),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        'الصلاة القادمة',
                        style: TextStyle(
                          color: Color(0xFFE8D5A5),
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 8),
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

          return SectionScreen(
            title: title,
            icon: icon,
          );
        },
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
    'name': 'الأذان المصري - محمد رفعت',
    'description': 'تسجيل الأذان',
    'file': 'adhan_mohamed_refaat1.mp3',
  },
];    'name': 'أذان هادئ',
      'description': 'تسجيل هادئ',
      'file': 'adhan_calm.mp3',
    },
    {
      'name': 'أذان الحرم المكي',
      'description': 'صوت الحرم المكي',
      'file': 'adhan_makkah.mp3',
    },
    {
      'name': 'أذان الحرم المدني',
      'description': 'صوت الحرم المدني',
      'file': 'adhan_madinah.mp3',
    },
  ];

  @override
  void initState() {
    super.initState();

    _audioPlayer = AudioPlayer();

    _audioPlayer.onPlayerComplete.listen((event) {
      if (mounted) {
        setState(() {
          isPlaying = false;
        });
      }
    });
  }

  Future<void> playSelectedVoice() async {
  final file = voices[selectedVoice]['file']!;

  try {
    await _audioPlayer.stop();

    if (mounted) {
      setState(() {
        isPlaying = false;
      });
    }

    await _audioPlayer.play(
      AssetSource('audio/$file'),
    );

    if (mounted) {
      setState(() {
        isPlaying = true;
      });
    }
  } catch (error) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('تعذر تشغيل الصوت: $error'),
      ),
    );
  }
}
  Future<void> stopAdhan() async {
    await _audioPlayer.stop();

    if (mounted) {
      setState(() {
        isPlaying = false;
      });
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
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: const Color(0xFF10533F),
                borderRadius: BorderRadius.circular(22),
              ),
              child: const Column(
                children: [
                  Icon(
                    Icons.mosque,
                    color: Color(0xFFE8D5A5),
                    size: 65,
                  ),
                  SizedBox(height: 15),
                  Text(
                    'اختر صوت الأذان المفضل لديك',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'استمع إلى الأذان واختر التسجيل المناسب',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFFD5E8DE),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 25),

            const Text(
              'قائمة أصوات الأذان',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            ...List.generate(voices.length, (index) {
              final voice = voices[index];
              final isSelected = selectedVoice == index;

              return Card(
                elevation: 0,
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: isSelected
                        ? const Color(0xFF146B50)
                        : const Color(0xFFE6EDE7),
                    width: isSelected ? 2 : 1,
                  ),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.all(12),
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFFE8F3EC),
                    child: Icon(
                      isSelected ? Icons.check : Icons.volume_up,
                      color: const Color(0xFF146B50),
                    ),
                  ),
                  title: Text(
                    voice['name']!,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Text(voice['description']!),
                  trailing: Radio<int>(
                    value: index,
                    groupValue: selectedVoice,
                    activeColor: const Color(0xFF146B50),
                    onChanged: (value) {
                      setState(() {
                        selectedVoice = value!;
                      });
                    },
                  ),
                  onTap: () {
                    setState(() {
                      selectedVoice = index;
                    });
                  },
                ),
              );
            }),

            const SizedBox(height: 15),

            ElevatedButton.icon(
              onPressed: isPlaying ? stopAdhan : playSelectedVoice,
              icon: Icon(
                isPlaying ? Icons.stop : Icons.play_arrow,
              ),
              label: Text(
                isPlaying ? 'إيقاف الأذان' : 'تشغيل الأذان',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF146B50),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.all(17),
              ),
            ),

            const SizedBox(height: 15),

            const Text(
              'أضف ملفات الأذان إلى مجلد assets/audio لتشغيل التسجيلات.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey,
                fontSize: 12,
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
