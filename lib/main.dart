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
      title: 'Islamic App',
      theme: ThemeData(primarySwatch: Colors.green),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  Widget state => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final AudioPlayer _audioPlayer = AudioPlayer();
  
  // حساب مواقيت الصلاة (مثال لإحداثيات القاهرة)
  PrayerTimes getPrayerTimes() {
    final coordinates = Coordinates(30.0444, 31.2357); // Cairo
    final params = CalculationMethod.egyptian.getParameters();
    params.madhab = Madhab.shafi;
    return PrayerTimes.today(coordinates, params);
  }

  // تشغيل صوت المؤذن المصري (يُحدد حسَب الاختيار)
  Future<void> playAdhan(String muezzinAudioPath) async {
    await _audioPlayer.play(AssetSource(muezzinAudioPath));
  }

  @override
  Widget build(BuildContext context) {
    final prayers = getPrayerTimes();
    return Scaffold(
      appBar: AppBar(title: const Text('مواقيت الصلاة والأذكار')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ListTile(title: const Text('الفجر'), trailing: Text('${prayers.fajr.hour}:${prayers.fajr.minute}')),
          ListTile(title: const Text('الظهر'), trailing: Text('${prayers.dhuhr.hour}:${prayers.dhuhr.minute}')),
          ListTile(title: const Text('العصر'), trailing: Text('${prayers.asr.hour}:${prayers.asr.minute}')),
          ListTile(title: const Text('المغرب'), trailing: Text('${prayers.maghrib.hour}:${prayers.maghrib.minute}')),
          ListTile(title: const Text('العشاء'), trailing: Text('${prayers.isha.hour}:${prayers.isha.minute}')),
          const Divider(),
          ElevatedButton(
            onPressed: () => playAdhan('audio/adhan_egypt.mp3'),
            child: const Text('تجربة صوت الأذان المصري'),
          ),
        ],
      ),
    );
  }
}
