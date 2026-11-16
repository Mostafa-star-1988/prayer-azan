
import 'package:flutter/material.dart';
import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';

import 'screens/home_screen.dart';
import 'services/quran_audio_handler.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  QuranAudioHandler.instance = await AudioService.init(
    builder: () => QuranAudioHandler(),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.prayerazan.audio',
      androidNotificationChannelName: 'PRAYER AZAN - القرآن الكريم',
      androidNotificationOngoing: false,
      androidStopForegroundOnPause: true,
    ),
  );

  final session = await AudioSession.instance;
  await session.configure(
    const AudioSessionConfiguration.music(),
  );

  runApp(const PrayerAzanApp());
}

class PrayerAzanApp extends StatelessWidget {
  const PrayerAzanApp({super.key});

  static const Color purple = Color(0xFF3A2543);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PRAYER AZAN',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: purple,
          primary: purple,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFFFFDFA),
          foregroundColor: purple,
          centerTitle: true,
        ),
        scaffoldBackgroundColor: const Color(0xFFF8F5EF),
      ),
      home: const HomeScreen(),
    );
  }
}
