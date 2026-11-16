
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/prayer_settings.dart';

class SettingsService {
  static const String _settingsKey = 'prayer_settings';

  Future<void> saveSettings(PrayerSettings settings) async {
    final preferences = await SharedPreferences.getInstance();

    final settingsJson = jsonEncode(settings.toJson());

    await preferences.setString(
      _settingsKey,
      settingsJson,
    );
  }

  Future<PrayerSettings> loadSettings() async {
    final preferences = await SharedPreferences.getInstance();

    final savedSettings = preferences.getString(_settingsKey);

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
    } catch (error) {
      return const PrayerSettings();
    }
  }

  Future<void> clearSettings() async {
    final preferences = await SharedPreferences.getInstance();

    await preferences.remove(_settingsKey);
  }
}
