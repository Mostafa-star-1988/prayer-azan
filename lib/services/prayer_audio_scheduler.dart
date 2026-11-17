
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'quran_audio_handler.dart';

class PrayerAudioScheduler {
  PrayerAudioScheduler._();

  static final PrayerAudioScheduler instance =
      PrayerAudioScheduler._();

  // SharedPreferences keys
  static const String _duaEnabledKey =
      'post_adhan_dua_enabled';

  static const String _duaPathKey =
      'post_adhan_dua_asset_path';

  static const String _audioPlayedPrefix =
      'prayer_audio_fired_';

  // Audio configuration
  static const Duration _allowedLateStart =
      Duration(minutes: 2);

  static const String defaultDuaPath =
      'assets/audio/dua_shaarawy.mp3';

  // منع تكرار الصلاة أثناء عملية التشغيل.
  final Set<String> _currentlyPlaying = {};

  // حماية مؤقتة إذا تعذر حفظ علامة التشغيل.
  final Set<String> _currentlyPlayedInMemory = {};

  // --------------------------------------------------
  // التحقق من موعد الصلاة وتشغيل الأذان ثم الدعاء
  // --------------------------------------------------

  Future<bool> checkAndPlay({
    required String prayerId,
    required DateTime prayerTime,
    required String adhanAssetPath,
  }) async {
    final normalizedPrayerId = prayerId.trim();

    if (normalizedPrayerId.isEmpty ||
        adhanAssetPath.trim().isEmpty) {
      return false;
    }

    final now = DateTime.now();

    if (now.isBefore(prayerTime)) {
      return false;
    }

    if (now.difference(prayerTime) > _allowedLateStart) {
      return false;
    }

    final eventKey = _createEventKey(
      normalizedPrayerId,
      prayerTime,
    );

    // منع التكرار أثناء التشغيل.
    if (_currentlyPlaying.contains(eventKey)) {
      return false;
    }

    // منع التكرار في الذاكرة إذا فشل الحفظ سابقاً.
    if (_currentlyPlayedInMemory.contains(eventKey)) {
      return false;
    }

    _currentlyPlaying.add(eventKey);

    try {
      final preferences =
          await SharedPreferences.getInstance();

      final playedKey = '$_audioPlayedPrefix$eventKey';

      // منع إعادة تشغيل صلاة تم تسجيلها سابقاً.
      final alreadyPlayed =
          preferences.getBool(playedKey) ?? false;

      if (alreadyPlayed) {
        return false;
      }

      // قراءة إعداد تشغيل دعاء الشيخ الشعراوي.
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

      // تجهيز مسار الأذان.
      final normalizedAdhanPath =
          _normalizeAssetPath(adhanAssetPath);

      // تشغيل الأذان ثم الدعاء باستخدام المشغل الموحد.
      await QuranAudioHandler.instance.playPrayerAudio(
        adhanAssetPath: normalizedAdhanPath,
        duaAssetPath: duaPath,
        autoPlay: true,
      );

      // تسجيل الحدث بعد نجاح استدعاء المشغل.
      final saved = await preferences.setBool(
        playedKey,
        true,
      );

      if (!saved) {
        // لا نعيد تشغيل الأذان في نفس جلسة التطبيق.
        _currentlyPlayedInMemory.add(eventKey);

        debugPrint(
          'Could not save prayer audio flag: $eventKey',
        );
      }

      return true;
    } catch (error, stackTrace) {
      debugPrint('PrayerAudioScheduler error: $error');
      debugPrintStack(stackTrace: stackTrace);

      return false;
    } finally {
      _currentlyPlaying.remove(eventKey);
    }
  }

  // --------------------------------------------------
  // حفظ إعداد دعاء الشيخ الشعراوي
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
        _normalizeAssetPath(assetPath),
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

    final savedPath =
        preferences.getString(_duaPathKey);

    if (savedPath == null ||
        savedPath.trim().isEmpty) {
      return defaultDuaPath;
    }

    return _normalizeAssetPath(savedPath);
  }

  // --------------------------------------------------
  // تعطيل دعاء الشيخ الشعراوي
  // --------------------------------------------------

  Future<void> disablePostAdhanDua() async {
    final preferences =
        await SharedPreferences.getInstance();

    await preferences.setBool(
      _duaEnabledKey,
      false,
    );
  }

  // --------------------------------------------------
  // تطبيع مسارات ملفات الصوت
  // --------------------------------------------------

  String _normalizeAssetPath(String path) {
    String normalized = path.trim();

    normalized = normalized.replaceAll('\\', '/');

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

  // --------------------------------------------------
  // إنشاء معرف فريد للصلاة حسب اليوم
  // --------------------------------------------------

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

    return '${prayerId}_$year$month$day';
  }
}
