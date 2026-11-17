
import 'package:flutter/material.dart';
import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';

import 'screens/home_screen.dart';
import 'services/quran_audio_handler.dart';
import 'services/settings_service.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // تهيئة مشغل القرآن الكريم.
  // نحتفظ به كخدمة مستقلة لتشغيل القرآن في الخلفية.
  QuranAudioHandler.instance = await AudioService.init(
    builder: () => QuranAudioHandler(),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.prayerazan.audio',
      androidNotificationChannelName: 'PRAYER AZAN - القرآن الكريم',
      androidNotificationOngoing: false,
      androidStopForegroundOnPause: true,
    ),
  );

  // إعداد جلسة الصوت.
  // عدم السماح لفشل إعداد الجلسة بمنع فتح التطبيق.
  try {
    final session = await AudioSession.instance;

    await session.configure(
      const AudioSessionConfiguration.music(),
    );
  } catch (error) {
    debugPrint('Audio session initialization error: $error');
  }

  // تحميل إعدادات الصلاة المحفوظة.
  final savedSettings = await SettingsService().loadSettings();

  // تهيئة وجدولة إشعارات الصلاة.
  // لا نطلب أذونات الإشعارات هنا تلقائياً.
  // طلب الأذونات يظل من صفحة الإعدادات.
  try {
    final notificationService = NotificationService();

    await notificationService.initialize();

    await notificationService.schedulePrayerNotifications(
      settings: savedSettings,
    );
  } catch (error) {
    debugPrint('Prayer notifications initialization error: $error');
  }

  // تشغيل التطبيق حتى لو تعذر إعداد الإشعارات.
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
