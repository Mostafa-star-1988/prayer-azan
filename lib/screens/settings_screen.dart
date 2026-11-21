
import 'package:flutter/material.dart';

import '../models/prayer_settings.dart';
import '../services/settings_service.dart';
import '../services/location_service.dart';
import '../services/notification_service.dart';
import '../services/prayer_audio_scheduler.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final SettingsService _settingsService = SettingsService();
  final LocationService _locationService = LocationService();
  final NotificationService _notificationService =
      NotificationService();

  PrayerSettings _settings = const PrayerSettings();

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isLocating = false;

  bool _postAdhanDuaEnabled = false;

  static const Color mainPurple = Color(0xFF3A2543);
  static const Color backgroundColor = Color(0xFFF8F5EF);
  static const Color goldColor = Color(0xFFE5C891);

  static const String _duaAssetPath =
      'assets/audio/dua_shaarawy.mp3';

  static const int _maxProphetReminderTimes = 5;

  static const List<Map<String, dynamic>> _cities = [
    {
      'name': 'القاهرة',
      'latitude': 30.0444,
      'longitude': 31.2357,
    },
    {
      'name': 'الإسكندرية',
      'latitude': 31.2001,
      'longitude': 29.9187,
    },
    {
      'name': 'الجيزة',
      'latitude': 30.0131,
      'longitude': 31.2089,
    },
    {
      'name': 'مدينة الشروق',
      'latitude': 30.1392,
      'longitude': 31.6285,
    },
    {
      'name': 'طنطا',
      'latitude': 30.7865,
      'longitude': 31.0004,
    },
    {
      'name': 'المنصورة',
      'latitude': 31.0409,
      'longitude': 31.3785,
    },
    {
      'name': 'دمنهور',
      'latitude': 31.0341,
      'longitude': 30.4682,
    },
    {
      'name': 'أسيوط',
      'latitude': 27.1809,
      'longitude': 31.1837,
    },
    {
      'name': 'الأقصر',
      'latitude': 25.6872,
      'longitude': 32.6396,
    },
    {
      'name': 'أسوان',
      'latitude': 24.0889,
      'longitude': 32.8998,
    },
    {
      'name': 'بورسعيد',
      'latitude': 31.2653,
      'longitude': 32.3019,
    },
    {
      'name': 'السويس',
      'latitude': 29.9668,
      'longitude': 32.5498,
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final settings = await _settingsService.loadSettings();

      final duaEnabled =
          await PrayerAudioScheduler.instance
              .isPostAdhanDuaEnabled();

      if (!mounted) return;

      setState(() {
        _settings = settings;
        _postAdhanDuaEnabled = duaEnabled;
        _isLoading = false;
      });
    } catch (error) {
      debugPrint('Settings loading error: $error');

      if (!mounted) return;

      setState(() {
        _settings = const PrayerSettings();
        _postAdhanDuaEnabled = false;
        _isLoading = false;
      });

      _showMessage('تعذر تحميل الإعدادات');
    }
  }

  // =========================================================
  // SAVE SETTINGS
  // =========================================================

  Future<void> _saveSettings() async {
    if (_isSaving) return;

    setState(() {
      _isSaving = true;
    });

    bool settingsSaved = false;
    bool duaSaved = false;

    try {
      await _settingsService.saveSettings(_settings);
      settingsSaved = true;

      await PrayerAudioScheduler.instance.setPostAdhanDua(
        enabled: _postAdhanDuaEnabled,
        assetPath: _duaAssetPath,
      );
      duaSaved = true;

      await _notificationService.requestPermissions();

      await _notificationService.schedulePrayerNotifications(
        settings: _settings,
      );

      if (!mounted) return;

      _showMessage('تم حفظ الإعدادات وتحديث التنبيهات');

      Navigator.of(context).pop(true);
    } catch (error) {
      debugPrint('Settings saving error: $error');

      if (!mounted) return;

      if (settingsSaved && duaSaved) {
        _showMessage(
          'تم حفظ الإعدادات، لكن تعذر تحديث التنبيهات',
        );
      } else if (settingsSaved) {
        _showMessage(
          'تم حفظ إعدادات الصلاة، لكن تعذر حفظ إعداد الدعاء',
        );
      } else {
        _showMessage('تعذر حفظ الإعدادات، حاول مرة أخرى');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  void _updateSettings(PrayerSettings updated) {
    if (!mounted) return;

    setState(() {
      _settings = updated;
    });
  }

  // =========================================================
  // LOCATION
  // =========================================================

  void _selectCity(String? cityName) {
    if (cityName == null) return;

    final city = _cities.firstWhere(
      (item) => item['name'] == cityName,
    );

    _updateSettings(
      _settings.copyWith(
        cityName: city['name'] as String,
        countryName: 'مصر',
        latitude: (city['latitude'] as num).toDouble(),
        longitude: (city['longitude'] as num).toDouble(),
      ),
    );
  }

  Future<void> _useCurrentLocation() async {
    if (_isLocating) return;

    setState(() {
      _isLocating = true;
    });

    try {
      final position =
          await _locationService.getCurrentPosition();

      if (!mounted) return;

      _updateSettings(
        _settings.copyWith(
          latitude: position.latitude,
          longitude: position.longitude,
          cityName: 'موقعي الحالي',
          countryName: 'غير محدد',
        ),
      );

      _showMessage('تم تحديث موقعك بنجاح');
    } catch (error) {
      if (!mounted) return;

      _showMessage(
        error.toString().replaceFirst('Exception: ', ''),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLocating = false;
        });
      }
    }
  }

  // =========================================================
  // TIME HELPERS
  // =========================================================

  TimeOfDay _parseTime(String value) {
    final parts = value.split(':');

    if (parts.length != 2) {
      return const TimeOfDay(hour: 22, minute: 0);
    }

    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);

    if (hour == null ||
        minute == null ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59) {
      return const TimeOfDay(hour: 22, minute: 0);
    }

    return TimeOfDay(hour: hour, minute: minute);
  }

  String _timeToString(TimeOfDay time) {
    return '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}';
  }

  String _formatTime(String value) {
    final time = _parseTime(value);

    final hour = time.hourOfPeriod == 0
        ? 12
        : time.hourOfPeriod;

    final minute = time.minute.toString().padLeft(2, '0');

    final period = time.period == DayPeriod.am ? 'صباحاً' : 'مساءً';

    return '$hour:$minute $period';
  }

  Future<TimeOfDay?> _showArabicTimePicker({
    required TimeOfDay initialTime,
    required String helpText,
  }) {
    return showTimePicker(
      context: context,
      initialTime: initialTime,
      helpText: helpText,
      cancelText: 'إلغاء',
      confirmText: 'اختيار',
      hourLabelText: 'الساعة',
      minuteLabelText: 'الدقيقة',
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Theme(
            data: Theme.of(context).copyWith(
              colorScheme: const ColorScheme.light(
                primary: mainPurple,
                onPrimary: Colors.white,
                surface: backgroundColor,
                onSurface: mainPurple,
              ),
            ),
            child: child!,
          ),
        );
      },
    );
  }

  // =========================================================
  // PROPHET REMINDER TIMES
  // =========================================================

  Future<void> _addProphetReminderTime() async {
    final currentTimes =
        List<String>.from(_settings.prophetReminderTimes);

    if (currentTimes.length >= _maxProphetReminderTimes) {
      _showMessage('يمكنك إضافة خمسة مواعيد كحد أقصى يومياً');
      return;
    }

    final selectedTime = await _showArabicTimePicker(
      initialTime: const TimeOfDay(hour: 9, minute: 0),
      helpText: 'اختر موعد الصلاة على النبي ﷺ',
    );

    if (selectedTime == null || !mounted) return;

    final timeString = _timeToString(selectedTime);

    if (currentTimes.contains(timeString)) {
      _showMessage('هذا الموعد مضاف بالفعل');
      return;
    }

    currentTimes.add(timeString);
    currentTimes.sort();

    _updateSettings(
      _settings.copyWith(
        prophetReminderTimes: currentTimes,
      ),
    );
  }

  void _removeProphetReminderTime(String time) {
    final updatedTimes =
        List<String>.from(_settings.prophetReminderTimes);

    updatedTimes.remove(time);

    _updateSettings(
      _settings.copyWith(
        prophetReminderTimes: updatedTimes,
      ),
    );
  }

  Future<void> _editProphetReminderTime(String oldTime) async {
    final selectedTime = await _showArabicTimePicker(
      initialTime: _parseTime(oldTime),
      helpText: 'تعديل موعد الصلاة على النبي ﷺ',
    );

    if (selectedTime == null || !mounted) return;

    final newTime = _timeToString(selectedTime);

    final updatedTimes =
        List<String>.from(_settings.prophetReminderTimes);

    if (newTime != oldTime && updatedTimes.contains(newTime)) {
      _showMessage('هذا الموعد موجود بالفعل');
      return;
    }

    final index = updatedTimes.indexOf(oldTime);

    if (index == -1) return;

    updatedTimes[index] = newTime;
    updatedTimes.sort();

    _updateSettings(
      _settings.copyWith(
        prophetReminderTimes: updatedTimes,
      ),
    );
  }

  Widget _buildProphetReminderSettings() {
    final times = List<String>.from(
      _settings.prophetReminderTimes,
    )..sort();

    return Card(
      color: Colors.white,
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: goldColor.withValues(alpha: 0.55),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _settings.prophetReminderEnabled,
              activeColor: mainPurple,
              secondary: const Icon(
                Icons.favorite_rounded,
                color: mainPurple,
                size: 28,
              ),
              title: const Text(
                'تفعيل التذكير بالصلاة على النبي ﷺ',
                style: TextStyle(
                  color: mainPurple,
                  fontWeight: FontWeight.bold,
                ),
              ),
              subtitle: const Text(
                'تذكيرات يومية في المواعيد التي تختارها',
              ),
              onChanged: (value) {
                _updateSettings(
                  _settings.copyWith(
                    prophetReminderEnabled: value,
                  ),
                );
              },
            ),

            const Divider(height: 22),

            Row(
              children: [
                const Expanded(
                  child: Text(
                    'مواعيد التذكير اليومية',
                    style: TextStyle(
                      color: mainPurple,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(
                  '${times.length}/$_maxProphetReminderTimes',
                  style: const TextStyle(
                    color: Colors.black54,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),

            if (times.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: backgroundColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'لم تتم إضافة مواعيد بعد. أضف موعداً ليصلك التذكير فيه.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.black54,
                    height: 1.5,
                  ),
                ),
              )
            else
              ...times.map(
                (time) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: backgroundColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ListTile(
                    dense: true,
                    leading: const Icon(
                      Icons.notifications_active_outlined,
                      color: mainPurple,
                    ),
                    title: Text(
                      _formatTime(time),
                      style: const TextStyle(
                        color: mainPurple,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    subtitle: Text(
                      time,
                      style: const TextStyle(fontSize: 11),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'تعديل الموعد',
                          onPressed: _isSaving
                              ? null
                              : () => _editProphetReminderTime(time),
                          icon: const Icon(
                            Icons.edit_outlined,
                            color: mainPurple,
                          ),
                        ),
                        IconButton(
                          tooltip: 'حذف الموعد',
                          onPressed: _isSaving
                              ? null
                              : () => _removeProphetReminderTime(time),
                          icon: const Icon(
                            Icons.delete_outline,
                            color: Colors.redAccent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            const SizedBox(height: 8),

            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _isSaving ||
                        times.length >= _maxProphetReminderTimes
                    ? null
                    : _addProphetReminderTime,
                icon: const Icon(Icons.add_alarm),
                label: const Text('إضافة موعد جديد'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: mainPurple,
                  side: const BorderSide(color: mainPurple),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),

            const SizedBox(height: 8),

            const Text(
              'يمكنك اختيار حتى خمسة مواعيد مختلفة يومياً. '
              'تُحدّث التذكيرات بعد الضغط على حفظ الإعدادات.',
              style: TextStyle(
                color: Colors.black54,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // NIGHT PRAYER REMINDER
  // =========================================================

  Future<void> _selectNightPrayerTime() async {
    final selectedTime = await _showArabicTimePicker(
      initialTime: _parseTime(
        _settings.nightPrayerReminderTime,
      ),
      helpText: 'اختر موعد تذكير قيام الليل',
    );

    if (selectedTime == null || !mounted) return;

    _updateSettings(
      _settings.copyWith(
        nightPrayerReminderTime: _timeToString(selectedTime),
      ),
    );
  }

  Widget _buildNightPrayerSettings() {
    return Card(
      color: Colors.white,
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: goldColor.withValues(alpha: 0.55),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _settings.nightPrayerReminderEnabled,
              activeColor: mainPurple,
              secondary: const Icon(
                Icons.nightlight_round,
                color: mainPurple,
                size: 29,
              ),
              title: const Text(
                'تفعيل تذكير قيام الليل',
                style: TextStyle(
                  color: mainPurple,
                  fontWeight: FontWeight.bold,
                ),
              ),
              subtitle: const Text(
                'تذكير يومي بالقيام والذكر والدعاء',
              ),
              onChanged: (value) {
                _updateSettings(
                  _settings.copyWith(
                    nightPrayerReminderEnabled: value,
                  ),
                );
              },
            ),

            const Divider(height: 22),

            InkWell(
              onTap: _isSaving ? null : _selectNightPrayerTime,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: backgroundColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.access_time_rounded,
                      color: mainPurple,
                      size: 27,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'موعد تذكير قيام الليل',
                            style: TextStyle(
                              color: mainPurple,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            _formatTime(
                              _settings.nightPrayerReminderTime,
                            ),
                            style: const TextStyle(
                              color: Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.edit_outlined,
                      color: mainPurple,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 10),

            const Align(
              alignment: Alignment.centerRight,
              child: Text(
                'يمكنك تغيير الموعد إلى الوقت المناسب لك، '
                'وسيتم تحديث التذكير بعد الحفظ.',
                style: TextStyle(
                  color: Colors.black54,
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // MESSAGES AND UI HELPERS
  // =========================================================

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: mainPurple,
      ),
    );
  }

  Widget _sectionTitle(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, top: 20),
      child: Row(
        children: [
          Icon(icon, color: mainPurple),
          const SizedBox(width: 9),
          Text(
            title,
            style: const TextStyle(
              color: mainPurple,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _decoration({
    required String label,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: mainPurple),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: mainPurple.withValues(alpha: 0.18),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: mainPurple,
          width: 1.5,
        ),
      ),
    );
  }

  // =========================================================
  // POST ADHAN DUA
  // =========================================================

  Widget _buildDuaSettings() {
    return Card(
      color: Colors.white,
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: goldColor.withValues(alpha: 0.55),
        ),
      ),
      child: SwitchListTile(
        value: _postAdhanDuaEnabled,
        activeColor: mainPurple,
        secondary: const Icon(
          Icons.record_voice_over_rounded,
          color: mainPurple,
          size: 29,
        ),
        title: const Text(
          'دعاء الشيخ الشعراوي بعد الأذان',
          style: TextStyle(
            color: mainPurple,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text(
            'يعمل الدعاء بعد انتهاء الأذان تلقائياً، '
            'ويمكنك إيقافه في أي وقت.',
            style: TextStyle(height: 1.5),
          ),
        ),
        onChanged: (value) {
          setState(() {
            _postAdhanDuaEnabled = value;
          });
        },
      ),
    );
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: backgroundColor,
        body: Center(
          child: CircularProgressIndicator(
            color: mainPurple,
          ),
        ),
      );
    }

    final cityExists = _cities.any(
      (city) => city['name'] == _settings.cityName,
    );

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: backgroundColor,
        appBar: AppBar(
          title: const Text('الإعدادات'),
          backgroundColor: mainPurple,
          foregroundColor: Colors.white,
          centerTitle: true,
          elevation: 0,
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // LOCATION

            _sectionTitle(
              'الموقع ومواقيت الصلاة',
              Icons.location_on_outlined,
            ),

            DropdownButtonFormField<String>(
              value: cityExists ? _settings.cityName : null,
              decoration: _decoration(
                label: 'اختر المدينة',
                icon: Icons.location_city,
              ),
              items: _cities.map((city) {
                return DropdownMenuItem<String>(
                  value: city['name'] as String,
                  child: Text(city['name'] as String),
                );
              }).toList(),
              onChanged: _selectCity,
            ),

            const SizedBox(height: 12),

            Card(
              color: Colors.white,
              elevation: 1,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              child: ListTile(
                leading: const Icon(
                  Icons.location_on,
                  color: mainPurple,
                ),
                title: Text(
                  _settings.cityName,
                  style: const TextStyle(
                    color: mainPurple,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Text(
                  '${_settings.countryName}\n'
                  'خط العرض: ${_settings.latitude.toStringAsFixed(4)}\n'
                  'خط الطول: ${_settings.longitude.toStringAsFixed(4)}',
                ),
                isThreeLine: true,
              ),
            ),

            OutlinedButton.icon(
              onPressed:
                  _isLocating ? null : _useCurrentLocation,
              style: OutlinedButton.styleFrom(
                foregroundColor: mainPurple,
                side: const BorderSide(color: mainPurple),
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
              icon: _isLocating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.my_location),
              label: Text(
                _isLocating
                    ? 'جارٍ تحديد الموقع...'
                    : 'استخدام موقعي الحالي',
              ),
            ),

            // CALCULATION METHOD

            _sectionTitle(
              'طريقة حساب مواقيت الصلاة',
              Icons.calculate_outlined,
            ),

            DropdownButtonFormField<String>(
              value: _settings.calculationMethod,
              decoration: _decoration(
                label: 'طريقة الحساب',
                icon: Icons.calculate,
              ),
              items: const [
                DropdownMenuItem(
                  value: 'egyptian',
                  child: Text('الهيئة المصرية العامة للمساحة'),
                ),
                DropdownMenuItem(
                  value: 'muslim_world_league',
                  child: Text('رابطة العالم الإسلامي'),
                ),
                DropdownMenuItem(
                  value: 'karachi',
                  child: Text('جامعة العلوم الإسلامية - كراتشي'),
                ),
                DropdownMenuItem(
                  value: 'umm_al_qura',
                  child: Text('أم القرى'),
                ),
                DropdownMenuItem(
                  value: 'north_america',
                  child: Text('أمريكا الشمالية'),
                ),
              ],
              onChanged: (value) {
                if (value != null) {
                  _updateSettings(
                    _settings.copyWith(
                      calculationMethod: value,
                    ),
                  );
                }
              },
            ),

            const SizedBox(height: 14),

            DropdownButtonFormField<String>(
              value: _settings.madhab,
              decoration: _decoration(
                label: 'المذهب لحساب صلاة العصر',
                icon: Icons.menu_book,
              ),
              items: const [
                DropdownMenuItem(
                  value: 'shafi',
                  child: Text('الشافعي'),
                ),
                DropdownMenuItem(
                  value: 'hanafi',
                  child: Text('الحنفي'),
                ),
              ],
              onChanged: (value) {
                if (value != null) {
                  _updateSettings(
                    _settings.copyWith(madhab: value),
                  );
                }
              },
            ),

            // ADHAN AND DUA

            _sectionTitle(
              'صوت الأذان والدعاء',
              Icons.volume_up_outlined,
            ),

            _buildDuaSettings(),

            const SizedBox(height: 8),

            Card(
              color: const Color(0xFFFFF9ED),
              elevation: 0,
              child: const Padding(
                padding: EdgeInsets.all(13),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: mainPurple,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'عند تفعيل هذا الخيار، يُضاف دعاء الشيخ '
                        'الشعراوي إلى قائمة التشغيل بعد انتهاء '
                        'الأذان، ولا يُفترض تشغيلهما معاً.',
                        style: TextStyle(
                          color: mainPurple,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // APPROACH NOTIFICATIONS

            _sectionTitle(
              'تنبيهات اقتراب الصلاة',
              Icons.notifications_active_outlined,
            ),

            Card(
              color: Colors.white,
              elevation: 1,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              child: SwitchListTile(
                value: _settings.approachNotificationsEnabled,
                activeColor: mainPurple,
                title: const Text(
                  'تفعيل تنبيه اقتراب الصلاة',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: mainPurple,
                  ),
                ),
                subtitle: const Text(
                  'يصلك إشعار قبل موعد الصلاة',
                ),
                secondary: const Icon(
                  Icons.notifications_active,
                  color: mainPurple,
                ),
                onChanged: (value) {
                  _updateSettings(
                    _settings.copyWith(
                      approachNotificationsEnabled: value,
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 12),

            Card(
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'وقت التنبيه قبل الصلاة',
                      style: TextStyle(
                        color: mainPurple,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(
                          Icons.access_time,
                          color: mainPurple,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${_settings.approachMinutes} دقائق قبل الصلاة',
                          style: const TextStyle(
                            color: mainPurple,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: _settings.approachMinutes
                          .clamp(1, 60)
                          .toDouble(),
                      min: 1,
                      max: 60,
                      divisions: 59,
                      activeColor: mainPurple,
                      inactiveColor: goldColor,
                      label: '${_settings.approachMinutes} دقائق',
                      onChanged:
                          _settings.approachNotificationsEnabled
                              ? (value) {
                                  _updateSettings(
                                    _settings.copyWith(
                                      approachMinutes:
                                          value.round(),
                                    ),
                                  );
                                }
                              : null,
                    ),
                    const Text(
                      'يمكنك اختيار مدة من دقيقة واحدة إلى 60 دقيقة.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

            DropdownButtonFormField<String>(
              value: _settings.approachSound,
              decoration: _decoration(
                label: 'صوت تنبيه الاقتراب',
                icon: Icons.volume_up_outlined,
              ),
              items: const [
                DropdownMenuItem(
                  value: 'system',
                  child: Text('صوت إشعار النظام'),
                ),
                DropdownMenuItem(
                  value: 'silent',
                  child: Text('بدون صوت'),
                ),
              ],
              onChanged: _settings.approachNotificationsEnabled
                  ? (value) {
                      if (value != null) {
                        _updateSettings(
                          _settings.copyWith(
                            approachSound: value,
                          ),
                        );
                      }
                    }
                  : null,
            ),

            const SizedBox(height: 10),

            Card(
              color: const Color(0xFFFFF9ED),
              elevation: 0,
              child: const Padding(
                padding: EdgeInsets.all(13),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: mainPurple,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'يوم الجمعة سيظهر تنبيه "اقتربت صلاة الجمعة" '
                        'بدل تنبيه الظهر. صوت التنبيه مستقل عن ملفات الأذان.',
                        style: TextStyle(
                          color: mainPurple,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // PROPHET REMINDERS

            _sectionTitle(
              'التذكير بالصلاة على النبي ﷺ',
              Icons.favorite_outline_rounded,
            ),

            _buildProphetReminderSettings(),

            // NIGHT PRAYER

            _sectionTitle(
              'تذكير قيام الليل',
              Icons.nightlight_round,
            ),

            _buildNightPrayerSettings(),

            // SAVE BUTTON

            const SizedBox(height: 28),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isSaving ? null : _saveSettings,
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.save),
                label: Text(
                  _isSaving
                      ? 'جارٍ حفظ الإعدادات وتحديث التنبيهات...'
                      : 'حفظ الإعدادات',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: mainPurple,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
