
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

  // يجب أن تتطابق المسارات مع ملفات assets/audio الفعلية
  // ومع ترتيب الأصوات في AdhanScreen وHomeScreen.
  static const List<String> _adhanVoices = [
    'assets/audio/adhan_mohamed_refaat1.mp3',
    'assets/audio/adhan_mohamed_refaat2.mp3',
    'assets/audio/adhan_Abed Albase.mp3',
    'assets/audio/adhan_Ahmad Nuyne3.mp3',
    'assets/audio/adhan_Al-fajer - Malek chebae.mp3',
    "assets/audio/adhan_Ghazi A-Sa'adoni.mp3",
    'assets/audio/adhan_Hamad Deghreri.mp3',
    'assets/audio/adhan_Hamdan Almalki.mp3',
    'assets/audio/adhan_Ibrahim Al-Arkani.mp3',
    'assets/audio/adhan_Majed Al-hamathani.mp3',
    'assets/audio/adhan_Makkah.mp3',
    'assets/audio/adhan_Mansoor Az-Zahrani.mp3',
    'assets/audio/adhan_Mishary Alafasi.mp3',
    'assets/audio/adhan_Mohammad Almenshawy.mp3',
    'assets/audio/adhan_Nasser Alqatami.mp3',
    'assets/audio/adhan_Suhaib Khatba.mp3',
  ];

  static const List<String> _prayerNames = [
    'الفجر',
    'الظهر',
    'العصر',
    'المغرب',
    'العشاء',
  ];

  /// جدولة صلوات اليوم والغد على Android.
  Future<bool> scheduleNextTwoDays({
    required PrayerSettings settings,
  }) async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    try {
      final service = AndroidAdhanService.instance;

      var hasPermission =
          await service.canScheduleExactAlarms();

      if (!hasPermission) {
        await service.requestExactAlarmPermission();

        hasPermission =
            await service.canScheduleExactAlarms();
      }

      if (!hasPermission) {
        debugPrint(
          'PRAYER AZAN: Exact alarm permission is not granted.',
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

      final selectedAsset = _adhanVoices[voiceIndex];

      final now = DateTime.now();

      final alarms = <Map<String, dynamic>>[];

      for (var dayOffset = 0; dayOffset < 2; dayOffset++) {
        final date = DateTime(
          now.year,
          now.month,
          now.day + dayOffset,
        );

        final schedule = _prayerService.getPrayerSchedule(
          settings: settings,
          date: date,
        );

        for (var prayerIndex = 0;
            prayerIndex < _prayerNames.length;
            prayerIndex++) {
          final prayerName = _prayerNames[prayerIndex];
          final prayerTime = schedule[prayerName];

          if (prayerTime == null) {
            continue;
          }

          if (!prayerTime.isAfter(now)) {
            continue;
          }

          final alarmId =
              1000 + (dayOffset * 10) + prayerIndex;

          alarms.add({
            'id': alarmId,
            'timeMillis':
                prayerTime.millisecondsSinceEpoch,
            'assetPath': selectedAsset,
          });
        }
      }

      if (alarms.isEmpty) {
        debugPrint(
          'PRAYER AZAN: No future prayer alarms to schedule.',
        );

        await service.cancelPrayerAlarms();
        return true;
      }

      final scheduled =
          await service.schedulePrayerAlarms(
        alarms: alarms,
      );

      if (scheduled) {
        debugPrint(
          'PRAYER AZAN: ${alarms.length} prayer alarms scheduled.',
        );
      }

      return scheduled;
    } catch (error, stackTrace) {
      debugPrint(
        'PRAYER AZAN scheduler error: $error',
      );
      debugPrintStack(stackTrace: stackTrace);
      return false;
    }
  }

  /// طلب صلاحية المنبهات الدقيقة.
  Future<bool> requestPermission() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    try {
      final service = AndroidAdhanService.instance;

      var allowed =
          await service.canScheduleExactAlarms();

      if (!allowed) {
        await service.requestExactAlarmPermission();

        allowed =
            await service.canScheduleExactAlarms();
      }

      return allowed;
    } catch (error) {
      debugPrint(
        'PRAYER AZAN permission error: $error',
      );
      return false;
    }
  }

  /// إلغاء جميع مواعيد الأذان المجدولة.
  Future<bool> cancelAll() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    return AndroidAdhanService.instance
        .cancelPrayerAlarms();
  }

  /// إيقاف الأذان الذي يعمل حاليًا في خدمة Android.
  Future<bool> stopAdhan() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    return AndroidAdhanService.instance.stopAdhan();
  }
}
