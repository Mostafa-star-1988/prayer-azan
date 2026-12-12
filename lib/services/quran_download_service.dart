import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

class QuranDownloadProgress {
  final int totalTracks;
  final int completedTracks;
  final int surahNumber;
  final int ayahNumber;
  final int currentBytes;
  final int expectedBytes;
  final String message;

  const QuranDownloadProgress({
    required this.totalTracks,
    required this.completedTracks,
    required this.surahNumber,
    required this.ayahNumber,
    required this.currentBytes,
    required this.expectedBytes,
    required this.message,
  });

  double get fraction {
    if (totalTracks <= 0) return 0;
    final current = expectedBytes > 0
        ? (currentBytes / expectedBytes).clamp(0.0, 1.0).toDouble()
        : 0.0;
    return ((completedTracks + current) / totalTracks)
        .clamp(0.0, 1.0)
        .toDouble();
  }
}

class QuranDownloadService {
  QuranDownloadService._();
  static final QuranDownloadService instance = QuranDownloadService._();

  static const String _apiBase = 'https://api.alquran.cloud/v1';
  HttpClient? _activeClient;
  bool _cancelRequested = false;
  Future<void>? _manifestLoad;
  Map<String, String> _manifest = {};

  Future<Directory> _root() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/quran_audio');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<File> _manifestFile() async {
    final root = await _root();
    return File('${root.path}/downloads.json');
  }

  Future<void> _ensureManifest() async {
    _manifestLoad ??= () async {
      try {
        final file = await _manifestFile();
        if (await file.exists()) {
          final decoded = jsonDecode(await file.readAsString());
          if (decoded is Map) {
            _manifest = decoded.map(
              (key, value) => MapEntry(key.toString(), value.toString()),
            );
          }
        }
      } catch (error) {
        debugPrint('Quran download index read failed: $error');
        _manifest = {};
      }
    }();
    await _manifestLoad;
  }

  String _key(String edition, int surah, int ayah) =>
      '$edition|$surah|$ayah';

  String _completeKey(String edition, int surah) =>
      '$edition|$surah|complete';

  Future<void> _saveManifest() async {
    final file = await _manifestFile();
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(jsonEncode(_manifest), flush: true);
    if (await file.exists()) await file.delete();
    await temp.rename(file.path);
  }

  Future<String?> getDownloadedAyahPath({
    required String edition,
    required int surahNumber,
    required int ayahNumber,
  }) async {
    await _ensureManifest();
    final path = _manifest[_key(edition, surahNumber, ayahNumber)];
    if (path == null) return null;
    final file = File(path);
    if (!await file.exists() || await file.length() < 512) {
      _manifest.remove(_key(edition, surahNumber, ayahNumber));
      await _saveManifest();
      return null;
    }
    return file.path;
  }

  Future<List<int>> getDownloadedSurahs(String edition) async {
    await _ensureManifest();
    final found = <int>{};
    for (final key in _manifest.keys) {
      final parts = key.split('|');
      if (parts.length == 3 && parts[0] == edition && parts[2] == 'complete') {
        final number = int.tryParse(parts[1]);
        if (number != null) found.add(number);
      }
    }
    final valid = <int>[];
    for (final number in found) {
      final paths = _manifest.entries
          .where((entry) =>
              entry.key.startsWith('$edition|$number|') &&
              !entry.key.endsWith('|complete'))
          .map((entry) => entry.value);
      var allValid = true;
      for (final path in paths) {
        final file = File(path);
        if (!await file.exists() || await file.length() < 512) {
          allValid = false;
          break;
        }
      }
      if (allValid) valid.add(number);
    }
    valid.sort();
    return valid;
  }

  Future<void> cancel() async {
    _cancelRequested = true;
    _activeClient?.close(force: true);
    _activeClient = null;
  }

  Future<void> downloadAyah({
    required int surahNumber,
    required int ayahNumber,
    required String edition,
    required void Function(QuranDownloadProgress progress) onProgress,
  }) async {
    _cancelRequested = false;
    await _downloadSurahInternal(
      surahNumber: surahNumber,
      edition: edition,
      onProgress: onProgress,
      completedBefore: 0,
      totalTracks: 1,
      onlyAyah: ayahNumber,
    );
  }

  Future<void> downloadSurah({
    required int surahNumber,
    required String edition,
    required void Function(QuranDownloadProgress progress) onProgress,
  }) async {
    await _downloadSurahInternal(
      surahNumber: surahNumber,
      edition: edition,
      onProgress: onProgress,
      completedBefore: 0,
      totalTracks: 0,
    );
  }

  Future<void> downloadWholeQuran({
    required String edition,
    required void Function(QuranDownloadProgress progress) onProgress,
  }) async {
    _cancelRequested = false;
    var completed = 0;
    var total = 6236;
    for (var surah = 1; surah <= 114; surah++) {
      if (_cancelRequested) throw const _QuranDownloadCancelled();
      completed = await _downloadSurahInternal(
        surahNumber: surah,
        edition: edition,
        onProgress: onProgress,
        completedBefore: completed,
        totalTracks: total,
      );
    }
  }

  Future<int> _downloadSurahInternal({
    required int surahNumber,
    required String edition,
    required void Function(QuranDownloadProgress progress) onProgress,
    required int completedBefore,
    required int totalTracks,
    int? onlyAyah,
  }) async {
    if (surahNumber < 1 || surahNumber > 114) {
      throw ArgumentError('رقم السورة غير صحيح');
    }
    await _ensureManifest();
    if (completedBefore == 0 && totalTracks == 0) {
      _cancelRequested = false;
    }

    final uri = Uri.parse('$_apiBase/surah/$surahNumber/$edition');
    final apiClient = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    late final String body;
    try {
      final request = await apiClient
          .getUrl(uri)
          .timeout(const Duration(seconds: 20));
      final response = await request
          .close()
          .timeout(const Duration(seconds: 30));
      if (response.statusCode != HttpStatus.ok) {
        await response.drain<void>();
        throw HttpException(
          'تعذر جلب قائمة آيات السورة (${response.statusCode})',
        );
      }
      body = await utf8.decoder.bind(response).join();
    } finally {
      apiClient.close(force: true);
    }
    final decoded = jsonDecode(body);
    if (decoded is! Map || decoded['code'] != 200) {
      throw const FormatException('استجابة بيانات التلاوة غير صالحة');
    }
    final data = decoded['data'];
    final ayahs = data is Map ? data['ayahs'] : null;
    if (ayahs is! List || ayahs.isEmpty) {
      throw const FormatException('لا توجد روابط صوتية لهذه السورة');
    }

    final total = onlyAyah != null ? 1 : (totalTracks > 0 ? totalTracks : ayahs.length);
    var completed = completedBefore;
    for (final raw in ayahs) {
      if (_cancelRequested) throw const _QuranDownloadCancelled();
      if (raw is! Map) continue;
      final ayah = raw['numberInSurah'];
      final audio = raw['audio']?.toString();
      if (ayah is! int || audio == null || audio.isEmpty) continue;
      if (onlyAyah != null && ayah != onlyAyah) continue;

      final existing = await getDownloadedAyahPath(
        edition: edition,
        surahNumber: surahNumber,
        ayahNumber: ayah,
      );
      if (existing != null) {
        completed++;
        onProgress(QuranDownloadProgress(
          totalTracks: total,
          completedTracks: completed,
          surahNumber: surahNumber,
          ayahNumber: ayah,
          currentBytes: 0,
          expectedBytes: 0,
          message: 'تم التحقق من ملف موجود',
        ));
        continue;
      }

      final audioUri = Uri.tryParse(audio);
      if (audioUri == null ||
          (audioUri.scheme != 'https' && audioUri.scheme != 'http')) {
        throw const FormatException('رابط أحد الملفات الصوتية غير صالح');
      }
      final root = await _root();
      final folder = Directory('${root.path}/$edition/surah_${surahNumber.toString().padLeft(3, '0')}');
      await folder.create(recursive: true);
      final name = 'ayah_${ayah.toString().padLeft(3, '0')}.mp3';
      final destination = File('${folder.path}/$name');
      final temporary = File('${destination.path}.part');
      await _downloadFile(
        audioUri,
        temporary,
        (received, expected) {
          onProgress(QuranDownloadProgress(
            totalTracks: total,
            completedTracks: completed,
            surahNumber: surahNumber,
            ayahNumber: ayah,
            currentBytes: received,
            expectedBytes: expected,
            message: 'جارٍ تنزيل السورة $surahNumber - الآية $ayah',
          ));
        },
      );
      final size = await temporary.length();
      if (size < 512) {
        await temporary.delete();
        throw const FormatException('الملف الصوتي المحمّل غير مكتمل');
      }
      if (await destination.exists()) await destination.delete();
      await temporary.rename(destination.path);
      _manifest[_key(edition, surahNumber, ayah)] = destination.path;
      await _saveManifest();
      completed++;
      onProgress(QuranDownloadProgress(
        totalTracks: total,
        completedTracks: completed,
        surahNumber: surahNumber,
        ayahNumber: ayah,
        currentBytes: size,
        expectedBytes: size,
        message: 'تم تنزيل الآية $ayah',
      ));
    }
    if (onlyAyah == null) {
      _manifest[_completeKey(edition, surahNumber)] = 'true';
      await _saveManifest();
    }
    return completed;
  }

  Future<void> _downloadFile(
    Uri uri,
    File destination,
    void Function(int received, int expected) onProgress,
  ) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 25);
    _activeClient = client;
    try {
      final request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      final response = await request.close().timeout(const Duration(seconds: 60));
      if (response.statusCode != HttpStatus.ok) {
        await response.drain<void>();
        throw HttpException('فشل تنزيل ملف صوتي (${response.statusCode})', uri: uri);
      }
      final expected = response.contentLength;
      var received = 0;
      final sink = destination.openWrite();
      try {
        await for (final chunk in response) {
          if (_cancelRequested) throw const _QuranDownloadCancelled();
          sink.add(chunk);
          received += chunk.length;
          onProgress(received, expected);
        }
        await sink.flush();
      } finally {
        await sink.close();
      }
      if (_cancelRequested) throw const _QuranDownloadCancelled();
    } finally {
      client.close(force: _cancelRequested);
      if (identical(_activeClient, client)) _activeClient = null;
      if (_cancelRequested && await destination.exists()) {
        await destination.delete();
      }
    }
  }

  Future<void> deleteSurah({
    required int surahNumber,
    required String edition,
  }) async {
    await _ensureManifest();
    final prefix = '$edition|$surahNumber|';
    final keys = _manifest.keys.where((key) => key.startsWith(prefix) || key == _completeKey(edition, surahNumber)).toList();
    for (final key in keys) {
      final path = _manifest[key]!;
      if (path != 'true') {
        final file = File(path);
        if (await file.exists()) await file.delete();
      }
      _manifest.remove(key);
    }
    await _saveManifest();
  }

  Future<void> deleteAllForReciter(String edition) async {
    await _ensureManifest();
    final keys = _manifest.keys.where((key) => key.startsWith('$edition|')).toList();
    for (final key in keys) {
      final path = _manifest[key]!;
      if (path != 'true') {
        final file = File(path);
        if (await file.exists()) await file.delete();
      }
      _manifest.remove(key);
    }
    await _saveManifest();
  }
}

class _QuranDownloadCancelled implements Exception {
  const _QuranDownloadCancelled();
}
