import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Caches one authentic Madani Mushaf SVG page at a time.
/// Page SVGs are served by Al Furqan's documented Quran Text v2 API.
class QuranMushafPageService {
  QuranMushafPageService._();
  static final QuranMushafPageService instance = QuranMushafPageService._();

  Future<Directory> _directory() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/quran_mushaf_svg');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File> _fileFor(int page) async {
    if (page < 1 || page > 604) {
      throw RangeError.range(page, 1, 604, 'page');
    }
    final dir = await _directory();
    return File('${dir.path}/page_${page.toString().padLeft(3, '0')}.svg');
  }

  Future<bool> isPageSaved(int page) async {
    final file = await _fileFor(page);
    return await file.exists() && await file.length() > 1024;
  }

  /// Returns a previously cached page immediately, without network access.
  Future<String?> getCachedPageSvg(int page) async {
    final file = await _fileFor(page);
    if (!await file.exists() || await file.length() <= 1024) return null;
    final cached = await file.readAsString();
    return cached.contains('<svg') ? cached : null;
  }

  bool _cancelRequested = false;

  Future<void> cancelDownloads() async {
    _cancelRequested = true;
  }

  Future<void> downloadAllPages({
    required void Function(int completed, int total) onProgress,
  }) async {
    _cancelRequested = false;
    for (var page = 1; page <= 604; page++) {
      if (_cancelRequested) throw const _MushafDownloadCancelled();
      await getPageSvg(page);
      onProgress(page, 604);
    }
  }

  Future<String> getPageSvg(int page, {bool forceRefresh = false}) async {
    final file = await _fileFor(page);
    if (!forceRefresh && await file.exists() && await file.length() > 1024) {
      final cached = await file.readAsString();
      if (cached.contains('<svg')) return cached;
    }

    if (_cancelRequested) {
      throw const _MushafDownloadCancelled();
    }
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      final uri = Uri.parse(
        'https://alfurqan.online/api/v1/quran-text/v2/page/$page',
      );
      final request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.acceptHeader, 'image/svg+xml');
      final response = await request.close().timeout(
        const Duration(seconds: 45),
      );
      if (_cancelRequested) {
        await response.drain<void>();
        throw const _MushafDownloadCancelled();
      }
      if (response.statusCode != HttpStatus.ok) {
        await response.drain<void>();
        throw HttpException(
          'تعذر تحميل صفحة المصحف رقم $page (HTTP ${response.statusCode})',
        );
      }
      final bytes = await response.fold<List<int>>(<int>[], (all, chunk) => all..addAll(chunk));
      if (_cancelRequested) throw const _MushafDownloadCancelled();
      final body = utf8.decode(bytes, allowMalformed: false);
      if (!body.contains('<svg') || body.length < 1024) {
        throw const FormatException('ملف صفحة المصحف غير صالح');
      }
      final temp = File('${file.path}.part');
      await temp.writeAsString(body, flush: true);
      if (await file.exists()) await file.delete();
      await temp.rename(file.path);
      return body;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> deleteCachedPage(int page) async {
    final file = await _fileFor(page);
    if (await file.exists()) await file.delete();
  }
}

class _MushafDownloadCancelled implements Exception {
  const _MushafDownloadCancelled();
}
