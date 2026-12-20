import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/prayer_settings.dart';
import '../services/prayer_service.dart';
import '../services/settings_service.dart';
import '../services/prayer_theme_service.dart';

class ImsakiahScreen extends StatefulWidget {
  const ImsakiahScreen({super.key});

  @override
  State<ImsakiahScreen> createState() => _ImsakiahScreenState();
}

class _ImsakiahScreenState extends State<ImsakiahScreen> {
  static const _startDateKey = 'imsakiah_ramadan_start_date';
  static const _offsetKey = 'imsakiah_offset_minutes';
  static const _daysKey = 'imsakiah_month_days';

  final PrayerService _prayerService = PrayerService();
  PrayerSettings _settings = const PrayerSettings();
  DateTime _startDate = DateTime.now();
  int _imsakOffset = 10;
  int _monthDays = 30;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final settings = await SettingsService().loadSettings();
      final savedDate = prefs.getString(_startDateKey);
      final parsedDate = savedDate == null ? null : DateTime.tryParse(savedDate);
      if (!mounted) return;
      setState(() {
        _settings = settings;
        _startDate = parsedDate == null
            ? DateUtils.dateOnly(DateTime.now())
            : DateUtils.dateOnly(parsedDate);
        _imsakOffset = (prefs.getInt(_offsetKey) ?? 10).clamp(0, 30);
        _monthDays = (prefs.getInt(_daysKey) ?? 30) == 29 ? 29 : 30;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_startDateKey, _startDate.toIso8601String());
    await prefs.setInt(_offsetKey, _imsakOffset);
    await prefs.setInt(_daysKey, _monthDays);
  }

  String _two(int value) => value.toString().padLeft(2, '0');

  String _dateLabel(DateTime date) =>
      '${_two(date.day)}/${_two(date.month)}/${date.year}';

  String _time(DateTime date) {
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final suffix = date.hour >= 12 ? 'م' : 'ص';
    return '${_two(hour)}:${_two(date.minute)} $suffix';
  }

  List<Map<String, dynamic>> _buildDays() {
    return List.generate(_monthDays, (index) {
      final date = DateTime(_startDate.year, _startDate.month, _startDate.day + index);
      final times = _prayerService.getPrayerSchedule(settings: _settings, date: date);
      final fajr = times['الفجر']!;
      return {
        'day': index + 1,
        'date': date,
        'imsak': fajr.subtract(Duration(minutes: _imsakOffset)),
        'fajr': fajr,
        'sunrise': times['الشروق']!,
        'dhuhr': times['الظهر']!,
        'asr': times['العصر']!,
        'maghrib': times['المغرب']!,
        'isha': times['العشاء']!,
      };
    });
  }

