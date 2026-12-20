import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../services/prayer_theme_service.dart';

class HijriCalendarScreen extends StatefulWidget {
  const HijriCalendarScreen({super.key});

  @override
  State<HijriCalendarScreen> createState() => _HijriCalendarScreenState();
}

class _HijriCalendarScreenState extends State<HijriCalendarScreen> {
  static const _monthNames = <String>[
    'محرم', 'صفر', 'ربيع الأول', 'ربيع الآخر',
    'جمادى الأولى', 'جمادى الآخرة', 'رجب', 'شعبان',
    'رمضان', 'شوال', 'ذو القعدة', 'ذو الحجة',
  ];
  static const _weekdayNames = <String>[
    'الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت',
  ];
  static const _adjustmentKey = 'hijri_calendar_adjustment';

  int _year = 1448;
  int _month = 1;
  int _adjustment = 0;
  List<Map<String, dynamic>> _days = [];
  Map<String, dynamic>? _selectedDay;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    final prefs = await SharedPreferences.getInstance();
    _adjustment = (prefs.getInt(_adjustmentKey) ?? 0).clamp(-2, 2).toInt();
    try {
      final now = DateTime.now();
      final response = await http.get(
        Uri.parse('https://api.aladhan.com/v1/gToH/${_formatGregorian(now)}'),
      ).timeout(const Duration(seconds: 12));
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final hijri = body['data']['hijri'] as Map<String, dynamic>;
        _year = int.tryParse(hijri['year'].toString()) ?? _year;
        _month = int.tryParse(hijri['month']['number'].toString()) ?? _month;
      }
    } catch (_) {
      // Keep a sensible default and let the selected month load from cache/API.
    }
    if (!mounted) return;
    await _loadMonth();
  }

  String _formatGregorian(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}-${date.month.toString().padLeft(2, '0')}-${date.year}';

  String _cacheKey() => 'hijri_calendar_${_year}_${_month}_$_adjustment';

  Future<void> _loadMonth() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getString(_cacheKey());
    if (cached != null) {
      try {
        final decoded = jsonDecode(cached) as List;
        _applyDays(decoded);
        if (mounted) setState(() => _loading = false);
      } catch (_) {}
    }

    try {
      final uri = Uri.https(
        'api.aladhan.com',
        '/v1/hToGCalendar/$_year/$_month',
        {'adjustment': '$_adjustment'},
      );
      final response = await http.get(uri).timeout(const Duration(seconds: 18));
      if (response.statusCode != 200) {
        throw Exception('تعذر تحميل بيانات الشهر');
      }
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final data = decoded['data'];
      if (data is! List || data.isEmpty) {
        throw Exception('لا توجد بيانات لهذا الشهر');
      }
      await prefs.setString(_cacheKey(), jsonEncode(data));
      if (!mounted) return;
      _applyDays(data);
      setState(() => _loading = false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (_days.isEmpty) _error = 'تعذر تحميل التقويم. تحقق من اتصال الإنترنت وحاول مرة أخرى.';
      });
    }
  }

  void _applyDays(List<dynamic> raw) {
    final parsed = raw.whereType<Map>().map((item) {
      return Map<String, dynamic>.from(item);
    }).toList();
    parsed.sort((a, b) {
      final da = int.tryParse(a['hijri']?['day']?.toString() ?? '') ?? 0;
      final db = int.tryParse(b['hijri']?['day']?.toString() ?? '') ?? 0;
      return da.compareTo(db);
    });
    _days = parsed;
    if (_days.isNotEmpty) {
      final today = DateTime.now();
      _selectedDay = _days.firstWhere(
        (item) {
          final date = item['gregorian']?['date']?.toString();
          return date == _formatGregorian(today);
        },
        orElse: () => _days.first,
      );
    }
  }

  Future<void> _changeMonth(int delta) async {
    var month = _month + delta;
    var year = _year;
    if (month < 1) {
      month = 12;
      year--;
    } else if (month > 12) {
      month = 1;
      year++;
    }
    setState(() {
      _month = month;
      _year = year;
      _days = [];
      _selectedDay = null;
    });
    await _loadMonth();
  }

  Future<void> _setAdjustment(int value) async {
    setState(() {
      _adjustment = value;
      _days = [];
      _selectedDay = null;
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_adjustmentKey, value);
    await _loadMonth();
  }

  String _gregorianLabel(Map<String, dynamic> item) {
    final value = item['gregorian']?['date']?.toString() ?? '';
    final parts = value.split('-');
    if (parts.length != 3) return value;
    return '${parts[0]}/${parts[1]}/${parts[2]}';
  }

  List<String> _holidays(Map<String, dynamic> item) {
    final values = item['hijri']?['holidays'];
    if (values is! List) return [];
    return values.map((value) => value.toString()).where((value) => value.trim().isNotEmpty).toList();
  }

  int _leadingDays() {
    if (_days.isEmpty) return 0;
    final date = _days.first['gregorian']?['date']?.toString() ?? '';
    final parts = date.split('-');
    if (parts.length != 3) return 0;
    final day = int.tryParse(parts[0]) ?? 1;
    final month = int.tryParse(parts[1]) ?? 1;
    final year = int.tryParse(parts[2]) ?? 2000;
    return DateTime(year, month, day).weekday % 7;
  }

  Widget _calendarDay(Map<String, dynamic> item, Color foreground, Color muted, Color primary) {
    final selected = identical(item, _selectedDay);
    final holiday = _holidays(item).isNotEmpty;
    final day = item['hijri']?['day']?.toString() ?? '';
    final gregorian = item['gregorian']?['day']?.toString() ?? '';
    return InkWell(
      onTap: () => setState(() => _selectedDay = item),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: selected ? primary : (holiday ? primary.withValues(alpha: 0.09) : Colors.transparent),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? primary : (holiday ? primary.withValues(alpha: 0.25) : muted.withValues(alpha: 0.10))),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(day, style: TextStyle(color: selected ? Colors.white : foreground, fontSize: 15, fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text(gregorian, style: TextStyle(color: selected ? Colors.white70 : muted, fontSize: 9)),
            if (holiday)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(Icons.star_rounded, size: 10, color: selected ? Colors.white : primary),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = PrayerThemeService.instance.palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final background = dark ? palette.darkBackground : palette.lightBackground;
    final card = dark ? const Color(0xFF211D27) : Colors.white;
    final foreground = dark ? Colors.white : const Color(0xFF34233B);
    final muted = dark ? Colors.white60 : const Color(0xFF847581);
    final years = List<int>.generate(41, (index) => 1430 + index);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: background,
        appBar: AppBar(
          title: const Text('التقويم الهجري'),
          actions: [
            IconButton(
              tooltip: 'تحديث',
              onPressed: _loadMonth,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: LinearGradient(
                  colors: [palette.primary, Color.lerp(palette.primary, Colors.black, 0.3)!],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(children: [
                    Icon(Icons.calendar_month_rounded, color: Colors.white, size: 25),
                    SizedBox(width: 9),
                    Text('التاريخ الهجري', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
                  ]),
                  const SizedBox(height: 16),
                  Row(children: [
                    Expanded(
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<int>(
                          value: _month,
                          isExpanded: true,
                          dropdownColor: card,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                          iconEnabledColor: Colors.white,
                          items: List.generate(12, (index) => DropdownMenuItem(
                            value: index + 1,
                            child: Text(_monthNames[index], overflow: TextOverflow.ellipsis),
                          )),
                          onChanged: (value) async {
                            if (value == null) return;
                            setState(() { _month = value; _days = []; _selectedDay = null; });
                            await _loadMonth();
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    DropdownButtonHideUnderline(
                      child: DropdownButton<int>(
                        value: years.contains(_year) ? _year : null,
                        hint: const Text('السنة', style: TextStyle(color: Colors.white)),
                        dropdownColor: card,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        iconEnabledColor: Colors.white,
                        items: years.map((year) => DropdownMenuItem(value: year, child: Text('$year هـ'))).toList(),
                        onChanged: (value) async {
                          if (value == null) return;
                          setState(() { _year = value; _days = []; _selectedDay = null; });
                          await _loadMonth();
                        },
                      ),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  Text('الشهر $_month من 12 • السنة $_year هـ', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(18)),
              child: Column(children: [
                Row(children: [
                  IconButton(onPressed: () => _changeMonth(-1), icon: const Icon(Icons.chevron_right_rounded)),
                  Expanded(child: Text('${_monthNames[_month - 1]} $_year هـ', textAlign: TextAlign.center, style: TextStyle(color: foreground, fontSize: 17, fontWeight: FontWeight.w900))),
                  IconButton(onPressed: () => _changeMonth(1), icon: const Icon(Icons.chevron_left_rounded)),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  for (final name in _weekdayNames)
                    Expanded(child: Text(name.substring(0, name.length > 2 ? 2 : name.length), textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 10, fontWeight: FontWeight.bold))),
                ]),
                const SizedBox(height: 8),
                if (_loading && _days.isEmpty)
                  Padding(padding: const EdgeInsets.all(28), child: CircularProgressIndicator(color: palette.primary))
                else if (_error != null && _days.isEmpty)
                  Padding(padding: const EdgeInsets.all(20), child: Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: muted)))
                else
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _leadingDays() + _days.length,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, childAspectRatio: 0.82),
                    itemBuilder: (context, index) {
                      if (index < _leadingDays()) return const SizedBox.shrink();
                      return _calendarDay(_days[index - _leadingDays()], foreground, muted, palette.primary);
                    },
                  ),
                if (_loading && _days.isNotEmpty)
                  const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
              ]),
            ),
            const SizedBox(height: 14),
            if (_selectedDay != null)
              Container(
                padding: const EdgeInsets.all(17),
                decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(18), border: Border.all(color: palette.accent.withValues(alpha: 0.5))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('تفاصيل اليوم المحدد', style: TextStyle(color: foreground, fontWeight: FontWeight.w900, fontSize: 15)),
                  const SizedBox(height: 9),
                  Text('${_selectedDay!['hijri']?['weekday']?['ar'] ?? ''}، ${_selectedDay!['hijri']?['day'] ?? ''} ${_selectedDay!['hijri']?['month']?['ar'] ?? _monthNames[_month - 1]} ${_selectedDay!['hijri']?['year'] ?? _year} هـ', style: TextStyle(color: palette.primary, fontWeight: FontWeight.w900, fontSize: 18)),
                  const SizedBox(height: 5),
                  Text('الموافق ${_gregorianLabel(_selectedDay!)} م', style: TextStyle(color: muted, fontSize: 13)),
                  if (_holidays(_selectedDay!).isNotEmpty) ...[
                    const Divider(height: 22),
                    Text('مناسبة إسلامية', style: TextStyle(color: foreground, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 5),
                    for (final holiday in _holidays(_selectedDay!))
                      Padding(padding: const EdgeInsets.only(bottom: 3), child: Text('• $holiday', style: TextStyle(color: palette.primary, fontSize: 13))),
                  ],
                ]),
              ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(16)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('ضبط التاريخ الهجري', style: TextStyle(color: foreground, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text('قد يختلف التاريخ حسب رؤية الهلال. يمكنك تقديم أو تأخير التقويم حتى يومين.', style: TextStyle(color: muted, fontSize: 11, height: 1.5)),
                const SizedBox(height: 8),
                Row(children: [
                  IconButton(onPressed: _adjustment > -2 ? () => _setAdjustment(_adjustment - 1) : null, icon: const Icon(Icons.remove_circle_outline)),
                  Expanded(child: Text(_adjustment == 0 ? 'بدون تعديل' : '${_adjustment > 0 ? '+' : ''}$_adjustment يوم', textAlign: TextAlign.center, style: TextStyle(color: palette.primary, fontWeight: FontWeight.bold))),
                  IconButton(onPressed: _adjustment < 2 ? () => _setAdjustment(_adjustment + 1) : null, icon: const Icon(Icons.add_circle_outline)),
                ]),
              ]),
            ),
            const SizedBox(height: 12),
            Text('تُعرض الشهور وفق تقويم أم القرى/بيانات التحويل المتاحة من خدمة Aladhan. قد تختلف بداية الشهر محليًا حسب ثبوت رؤية الهلال.', style: TextStyle(color: muted, fontSize: 11, height: 1.5)),
          ],
        ),
      ),
    );
  }
}
