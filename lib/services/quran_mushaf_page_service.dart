import 'dart:convert';

import 'package:flutter/services.dart';

/// Offline Madani Mushaf reader.
///
/// The 604 SVG pages are bundled into the app during the Codemagic build.
/// Reading never performs HTTP requests and never copies bundled pages to disk.
class QuranMushafPageService {
  QuranMushafPageService._();
  static final QuranMushafPageService instance = QuranMushafPageService._();

  static const int totalPages = 604;

  // Keep only the current page and a small number of nearby pages in memory.
  // The original SVG files remain bundled locally in the installed app.
  final Map<int, String> _memoryPages = <int, String>{};
  final Map<int, Future<String>> _inFlight = <int, Future<String>>{};
  final Map<int, List<Map<String, dynamic>>> _ayahPolygons =
      <int, List<Map<String, dynamic>>>{};
  bool _cancelRequested = false;

  String _assetPath(int page) =>
      'assets/mushaf_pages/${page.toString().padLeft(3, '0')}.svg';

  String _polygonAssetPath(int page) =>
      'assets/mushaf_polygons/${page.toString().padLeft(3, '0')}.json';

  void _validatePage(int page) {
    if (page < 1 || page > totalPages) {
      throw RangeError.range(page, 1, totalPages, 'page');
    }
  }

  void _remember(int page, String svg) {
    _memoryPages.remove(page);
    _memoryPages[page] = svg;
    while (_memoryPages.length > 3) {
      _memoryPages.remove(_memoryPages.keys.first);
    }
  }

  /// Loads a bundled page directly. No network or filesystem access is used.
  Future<String?> getCachedPageSvg(int page) async {
    _validatePage(page);
    final memory = _memoryPages[page];
    if (memory != null) return memory;

    try {
      final pending = _inFlight[page] ?? _loadBundledPage(page);
      _inFlight[page] = pending;
      final svg = await pending;
      return svg;
    } catch (_) {
      return null;
    } finally {
      _inFlight.remove(page);
    }
  }

  Future<String> _loadBundledPage(int page) async {
    final svg = await rootBundle.loadString(_assetPath(page));
    if (!svg.contains('<svg') || svg.length < 1024) {
      throw FormatException('ملف صفحة المصحف رقم $page غير صالح');
    }
    _remember(page, svg);
    return svg;
  }

  Future<String> getHighlightedPageSvg(
    int page, int surah, int ayah, {String color = '#E5C891'}
  ) async {
    final svg = await getPageSvg(page);
    final polygons = _ayahPolygons[page] ??= await _loadAyahPolygons(page);
    Map<String, dynamic>? match;
    for (final item in polygons) {
      if (item['surahNumber'] == surah && item['ayahNumber'] == ayah) {
        match = item;
        break;
      }
    }
    if (match == null) return svg;
    final polygon = (match['polygon'] ?? '').toString().trim();
    if (polygon.isEmpty) return svg;
    final path = polygon.startsWith('M') ? polygon : _pointListToPath(polygon);
    if (path.isEmpty) return svg;
    final overlay = '<path d="$path" fill="$color" fill-opacity="0.42" '
        'stroke="$color" stroke-width="0.8" pointer-events="none"/>';
    final closing = svg.lastIndexOf('</svg>');
    if (closing < 0) throw FormatException('SVG page $page has no closing tag');
    return svg.replaceRange(closing, closing, overlay);
  }

  Future<List<Map<String, dynamic>>> _loadAyahPolygons(int page) async {
    final raw = await rootBundle.loadString(_polygonAssetPath(page));
    final decoded = jsonDecode(raw);
    if (decoded is! List) throw FormatException('Invalid ayah polygons for page $page');
    return decoded.whereType<Map>().map((item) =>
      Map<String, dynamic>.from(item)
    ).toList(growable: false);
  }

  String _pointListToPath(String points) {
    final values = RegExp(r'-?\d+(?:\.\d+)?')
        .allMatches(points).map((m) => m.group(0)!).toList();
    if (values.length < 6 || values.length.isOdd) return '';
    final pairs = <String>[];
    for (var i = 0; i < values.length; i += 2) {
      pairs.add('\${values[i]} \${values[i + 1]}');
    }
    return 'M \${pairs.join(' L ')} Z';
  }

  Future<bool> isPageSaved(int page) async =>
      await getCachedPageSvg(page) != null;

  Future<void> cancelDownloads() async {
    _cancelRequested = true;
  }

  /// Verifies all 604 bundled pages. This is an integrity check, not a
  /// download: all pages are already included in the installed application.
  Future<void> downloadAllPages({
    required void Function(int completed, int total) onProgress,
  }) async {
    _cancelRequested = false;
    for (var page = 1; page <= totalPages; page++) {
      if (_cancelRequested) throw const _MushafDownloadCancelled();
      try {
        final svg = await rootBundle.loadString(_assetPath(page));
        if (!svg.contains('<svg') || svg.length < 1024) {
          throw FormatException('ملف صفحة المصحف رقم $page غير صالح');
        }
      } catch (error) {
        throw StateError(
          'صفحة المصحف رقم $page غير موجودة داخل التطبيق. '
          'أعد البناء بعد تجهيز ملفات المصحف. التفاصيل: $error',
        );
      }
      onProgress(page, totalPages);
    }
  }

  Future<void> prefetchPage(int page) async {
    if (page < 1 || page > totalPages || _cancelRequested) return;
    try {
      await getPageSvg(page);
    } catch (_) {
      // Prefetch is best-effort and must never interrupt reading.
    }
  }

  Future<String> getPageSvg(int page, {bool forceRefresh = false}) async {
    _validatePage(page);
    if (!forceRefresh) {
      final memory = _memoryPages[page];
      if (memory != null) return memory;
      final pending = _inFlight[page];
      if (pending != null) return pending;
    }
    final future = _loadBundledPage(page);
    _inFlight[page] = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlight[page], future)) _inFlight.remove(page);
    }
  }

  Future<void> deleteCachedPage(int page) async {
    _validatePage(page);
    _memoryPages.remove(page);
  }
}

class _MushafDownloadCancelled implements Exception {
  const _MushafDownloadCancelled();
}
