import 'package:flutter/material.dart';

import '../services/quran_download_service.dart';
import '../services/quran_reciters.dart';

class QuranDownloadsScreen extends StatefulWidget {
  final List<dynamic> surahs;
  final String initialReciter;

  const QuranDownloadsScreen({
    super.key,
    required this.surahs,
    required this.initialReciter,
  });

  @override
  State<QuranDownloadsScreen> createState() => _QuranDownloadsScreenState();
}

class _QuranDownloadsScreenState extends State<QuranDownloadsScreen> {
  String _reciter = 'مشاري العفاسي';
  int _surahNumber = 1;
  bool _busy = false;
  bool _cancelled = false;
  QuranDownloadProgress? _progress;
  List<int> _downloaded = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _reciter = quranReciters.containsKey(widget.initialReciter)
        ? widget.initialReciter
        : quranReciters.keys.first;
    _refresh();
  }

  String get _edition => quranReciters[_reciter]!;

  Future<void> _refresh() async {
    try {
      final result = await QuranDownloadService.instance
          .getDownloadedSurahs(_edition);
      if (!mounted) return;
      setState(() {
        _downloaded = result;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    }
  }

  Future<void> _chooseReciter() async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFFFFFEFA),
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(
              title: Text('اختر القارئ', textAlign: TextAlign.center),
            ),
            ...quranReciters.keys.map((name) => ListTile(
              title: Text(name, textAlign: TextAlign.right),
              trailing: name == _reciter
                  ? const Icon(Icons.check_circle, color: Color(0xFFE5C891))
                  : null,
              onTap: () => Navigator.pop(context, name),
            )),
          ],
        ),
      ),
    );
    if (selected == null || !mounted) return;
    if (_busy) return;
    setState(() {
      _reciter = selected;
      _downloaded = [];
    });
    await _refresh();
  }

  Future<void> _chooseSurah() async {
    final selected = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: const Color(0xFFFFFEFA),
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(
              title: Text('اختر السورة', textAlign: TextAlign.center),
            ),
            ...widget.surahs.map((raw) {
              final number = (raw as dynamic).number as int;
              final name = raw.arabicName as String;
              return ListTile(
                title: Text(name, textAlign: TextAlign.right),
                subtitle: Text('السورة رقم $number'),
                trailing: number == _surahNumber
                    ? const Icon(Icons.check_circle, color: Color(0xFFE5C891))
                    : null,
                onTap: () => Navigator.pop(context, number),
              );
            }),
          ],
        ),
      ),
    );
    if (selected != null && mounted) {
      setState(() => _surahNumber = selected);
    }
  }

  Future<void> _runDownload({required bool wholeQuran}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _cancelled = false;
      _error = null;
      _progress = null;
    });
    try {
      final service = QuranDownloadService.instance;
      void update(QuranDownloadProgress value) {
        if (!mounted) return;
        setState(() => _progress = value);
      }

      if (wholeQuran) {
        await service.downloadWholeQuran(
          edition: _edition,
          onProgress: update,
        );
      } else {
        await service.downloadSurah(
          surahNumber: _surahNumber,
          edition: _edition,
          onProgress: update,
        );
      }
      await _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(wholeQuran
                ? 'اكتمل تنزيل القرآن الكريم لهذا القارئ'
                : 'اكتمل تنزيل السورة'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted) setState(() => _busy = false);
      await _refresh();
    }
  }

  Future<void> _cancelDownload() async {
    setState(() => _cancelled = true);
    await QuranDownloadService.instance.cancel();
  }

  Future<void> _deleteSurah(int number) async {
    if (_busy) return;
    await QuranDownloadService.instance.deleteSurah(
      surahNumber: number,
      edition: _edition,
    );
    await _refresh();
  }

  Future<void> _deleteAll() async {
    if (_busy || _downloaded.isEmpty) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف تنزيلات القارئ؟'),
        content: const Text('سيتم حذف جميع الملفات المحمّلة لهذا القارئ من الجهاز.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    await QuranDownloadService.instance.deleteAllForReciter(_edition);
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    const purple = Color(0xFF3A2543);
    const gold = Color(0xFFE5C891);
    const background = Color(0xFFF8F5EF);
    final progress = _progress;

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: purple,
        foregroundColor: Colors.white,
        title: const Text('تنزيلات المصحف'),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'اختر القارئ',
                    style: TextStyle(fontWeight: FontWeight.bold, color: purple),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _chooseReciter,
                    icon: const Icon(Icons.record_voice_over),
                    label: Text(_reciter),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'تنزيل القرآن كاملًا',
                    style: TextStyle(fontWeight: FontWeight.bold, color: purple),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'تنزيل الآيات الـ 6236 بصوت القارئ المختار. قد يحتاج مساحة تخزين ووقتًا واتصالًا مستقرًا.',
                    style: TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: _busy ? null : () => _runDownload(wholeQuran: true),
                    style: FilledButton.styleFrom(backgroundColor: purple),
                    icon: const Icon(Icons.download),
                    label: const Text('تنزيل القرآن كاملًا'),
                  ),
                  const Divider(height: 26),
                  const Text(
                    'تنزيل سورة واحدة',
                    style: TextStyle(fontWeight: FontWeight.bold, color: purple),
                  ),
                  const SizedBox(height: 5),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _chooseSurah,
                    icon: const Icon(Icons.menu_book),
                    label: Text('اختيار السورة رقم $_surahNumber'),
                  ),
                  FilledButton.icon(
                    onPressed: _busy ? null : () => _runDownload(wholeQuran: false),
                    style: FilledButton.styleFrom(backgroundColor: purple),
                    icon: const Icon(Icons.download_for_offline),
                    label: const Text('تنزيل السورة المختارة'),
                  ),
                ],
              ),
            ),
          ),
          if (_busy) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(progress?.message ?? 'جارٍ تجهيز التنزيل...'),
                    const SizedBox(height: 10),
                    LinearProgressIndicator(
                      value: progress?.fraction,
                      color: gold,
                      backgroundColor: background,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      progress == null
                          ? 'يتم الاتصال بالخدمة...'
                          : '${progress.completedTracks} من ${progress.totalTracks} آية',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _cancelDownload ? null : _cancelDownload,
                      icon: const Icon(Icons.stop_circle_outlined),
                      label: const Text('إيقاف التنزيل'),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (_error != null)
            Card(
              color: Colors.red.shade50,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text('تعذر إكمال التنزيل: $_error'),
              ),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'السور المحمّلة على هذا الجهاز',
                  style: TextStyle(
                    color: purple,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              TextButton(
                onPressed: _busy ? null : _deleteAll,
                child: const Text('حذف الكل'),
              ),
            ],
          ),
          if (_downloaded.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(18),
                child: Text(
                  'لا توجد سور مكتملة التنزيل لهذا القارئ بعد.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else
            ..._downloaded.map((number) {
              final raw = widget.surahs.firstWhere(
                (item) => (item as dynamic).number == number,
              );
              final name = (raw as dynamic).arabicName as String;
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.offline_pin, color: purple),
                  title: Text(name, textAlign: TextAlign.right),
                  subtitle: const Text('متاحة للاستماع دون إنترنت'),
                  trailing: IconButton(
                    tooltip: 'حذف التنزيل',
                    onPressed: _busy ? null : () => _deleteSurah(number),
                    icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                  ),
                ),
              );
            }),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
