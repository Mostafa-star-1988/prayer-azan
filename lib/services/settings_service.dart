import 'package:flutter/foundation.dart';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/prayer_settings.dart';

class SettingsService {
  static const String _settingsKey = 'prayer_settings';

  /// Persist settings only. Alarm scheduling is coordinated once by the
  /// settings screen after all values have been saved, avoiding duplicate
  /// 30-day scheduling passes and keeping the UI responsive.
  Future<void> saveSettings(PrayerSettings settings) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _settingsKey,
      jsonEncode(settings.toJson()),
    );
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

  }
}
