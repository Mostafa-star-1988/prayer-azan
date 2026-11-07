
import 'package:flutter/material.dart';
import 'package:adhan/adhan.dart';
import 'package:audioplayers/audioplayers.dart';

void main() {
  runApp(const PrayerApp());
}

class PrayerApp extends StatelessWidget {
  const PrayerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'PRAYER AZAN',
      theme: ThemeData(
        primarySwatch: Colors.green,
        useMaterial3: true,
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
  final AudioPlayer _audioPlayer = AudioPlayer();

  PrayerTimes getPrayerTimes() {
    final coordinates = Coordinates(30.0444, 31.2357);

    final params = CalculationMethod.egyptian.getParameters();
    params.madhab = Madhab.shafi;

    return PrayerTimes.today(coordinates, params);
  }

  Future<void> playAdhan(String audioPath) async {
    try {
      await _audioPlayer.stop();
      await _audioPlayer.play(AssetSource(audioPath));
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تشغيل الأذان: $e')),
      );
    }
  }

  String formatTime(DateTime time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prayers = getPrayerTimes();

    final prayerList = [
      {'name': 'الفجر', 'time': prayers.fajr},
      {'name': 'الشروق', 'time': prayers.sunrise},
      {'name': 'الظهر', 'time': prayers.dhuhr},
      {'name': 'العصر', 'time': prayers.asr},
      {'name': 'المغرب', 'time': prayers.maghrib},
      {'name': 'العشاء', 'time': prayers.isha},
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('PRAYER AZAN'),
        centerTitle: true,
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Column(
                children: [
                  Icon(
                    Icons.mosque,
                    size: 55,
                    color: Colors.green,
                  ),
                  SizedBox(height: 10),
                  Text(
                    'مواقيت الصلاة',
                    style: TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text('القاهرة - مصر'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 15),

          ...prayerList.map(
            (prayer) => Card(
              child: ListTile(
                leading: const Icon(
                  Icons.access_time,
                  color: Colors.green,
                ),
                title: Text(
                  prayer['name'] as String,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                trailing: Text(
                  formatTime(prayer['time'] as DateTime),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(height: 20),

          ElevatedButton.icon(
            onPressed: () {
              playAdhan('audio/adhan_egypt.mp3');
            },
            icon: const Icon(Icons.volume_up),
            label: const Text('تجربة الأذان المصري'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.all(16),
            ),
          ),
        ],
      ),
    );
  }
}
