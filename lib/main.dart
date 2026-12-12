
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';

import 'screens/home_screen.dart';
import 'services/quran_audio_handler.dart';
import 'services/app_language_service.dart';
import 'services/settings_service.dart';
import 'services/android_adhan_service.dart';
import 'services/android_adhan_scheduler.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // تحميل اللغة المحفوظة.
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
        androidNotificationOngoing: true,
        androidStopForegroundOnPause: false,
      ),
    );
  } catch (error, stackTrace) {
    debugPrint('Quran audio initialization error: $error');
    debugPrintStack(stackTrace: stackTrace);

    // مشغل احتياطي داخل التطبيق.
    try {
      QuranAudioHandler.instance = QuranAudioHandler();
      debugPrint('Fallback Quran audio handler initialized.');
    } catch (fallbackError, fallbackStackTrace) {
      debugPrint(
        'Fallback audio initialization error: $fallbackError',
      );
      debugPrintStack(stackTrace: fallbackStackTrace);
    }
  }

  // إعداد جلسة الصوت.
  try {
    final session = await AudioSession.instance;

    await session.configure(
      const AudioSessionConfiguration.speech(),
    );
  } catch (error, stackTrace) {
    debugPrint('Audio session initialization error: $error');
    debugPrintStack(stackTrace: stackTrace);
  }

  runApp(const PrayerAzanApp());
}

class PrayerAzanApp extends StatefulWidget {
  const PrayerAzanApp({super.key});

  static const Color primaryPurple = Color(0xFF3A2543);
  static const Color backgroundIvory = Color(0xFFF8F5EF);
  static const Color accentGold = Color(0xFFE5C891);

  @override
  State<PrayerAzanApp> createState() => _PrayerAzanAppState();
}

class _PrayerAzanAppState extends State<PrayerAzanApp>
    with WidgetsBindingObserver {
  final SettingsService _settingsService = SettingsService();

  bool _isScheduling = false;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    // جدولة مواقيت الصلاة بعد تشغيل الواجهة.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _schedulePrayerAlarms();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // إعادة تحديث المنبهات عند الرجوع للتطبيق.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _schedulePrayerAlarms();
    }
  }

  Future<void> _schedulePrayerAlarms() async {
    if (_isScheduling) return;

    if (defaultTargetPlatform != TargetPlatform.android) {
      return;
    }

    _isScheduling = true;

    try {
      // التحقق من صلاحية المنبهات الدقيقة.
      final hasPermission =
          await AndroidAdhanService.instance.canScheduleExactAlarms();

      if (!hasPermission) {
        debugPrint(
          'PRAYER AZAN: Exact alarm permission is not granted.',
        );
        return;
      }

      // تحميل إعدادات الموقع وطريقة الحساب.
      final settings = await _settingsService.loadSettings();

      // إعادة حساب وجدولة مواقيت الصلاة.
      final scheduled =
          await AndroidAdhanScheduler.instance.scheduleNextTwoDays(
        settings: settings,
      );

      debugPrint(
        scheduled
            ? 'PRAYER AZAN: Prayer alarms scheduled successfully.'
            : 'PRAYER AZAN: Prayer alarm scheduling failed.',
      );
    } catch (error, stackTrace) {
      debugPrint('Prayer alarm scheduling error: $error');
      debugPrintStack(stackTrace: stackTrace);
    } finally {
      _isScheduling = false;
    }
  }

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
            primaryColor: PrayerAzanApp.primaryPurple,
            scaffoldBackgroundColor:
                PrayerAzanApp.backgroundIvory,
            colorScheme: ColorScheme.fromSeed(
              seedColor: PrayerAzanApp.primaryPurple,
              primary: PrayerAzanApp.primaryPurple,
              secondary: PrayerAzanApp.accentGold,
              surface: PrayerAzanApp.backgroundIvory,
            ),
            appBarTheme: const AppBarTheme(
              backgroundColor: PrayerAzanApp.primaryPurple,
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
