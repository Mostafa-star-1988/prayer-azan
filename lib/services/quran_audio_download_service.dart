import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Downloads and manages complete-surah recitations from the AlQuran Cloud CDN.
///
/// Audio files are stored in the app support directory. This service does not
/// start downloads automatically; callers must explicitly request a download.
class QuranAudioDownloadService {
  QuranAudioDownloadService({
    http.Client? client,
    Directory? storageDirectory,
  })  : _client = client ?? http.Client(),
        _providedStorageDirectory = storageDirectory;

  static final QuranAudioDownloadService instance =
      QuranAudioDownloadService();

  static const int defaultBitrate = 64;
  static const int maxAudioBytes = 80 * 1024 * 1024;
  static const Duration requestTimeout = Duration(minutes: 5);

  final http.Client _client;
  final Directory? _providedStorageDirectory;

  Future<Directory> _directory() async {
    final base = _providedStorageDirectory ??
        await getApplicationSupportDirectory();
    final directory = Directory('${base.path}/quran_audio');
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    return directory;
  }

  void _validate(int surahNumber, String edition, int bitrate) {
    if (surahNumber < 1 || surahNumber > 114) {
      throw ArgumentError.value(surahNumber, 'surahNumber');
    }
    if (!RegExp(r'^[a-zA-Z0-9._-]+$').hasMatch(edition)) {
      throw ArgumentError.value(edition, 'edition');
    }
    if (![32, 40, 48, 64, 128, 192].contains(bitrate)) {
      throw ArgumentError.value(bitrate, 'bitrate');
    }
  }

  String _fileName(int surahNumber, String edition, int bitrate) =>
      'surah_${surahNumber}_${edition}_${bitrate}.mp3';

  Future<File> fileFor({
    required int surahNumber,
    required String edition,
    int bitrate = defaultBitrate,
  }) async {
    _validate(surahNumber, edition, bitrate);
    final directory = await _directory();
    return File('${directory.path}/${_fileName(surahNumber, edition, bitrate)}');
  }

  Future<bool> isDownloaded({
    required int surahNumber,
    required String edition,
    int bitrate = defaultBitrate,
  }) async {
    final file = await fileFor(
      surahNumber: surahNumber,
      edition: edition,
      bitrate: bitrate,
    );
    return await file.exists() && await file.length() > 0;
  }

  Future<File> downloadSurah({
    required int surahNumber,
    required String edition,
    int bitrate = defaultBitrate,
    void Function(int receivedBytes, int? totalBytes)? onProgress,
  }) async {
    _validate(surahNumber, edition, bitrate);

    final destination = await fileFor(
      surahNumber: surahNumber,
      edition: edition,
      bitrate: bitrate,
    );
    if (await destination.exists() && await destination.length() > 0) {
      return destination;
    }

    final temporary = File('${destination.path}.part');
    final uri = Uri.https(
      'cdn.islamic.network',
      '/quran/audio-surah/$bitrate/$edition/$surahNumber.mp3',
    );

    try {
      final request = http.Request('GET', uri);
      final response = await _client.send(request).timeout(requestTimeout);

      if (response.statusCode != HttpStatus.ok) {
        throw HttpException(
          'تعذر تنزيل التلاوة (HTTP ${response.statusCode})',
          uri: uri,
        );
      }

      final totalBytes =
          response.contentLength > 0 ? response.contentLength : null;
      if (totalBytes != null && totalBytes > maxAudioBytes) {
        throw const FormatException('حجم ملف التلاوة أكبر من الحد المسموح');
      }

      if (await temporary.exists()) {
        await temporary.delete();
      }

      final sink = temporary.openWrite();
      var receivedBytes = 0;
      try {
        await for (final chunk in response.stream) {
          receivedBytes += chunk.length;
          if (receivedBytes > maxAudioBytes) {
            throw const FormatException('حجم ملف التلاوة أكبر من الحد المسموح');
          }
          sink.add(chunk);
          onProgress?.call(receivedBytes, totalBytes);
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      if (receivedBytes == 0 ||
          (totalBytes != null && receivedBytes != totalBytes)) {
        throw const FormatException('ملف التلاوة الذي تم تنزيله غير مكتمل');
      }

      if (await destination.exists()) {
        await destination.delete();
      }
      return await temporary.rename(destination.path);
    } catch (_) {
      if (await temporary.exists()) {
        await temporary.delete();
      }
      rethrow;
    }
  }

  Future<List<File>> getDownloadedFiles() async {
    final directory = await _directory();
    final files = <File>[];
    await for (final entity in directory.list()) {
      if (entity is File &&
          entity.path.endsWith('.mp3') &&
          !entity.path.endsWith('.part') &&
          await entity.length() > 0) {
        files.add(entity);
      }
    }
    files.sort((a, b) => a.path.compareTo(b.path));
    return files;
  }

  Future<void> deleteSurah({
    required int surahNumber,
    required String edition,
    int bitrate = defaultBitrate,
  }) async {
    final file = await fileFor(
      surahNumber: surahNumber,
      edition: edition,
      bitrate: bitrate,
    );
    if (await file.exists()) {
      await file.delete();
    }
  }

  @visibleForTesting
  Future<void> clearDownloads() async {
    final directory = await _directory();
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  }
}
