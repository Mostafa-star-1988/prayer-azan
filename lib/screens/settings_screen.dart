import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../models/prayer_settings.dart';
import '../services/location_service.dart';
import '../services/notification_service.dart';
import '../services/prayer_audio_scheduler.dart';
import '../services/settings_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final SettingsService _settingsService = SettingsService();
  final LocationService _locationService = LocationService();
  final NotificationService _notificationService = NotificationService();
  final AudioPlayer _previewPlayer = AudioPlayer();

  StreamSubscription<void>? _previewCompleteSubscription;

  PrayerSettings _settings = const PrayerSettings();
  bool _postAdhanDuaEnabled = false;
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isLocating = false;
  bool _isPreviewing = false;
  bool _hasLoadError = false;

  static const Color _purple = Color(0xFF3A2543);
  static const Color _ivory = Color(0xFFF8F5EF);
  static const Color _gold = Color(0xFFE5C891);
  static const Color _card = Color(0xFFFFFDFA);
  static const Color _muted = Color(0xFF827785);
  static const Color _softPurple = Color(0xFFEDE6EF);
  static const Color _softGold = Color(0xFFF5EEDC);

  static const String _duaAssetPath = 'assets/audio/dua_shaarawy.mp3';

  static const List<Map<String, String>> _iqamaSounds = [
    {
      'path': 'assets/audio/Timesalla.mp3',
      'name': 'التسجيل الأول',
    },
    {
      'path': 'assets/audio/Timesalla1.mp3',
      'name': 'التسجيل الثاني',
    },
    {
      'path': 'assets/audio/Timesalla2.mp3',
      'name': 'التسجيل الثالث',
    },
  ];

  static const List<Map<String, dynamic>> _cities = [
    {'name': 'القاهرة', 'latitude': 30.0444, 'longitude': 31.2357},
    {'name': 'الإسكندرية', 'latitude': 31.2001, 'longitude': 29.9187},
    {'name': 'الجيزة', 'latitude': 30.0131, 'longitude': 31.2089},
    {'name': 'مدينة الشروق', 'latitude': 30.1392, 'longitude': 31.6285},
    {'name': 'طنطا', 'latitude': 30.7865, 'longitude': 31.0004},
    {'name': 'المنصورة', 'latitude': 31.0409, 'longitude': 31.3785},
    {'name': 'دمنهور', 'latitude': 31.0341, 'longitude': 30.4682},
    {'name': 'أسيوط', 'latitude': 27.1809, 'longitude': 31.1837},
    {'name': 'الأقصر', 'latitude': 25.6872, 'longitude': 32.6396},
    {'name': 'أسوان', 'latitude': 24.0889, 'longitude': 32.8998},
    {'name': 'بورسعيد', 'latitude': 31.2653, 'longitude': 32.3019},
    {'name': 'السويس', 'latitude': 29.9668, 'longitude': 32.5498},
  ];

  @override
  void initState() {
    super.initState();
    _previewCompleteSubscription =
        _previewPlayer.onPlayerComplete.listen((_) {
      if (!mounted) return;
      setState(() => _isPreviewing = false);
    });
    _loadSettings();
  }

  @override
  void dispose() {
    _previewCompleteSubscription?.cancel();
    _previewPlayer.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    try {
      final loadedSettings = await _settingsService.loadSettings();
      final duaEnabled =
          await PrayerAudioScheduler.instance.isPostAdhanDuaEnabled();

      if (!mounted) return;
      setState(() {
        _settings = loadedSettings;
        _postAdhanDuaEnabled = duaEnabled;
        _isLoading = false;
        _hasLoadError = false;
      });
    } catch (error, stackTrace) {
      debugPrint('Settings loading error: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _hasLoadError = true;
      });
      _showMessage('تعذر تحميل الإعدادات. حاول إعادة التحميل.');
    }
  }

  void _updateSettings(PrayerSettings updated) {
    if (!mounted || _isSaving) return;
    setState(() => _settings = updated);
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: isError ? const Color(0xFF8A3434) : _purple,
          margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      );
  }

  Future<void> _saveSettings() async {
    if (_isSaving || _isLoading) return;

    setState(() => _isSaving = true);
    var settingsSaved = false;
    var duaSaved = false;
    var notificationsUpdated = false;
    var notificationsAllowed = true;

    try {
      await _settingsService.saveSettings(_settings);
      settingsSaved = true;

      await PrayerAudioScheduler.instance.setPostAdhanDua(
        enabled: _postAdhanDuaEnabled,
        assetPath: _duaAssetPath,
      );
      duaSaved = true;

      notificationsAllowed =
          await _notificationService.areNotificationsEnabled();
      if (!notificationsAllowed) {
        notificationsAllowed =
            await _notificationService.requestPermissions();
      }

      // نعيد جدولة التنبيهات حتى تنعكس كل التغييرات المحفوظة.
      await _notificationService.schedulePrayerNotifications(
        settings: _settings,
      );
      notificationsUpdated = true;

      if (!mounted) return;

      if (!notificationsAllowed) {
        // نترك الشاشة مفتوحة حتى يقرأ المستخدم تنبيه عدم منح الإذن.
        _showMessage(
          'تم حفظ الإعدادات، لكن إذن الإشعارات غير متاح. '
          'فعّله من إعدادات iPhone لاستقبال التنبيهات.',
          isError: true,
        );
        return;
      }

      if (notificationsUpdated) {
        _showMessage('تم حفظ الإعدادات وتحديث التنبيهات بنجاح.');
      }

      // نرجع true للشاشة السابقة حتى تعيد تحميل مواقيت الصلاة والإعدادات.
      Navigator.of(context).pop(true);
    } catch (error, stackTrace) {
      debugPrint('Settings saving error: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;

      if (!settingsSaved) {
        _showMessage('تعذر حفظ الإعدادات. لم يتم اعتماد التغييرات.', isError: true);
      } else if (!duaSaved) {
        _showMessage(
          'تم حفظ إعدادات الصلاة، لكن تعذر حفظ إعداد دعاء ما بعد الأذان.',
          isError: true,
        );
      } else {
        _showMessage(
          'تم حفظ الإعدادات، لكن تعذر تحديث بعض التنبيهات. حاول الحفظ مرة أخرى.',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // ---------------------------------------------------------------------------
  // Location and prayer calculation
  // ---------------------------------------------------------------------------

  void _selectCity(String? cityName) {
    if (cityName == null) return;
    final city = _cities.firstWhere(
      (item) => item['name'] == cityName,
      orElse: () => _cities.first,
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
    if (_isLocating || _isSaving) return;
    setState(() => _isLocating = true);

    try {
      final position = await _locationService.getCurrentPosition();
      if (!mounted) return;
      _updateSettings(
        _settings.copyWith(
          latitude: position.latitude,
          longitude: position.longitude,
          cityName: 'موقعي الحالي',
          countryName: 'غير محدد',
        ),
      );
      _showMessage('تم تحديد موقعك. احفظ الإعدادات لاعتماد الموقع الجديد.');
    } catch (error) {
      if (!mounted) return;
      _showMessage(
        error.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  // ---------------------------------------------------------------------------
  // Time selection
  // ---------------------------------------------------------------------------

  TimeOfDay _parseTime(String value) {
    final parts = value.split(':');
    if (parts.length != 2) return const TimeOfDay(hour: 9, minute: 0);
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null || hour < 0 || hour > 23 || minute < 0 || minute > 59) {
      return const TimeOfDay(hour: 9, minute: 0);
    }
    return TimeOfDay(hour: hour, minute: minute);
  }

  String _timeToString(TimeOfDay time) {
    return '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}';
  }

  String _formatTime(String value) {
    final time = _parseTime(value);
    final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.period == DayPeriod.am ? 'صباحاً' : 'مساءً';
    return '$hour:$minute $period';
  }

  Future<TimeOfDay?> _pickTime({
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
                primary: _purple,
                onPrimary: Colors.white,
                surface: _ivory,
                onSurface: _purple,
              ),
            ),
            child: child!,
          ),
        );
      },
    );
  }

  Future<void> _selectProphetStartTime() async {
    final selected = await _pickTime(
      initialTime: _parseTime(_settings.prophetReminderStartTime),
      helpText: 'اختر بداية التذكير بالصلاة على النبي ﷺ',
    );
    if (selected == null || !mounted) return;
    _updateSettings(
      _settings.copyWith(prophetReminderStartTime: _timeToString(selected)),
    );
  }

  Future<void> _selectNightPrayerTime() async {
    final selected = await _pickTime(
      initialTime: _parseTime(_settings.nightPrayerReminderTime),
      helpText: 'اختر موعد تذكير قيام الليل',
    );
    if (selected == null || !mounted) return;
    _updateSettings(
      _settings.copyWith(nightPrayerReminderTime: _timeToString(selected)),
    );
  }

  // ---------------------------------------------------------------------------
  // Iqama announcement audio preview
  // ---------------------------------------------------------------------------

  Future<void> _previewIqamaSound() async {
    if (_isSaving || !_settings.automaticIqamaEnabled) return;
    if (_isPreviewing) {
      await _stopIqamaPreview();
      return;
    }

    try {
      await _previewPlayer.stop();
      final assetPath = _settings.iqamaAnnouncementSoundPath;
      final sourcePath = assetPath.startsWith('assets/')
          ? assetPath.substring('assets/'.length)
          : assetPath;
      await _previewPlayer.play(AssetSource(sourcePath));
      if (!mounted) return;
      setState(() => _isPreviewing = true);
    } catch (error, stackTrace) {
      debugPrint('Iqama preview error: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      setState(() => _isPreviewing = false);
      _showMessage(
        'تعذر تشغيل التسجيل. تأكد من إضافة الملف إلى assets/audio/ في pubspec.yaml.',
        isError: true,
      );
    }
  }

  Future<void> _stopIqamaPreview() async {
    try {
      await _previewPlayer.stop();
    } catch (error) {
      debugPrint('Stopping iqama preview error: $error');
    }
    if (mounted) setState(() => _isPreviewing = false);
  }

  Future<void> _selectIqamaSound(String? path) async {
    if (path == null || _isSaving) return;
    if (_isPreviewing) await _stopIqamaPreview();
    if (!mounted) return;
    _updateSettings(
      _settings.copyWith(iqamaAnnouncementSoundPath: path),
    );
  }

  String _selectedIqamaSoundName() {
    final selected = _iqamaSounds.firstWhere(
      (sound) => sound['path'] == _settings.iqamaAnnouncementSoundPath,
      orElse: () => _iqamaSounds.first,
    );
    return selected['name']!;
  }

  // ---------------------------------------------------------------------------
  // Reusable design components
  // ---------------------------------------------------------------------------

  Widget _heroHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [_purple, Color(0xFF503B58)],
        ),
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: _purple.withValues(alpha: 0.18),
            blurRadius: 20,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            left: -8,
            top: -16,
            child: Icon(
              Icons.settings_suggest_rounded,
              size: 112,
              color: Colors.white.withValues(alpha: 0.055),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 43,
                    height: 43,
                    decoration: BoxDecoration(
                      color: _gold.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _gold.withValues(alpha: 0.45)),
                    ),
                    child: const Icon(Icons.tune_rounded, color: _gold),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'خصص تجربتك',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: const Text(
                      'PRAYER AZAN',
                      style: TextStyle(
                        color: _gold,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 15),
              Text(
                'اضبط مواقيت الصلاة والأصوات والتنبيهات بالطريقة المناسبة لك.',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.82),
                  fontSize: 13,
                  height: 1.7,
                ),
              ),
              const SizedBox(height: 17),
              Row(
                children: [
                  _heroTag(Icons.location_on_outlined, _settings.cityName),
                  const SizedBox(width: 8),
                  _heroTag(
                    Icons.notifications_active_outlined,
                    _settings.automaticIqamaEnabled ? 'الإقامة مفعلة' : 'الإقامة متوقفة',
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _heroTag(IconData icon, String label) {
    return Flexible(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: _gold, size: 14),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 11),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeading({
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 25, bottom: 12),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: _purple,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: _gold, size: 21),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: _purple,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(color: _muted, fontSize: 11),
                ),
              ],
            ),
          ),
          Container(
            width: 27,
            height: 3,
            decoration: BoxDecoration(
              color: _gold,
              borderRadius: BorderRadius.circular(5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard({required Widget child, EdgeInsets padding = const EdgeInsets.all(16)}) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: _gold.withValues(alpha: 0.48)),
        boxShadow: [
          BoxShadow(
            color: _purple.withValues(alpha: 0.045),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: child,
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: _muted, fontSize: 13),
      prefixIcon: Icon(icon, color: _purple, size: 21),
      filled: true,
      fillColor: _ivory,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: _purple.withValues(alpha: 0.10)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: _purple, width: 1.4),
      ),
    );
  }

  Widget _note(String text, {IconData icon = Icons.info_outline_rounded}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _softGold,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _gold.withValues(alpha: 0.55)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: _purple, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: _purple, fontSize: 11, height: 1.65),
            ),
          ),
        ],
      ),
    );
  }

  Widget _switchTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile.adaptive(
      contentPadding: EdgeInsets.zero,
      value: value,
      activeColor: _purple,
      activeTrackColor: _gold,
      inactiveTrackColor: _softPurple,
      secondary: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: _softPurple,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(icon, color: _purple, size: 21),
      ),
      title: Text(
        title,
        style: const TextStyle(color: _purple, fontSize: 13, fontWeight: FontWeight.w800),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          subtitle,
          style: const TextStyle(color: _muted, fontSize: 11, height: 1.45),
        ),
      ),
      onChanged: _isSaving ? null : onChanged,
    );
  }

  Widget _valueRow({required String title, required String value, IconData icon = Icons.tune_rounded}) {
    return Row(
      children: [
        Icon(icon, color: _purple, size: 18),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(color: _purple, fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ),
        Text(
          value,
          style: const TextStyle(color: _purple, fontSize: 12, fontWeight: FontWeight.w800),
        ),
      ],
    );
  }

  Widget _slider({
    required double value,
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<double>? onChanged,
    String? label,
  }) {
    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        activeTrackColor: _purple,
        inactiveTrackColor: _gold.withValues(alpha: 0.55),
        thumbColor: _purple,
        overlayColor: _purple.withValues(alpha: 0.10),
        trackHeight: 4,
      ),
      child: Slider(
        value: value.clamp(min, max).toDouble(),
        min: min,
        max: max,
        divisions: divisions,
        label: label,
        onChanged: _isSaving ? null : onChanged,
      ),
    );
  }

  Widget _timeButton({
    required String title,
    required String time,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: _isSaving ? null : onTap,
      borderRadius: BorderRadius.circular(15),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
        decoration: BoxDecoration(
          color: _ivory,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: _purple.withValues(alpha: 0.08)),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: _softGold, borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: _purple, size: 20),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(color: _purple, fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(_formatTime(time), style: const TextStyle(color: _muted, fontSize: 12)),
                ],
              ),
            ),
            const Icon(Icons.edit_calendar_outlined, color: _purple, size: 19),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Section: Location and prayer calculation
  // ---------------------------------------------------------------------------

  Widget _buildLocationSection() {
    final cityExists = _cities.any((city) => city['name'] == _settings.cityName);
    final validCalculationMethods = <String>{
      'egyptian',
      'muslim_world_league',
      'karachi',
      'umm_al_qura',
      'north_america',
    };
    final calculationMethod = validCalculationMethods.contains(_settings.calculationMethod)
        ? _settings.calculationMethod
        : 'egyptian';
    final madhab = _settings.madhab == 'hanafi' ? 'hanafi' : 'shafi';

    return _buildCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DropdownButtonFormField<String>(
            value: cityExists ? _settings.cityName : null,
            isExpanded: true,
            decoration: _inputDecoration(label: 'المدينة', icon: Icons.location_city_rounded),
            hint: const Text('اختر المدينة'),
            items: _cities.map((city) {
              return DropdownMenuItem<String>(
                value: city['name'] as String,
                child: Text(city['name'] as String),
              );
            }).toList(),
            onChanged: _isSaving ? null : _selectCity,
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: _softPurple,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Row(
              children: [
                const Icon(Icons.my_location_rounded, color: _purple, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_settings.cityName, style: const TextStyle(color: _purple, fontWeight: FontWeight.w800, fontSize: 13)),
                      const SizedBox(height: 4),
                      Text(
                        '${_settings.latitude.toStringAsFixed(4)}, ${_settings.longitude.toStringAsFixed(4)}',
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(color: _muted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                if (_isLocating)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: _purple),
                  )
                else
                  IconButton(
                    tooltip: 'تحديد موقعي الحالي',
                    onPressed: _isSaving ? null : _useCurrentLocation,
                    icon: const Icon(Icons.gps_fixed_rounded, color: _purple),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 15),
          DropdownButtonFormField<String>(
            value: calculationMethod,
            isExpanded: true,
            decoration: _inputDecoration(label: 'طريقة حساب مواقيت الصلاة', icon: Icons.calculate_outlined),
            items: const [
              DropdownMenuItem(value: 'egyptian', child: Text('الهيئة المصرية العامة للمساحة')),
              DropdownMenuItem(value: 'muslim_world_league', child: Text('رابطة العالم الإسلامي')),
              DropdownMenuItem(value: 'karachi', child: Text('جامعة العلوم الإسلامية - كراتشي')),
              DropdownMenuItem(value: 'umm_al_qura', child: Text('أم القرى')),
              DropdownMenuItem(value: 'north_america', child: Text('أمريكا الشمالية')),
            ],
            onChanged: _isSaving
                ? null
                : (value) {
                    if (value != null) {
                      _updateSettings(_settings.copyWith(calculationMethod: value));
                    }
                  },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: madhab,
            isExpanded: true,
            decoration: _inputDecoration(label: 'طريقة حساب صلاة العصر', icon: Icons.menu_book_rounded),
            items: const [
              DropdownMenuItem(value: 'shafi', child: Text('الشافعي')),
              DropdownMenuItem(value: 'hanafi', child: Text('الحنفي')),
            ],
            onChanged: _isSaving
                ? null
                : (value) {
                    if (value != null) _updateSettings(_settings.copyWith(madhab: value));
                  },
          ),
          const SizedBox(height: 12),
          _note('اختيار المدينة أو استخدام الموقع الحالي يغيّر إحداثيات حساب المواقيت. احفظ التعديلات لتحديث المواقيت والتنبيهات.'),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Section: Adhan and post-Adhan dua
  // ---------------------------------------------------------------------------

  Widget _buildAdhanSection() {
    return _buildCard(
      child: Column(
        children: [
          _switchTile(
            title: 'دعاء الشيخ الشعراوي بعد الأذان',
            subtitle: 'تشغيل الدعاء تلقائياً بعد انتهاء الأذان.',
            icon: Icons.record_voice_over_rounded,
            value: _postAdhanDuaEnabled,
            onChanged: (value) => setState(() => _postAdhanDuaEnabled = value),
          ),
          const Divider(height: 24, color: _softPurple),
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: _softGold, borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.music_note_rounded, color: _purple),
              ),
              const SizedBox(width: 11),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('ملف الدعاء', style: TextStyle(color: _purple, fontSize: 12, fontWeight: FontWeight.w800)),
                    SizedBox(height: 4),
                    Text('dua_shaarawy.mp3', style: TextStyle(color: _muted, fontSize: 11)),
                  ],
                ),
              ),
              Icon(
                _postAdhanDuaEnabled ? Icons.check_circle_rounded : Icons.pause_circle_outline_rounded,
                color: _postAdhanDuaEnabled ? _purple : _muted,
              ),
            ],
          ),
          const SizedBox(height: 12),
          _note('يتم استخدام ملف الدعاء الموجود في assets/audio/dua_shaarawy.mp3. اختيار المؤذن الأساسي يتم من قسم الأذان في التطبيق.'),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Section: Prayer approach notification
  // ---------------------------------------------------------------------------

  Widget _buildApproachSection() {
    final soundValue = _settings.approachSound == 'silent' ? 'silent' : 'custom';
    final minutes = _settings.approachMinutes.clamp(1, 60).toInt();

    return _buildCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _switchTile(
            title: 'تنبيه اقتراب الصلاة',
            subtitle: 'إشعار يذكّرك بقرب موعد الصلاة قبل الأذان.',
            icon: Icons.notifications_active_rounded,
            value: _settings.approachNotificationsEnabled,
            onChanged: (value) => _updateSettings(
              _settings.copyWith(approachNotificationsEnabled: value),
            ),
          ),
          AnimatedOpacity(
            opacity: _settings.approachNotificationsEnabled ? 1 : 0.42,
            duration: const Duration(milliseconds: 180),
            child: IgnorePointer(
              ignoring: !_settings.approachNotificationsEnabled || _isSaving,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Divider(height: 24, color: _softPurple),
                  _valueRow(title: 'التنبيه قبل الصلاة', value: '$minutes دقيقة', icon: Icons.timer_outlined),
                  _slider(
                    value: minutes.toDouble(),
                    min: 1,
                    max: 60,
                    divisions: 59,
                    label: '$minutes دقيقة',
                    onChanged: (value) => _updateSettings(
                      _settings.copyWith(approachMinutes: value.round()),
                    ),
                  ),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('دقيقة واحدة', style: TextStyle(color: _muted, fontSize: 10)),
                      Text('60 دقيقة', style: TextStyle(color: _muted, fontSize: 10)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    value: soundValue,
                    isExpanded: true,
                    decoration: _inputDecoration(label: 'صوت تنبيه الاقتراب', icon: Icons.volume_up_rounded),
                    items: const [
                      DropdownMenuItem(value: 'custom', child: Text('صوت إشعار الجهاز')),
                      DropdownMenuItem(value: 'silent', child: Text('بدون صوت')),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        _updateSettings(_settings.copyWith(approachSound: value));
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  _note('في يوم الجمعة يظهر تنبيه اقتراب صلاة الجمعة بدلاً من تنبيه الظهر، وفق آلية التنبيهات الموجودة في التطبيق.'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Section: Iqama and Qad Qamatis-Salah
  // ---------------------------------------------------------------------------

  Widget _buildIqamaSection() {
    final enabled = _settings.automaticIqamaEnabled;
    final delay = _settings.iqamaDelayMinutes.clamp(1, 60).toInt();
    final maxAnnouncement = delay;
    final announcementMinutes = _settings.iqamaAnnouncementMinutesBefore
        .clamp(1, maxAnnouncement)
        .toInt();
    final selectedSound = _iqamaSounds.any(
      (sound) => sound['path'] == _settings.iqamaAnnouncementSoundPath,
    )
        ? _settings.iqamaAnnouncementSoundPath
        : _iqamaSounds.first['path']!;

    return _buildCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _switchTile(
            title: 'تفعيل حساب وقت الإقامة',
            subtitle: 'مفتاح واحد لتفعيل حساب موعد الإقامة وتنبيه «قد قامت الصلاة».',
            icon: Icons.mosque_rounded,
            value: enabled,
            onChanged: (value) async {
              if (!value && _isPreviewing) await _stopIqamaPreview();
              if (!mounted) return;
              _updateSettings(_settings.copyWith(automaticIqamaEnabled: value));
            },
          ),
          AnimatedOpacity(
            opacity: enabled ? 1 : 0.40,
            duration: const Duration(milliseconds: 180),
            child: IgnorePointer(
              ignoring: !enabled || _isSaving,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Divider(height: 24, color: _softPurple),
                  _valueRow(title: 'المدة بعد الأذان', value: '$delay دقيقة', icon: Icons.hourglass_bottom_rounded),
                  _slider(
                    value: delay.toDouble(),
                    min: 1,
                    max: 60,
                    divisions: 59,
                    label: '$delay دقيقة',
                    onChanged: (value) {
                      final newDelay = value.round();
                      final newAnnouncement = _settings.iqamaAnnouncementMinutesBefore
                          .clamp(1, newDelay)
                          .toInt();
                      _updateSettings(
                        _settings.copyWith(
                          iqamaDelayMinutes: newDelay,
                          iqamaAnnouncementMinutesBefore: newAnnouncement,
                        ),
                      );
                    },
                  ),
                  _note('هذا وقت تقديري يُحسب بإضافة مدة التأخير إلى موعد الأذان، ولا يستبدل وقت الإقامة الرسمي الذي يحدده المسجد.'),
                  const SizedBox(height: 17),
                  const Text(
                    'تنبيه قد قامت الصلاة',
                    style: TextStyle(color: _purple, fontSize: 14, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'اختر التسجيل الصوتي وحدد موعد التنبيه قبل الإقامة المحسوبة.',
                    style: TextStyle(color: _muted, fontSize: 11, height: 1.5),
                  ),
                  const SizedBox(height: 13),
                  DropdownButtonFormField<String>(
                    value: selectedSound,
                    isExpanded: true,
                    decoration: _inputDecoration(label: 'صوت التنبيه', icon: Icons.record_voice_over_rounded),
                    items: _iqamaSounds.map((sound) {
                      return DropdownMenuItem<String>(
                        value: sound['path'],
                        child: Text(sound['name']!),
                      );
                    }).toList(),
                    onChanged: _selectIqamaSound,
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _isSaving ? null : _previewIqamaSound,
                    icon: Icon(
                      _isPreviewing ? Icons.stop_circle_outlined : Icons.play_circle_outline_rounded,
                    ),
                    label: Text(
                      _isPreviewing ? 'إيقاف المعاينة' : 'معاينة ${_selectedIqamaSoundName()}',
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _purple,
                      side: const BorderSide(color: _purple),
                      minimumSize: const Size(double.infinity, 47),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                  const SizedBox(height: 18),
                  _valueRow(
                    title: 'التنبيه قبل موعد الإقامة',
                    value: '$announcementMinutes دقيقة',
                    icon: Icons.notifications_none_rounded,
                  ),
                  if (maxAnnouncement > 1)
                    _slider(
                      value: announcementMinutes.toDouble(),
                      min: 1,
                      max: maxAnnouncement.toDouble(),
                      divisions: maxAnnouncement - 1,
                      label: '$announcementMinutes دقيقة',
                      onChanged: (value) => _updateSettings(
                        _settings.copyWith(iqamaAnnouncementMinutesBefore: value.round()),
                      ),
                    )
                  else
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        'مدة التأخير دقيقة واحدة؛ لذلك لا توجد مدة فاصلة قبل الإقامة.',
                        style: TextStyle(color: _muted, fontSize: 11, height: 1.5),
                      ),
                    ),
                  _note('يتم استخدام المفتاح نفسه لتفعيل حساب الإقامة وتنبيه «قد قامت الصلاة». يظل موعد تشغيل ملف الإقامة الفعلي مرتبطاً بآلية تشغيل الصوت داخل التطبيق وقيود عمل iOS في الخلفية.'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Section: Prophet reminder
  // ---------------------------------------------------------------------------

  Widget _buildProphetReminderSection() {
    final interval = _settings.prophetReminderIntervalMinutes.clamp(1, 1440).toInt();
    final intervalLabel = interval < 60
        ? '$interval دقيقة'
        : interval == 60
            ? 'ساعة واحدة'
            : interval % 60 == 0
                ? '${interval ~/ 60} ساعات'
                : '$interval دقيقة';

    return _buildCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _switchTile(
            title: 'التذكير بالصلاة على النبي ﷺ',
            subtitle: 'تذكير متكرر يبدأ من الوقت الذي تحدده.',
            icon: Icons.favorite_rounded,
            value: _settings.prophetReminderEnabled,
            onChanged: (value) => _updateSettings(
              _settings.copyWith(prophetReminderEnabled: value),
            ),
          ),
          AnimatedOpacity(
            opacity: _settings.prophetReminderEnabled ? 1 : 0.40,
            duration: const Duration(milliseconds: 180),
            child: IgnorePointer(
              ignoring: !_settings.prophetReminderEnabled || _isSaving,
              child: Column(
                children: [
                  const Divider(height: 24, color: _softPurple),
                  _timeButton(
                    title: 'بداية التذكير',
                    time: _settings.prophetReminderStartTime,
                    icon: Icons.play_circle_outline_rounded,
                    onTap: _selectProphetStartTime,
                  ),
                  const SizedBox(height: 17),
                  _valueRow(title: 'الفاصل بين التذكيرات', value: intervalLabel, icon: Icons.repeat_rounded),
                  _slider(
                    value: interval.toDouble(),
                    min: 1,
                    max: 1440,
                    divisions: 1439,
                    label: '$interval دقيقة',
                    onChanged: (value) => _updateSettings(
                      _settings.copyWith(prophetReminderIntervalMinutes: value.round()),
                    ),
                  ),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('دقيقة واحدة', style: TextStyle(color: _muted, fontSize: 10)),
                      Text('24 ساعة', style: TextStyle(color: _muted, fontSize: 10)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _note('يتم جدولة عدد محدود من التذكيرات مسبقاً لمراعاة قيود إشعارات iPhone. اختيار فاصل قصير لا يضمن إشعاراً كل دقيقة طوال اليوم.'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Section: Night prayer reminder
  // ---------------------------------------------------------------------------

  Widget _buildNightPrayerSection() {
    return _buildCard(
      child: Column(
        children: [
          _switchTile(
            title: 'تذكير قيام الليل',
            subtitle: 'تنبيه يومي بالقيام والذكر والدعاء في الموعد الذي تختاره.',
            icon: Icons.nightlight_round,
            value: _settings.nightPrayerReminderEnabled,
            onChanged: (value) => _updateSettings(
              _settings.copyWith(nightPrayerReminderEnabled: value),
            ),
          ),
          AnimatedOpacity(
            opacity: _settings.nightPrayerReminderEnabled ? 1 : 0.40,
            duration: const Duration(milliseconds: 180),
            child: IgnorePointer(
              ignoring: !_settings.nightPrayerReminderEnabled || _isSaving,
              child: Column(
                children: [
                  const Divider(height: 24, color: _softPurple),
                  _timeButton(
                    title: 'موعد تذكير قيام الليل',
                    time: _settings.nightPrayerReminderTime,
                    icon: Icons.nights_stay_outlined,
                    onTap: _selectNightPrayerTime,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAboutSection() {
    return _buildCard(
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: _purple, borderRadius: BorderRadius.circular(16)),
            child: const Icon(Icons.mosque_rounded, color: _gold, size: 28),
          ),
          const SizedBox(width: 13),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('PRAYER AZAN', style: TextStyle(color: _purple, fontWeight: FontWeight.w900, fontSize: 15, letterSpacing: 0.4)),
                SizedBox(height: 5),
                Text(
                  'مواقيت الصلاة والأذان والقرآن والأذكار والتذكيرات في مكان واحد.',
                  style: TextStyle(color: _muted, fontSize: 11, height: 1.55),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSaveButton() {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        decoration: BoxDecoration(
          color: _ivory.withValues(alpha: 0.97),
          boxShadow: [
            BoxShadow(
              color: _purple.withValues(alpha: 0.07),
              blurRadius: 14,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SizedBox(
          width: double.infinity,
          height: 53,
          child: ElevatedButton.icon(
            onPressed: _isSaving || _isLoading ? null : _saveSettings,
            icon: _isSaving
                ? const SizedBox(
                    width: 19,
                    height: 19,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.check_circle_outline_rounded),
            label: Text(
              _isSaving ? 'جارٍ حفظ الإعدادات...' : 'حفظ التغييرات',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: _purple,
              foregroundColor: Colors.white,
              disabledBackgroundColor: _purple.withValues(alpha: 0.55),
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: _ivory,
        body: Center(child: CircularProgressIndicator(color: _purple)),
      );
    }

    if (_hasLoadError) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: _ivory,
          appBar: AppBar(
            title: const Text('الإعدادات'),
            backgroundColor: _purple,
            foregroundColor: Colors.white,
          ),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline_rounded, color: _purple, size: 48),
                  const SizedBox(height: 12),
                  const Text('تعذر تحميل الإعدادات', style: TextStyle(color: _purple, fontWeight: FontWeight.bold, fontSize: 17)),
                  const SizedBox(height: 8),
                  const Text('تحقق من المحاولة مرة أخرى.', textAlign: TextAlign.center, style: TextStyle(color: _muted)),
                  const SizedBox(height: 18),
                  ElevatedButton.icon(
                    onPressed: () {
                      setState(() {
                        _isLoading = true;
                        _hasLoadError = false;
                      });
                      _loadSettings();
                    },
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('إعادة المحاولة'),
                    style: ElevatedButton.styleFrom(backgroundColor: _purple, foregroundColor: Colors.white),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _ivory,
        appBar: AppBar(
          backgroundColor: _ivory,
          foregroundColor: _purple,
          elevation: 0,
          centerTitle: true,
          title: const Text(
            'الإعدادات',
            style: TextStyle(color: _purple, fontSize: 18, fontWeight: FontWeight.w900),
          ),
          iconTheme: const IconThemeData(color: _purple),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
          children: [
            _heroHeader(),
            _sectionHeading(
              title: 'الموقع وحساب المواقيت',
              subtitle: 'حدد موقعك وطريقة حساب الصلاة',
              icon: Icons.public_rounded,
            ),
            _buildLocationSection(),
            _sectionHeading(
              title: 'الأذان وما بعده',
              subtitle: 'إعدادات الدعاء والتنبيه قبل الصلاة',
              icon: Icons.volume_up_rounded,
            ),
            _buildAdhanSection(),
            const SizedBox(height: 12),
            _buildApproachSection(),
            _sectionHeading(
              title: 'الإقامة',
              subtitle: 'موعد الإقامة والتنبيه الصوتي',
              icon: Icons.mosque_outlined,
            ),
            _buildIqamaSection(),
            _sectionHeading(
              title: 'التذكيرات اليومية',
              subtitle: 'الصلاة على النبي ﷺ وقيام الليل',
              icon: Icons.favorite_outline_rounded,
            ),
            _buildProphetReminderSection(),
            const SizedBox(height: 12),
            _buildNightPrayerSection(),
            _sectionHeading(
              title: 'عن التطبيق',
              subtitle: 'معلومات عن PRAYER AZAN',
              icon: Icons.info_outline_rounded,
            ),
            _buildAboutSection(),
            const SizedBox(height: 16),
          ],
        ),
        bottomNavigationBar: _buildSaveButton(),
      ),
    );
  }
}
