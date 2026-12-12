import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// Reads the complete Madani Mushaf from bundled app assets.
/// All 604 Hafs pages are packaged at build time; reading never needs a network.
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

  Future<bool> isPageSaved(int page) async =>
      await getCachedPageSvg(page) != null;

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

  /// Returns a bundled page (or its local disk copy) without network access.
  Future<String?> getCachedPageSvg(int page) async {
    if (page < 1 || page > 604) {
      throw RangeError.range(page, 1, 604, 'page');
    }
    final memory = _memoryPages[page];
    if (memory != null) return memory;
    final file = await _fileFor(page);
    if (await file.exists() && await file.length() > 1024) {
      final cached = await file.readAsString();
      if (cached.contains('<svg')) {
        _remember(page, cached);
        return cached;
      }
    }
    try {
      final bundled = await rootBundle.loadString(_assetPath(page));
      if (!bundled.contains('<svg') || bundled.length < 1024) return null;
      _remember(page, bundled);
      return bundled;
    } catch (_) {
      return null;
    }
  }

  String _assetPath(int page) =>
      'assets/mushaf_pages/${page.toString().padLeft(3, '0')}.svg';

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
    if (_cancelRequested) throw const _MushafDownloadCancelled();
    final file = await _fileFor(page);
    final body = await rootBundle.loadString(_assetPath(page));
    if (!body.contains('<svg') || body.length < 1024) {
      throw FormatException('ملف صفحة المصحف رقم $page غير صالح');
    }
    if (_cancelRequested) throw const _MushafDownloadCancelled();
    final temp = File('${file.path}.part');
    await temp.writeAsString(body, flush: true);
    if (await file.exists()) await file.delete();
    await temp.rename(file.path);
    _remember(page, body);
    return body;
  }

  Future<void> deleteCachedPage(int page) async {
    final file = await _fileFor(page);
    if (await file.exists()) await file.delete();
  }
}

class _MushafDownloadCancelled implements Exception {
  const _MushafDownloadCancelled();
}
