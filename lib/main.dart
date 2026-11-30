
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';

import 'screens/home_screen.dart';
import 'services/quran_audio_handler.dart';
import 'services/app_language_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // تحميل اللغة دون السماح لخطأ التخزين بمنع تشغيل التطبيق.
  try {
    await AppLanguageService.loadLanguage();
  } catch (error, stackTrace) {
    debugPrint('Language initialization error: $error');
    debugPrintStack(stackTrace: stackTrace);
  }

  // تهيئة مشغل القرآن.
  try {
    QuranAudioHandler.instance = await AudioService.init(
      builder: () => QuranAudioHandler(),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.prayerazan.audio',
        androidNotificationChannelName: 'PRAYER AZAN - القرآن الكريم',
        androidNotificationOngoing: false,
        androidStopForegroundOnPause: true,
      ),
    );
  } catch (error, stackTrace) {
    debugPrint('Quran audio initialization error: $error');
    debugPrintStack(stackTrace: stackTrace);

    // مشغل احتياطي حتى لا تتوقف واجهة التطبيق.
    try {
      QuranAudioHandler.instance = QuranAudioHandler();
      debugPrint('Fallback Quran audio handler initialized.');
    } catch (fallbackError, fallbackStackTrace) {
      debugPrint('Fallback audio initialization error: $fallbackError');
      debugPrintStack(stackTrace: fallbackStackTrace);
    }
  }

  // إعداد جلسة الصوت، وهي خدمة اختيارية عند بدء التطبيق.
  try {
    final session = await AudioSession.instance;

    await session.configure(
      const AudioSessionConfiguration.music(),
    );
  } catch (error, stackTrace) {
    debugPrint('Audio session initialization error: $error');
    debugPrintStack(stackTrace: stackTrace);
  }

  // تشغيل الواجهة الرئيسية.
  runApp(const PrayerAzanApp());
}

class PrayerAzanApp extends StatelessWidget {
  const PrayerAzanApp({super.key});

  static const Color primaryPurple = Color(0xFF3A2543);
  static const Color backgroundIvory = Color(0xFFF8F5EF);
  static const Color accentGold = Color(0xFFE5C891);

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: AppLanguageService.localeNotifier,
      builder: (context, locale, child) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'PRAYER AZAN',
          locale: locale,
          supportedLocales: const [
            Locale('ar'),
            Locale('en'),
          ],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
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
      },
    );
  }
}
