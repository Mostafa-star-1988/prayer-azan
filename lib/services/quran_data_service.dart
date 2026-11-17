import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Loads Quran text from AlQuran Cloud and keeps a local file copy
/// so previously opened Quran content remains available offline.
class QuranDataService {
  QuranDataService({
    http.Client? client,
    Directory? cacheDirectory,
  })  : _client = client ?? http.Client(),
        _providedCacheDirectory = cacheDirectory;

  static final QuranDataService instance = QuranDataService();

  static const Duration _requestTimeout = Duration(seconds: 20);

  final http.Client _client;
  final Directory? _providedCacheDirectory;

  Future<Directory> _getCacheDirectory() async {
    final base = _providedCacheDirectory ??
        await getApplicationSupportDirectory();
    final directory = Directory('${base.path}/quran_cache');
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    return directory;
  }

  Future<File> _cacheFile(String fileName) async {
    final directory = await _getCacheDirectory();
    return File('${directory.path}/$fileName');
  }

  Future<void> _writeCache(File file, Object data) async {
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsString(jsonEncode(data), flush: true);
    if (await file.exists()) {
      await file.delete();
    }
    await temporary.rename(file.path);
  }

  Future<dynamic> _readCache(File file) async {
    if (!await file.exists()) return null;
    return jsonDecode(await file.readAsString());
  }

  Future<List<Map<String, dynamic>>> getSurahList() async {
    final cache = await _cacheFile('surah_list.json');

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

      await _writeCache(cache, surahs);
      return surahs;
    } catch (error) {
      debugPrint('Quran surah list network/cache fallback: $error');
      final cached = await _readCache(cache);
      if (cached == null) rethrow;

      final surahs = _toMapList(cached);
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
    if (!RegExp(r'^[a-zA-Z0-9._-]+$').hasMatch(edition)) {
      throw ArgumentError.value(edition, 'edition');
    }

    final cache = await _cacheFile('surah_${surahNumber}_${edition}.json');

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

      await _writeCache(cache, ayahs);
      return ayahs;
    } catch (error) {
      debugPrint('Quran surah $surahNumber network/cache fallback: $error');
      final cached = await _readCache(cache);
      if (cached == null) rethrow;

      final ayahs = _toMapList(cached);
      if (ayahs.isEmpty) {
        throw const FormatException('النسخة المحفوظة من السورة فارغة');
      }
      return ayahs;
    }
  }

  Future<List<int>> getCachedSurahNumbers({
    String edition = 'ar.alafasy',
  }) async {
    if (!RegExp(r'^[a-zA-Z0-9._-]+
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
    final directory = await _getCacheDirectory();
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  }
}
).hasMatch(edition)) {
      throw ArgumentError.value(edition, 'edition');
    }

    final directory = await _getCacheDirectory();
    final pattern = RegExp(r'^surah_(\\d+)_${RegExp.escape(edition)}\\.json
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
    final directory = await _getCacheDirectory();
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  }
}
);
    final numbers = <int>[];

    await for (final entity in directory.list()) {
      if (entity is! File) continue;
      final match = pattern.firstMatch(entity.uri.pathSegments.last);
      final number = int.tryParse(match?.group(1) ?? '');
      if (number != null && number >= 1 && number <= 114) {
        numbers.add(number);
      }
    }

    numbers.sort();
    return numbers;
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
    final directory = await _getCacheDirectory();
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  }
}
