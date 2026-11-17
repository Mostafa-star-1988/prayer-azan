
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'quran_audio_handler.dart';

class PrayerAudioScheduler {
  PrayerAudioScheduler._();

  static final PrayerAudioScheduler instance =
      PrayerAudioScheduler._();

  // --------------------------------------------------
  // SharedPreferences keys
  // --------------------------------------------------

  static const String _duaEnabledKey =
      'post_adhan_dua_enabled';

  static const String _duaPathKey =
      'post_adhan_dua_asset_path';

  static const String _audioPlayedPrefix =
      'prayer_audio_fired_';

  // --------------------------------------------------
  // Audio configuration
  // --------------------------------------------------

  static const Duration _allowedLateStart =
      Duration(minutes: 2);

  static const String defaultDuaPath =
      'assets/audio/dua_shaarawy.mp3';

  // يمنع تشغيل الصلاة نفسها أكثر من مرة أثناء التنفيذ.
  final Set<String> _currentlyPlaying = {};

  // حماية إضافية عند تعذر حفظ علامة التشغيل.
  final Set<String> _currentlyPlayedInMemory = {};

  // --------------------------------------------------
  // التحقق من موعد الصلاة وتشغيل الأذان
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

    // لا تشغل الأذان قبل موعد الصلاة.
    if (now.isBefore(prayerTime)) {
      return false;
    }

    // لا تشغل أذاناً تأخر موعده أكثر من دقيقتين.
    if (now.difference(prayerTime) > _allowedLateStart) {
      return false;
    }

    final eventKey = _createEventKey(
      normalizedPrayerId,
      prayerTime,
    );

    // منع التكرار إذا كان التشغيل جارياً.
    if (_currentlyPlaying.contains(eventKey)) {
      return false;
    }

    // منع التكرار إذا تعذر حفظ العلامة سابقاً.
    if (_currentlyPlayedInMemory.contains(eventKey)) {
      return false;
    }

    _currentlyPlaying.add(eventKey);

    try {
      final preferences =
          await SharedPreferences.getInstance();

      final playedKey = '$_audioPlayedPrefix$eventKey';

      // التأكد من أن الصلاة لم يتم تشغيل صوتها سابقاً.
      final alreadyPlayed =
          preferences.getBool(playedKey) ?? false;

      if (alreadyPlayed) {
        return false;
      }

      // --------------------------------------------------
      // قراءة إعدادات دعاء الشيخ الشعراوي
      // --------------------------------------------------

      final duaEnabled =
          preferences.getBool(_duaEnabledKey) ?? false;

      final savedDuaPath =
          preferences.getString(_duaPathKey);

      String? duaPath;

      if (duaEnabled) {
        final selectedDuaPath =
            savedDuaPath == null ||
                    savedDuaPath.trim().isEmpty
                ? defaultDuaPath
                : savedDuaPath;

        duaPath = _normalizeAssetPath(selectedDuaPath);
      }

      // --------------------------------------------------
      // تجهيز مسار الأذان
      // --------------------------------------------------

      final normalizedAdhanPath =
          _normalizeAssetPath(adhanAssetPath);

      // --------------------------------------------------
      // تشغيل الأذان ثم الدعاء بالمشغل الموحد
      // --------------------------------------------------

      await QuranAudioHandler.instance.playPrayerAudio(
        adhanAssetPath: normalizedAdhanPath,
        duaAssetPath: duaPath,
        autoPlay: true,
      );

      // نسجل الحدث بعد نجاح استدعاء المشغل.
      // ملاحظة: هذا لا يثبت أن ملف الصوت انتهى من التشغيل.
      final saved = await preferences.setBool(
        playedKey,
        true,
      );

      if (!saved) {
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
  // تشغيل أو إيقاف دعاء الشيخ الشعراوي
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
  // معرفة حالة دعاء الشيخ الشعراوي
  // --------------------------------------------------

  Future<bool> isPostAdhanDuaEnabled() async {
    final preferences =
        await SharedPreferences.getInstance();

    return preferences.getBool(_duaEnabledKey) ?? false;
  }

  // --------------------------------------------------
  // معرفة مسار الدعاء المحفوظ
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
  // إيقاف الدعاء من الإعدادات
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
  // إنشاء معرف فريد لكل صلاة في كل يوم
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
