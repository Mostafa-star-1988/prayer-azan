import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppThemeService {
  AppThemeService._();

  static const String _themeModeKey = 'prayer_azan_theme_mode';
  static final ValueNotifier<ThemeMode> modeNotifier =
      ValueNotifier<ThemeMode>(ThemeMode.light);

  static ThemeMode get mode => modeNotifier.value;

  static Future<void> loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    switch (prefs.getString(_themeModeKey)) {
      case 'dark':
        modeNotifier.value = ThemeMode.dark;
        break;
      case 'system':
        modeNotifier.value = ThemeMode.system;
        break;
      default:
        modeNotifier.value = ThemeMode.light;
    }
  }

  static Future<void> setMode(ThemeMode mode) async {
    modeNotifier.value = mode;
    final prefs = await SharedPreferences.getInstance();
    final value = mode == ThemeMode.dark
        ? 'dark'
        : mode == ThemeMode.system
            ? 'system'
            : 'light';
    await prefs.setString(_themeModeKey, value);
  }
}
