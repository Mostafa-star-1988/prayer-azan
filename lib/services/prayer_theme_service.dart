import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum PrayerThemeMode { system, light, dark }

class PrayerThemePalette {
  final String id;
  final String nameAr;
  final String nameEn;
  final Color primary;
  final Color accent;
  final Color lightBackground;
  final Color darkBackground;

  const PrayerThemePalette({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.primary,
    required this.accent,
    required this.lightBackground,
    required this.darkBackground,
  });

  static const palettes = <PrayerThemePalette>[
    PrayerThemePalette(
      id: 'royal', nameAr: 'ملكي', nameEn: 'Royal',
      primary: Color(0xFF3A2543), accent: Color(0xFFE5C891),
      lightBackground: Color(0xFFF8F5EF), darkBackground: Color(0xFF17131B),
    ),
    PrayerThemePalette(
      id: 'emerald', nameAr: 'زمردي', nameEn: 'Emerald',
      primary: Color(0xFF145B49), accent: Color(0xFFD8B76A),
      lightBackground: Color(0xFFF2F7F2), darkBackground: Color(0xFF101B18),
    ),
    PrayerThemePalette(
      id: 'navy', nameAr: 'ليلي', nameEn: 'Midnight',
      primary: Color(0xFF203653), accent: Color(0xFFE2C27B),
      lightBackground: Color(0xFFF1F4F8), darkBackground: Color(0xFF111923),
    ),
    PrayerThemePalette(
      id: 'sand', nameAr: 'هادئ', nameEn: 'Sand',
      primary: Color(0xFF79543B), accent: Color(0xFFC79B61),
      lightBackground: Color(0xFFFAF5EC), darkBackground: Color(0xFF201A15),
    ),
    PrayerThemePalette(
      id: 'teal', nameAr: 'تركوازي', nameEn: 'Teal',
      primary: Color(0xFF17636A), accent: Color(0xFFE0BE83),
      lightBackground: Color(0xFFF0F7F7), darkBackground: Color(0xFF101C1E),
    ),
  ];

  static PrayerThemePalette getById(String id) =>
      palettes.firstWhere((palette) => palette.id == id,
          orElse: () => palettes.first);
}

class PrayerThemeService {
  PrayerThemeService._();
  static final PrayerThemeService instance = PrayerThemeService._();

  static const _paletteKey = 'prayer_theme_palette';
  static const _modeKey = 'prayer_theme_mode';

  final ValueNotifier<String> paletteId = ValueNotifier<String>('royal');
  final ValueNotifier<PrayerThemeMode> mode =
      ValueNotifier<PrayerThemeMode>(PrayerThemeMode.system);

  PrayerThemePalette get palette => PrayerThemePalette.getById(paletteId.value);

  Brightness get effectiveBrightness {
    switch (mode.value) {
      case PrayerThemeMode.light:
        return Brightness.light;
      case PrayerThemeMode.dark:
        return Brightness.dark;
      case PrayerThemeMode.system:
        return WidgetsBinding.instance.platformDispatcher.platformBrightness;
    }
  }

  bool get isDark => effectiveBrightness == Brightness.dark;

  Color get primary => palette.primary;
  Color get accent => palette.accent;
  Color get background => isDark ? palette.darkBackground : palette.lightBackground;
  Color get cardBackground =>
      isDark ? const Color(0xFF211D27) : const Color(0xFFFFFDFA);
  Color get primaryText =>
      isDark ? const Color(0xFFF4EFF6) : const Color(0xFF34233B);
  Color get secondaryText =>
      isDark ? const Color(0xFFB9AFBF) : const Color(0xFF847581);
  Color get softPrimary =>
      Color.alphaBlend(primary.withValues(alpha: 0.10), background);
  Color get softAccent =>
      Color.alphaBlend(accent.withValues(alpha: 0.16), background);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final savedPalette = prefs.getString(_paletteKey) ?? 'royal';
    final savedMode = prefs.getString(_modeKey) ?? 'system';
    paletteId.value = PrayerThemePalette.getById(savedPalette).id;
    mode.value = PrayerThemeMode.values.firstWhere(
      (item) => item.name == savedMode,
      orElse: () => PrayerThemeMode.system,
    );
  }

  Future<void> setPalette(String id) async {
    paletteId.value = PrayerThemePalette.getById(id).id;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_paletteKey, paletteId.value);
  }

  Future<void> setMode(PrayerThemeMode value) async {
    mode.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_modeKey, value.name);
  }
}
