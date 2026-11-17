import 'package:shared_preferences/shared_preferences.dart';

import 'quran_audio_handler.dart';

class PrayerAudioScheduler {
  PrayerAudioScheduler._();

  static final PrayerAudioScheduler instance =
      PrayerAudioScheduler._();

  static const String _duaEnabledKey =
      'post_adhan_dua_enabled';

  static const String _duaPathKey =
      'post_adhan_dua_asset_path';

  static const Duration _allowedLateStart =
      Duration(minutes: 2);

  final Set<String> _currentlyPlaying = {};

  static const String defaultDuaPath =
      'assets/audio/dua_shaarawy.mp3';

  // --------------------------------------------------
  // التحقق من موعد الصلاة وتشغيل الأذان
  // --------------------------------------------------

  Future<bool> checkAndPlay({
    required String prayerId,
    required DateTime prayerTime,
    required String adhanAssetPath,
  }) async {
    final now = DateTime.now();

    if (now.isBefore(prayerTime)) {
      return false;
    }

    if (now.difference(prayerTime) > _allowedLateStart) {
      return false;
    }

    final eventKey = _createEventKey(
      prayerId,
      prayerTime,
    );

    if (_currentlyPlaying.contains(eventKey)) {
      return false;
    }

    _currentlyPlaying.add(eventKey);

    try {
      final preferences =
          await SharedPreferences.getInstance();

      final alreadyPlayed =
          preferences.getBool(
                'prayer_audio_fired_$eventKey',
              ) ??
              false;

      if (alreadyPlayed) {
        return false;
      }

      final duaEnabled =
          preferences.getBool(_duaEnabledKey) ?? false;

      final savedDuaPath =
          preferences.getString(_duaPathKey);

      final duaPath = duaEnabled
          ? (savedDuaPath == null ||
                  savedDuaPath.trim().isEmpty
              ? defaultDuaPath
              : savedDuaPath)
          : null;

      await QuranAudioHandler.instance.playPrayerAudio(
        adhanAssetPath: adhanAssetPath,
        duaAssetPath: duaPath,
        autoPlay: true,
      );

      await preferences.setBool(
        'prayer_audio_fired_$eventKey',
        true,
      );

      return true;
    } finally {
      _currentlyPlaying.remove(eventKey);
    }
  }

  // --------------------------------------------------
  // تشغيل أو إيقاف دعاء الشعراوي
  // --------------------------------------------------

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

    if (assetPath != null &&
        assetPath.trim().isNotEmpty) {
      await preferences.setString(
        _duaPathKey,
        assetPath.trim(),
      );
    } else if (enabled) {
      await preferences.setString(
        _duaPathKey,
        defaultDuaPath,
      );
    }
  }

  // --------------------------------------------------
  // معرفة حالة الدعاء
  // --------------------------------------------------

  Future<bool> isPostAdhanDuaEnabled() async {
    final preferences =
        await SharedPreferences.getInstance();

    return preferences.getBool(_duaEnabledKey) ?? false;
  }

  // --------------------------------------------------
  // معرفة مسار الدعاء
  // --------------------------------------------------

  Future<String> getPostAdhanDuaPath() async {
    final preferences =
        await SharedPreferences.getInstance();

    return preferences.getString(_duaPathKey) ??
        defaultDuaPath;
  }

  // --------------------------------------------------
  // إنشاء معرف فريد لكل صلاة في كل يوم
  // --------------------------------------------------

  String _createEventKey(
    String prayerId,
    DateTime prayerTime,
  ) {
    final date = prayerTime;

    final year = date.year.toString();
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');

    return '${prayerId}_${year}${month}${day}';
  }
}
