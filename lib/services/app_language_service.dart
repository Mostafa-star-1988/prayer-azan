
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppLanguageService {
  AppLanguageService._();

  static const String _languageKey = 'app_language';

  static final ValueNotifier<Locale> localeNotifier =
      ValueNotifier<Locale>(const Locale('ar'));

  static Locale get currentLocale => localeNotifier.value;

  static bool get isArabic =>
      currentLocale.languageCode == 'ar';

  static Future<void> loadLanguage() async {
    try {
      final preferences = await SharedPreferences.getInstance();

      final savedLanguage =
          preferences.getString(_languageKey) ?? 'ar';

      localeNotifier.value = Locale(
        savedLanguage == 'en' ? 'en' : 'ar',
      );
    } catch (error, stackTrace) {
      debugPrint('Language loading error: $error');
      debugPrintStack(stackTrace: stackTrace);

      localeNotifier.value = const Locale('ar');
    }
  }

  static Future<void> changeLanguage(String languageCode) async {
    final language = languageCode == 'en' ? 'en' : 'ar';

    final newLocale = Locale(language);

    if (localeNotifier.value.languageCode == language) {
      return;
    }

    final preferences = await SharedPreferences.getInstance();

    await preferences.setString(_languageKey, language);

    localeNotifier.value = newLocale;
  }
}
