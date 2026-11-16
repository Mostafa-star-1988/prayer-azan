
import 'package:flutter/material.dart';
import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';

import 'screens/home_screen.dart';
import 'services/quran_audio_handler.dart';
import 'services/settings_service.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // تهيئة مشغل القرآن الكريم
  QuranAudioHandler.instance = await AudioService.init(
    builder: () => QuranAudioHandler(),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.prayerazan.audio',
      androidNotificationChannelName: 'PRAYER AZAN - القرآن الكريم',
      androidNotificationOngoing: false,
      androidStopForegroundOnPause: true,
    ),
  );

  // إعداد جلسة الصوت
  final session = await AudioSession.instance;

  await session.configure(
    const AudioSessionConfiguration.music(),
  );

  // تحميل إعدادات الصلاة المحفوظة
  final savedSettings =
      await SettingsService().loadSettings();

  // تحديث إشعارات الصلاة والتنبيه قبل موعدها
  final notificationService = NotificationService();

  await notificationService.initialize();

  await notificationService.schedulePrayerNotifications(
    settings: savedSettings,
  );

  // تشغيل التطبيق
  runApp(const PrayerAzanApp());
}

class PrayerAzanApp extends StatelessWidget {
  const PrayerAzanApp({super.key});

  static const Color primaryPurple = Color(0xFF3A2543);
  static const Color backgroundIvory = Color(0xFFF8F5EF);
  static const Color accentGold = Color(0xFFE5C891);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'PRAYER AZAN',
      theme: ThemeData(
        useMaterial3: true,
        primaryColor: primaryPurple,
        scaffoldBackgroundColor: backgroundIvory,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primaryPurple,
          primary: primaryPurple,
          secondary: accentGold,
          surface: backgroundIvory,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: primaryPurple,
          foregroundColor: Colors.white,
          centerTitle: true,
          elevation: 0,
        ),
      ),
      home: const HomeScreen(),
    );
  }
}
