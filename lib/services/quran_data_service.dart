import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Loads Quran text from AlQuran Cloud and keeps a local copy
/// so previously opened Quran content remains available offline.
class QuranDataService {
  QuranDataService({http.Client? client}) : _client = client ?? http.Client();

  static final QuranDataService instance = QuranDataService();

  static const String _surahListCacheKey = 'quran_cache_surah_list_v1';
  static const Duration _requestTimeout = Duration(seconds: 20);

  final http.Client _client;

  Future<List<Map<String, dynamic>>> getSurahList() async {
    final prefs = await SharedPreferences.getInstance();

    try {
      final response = await _client
          .get(Uri.parse('https://api.alquran.cloud/v1/surah'))
          .timeout(_requestTimeout);

      if (response.statusCode != 200) {
        throw Exception('تعذر تحميل قائمة السور');
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map || decoded['data'] is! List) {
        throw const FormatException('بيانات قائمة السور غير صالحة');
      }

      final surahs = _toMapList(decoded['data']);
      if (surahs.length != 114) {
        throw const FormatException('قائمة السور غير مكتملة');
      }

      await prefs.setString(_surahListCacheKey, jsonEncode(surahs));
      return surahs;
    } catch (error) {
      debugPrint('Quran surah list network/cache fallback: $error');
      final cached = prefs.getString(_surahListCacheKey);
      if (cached == null) rethrow;

      final decoded = jsonDecode(cached);
      final surahs = _toMapList(decoded);
      if (surahs.length != 114) {
        throw const FormatException('النسخة المحفوظة من قائمة السور غير مكتملة');
      }
      return surahs;
    }
  }

  Future<List<Map<String, dynamic>>> getSurahAyahs(
    int surahNumber,
    String edition,
  ) async {
    if (surahNumber < 1 || surahNumber > 114) {
      throw ArgumentError.value(surahNumber, 'surahNumber');
    }
    if (edition.trim().isEmpty) {
      throw ArgumentError.value(edition, 'edition');
    }

    final prefs = await SharedPreferences.getInstance();
    final cacheKey = 'quran_cache_surah_${surahNumber}_${edition}_v1';

    try {
      final uri = Uri.https(
        'api.alquran.cloud',
        '/v1/surah/$surahNumber/$edition',
      );
      final response = await _client.get(uri).timeout(_requestTimeout);

      if (response.statusCode != 200) {
        throw Exception('تعذر تحميل السورة رقم $surahNumber');
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map ||
          decoded['data'] is! Map ||
          decoded['data']['ayahs'] is! List) {
        throw const FormatException('بيانات آيات السورة غير صالحة');
      }

      final ayahs = _toMapList(decoded['data']['ayahs']);
      if (ayahs.isEmpty) {
        throw const FormatException('السورة المحملة لا تحتوي على آيات');
      }

      await prefs.setString(cacheKey, jsonEncode(ayahs));
      return ayahs;
    } catch (error) {
      debugPrint('Quran surah $surahNumber network/cache fallback: $error');
      final cached = prefs.getString(cacheKey);
      if (cached == null) rethrow;

      final ayahs = _toMapList(jsonDecode(cached));
      if (ayahs.isEmpty) {
        throw const FormatException('النسخة المحفوظة من السورة فارغة');
      }
      return ayahs;
    }
  }

  List<Map<String, dynamic>> _toMapList(dynamic value) {
    if (value is! List) {
      throw const FormatException('صيغة بيانات القرآن غير صالحة');
    }

    return value.map((item) {
      if (item is! Map) {
        throw const FormatException('عنصر غير صالح في بيانات القرآن');
      }
      return Map<String, dynamic>.from(item);
    }).toList(growable: false);
  }

  @visibleForTesting
  Future<void> clearCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_surahListCacheKey);
    for (var number = 1; number <= 114; number++) {
      for (final edition in const [
        'ar.alafasy',
        'ar.husary',
        'ar.abdulbasitmurattal',
      ]) {
        await prefs.remove('quran_cache_surah_${number}_${edition}_v1');
      }
    }
  }
}
