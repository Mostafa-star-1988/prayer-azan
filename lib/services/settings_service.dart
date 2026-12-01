import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/prayer_settings.dart';
import 'android_adhan_scheduler.dart';
import 'android_adhan_service.dart';

class SettingsService {
  static const String _settingsKey = 'prayer_settings';

  Future<void> saveSettings(PrayerSettings settings) async {
    final preferences = await SharedPreferences.getInstance();

    await preferences.setString(
      _settingsKey,
      jsonEncode(settings.toJson()),
    );

    // نحفظ الإعدادات أولًا، ثم نحدّث الجدولة إن كانت الصلاحية متاحة.
    // لا نفتح شاشة صلاحيات أندرويد أثناء حفظ الإعدادات.
    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        final allowed = await AndroidAdhanService.instance
            .canScheduleExactAlarms();

        if (!allowed) {
          debugPrint(
            'PRAYER AZAN: Settings saved; exact alarm permission is needed.',
          );
          return;
        }

        final scheduled =
            await AndroidAdhanScheduler.instance.scheduleNextTwoDays(
          settings: settings,
        );

        debugPrint(
          scheduled
              ? 'PRAYER AZAN: Android prayer alarms updated.'
              : 'PRAYER AZAN: Android prayer alarms were not updated.',
        );
      } catch (error, stackTrace) {
        debugPrint(
          'Android alarm update error: $error',
        );
        debugPrintStack(stackTrace: stackTrace);
      }
    }
  }

  Future<PrayerSettings> loadSettings() async {
    final preferences = await SharedPreferences.getInstance();

    final savedSettings =
        preferences.getString(_settingsKey);

    if (savedSettings == null || savedSettings.isEmpty) {
      return const PrayerSettings();
    }

    try {
      final decoded = jsonDecode(savedSettings);

      if (decoded is Map) {
        return PrayerSettings.fromJson(
          Map<String, dynamic>.from(decoded),
        );
      }

      return const PrayerSettings();
    } catch (error, stackTrace) {
      debugPrint(
        'Settings decoding error: $error',
      );
      debugPrintStack(stackTrace: stackTrace);
      return const PrayerSettings();
    }
  }

  Future<void> clearSettings() async {
    final preferences = await SharedPreferences.getInstance();

    await preferences.remove(_settingsKey);

    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        await AndroidAdhanScheduler.instance.cancelAll();
      } catch (error, stackTrace) {
        debugPrint(
          'Cancel Android alarms error: $error',
        );
        debugPrintStack(stackTrace: stackTrace);
      }
    }
  }
}
