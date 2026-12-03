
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

  /// آخر خطأ حدث أثناء تجهيز مواقيت الصلاة أو جدولة منبهات Android.
  String? lastScheduleError;

  static const String _voicePreferenceKey = 'adhan_voice_index';
  static const String _duaEnabledKey = 'post_adhan_dua_enabled';
  static const String _duaPathKey = 'post_adhan_dua_asset_path';

  static const String _defaultDuaPath =
      'assets/audio/dua_shaarawy.mp3';

  static const int _daysToSchedule = 2;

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

  Future<bool> scheduleNextTwoDays({
    required PrayerSettings settings,
  }) async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    lastScheduleError = null;

    try {
      final service = AndroidAdhanService.instance;

      final hasPermission =
          await service.canScheduleExactAlarms();

      if (!hasPermission) {
        lastScheduleError =
            'Android أفاد بأن صلاحية المنبهات الدقيقة غير مفعّلة.';
        debugPrint('PRAYER AZAN: $lastScheduleError');
        return false;
      }

      debugPrint('PRAYER AZAN: Loading saved adhan settings.');
      final preferences =
          await SharedPreferences.getInstance();

      final savedIndex =
          preferences.getInt(_voicePreferenceKey) ?? 0;

      final voiceIndex = savedIndex
          .clamp(0, _adhanVoices.length - 1)
          .toInt();

      final selectedAsset = _adhanVoices[voiceIndex];
      debugPrint('PRAYER AZAN: Selected voice index=$voiceIndex, asset=$selectedAsset.');

      final duaEnabled =
          preferences.getBool(_duaEnabledKey) ?? false;

      String? duaAssetPath;

      if (duaEnabled) {
        final savedDuaPath =
            preferences.getString(_duaPathKey);

        duaAssetPath =
            savedDuaPath == null ||
                    savedDuaPath.trim().isEmpty
                ? _defaultDuaPath
                : _normalizeAssetPath(savedDuaPath);
      }

      final now = DateTime.now();

      final alarms = <Map<String, dynamic>>[];

      for (var dayOffset = 0;
          dayOffset < _daysToSchedule;
          dayOffset++) {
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

          if (prayerTime == null ||
              !prayerTime.isAfter(now)) {
            continue;
          }

          final alarmId =
              1000 + (dayOffset * 10) + prayerIndex;

          alarms.add({
            'id': alarmId,
            'timeMillis':
                prayerTime.millisecondsSinceEpoch,
            'assetPath': selectedAsset,
            'duaEnabled': duaEnabled,
            if (duaAssetPath != null)
              'duaAssetPath': duaAssetPath,
          });
        }
      }

      debugPrint('PRAYER AZAN: Prepared ${alarms.length} future alarms.');
      if (alarms.isEmpty) {
        lastScheduleError =
            'لم يتم العثور على مواعيد صلاة قادمة لإضافتها إلى المنبهات.';
        return false;
      }

      final scheduled =
          await service.schedulePrayerAlarms(
        alarms: alarms,
      );

      if (!scheduled) {
        lastScheduleError = service.lastScheduleError ??
            'فشل Android في جدولة المنبهات دون إرجاع تفاصيل.';
      }

      debugPrint(
        scheduled
            ? 'PRAYER AZAN: ${alarms.length} alarms scheduled for 30 days. Dua enabled: $duaEnabled'
            : 'PRAYER AZAN: Alarm scheduling failed: ${lastScheduleError ?? 'unknown error'}',
      );

      return scheduled;
    } catch (error, stackTrace) {
      lastScheduleError = error.toString();
      debugPrint(
        'PRAYER AZAN scheduler error: $lastScheduleError',
      );
      debugPrintStack(stackTrace: stackTrace);
      return false;
    }
  }

  String _normalizeAssetPath(String path) {
    var normalized =
        path.trim().replaceAll('\\', '/');

    while (normalized.startsWith('/')) {
      normalized = normalized.substring(1);
    }

    if (normalized.startsWith('assets/')) {
      return normalized;
    }

    if (normalized.startsWith('audio/')) {
      return 'assets/$normalized';
    }

    return 'assets/audio/$normalized';
  }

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
        allowed = await service.canScheduleExactAlarms();
      }

      return allowed;
    } catch (error, stackTrace) {
      debugPrint(
        'PRAYER AZAN permission error: $error',
      );
      debugPrintStack(stackTrace: stackTrace);
      return false;
    }
  }

  Future<bool> cancelAll() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    return AndroidAdhanService.instance.cancelPrayerAlarms();
  }

  Future<bool> stopAdhan() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    return AndroidAdhanService.instance.stopAdhan();
  }
}
