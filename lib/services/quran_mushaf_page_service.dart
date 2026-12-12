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

  // Keep a small in-memory window so page changes and screen re-entry
  // do not repeatedly read and parse the same SVG from disk.
  final Map<int, String> _memoryPages = <int, String>{};
  final Map<int, Future<String>> _inFlight = <int, Future<String>>{};

  void _remember(int page, String svg) {
    _memoryPages.remove(page);
    _memoryPages[page] = svg;
    while (_memoryPages.length > 5) {
      _memoryPages.remove(_memoryPages.keys.first);
    }
  }

  /// Returns an already cached page without making a network request.
  Future<String?> getCachedPageSvg(int page) async {
    final memory = _memoryPages[page];
    if (memory != null) return memory;
    final file = await _fileFor(page);
    if (!await file.exists() || await file.length() <= 1024) return null;
    final cached = await file.readAsString();
    if (!cached.contains('<svg')) return null;
    _remember(page, cached);
    return cached;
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

  Future<void> prefetchPage(int page) async {
    if (page < 1 || page > 604 || _cancelRequested) return;
    try {
      await getPageSvg(page);
    } catch (_) {
      // Prefetch is best-effort; it must never interrupt reading.
    }
  }

  Future<String> getPageSvg(int page, {bool forceRefresh = false}) async {
    if (page < 1 || page > 604) {
      throw RangeError.range(page, 1, 604, 'page');
    }
    if (!forceRefresh) {
      final memory = _memoryPages[page];
      if (memory != null) return memory;
      final pending = _inFlight[page];
      if (pending != null) return pending;
    }

    final future = _fetchAndCachePage(page, forceRefresh: forceRefresh);
    _inFlight[page] = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlight[page], future)) _inFlight.remove(page);
    }
  }

  Future<String> _fetchAndCachePage(
    int page, {
    required bool forceRefresh,
  }) async {
    final file = await _fileFor(page);
    if (!forceRefresh && await file.exists() && await file.length() > 1024) {
      final cached = await file.readAsString();
      if (cached.contains('<svg')) {
        _remember(page, cached);
        return cached;
      }
    }

    if (_cancelRequested) throw const _MushafDownloadCancelled();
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
      final bytes = await response.fold<List<int>>(
        <int>[],
        (all, chunk) => all..addAll(chunk),
      );
      if (_cancelRequested) throw const _MushafDownloadCancelled();
      final body = utf8.decode(bytes, allowMalformed: false);
      if (!body.contains('<svg') || body.length < 1024) {
        throw const FormatException('ملف صفحة المصحف غير صالح');
      }
      final temp = File('${file.path}.part');
      await temp.writeAsString(body, flush: true);
      if (await file.exists()) await file.delete();
      await temp.rename(file.path);
      _remember(page, body);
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