  Future<void> _chooseStartDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
      helpText: 'حدد أول يوم من رمضان حسب إعلان بلدك',
      confirmText: 'اعتماد التاريخ',
      cancelText: 'إلغاء',
    );
    if (selected == null) return;
    setState(() => _startDate = DateUtils.dateOnly(selected));
    await _saveSettings();
  }

  Future<void> _copySchedule(List<Map<String, dynamic>> days) async {
    final buffer = StringBuffer()
      ..writeln('إمساكية PRAYER AZAN')
      ..writeln('الموقع: ${_settings.cityName}، ${_settings.countryName}')
      ..writeln('بداية الإمساكية: ${_dateLabel(_startDate)}')
      ..writeln('الإمساك قبل الفجر بـ $_imsakOffset دقيقة')
      ..writeln('');
    for (final day in days) {
      buffer.writeln(
        'اليوم ${day['day']} | ${_dateLabel(day['date'] as DateTime)}'
        ' | الإمساك ${_time(day['imsak'] as DateTime)}'
        ' | الفجر ${_time(day['fajr'] as DateTime)}'
        ' | الظهر ${_time(day['dhuhr'] as DateTime)}'
        ' | العصر ${_time(day['asr'] as DateTime)}'
        ' | المغرب ${_time(day['maghrib'] as DateTime)}'
        ' | العشاء ${_time(day['isha'] as DateTime)}',
      );
    }
    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم نسخ الإمساكية كاملة')),
    );
  }

  Widget _timeCell(String label, String value, Color color, {bool highlight = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 9),
      decoration: BoxDecoration(
        color: highlight ? color.withValues(alpha: 0.10) : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: TextStyle(fontSize: 10, color: color.withValues(alpha: 0.8), fontWeight: FontWeight.w600)),
          const SizedBox(height: 5),
          Text(value, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w800), textAlign: TextAlign.center),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = PrayerThemeService.instance.palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final foreground = dark ? Colors.white : const Color(0xFF34233B);
    final muted = dark ? Colors.white70 : const Color(0xFF847581);
    final card = dark ? const Color(0xFF211D27) : Colors.white;
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('إمساكية رمضان')),
        body: Center(child: CircularProgressIndicator(color: palette.primary)),
      );
    }
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('إمساكية رمضان')),
        body: Center(child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('تعذر تحميل إعدادات الإمساكية: $_error', textAlign: TextAlign.center),
        )),
      );
    }

    final days = _buildDays();
    final today = DateUtils.dateOnly(DateTime.now());
    final todayIndex = today.difference(_startDate).inDays;
    final todayEntry = todayIndex >= 0 && todayIndex < days.length ? days[todayIndex] : null;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: dark ? palette.darkBackground : palette.lightBackground,
        appBar: AppBar(
          title: const Text('إمساكية رمضان'),
          actions: [
            IconButton(
              tooltip: 'نسخ الإمساكية',
              onPressed: () => _copySchedule(days),
              icon: const Icon(Icons.copy_all_rounded),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: LinearGradient(
                  colors: [palette.primary, Color.lerp(palette.primary, Colors.black, 0.28)!],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Icon(Icons.nightlight_round, color: Colors.white, size: 25),
                    const SizedBox(width: 9),
                    const Expanded(child: Text('رمضان يجمعنا', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900))),
                    IconButton(onPressed: () => _copySchedule(days), icon: const Icon(Icons.share_rounded, color: Colors.white), tooltip: 'نسخ ومشاركة'),
                  ]),
                  const SizedBox(height: 8),
                  Text('${_settings.cityName}، ${_settings.countryName}', style: const TextStyle(color: Colors.white70)),
                  const SizedBox(height: 16),
                  const Text('بداية الإمساكية', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  const SizedBox(height: 4),
                  Row(children: [
                    Expanded(child: Text(_dateLabel(_startDate), style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.bold))),
                    OutlinedButton.icon(
                      onPressed: _chooseStartDate,
                      style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white70)),
                      icon: const Icon(Icons.edit_calendar, size: 17),
                      label: const Text('تعديل'),
                    ),
                  ]),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (todayEntry != null)
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(18), border: Border.all(color: palette.accent.withValues(alpha: 0.55))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('مواعيد اليوم — اليوم ${todayEntry['day']} من رمضان', style: TextStyle(color: foreground, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: _timeCell('الإمساك', _time(todayEntry['imsak']), palette.primary, highlight: true)),
                    Expanded(child: _timeCell('الفجر', _time(todayEntry['fajr']), palette.primary)),
                    Expanded(child: _timeCell('الإفطار', _time(todayEntry['maghrib']), palette.primary, highlight: true)),
                  ]),
                ]),
              )
            else
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(16)),
                child: Text('التاريخ الحالي خارج نطاق الإمساكية المحددة. يمكنك تعديل تاريخ بدايتها.', style: TextStyle(color: muted)),
              ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(18)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('ضبط الإمساك', style: TextStyle(color: foreground, fontSize: 15, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text('يُحسب موعد الإمساك قبل الفجر بعدد الدقائق الذي تحدده.', style: TextStyle(color: muted, fontSize: 12)),
                Slider(
                  value: _imsakOffset.toDouble(),
                  min: 0,
                  max: 30,
                  divisions: 30,
                  activeColor: palette.primary,
                  label: '$_imsakOffset دقيقة',
                  onChanged: (value) => setState(() => _imsakOffset = value.round()),
                  onChangeEnd: (_) => _saveSettings(),
                ),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text('وقت الفجر نفسه', style: TextStyle(color: muted, fontSize: 11)),
                  Text('$_imsakOffset دقيقة قبل الفجر', style: TextStyle(color: palette.primary, fontWeight: FontWeight.bold, fontSize: 12)),
                ]),
                const Divider(height: 24),
                Text('عدد أيام رمضان', style: TextStyle(color: foreground, fontWeight: FontWeight.w700)),
                const SizedBox(height: 9),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 29, label: Text('29 يوماً')),
                    ButtonSegment(value: 30, label: Text('30 يوماً')),
                  ],
                  selected: {_monthDays},
                  onSelectionChanged: (values) async {
                    setState(() => _monthDays = values.first);
                    await _saveSettings();
                  },
                ),
              ]),
            ),
            const SizedBox(height: 18),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('جدول الإمساكية', style: TextStyle(color: foreground, fontSize: 18, fontWeight: FontWeight.w900)),
              Text('$_monthDays يوماً', style: TextStyle(color: muted, fontSize: 12)),
            ]),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(16), border: Border.all(color: palette.primary.withValues(alpha: 0.12))),
              child: Column(children: [
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 7),
                  decoration: BoxDecoration(color: palette.primary, borderRadius: const BorderRadius.vertical(top: Radius.circular(15))),
                  child: const Row(children: [
                    SizedBox(width: 36, child: Text('يوم', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold), textAlign: TextAlign.center)),
                    Expanded(child: Text('التاريخ', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold), textAlign: TextAlign.center)),
                    Expanded(child: Text('الإمساك', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold), textAlign: TextAlign.center)),
                    Expanded(child: Text('الفجر', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold), textAlign: TextAlign.center)),
                    Expanded(child: Text('الظهر', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold), textAlign: TextAlign.center)),
                    Expanded(child: Text('العصر', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold), textAlign: TextAlign.center)),
                    Expanded(child: Text('المغرب', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold), textAlign: TextAlign.center)),
                    Expanded(child: Text('العشاء', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold), textAlign: TextAlign.center)),
                  ]),
                ),
                for (final day in days)
                  Container(
                    decoration: BoxDecoration(
                      color: (day['day'] as int).isOdd ? palette.primary.withValues(alpha: dark ? 0.12 : 0.035) : Colors.transparent,
                      border: Border(bottom: BorderSide(color: muted.withValues(alpha: 0.12))),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 4),
                    child: Row(children: [
                      SizedBox(width: 36, child: Text('${day['day']}', textAlign: TextAlign.center, style: TextStyle(color: palette.primary, fontWeight: FontWeight.w900, fontSize: 11))),
                      Expanded(child: Text(_dateLabel(day['date']), textAlign: TextAlign.center, style: TextStyle(color: foreground, fontSize: 10))),
                      Expanded(child: Text(_time(day['imsak']), textAlign: TextAlign.center, style: TextStyle(color: palette.primary, fontSize: 10, fontWeight: FontWeight.w800))),
                      Expanded(child: Text(_time(day['fajr']), textAlign: TextAlign.center, style: TextStyle(color: foreground, fontSize: 10))),
                      Expanded(child: Text(_time(day['dhuhr']), textAlign: TextAlign.center, style: TextStyle(color: foreground, fontSize: 10))),
                      Expanded(child: Text(_time(day['asr']), textAlign: TextAlign.center, style: TextStyle(color: foreground, fontSize: 10))),
                      Expanded(child: Text(_time(day['maghrib']), textAlign: TextAlign.center, style: TextStyle(color: palette.primary, fontSize: 10, fontWeight: FontWeight.w800))),
                      Expanded(child: Text(_time(day['isha']), textAlign: TextAlign.center, style: TextStyle(color: foreground, fontSize: 10))),
                    ]),
                  ),
              ]),
            ),
            const SizedBox(height: 12),
            Text('ملاحظة: يتم حساب المواقيت حسب الموقع وطريقة الحساب والمذهب المسجلين في إعدادات التطبيق. تاريخ بداية رمضان قد يختلف حسب الرؤية الشرعية؛ اضبطه وفق الإعلان الرسمي في بلدك. الإمساك هنا وقت اختياري قبل الفجر وليس موعداً شرعياً مستقلاً.', style: TextStyle(color: muted, fontSize: 11, height: 1.6)),
          ],
        ),
      ),
    );
  }
}
