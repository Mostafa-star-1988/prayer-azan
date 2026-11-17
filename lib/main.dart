
import 'package:flutter/material.dart';
import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';

import 'screens/home_screen.dart';
import 'services/quran_audio_handler.dart';
import 'services/global_audio_controls.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // =========================================================
  // QURAN AUDIO SERVICE
  // =========================================================

  try {
    QuranAudioHandler.instance = await AudioService.init(
      builder: () => QuranAudioHandler(),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.prayerazan.audio',
        androidNotificationChannelName:
            'PRAYER AZAN - القرآن الكريم',
        androidNotificationOngoing: false,
        androidStopForegroundOnPause: true,
      ),
    );
  } catch (error, stackTrace) {
    debugPrint('Quran audio initialization error: $error');
    debugPrintStack(stackTrace: stackTrace);

    rethrow;
  }

  // =========================================================
  // AUDIO SESSION
  // =========================================================

  try {
    final session = await AudioSession.instance;

    await session.configure(
      const AudioSessionConfiguration.music(),
    );
  } catch (error, stackTrace) {
    debugPrint('Audio session initialization error: $error');
    debugPrintStack(stackTrace: stackTrace);
  }

  // =========================================================
  // RUN APPLICATION
  // =========================================================

  // تتم تهيئة الإشعارات وجدولتها داخل HomeScreen
  // لمنع تكرار الجدولة بين main.dart وHomeScreen.
  // لا نطلب أذونات الإشعارات تلقائياً هنا.

  runApp(const PrayerAzanApp());
}

// =============================================================
// PRAYER AZAN APPLICATION
// =============================================================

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
      builder: (context, child) {
        return Column(
          children: [
            Expanded(child: child ?? const SizedBox.shrink()),
            const GlobalAudioControls(),
          ],
        );
      },
      home: const HomeScreen(),
    );
  }
}
