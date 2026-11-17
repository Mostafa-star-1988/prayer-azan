
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'quran_audio_handler.dart';

/// مسؤول عن تشغيل الأذان مرة واحدة عند دخول وقت الصلاة.
///
/// يعتمد على QuranAudioHandler حتى لا ينشئ مشغلاً صوتياً منفصلاً
/// يتداخل مع تشغيل القرآن.
class PrayerAudioScheduler {
  PrayerAudioScheduler._();

  static final PrayerAudioScheduler instance =
      PrayerAudioScheduler._();

  static const String _duaEnabledKey =
      'post_adhan_dua_enabled';

  static const String _duaAssetPathKey =
      'post_adhan_dua_asset_path';

  /// يمنع تشغيل أذان قديم إذا عاد المستخدم للتطبيق بعد وقت طويل.
  static const Duration _allowedLateStart =
      Duration(minutes: 2);

  final Set<String> _currentlyPlaying = <String>{};

  bool _disposed = false;

  /// تشغيل الأذان عند حلول موعد الصلاة.
  ///
  /// استدعِ هذه الدالة من مؤقت HomeScreen أثناء متابعة مواقيت الصلاة.
  ///
  /// prayerId: مثل fajr أو dhuhr أو asr أو maghrib أو isha.
  /// prayerTime: موعد الصلاة بالتوقيت المحلي للجهاز.
  /// adhanAssetPath: مثل audio/adhan_mohamed_refaat1.mp3
  Future<bool> checkAndPlay({
    required String prayerId,
    required DateTime prayerTime,
    required String adhanAssetPath,
  }) async {
    if (_disposed) return false;

    final normalizedId = prayerId.trim().toLowerCase();
    final rawPath = adhanAssetPath.trim();

final normalizedPath = rawPath.startsWith('assets/')
    ? rawPath
    : 'assets/${rawPath.replaceFirst(RegExp(r'^/+'), '')}';

    if (normalizedId.isEmpty || normalizedPath.isEmpty) {
      return false;
    }

    final now = DateTime.now();

    if (now.isBefore(prayerTime)) {
      return false;
    }

    final difference = now.difference(prayerTime);

    if (difference > _allowedLateStart) {
      return false;
    }

    final dateKey = _dateKey(prayerTime);

    final eventKey = '${normalizedId}_$dateKey';

    if (_currentlyPlaying.contains(eventKey)) {
      return false;
    }

    final preferences = await SharedPreferences.getInstance();

    if (_disposed) return false;

    final storageKey = 'prayer_audio_fired_$eventKey';

    if (preferences.getBool(storageKey) ?? false) {
      return false;
    }

    _currentlyPlaying.add(eventKey);

    try {
      String? duaAssetPath;

      final duaEnabled =
          preferences.getBool(_duaEnabledKey) ?? false;

      final savedDuaPath =
          preferences.getString(_duaAssetPathKey);

      if (duaEnabled &&
          savedDuaPath != null &&
          savedDuaPath.trim().isNotEmpty) {
        final rawDuaPath = savedDuaPath.trim();

duaAssetPath = rawDuaPath.startsWith('assets/')
    ? rawDuaPath
    : 'assets/${rawDuaPath.replaceFirst(RegExp(r'^/+'), '')}';
      }

      final handler = QuranAudioHandler.instance;

      await handler.playPrayerAudio(
        adhanAssetPath: normalizedPath,
        duaAssetPath: duaAssetPath,
        autoPlay: true,
      );

      await preferences.setBool(storageKey, true);

      debugPrint(
        'PRAYER AZAN: Started audio for $normalizedId',
      );

      return true;
    } catch (error, stackTrace) {
      debugPrint(
        'PRAYER AZAN: Could not play adhan: $error',
      );
      debugPrintStack(stackTrace: stackTrace);
      return false;
    } finally {
      _currentlyPlaying.remove(eventKey);
    }
  }

  /// حفظ إعداد تشغيل دعاء ما بعد الأذان.
  ///
  /// لا يتم تفعيل الدعاء فعلياً إلا عند توفير مسار ملف صوتي صحيح.
  Future<void> setPostAdhanDua({
    required bool enabled,
    String? assetPath,
  }) async {
    final preferences = await SharedPreferences.getInstance();

    final validPath = assetPath?.trim();

    final canEnable = enabled &&
        validPath != null &&
        validPath.isNotEmpty;

    await preferences.setBool(
      _duaEnabledKey,
      canEnable,
    );

    if (validPath != null && validPath.isNotEmpty) {
      await preferences.setString(
        _duaAssetPathKey,
        validPath,
      );
    } else if (!enabled) {
      await preferences.remove(_duaAssetPathKey);
    }
  }

  /// قراءة حالة خيار دعاء ما بعد الأذان.
  Future<bool> isPostAdhanDuaEnabled() async {
    final preferences = await SharedPreferences.getInstance();

    final enabled =
        preferences.getBool(_duaEnabledKey) ?? false;

    final path =
        preferences.getString(_duaAssetPathKey);

    return enabled &&
        path != null &&
        path.trim().isNotEmpty;
  }

  /// إنشاء مفتاح تاريخ ثابت لمنع تكرار أذان الصلاة في اليوم نفسه.
  String _dateKey(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');

    return '$year$month$day';
  }

  void dispose() {
    _disposed = true;
    _currentlyPlaying.clear();
  }
}
