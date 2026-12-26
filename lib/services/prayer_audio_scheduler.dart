
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'settings_service.dart';
import 'quran_audio_handler.dart';
import 'android_adhan_scheduler.dart';

class PrayerAudioScheduler {
  PrayerAudioScheduler._();

  static final PrayerAudioScheduler instance =
      PrayerAudioScheduler._();

  static const String _duaEnabledKey =
      'post_adhan_dua_enabled';

  static const String _duaPathKey =
      'post_adhan_dua_asset_path';

  static const String _audioPlayedPrefix =
      'prayer_audio_fired_';

  static const Duration _allowedLateStart =
      Duration(minutes: 2);

  static const String defaultDuaPath =
      'assets/audio/dua_shaarawy.mp3';

  final Set<String> _currentlyPlaying = {};
  final Set<String> _currentlyPlayedInMemory = {};

  Future<bool> checkAndPlay({
    required String prayerId,
    required DateTime prayerTime,
    required String adhanAssetPath,
  }) async {
    final normalizedPrayerId = prayerId.trim();
    final normalizedInputPath = adhanAssetPath.trim();

    if (normalizedPrayerId.isEmpty ||
        normalizedInputPath.isEmpty) {
      return false;
    }

    // Prayer notifications own automatic playback on iOS; Android uses
    // its native alarm service. Do not start a second Flutter playlist
    // when the home screen is open or resumes.
    if (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS) {
      return false;
    }

    final now = DateTime.now();

    if (now.isBefore(prayerTime)) {
      return false;
    }

    final lateBy = now.difference(prayerTime);

    if (lateBy > _allowedLateStart) {
      return false;
    }

    final eventKey = _createEventKey(
      normalizedPrayerId,
      prayerTime,
    );

    if (_currentlyPlaying.contains(eventKey) ||
        _currentlyPlayedInMemory.contains(eventKey)) {
      return false;
    }

    _currentlyPlaying.add(eventKey);

    try {
      final preferences =
          await SharedPreferences.getInstance();

      final playedKey = '$_audioPlayedPrefix$eventKey';

      if (preferences.getBool(playedKey) ?? false) {
        return false;
      }

      final duaEnabled =
          preferences.getBool(_duaEnabledKey) ?? false;

      String? duaPath;

      if (duaEnabled) {
        final savedDuaPath =
            preferences.getString(_duaPathKey);

        final selectedDuaPath =
            savedDuaPath == null ||
                    savedDuaPath.trim().isEmpty
                ? defaultDuaPath
                : savedDuaPath;

        duaPath = _normalizeAssetPath(selectedDuaPath);
      }

      final normalizedAdhanPath =
          _normalizeAssetPath(normalizedInputPath);

      final prayerSettings =
          await SettingsService().loadSettings();

      final String? iqamaPath =
          prayerSettings.automaticIqamaEnabled
              ? _normalizeAssetPath(
                  prayerSettings.iqamaAnnouncementSoundPath,
                )
              : null;

      await QuranAudioHandler.instance.playPrayerAudio(
        adhanAssetPath: normalizedAdhanPath,
        duaAssetPath: duaPath,
        iqamaAssetPath: iqamaPath,
        iqamaDelay: Duration(
          minutes: prayerSettings.iqamaDelayMinutes,
        ),
        autoPlay: true,
      );

      final saved = await preferences.setBool(
        playedKey,
        true,
      );

      if (!saved) {
        _currentlyPlayedInMemory.add(eventKey);

        debugPrint(
          'PRAYER AZAN: Could not persist playback flag: $eventKey',
        );
      }

      return true;
    } catch (error, stackTrace) {
      debugPrint(
        'PrayerAudioScheduler error: $error',
      );
      debugPrintStack(stackTrace: stackTrace);

      return false;
    } finally {
      _currentlyPlaying.remove(eventKey);
    }
  }

  Future<void> setPostAdhanDua({
    required bool enabled,
    String? assetPath,
  }) async {
    final preferences =
        await SharedPreferences.getInstance();

    await preferences.setBool(
      _duaEnabledKey,
      enabled,
    );

    if (assetPath != null && assetPath.trim().isNotEmpty) {
      await preferences.setString(
        _duaPathKey,
        _normalizeAssetPath(assetPath),
      );
    } else if (enabled) {
      await preferences.setString(
        _duaPathKey,
        defaultDuaPath,
      );
    }

    // تحديث منبهات Android بعد حفظ إعداد الدعاء الجديد.
    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        final settings =
            await SettingsService().loadSettings();

        final scheduled =
            await AndroidAdhanScheduler.instance.scheduleNextTwoDays(
          settings: settings,
        );

        debugPrint(
          scheduled
              ? 'PRAYER AZAN: Android alarms refreshed with the latest dua setting.'
              : 'PRAYER AZAN: Could not refresh Android alarms after changing dua setting.',
        );
      } catch (error, stackTrace) {
        debugPrint(
          'PRAYER AZAN: Dua alarm refresh error: $error',
        );
        debugPrintStack(stackTrace: stackTrace);
      }
    }
  }

  Future<bool> isPostAdhanDuaEnabled() async {
    final preferences =
        await SharedPreferences.getInstance();

    return preferences.getBool(_duaEnabledKey) ?? false;
  }

  Future<String> getPostAdhanDuaPath() async {
    final preferences =
        await SharedPreferences.getInstance();

    final savedPath =
        preferences.getString(_duaPathKey);

    if (savedPath == null || savedPath.trim().isEmpty) {
      return defaultDuaPath;
    }

    return _normalizeAssetPath(savedPath);
  }

  Future<void> disablePostAdhanDua() async {
    final preferences =
        await SharedPreferences.getInstance();

    await preferences.setBool(
      _duaEnabledKey,
      false,
    );

    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        final settings =
            await SettingsService().loadSettings();

        await AndroidAdhanScheduler.instance.scheduleNextTwoDays(
          settings: settings,
        );
      } catch (error, stackTrace) {
        debugPrint(
          'PRAYER AZAN: Could not refresh alarms after disabling dua: $error',
        );
        debugPrintStack(stackTrace: stackTrace);
      }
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

  String _createEventKey(
    String prayerId,
    DateTime prayerTime,
  ) {
    final year =
        prayerTime.year.toString().padLeft(4, '0');

    final month =
        prayerTime.month.toString().padLeft(2, '0');

    final day =
        prayerTime.day.toString().padLeft(2, '0');

    final hour =
        prayerTime.hour.toString().padLeft(2, '0');

    final minute =
        prayerTime.minute.toString().padLeft(2, '0');

    return '${prayerId}_$year$month${day}_$hour$minute';
  }
}
