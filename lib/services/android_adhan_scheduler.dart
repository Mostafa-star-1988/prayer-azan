
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/prayer_settings.dart';
import 'android_adhan_service.dart';
import 'prayer_service.dart';

class AndroidAdhanScheduler {
  AndroidAdhanScheduler._();

  static final AndroidAdhanScheduler instance =
      AndroidAdhanScheduler._();

  final PrayerService _prayerService = PrayerService();

  static const String _voicePreferenceKey = 'adhan_voice_index';

  static const List<Map<String, String>> _adhanVoices = [
    {
      'name': 'محمد رفعت - الأول',
      'file': 'assets/audio/adhan_mohamed_refaat1.mp3',
    },
    {
      'name': 'محمد رفعت - الثاني',
      'file': 'assets/audio/adhan_mohamed_refaat2.mp3',
    },
    {
      'name': 'عبد الباسط',
      'file': 'assets/audio/adhan_Abed Albase6.mp3',
    },
    {
      'name': 'أحمد نعينع',
      'file': 'assets/audio/adhan_Ahmad Nuyne3.mp3',
    },
    {
      'name': 'مالك شبانة',
      'file': 'assets/audio/adhan_Al-fajer - Malek chebae.mp3',
    },
    {
      'name': 'غازي السعدوني',
      'file': "assets/audio/adhan_Ghazi A-Sa'adoni.mp3",
    },
    {
      'name': 'حمد دغريري',
      'file': 'assets/audio/adhan_Hamad Deghreri.mp3',
    },
    {
      'name': 'حمدان المالكي',
      'file': 'assets/audio/adhan_Hamdan Almalki.mp3',
    },
    {
      'name': 'إبراهيم الأركاني',
      'file': 'assets/audio/adhan_Ibrahim Al-Arkani.mp3',
    },
    {
      'name': 'ماجد الحمثاني',
      'file': 'assets/audio/adhan_Majed Al-hamathani.mp3',
    },
    {
      'name': 'أذان مكة',
      'file': 'assets/audio/adhan_Makkah.mp3',
    },
    {
      'name': 'منصور الزهراني',
      'file': 'assets/audio/adhan_Mansoor Az-Zahrani.mp3',
    },
    {
      'name': 'مشاري العفاسي',
      'file': 'assets/audio/adhan_Mishary Alafasi.mp3',
    },
    {
      'name': 'محمد المنشاوي',
      'file': 'assets/audio/adhan_Mohammad Almenshawy.mp3',
    },
    {
      'name': 'ناصر القطامي',
      'file': 'assets/audio/adhan_Nasser Alqatami.mp3',
    },
    {
      'name': 'صهيب خطبة',
      'file': 'assets/audio/adhan_Suhaib Khatba.mp3',
    },
  ];

  static const List<String> _obligatoryPrayerNames = [
    'الفجر',
    'الظهر',
    'العصر',
    'المغرب',
    'العشاء',
  ];

  static const Map<String, int> _prayerIds = {
    'الفجر': 1,
    'الظهر': 2,
    'العصر': 3,
    'المغرب': 4,
    'العشاء': 5,
  };

  Future<bool> requestPermission() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    final granted =
        await AndroidAdhanService.instance
            .canScheduleExactAlarms();

    if (granted) return true;

    await AndroidAdhanService.instance
        .requestExactAlarmPermission();

    // المستخدم يحتاج للعودة من إعدادات النظام.
    // لذلك نتحقق من الصلاحية مرة أخرى عند استئناف التطبيق.
    return AndroidAdhanService.instance
        .canScheduleExactAlarms();
  }

  Future<bool> scheduleNextTwoDays({
    required PrayerSettings settings,
  }) async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    try {
      final hasPermission =
          await AndroidAdhanService.instance
              .canScheduleExactAlarms();

      if (!hasPermission) {
        debugPrint(
          'Exact alarm permission is not granted.',
        );
        return false;
      }

      final preferences =
          await SharedPreferences.getInstance();

      final savedIndex =
          preferences.getInt(_voicePreferenceKey) ?? 0;

      final voiceIndex = savedIndex
          .clamp(0, _adhanVoices.length - 1)
          .toInt();

      final audioPath =
          _adhanVoices[voiceIndex]['file']!;

      final now = DateTime.now();

      final List<Map<String, dynamic>> alarms = [];

      for (int dayOffset = 0; dayOffset < 2; dayOffset++) {
        final date = DateTime(
          now.year,
          now.month,
          now.day + dayOffset,
        );

        final schedule =
            _prayerService.getPrayerSchedule(
          settings: settings,
          date: date,
        );

        for (final prayerName in _obligatoryPrayerNames) {
          final prayerTime = schedule[prayerName];

          if (prayerTime == null ||
              !prayerTime.isAfter(now)) {
            continue;
          }

          final prayerId = _prayerIds[prayerName]!;

          final dateKey =
              date.year * 10000 +
              date.month * 100 +
              date.day;

          final alarmId = dateKey * 10 + prayerId;

          alarms.add({
            'id': alarmId,
            'timeMillis':
                prayerTime.millisecondsSinceEpoch,
            'assetPath': audioPath,
          });
        }
      }

      if (alarms.isEmpty) {
        debugPrint('No upcoming prayer alarms found.');
        await AndroidAdhanService.instance
            .cancelPrayerAlarms();
        return true;
      }

      return await AndroidAdhanService.instance
          .schedulePrayerAlarms(alarms: alarms);
    } catch (error, stackTrace) {
      debugPrint(
        'Android prayer scheduling error: $error',
      );
      debugPrintStack(stackTrace: stackTrace);
      return false;
    }
  }

  Future<bool> cancelAll() async {
    return AndroidAdhanService.instance
        .cancelPrayerAlarms();
  }

  Future<bool> stopAdhan() async {
    return AndroidAdhanService.instance.stopAdhan();
  }
}
