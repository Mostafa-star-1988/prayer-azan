
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';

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

  final AudioPlayer _previewPlayer = AudioPlayer();
  StreamSubscription<void>? _previewCompleteSubscription;

  PrayerSettings _settings = const PrayerSettings();

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isLocating = false;
  bool _postAdhanDuaEnabled = false;
  bool _isPreviewing = false;

  static const Color mainPurple = Color(0xFF3A2543);
  static const Color backgroundColor = Color(0xFFF8F5EF);
  static const Color goldColor = Color(0xFFE5C891);
  static const Color cardColor = Color(0xFFFFFDFA);
  static const Color mutedColor = Color(0xFF827785);

  static const String _duaAssetPath =
      'assets/audio/dua_shaarawy.mp3';

  static const List<Map<String, String>> _iqamaAnnouncementSounds = [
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
      final settings = await _settingsService.loadSettings();

      final duaEnabled =
          await PrayerAudioScheduler.instance.isPostAdhanDuaEnabled();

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

    setState(() => _isSaving = true);

    bool settingsSaved = false;
    bool duaSaved = false;
    bool notificationsAllowed = true;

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

      await _notificationService.schedulePrayerNotifications(
        settings: _settings,
      );

      if (!mounted) return;

      if (notificationsAllowed) {
        _showMessage('تم حفظ الإعدادات وتحديث التنبيهات');
      } else {
        _showMessage(
          'تم حفظ الإعدادات، لكن إذن الإشعارات غير متاح. '
          'يمكنك تفعيله من إعدادات iPhone.',
        );
      }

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
        setState(() => _isSaving = false);
      }
    }
  }

  void _updateSettings(PrayerSettings updated) {
    if (!mounted) return;
    setState(() => _settings = updated);
  }

  // =========================================================
  // IQAMA AUDIO PREVIEW
  // =========================================================

  Future<void> _previewIqamaAnnouncement() async {
    if (_isSaving) return;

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
    } catch (error) {
      debugPrint('Iqama preview error: $error');

      if (!mounted) return;

      setState(() => _isPreviewing = false);

      _showMessage(
        'تعذر تشغيل التسجيل. تأكد من وجود ملف الصوت داخل assets/audio/',
      );
    }
  }

  Future<void> _stopIqamaPreview() async {
    try {
      await _previewPlayer.stop();
    } catch (error) {
      debugPrint('Stopping preview error: $error');
    }

    if (!mounted) return;
    setState(() => _isPreviewing = false);
  }

  Future<void> _selectIqamaAnnouncementSound(
    String? soundPath,
  ) async {
    if (soundPath == null) return;

    if (_isPreviewing) {
      await _stopIqamaPreview();
    }

    _updateSettings(
      _settings.copyWith(
        iqamaAnnouncementSoundPath: soundPath,
      ),
    );
  }

  String _selectedIqamaSoundName() {
    final selected = _iqamaAnnouncementSounds.firstWhere(
      (item) =>
          item['path'] == _settings.iqamaAnnouncementSoundPath,
      orElse: () => _iqamaAnnouncementSounds.first,
    );

    return selected['name']!;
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

    setState(() => _isLocating = true);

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
        setState(() => _isLocating = false);
      }
    }
  }

  // =========================================================
  // TIME HELPERS
  // =========================================================

  TimeOfDay _parseTime(String value) {
    final parts = value.split(':');

    if (parts.length != 2) {
      return const TimeOfDay(hour: 9, minute: 0);
    }

    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);

    if (hour == null ||
        minute == null ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59) {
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
    final hour =
        time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final minute = time.minute.toString().padLeft(2, '0');
    final period =
        time.period == DayPeriod.am ? 'صباحاً' : 'مساءً';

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

  Future<void> _selectProphetStartTime() async {
    final selected = await _showArabicTimePicker(
      initialTime: _parseTime(
        _settings.prophetReminderStartTime,
      ),
      helpText: 'اختر بداية التذكير بالصلاة على النبي ﷺ',
    );

    if (selected == null || !mounted) return;

    _updateSettings(
      _settings.copyWith(
        prophetReminderStartTime: _timeToString(selected),
      ),
    );
  }

  Future<void> _selectNightPrayerTime() async {
    final selected = await _showArabicTimePicker(
      initialTime: _parseTime(
        _settings.nightPrayerReminderTime,
      ),
      helpText: 'اختر موعد تذكير قيام الليل',
    );

    if (selected == null || !mounted) return;

    _updateSettings(
      _settings.copyWith(
        nightPrayerReminderTime: _timeToString(selected),
      ),
    );
  }

  // =========================================================
  // DESIGN HELPERS
  // =========================================================

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: mainPurple,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        margin: const EdgeInsets.all(14),
      ),
    );
  }

  Widget _sectionTitle(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(top: 25, bottom: 13),
      child: Row(
        children: [
          Container(
            width: 43,
            height: 43,
            decoration: BoxDecoration(
              color: mainPurple,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              icon,
              color: goldColor,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: mainPurple,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Container(
            width: 35,
            height: 3,
            decoration: BoxDecoration(
              color: goldColor,
              borderRadius: BorderRadius.circular(5),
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
      labelStyle: const TextStyle(color: mutedColor),
      prefixIcon: Icon(icon, color: mainPurple),
      filled: true,
      fillColor: backgroundColor,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 16,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(
          color: mainPurple.withValues(alpha: 0.12),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(
          color: mainPurple,
          width: 1.5,
        ),
      ),
    );
  }

  Widget _settingsCard({required Widget child}) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: goldColor.withValues(alpha: 0.45),
        ),
        boxShadow: [
          BoxShadow(
            color: mainPurple.withValues(alpha: 0.045),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: child,
    );
  }

  Widget _timeTile({
    required String title,
    required String value,
    required VoidCallback onTap,
    IconData icon = Icons.access_time_rounded,
  }) {
    return InkWell(
      onTap: _isSaving ? null : onTap,
      borderRadius: BorderRadius.circular(15),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: mainPurple.withValues(alpha: 0.08),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 43,
              height: 43,
              decoration: BoxDecoration(
                color: goldColor.withValues(alpha: 0.30),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, color: mainPurple),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: mainPurple,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    _formatTime(value),
                    style: const TextStyle(
                      color: mutedColor,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.edit_outlined,
              color: mainPurple,
              size: 21,
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoBox(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF9ED),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: goldColor.withValues(alpha: 0.55),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            color: mainPurple,
            size: 20,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: mainPurple,
                height: 1.6,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _styledSlider({
    required double value,
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<double>? onChanged,
    String? label,
  }) {
    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        activeTrackColor: mainPurple,
        inactiveTrackColor: goldColor.withValues(alpha: 0.55),
        thumbColor: mainPurple,
        overlayColor: mainPurple.withValues(alpha: 0.10),
        trackHeight: 4,
      ),
      child: Slider(
        value: value,
        min: min,
        max: max,
        divisions: divisions,
        label: label,
        onChanged: onChanged,
      ),
    );
  }

  // =========================================================
  // PROPHET REMINDER
  // =========================================================

  Widget _buildProphetReminderSettings() {
    return _settingsCard(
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
              size: 27,
            ),
            title: const Text(
              'تفعيل التذكير بالصلاة على النبي ﷺ',
              style: TextStyle(
                color: mainPurple,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
            subtitle: const Text(
              'تذكير متكرر يبدأ في الوقت الذي تختاره',
              style: TextStyle(fontSize: 12),
            ),
            onChanged: (value) {
              _updateSettings(
                _settings.copyWith(
                  prophetReminderEnabled: value,
                ),
              );
            },
          ),
          const Divider(height: 25),
          Opacity(
            opacity: _settings.prophetReminderEnabled ? 1 : 0.45,
            child: IgnorePointer(
              ignoring: !_settings.prophetReminderEnabled,
              child: Column(
                children: [
                  _timeTile(
                    title: 'وقت بداية التذكير',
                    value: _settings.prophetReminderStartTime,
                    onTap: _selectProphetStartTime,
                    icon: Icons.play_circle_outline,
                  ),
                  const SizedBox(height: 18),
                  const Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      'الفاصل الزمني بين التذكيرات',
                      style: TextStyle(
                        color: mainPurple,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.repeat_rounded,
                        color: mainPurple,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'كل ${_settings.prophetReminderIntervalMinutes} دقيقة',
                          style: const TextStyle(
                            color: mainPurple,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  _styledSlider(
                    value: _settings
                        .prophetReminderIntervalMinutes
                        .clamp(1, 1440)
                        .toDouble(),
                    min: 1,
                    max: 1440,
                    divisions: 1439,
                    label:
                        '${_settings.prophetReminderIntervalMinutes} دقيقة',
                    onChanged: (value) {
                      _updateSettings(
                        _settings.copyWith(
                          prophetReminderIntervalMinutes:
                              value.round(),
                        ),
                      );
                    },
                  ),
                  const Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      'يمكن اختيار فاصل من دقيقة واحدة إلى 24 ساعة.',
                      style: TextStyle(
                        color: mutedColor,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          _infoBox(
            'يتم جدولة عدد محدود من التذكيرات مسبقاً '
            'لمراعاة قيود إشعارات iPhone. اختيار دقيقة '
            'واحدة لا يضمن إشعاراً كل دقيقة طوال اليوم.',
          ),
        ],
      ),
    );
  }

  // =========================================================
  // NIGHT PRAYER
  // =========================================================

  Widget _buildNightPrayerSettings() {
    return _settingsCard(
      child: Column(
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _settings.nightPrayerReminderEnabled,
            activeColor: mainPurple,
            secondary: const Icon(
              Icons.nightlight_round,
              color: mainPurple,
              size: 27,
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
              style: TextStyle(fontSize: 12),
            ),
            onChanged: (value) {
              _updateSettings(
                _settings.copyWith(
                  nightPrayerReminderEnabled: value,
                ),
              );
            },
          ),
          const Divider(height: 25),
          _timeTile(
            title: 'موعد تذكير قيام الليل',
            value: _settings.nightPrayerReminderTime,
            onTap: _selectNightPrayerTime,
            icon: Icons.nightlight_outlined,
          ),
        ],
      ),
    );
  }

  // =========================================================
  // POST ADHAN DUA
  // =========================================================

  Widget _buildDuaSettings() {
    return _settingsCard(
      child: SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: _postAdhanDuaEnabled,
        activeColor: mainPurple,
        secondary: const Icon(
          Icons.record_voice_over_rounded,
          color: mainPurple,
          size: 28,
        ),
        title: const Text(
          'دعاء الشيخ الشعراوي بعد الأذان',
          style: TextStyle(
            color: mainPurple,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: const Text(
          'تشغيل الدعاء بعد انتهاء الأذان تلقائياً.',
          style: TextStyle(fontSize: 12),
        ),
        onChanged: (value) {
          setState(() => _postAdhanDuaEnabled = value);
        },
      ),
    );
  }

  // =========================================================
  // APPROACH NOTIFICATIONS
  // =========================================================

  Widget _buildApproachSettings() {
    final soundValue =
        _settings.approachSound == 'silent' ? 'silent' : 'custom';

    return Column(
      children: [
        _settingsCard(
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _settings.approachNotificationsEnabled,
            activeColor: mainPurple,
            secondary: const Icon(
              Icons.notifications_active,
              color: mainPurple,
            ),
            title: const Text(
              'تفعيل تنبيه اقتراب الصلاة',
              style: TextStyle(
                color: mainPurple,
                fontWeight: FontWeight.bold,
              ),
            ),
            subtitle: const Text(
              'إشعار قبل موعد الصلاة',
              style: TextStyle(fontSize: 12),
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
        _settingsCard(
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
                    '${_settings.approachMinutes} دقيقة قبل الصلاة',
                    style: const TextStyle(
                      color: mainPurple,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              _styledSlider(
                value: _settings.approachMinutes
                    .clamp(1, 60)
                    .toDouble(),
                min: 1,
                max: 60,
                divisions: 59,
                onChanged: _settings.approachNotificationsEnabled
                    ? (value) {
                        _updateSettings(
                          _settings.copyWith(
                            approachMinutes: value.round(),
                          ),
                        );
                      }
                    : null,
              ),
              const Text(
                'يمكنك اختيار مدة من دقيقة واحدة إلى 60 دقيقة.',
                style: TextStyle(
                  fontSize: 12,
                  color: mutedColor,
                ),
              ),
              const Divider(height: 25),
              DropdownButtonFormField<String>(
                value: soundValue,
                decoration: _decoration(
                  label: 'صوت تنبيه الاقتراب',
                  icon: Icons.volume_up_outlined,
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'custom',
                    child: Text('صوت إشعار الجهاز'),
                  ),
                  DropdownMenuItem(
                    value: 'silent',
                    child: Text('بدون صوت'),
                  ),
                ],
                onChanged:
                    _settings.approachNotificationsEnabled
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
              const SizedBox(height: 12),
              const Text(
                'تنبيه الجمعة يظهر باسم "اقتربت صلاة الجمعة" '
                'بدلاً من تنبيه الظهر.',
                style: TextStyle(
                  color: mutedColor,
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // =========================================================
  // IQAMA SETTINGS
  // مفتاح واحد لحساب الإقامة وتنبيه قد قامت الصلاة
  // =========================================================

  Widget _buildIqamaSettings() {
    final enabled = _settings.automaticIqamaEnabled;

    final int maxAnnouncementMinutes =
        _settings.iqamaDelayMinutes.clamp(1, 60).toInt();

    final int selectedAnnouncementMinutes =
        _settings.iqamaAnnouncementMinutesBefore
            .clamp(1, maxAnnouncementMinutes)
            .toInt();

    final selectedSound = _iqamaAnnouncementSounds.any(
      (item) =>
          item['path'] == _settings.iqamaAnnouncementSoundPath,
    )
        ? _settings.iqamaAnnouncementSoundPath
        : _iqamaAnnouncementSounds.first['path']!;

    return _settingsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: enabled,
            activeColor: mainPurple,
            secondary: const Icon(
              Icons.mosque_outlined,
              color: mainPurple,
              size: 28,
            ),
            title: const Text(
              'تفعيل حساب وقت الإقامة وتنبيه قد قامت الصلاة',
              style: TextStyle(
                color: mainPurple,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
            subtitle: const Text(
              'مفتاح واحد لحساب موعد الإقامة وتفعيل التنبيه الصوتي',
              style: TextStyle(fontSize: 12),
            ),
            onChanged: (value) async {
              if (!value && _isPreviewing) {
                await _stopIqamaPreview();
              }

              if (!mounted) return;

              _updateSettings(
                _settings.copyWith(
                  automaticIqamaEnabled: value,
                ),
              );
            },
          ),

          const Divider(height: 25),

          Opacity(
            opacity: enabled ? 1 : 0.45,
            child: IgnorePointer(
              ignoring: !enabled,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'المدة بعد الأذان: ${_settings.iqamaDelayMinutes} دقيقة',
                    style: const TextStyle(
                      color: mainPurple,
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  _styledSlider(
                    value: _settings.iqamaDelayMinutes
                        .clamp(1, 60)
                        .toDouble(),
                    min: 1,
                    max: 60,
                    divisions: 59,
                    label:
                        '${_settings.iqamaDelayMinutes} دقيقة',
                    onChanged: enabled
                        ? (value) {
                            final newDelay = value.round();

                            final newAnnouncementMinutes =
                                _settings.iqamaAnnouncementMinutesBefore
                                    .clamp(1, newDelay)
                                    .toInt();

                            _updateSettings(
                              _settings.copyWith(
                                iqamaDelayMinutes: newDelay,
                                iqamaAnnouncementMinutesBefore:
                                    newAnnouncementMinutes,
                              ),
                            );
                          }
                        : null,
                  ),

                  const Text(
                    'هذا الإعداد يحسب وقتاً تقديرياً بعد الأذان، '
                    'ولا يستبدل وقت الإقامة الرسمي للمسجد.',
                    style: TextStyle(
                      color: mutedColor,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),

                  const Divider(height: 28),

                  const Text(
                    'تنبيه قد قامت الصلاة',
                    style: TextStyle(
                      color: mainPurple,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 6),

                  const Text(
                    'يتم تفعيل هذا التنبيه تلقائياً مع تفعيل حساب وقت الإقامة.',
                    style: TextStyle(
                      color: mutedColor,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),

                  const SizedBox(height: 18),

                  const Text(
                    'اختيار صوت التنبيه',
                    style: TextStyle(
                      color: mainPurple,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 10),

                  DropdownButtonFormField<String>(
                    value: selectedSound,
                    isExpanded: true,
                    decoration: _decoration(
                      label: 'التسجيل الصوتي',
                      icon: Icons.record_voice_over_rounded,
                    ),
                    items: _iqamaAnnouncementSounds.map((sound) {
                      return DropdownMenuItem<String>(
                        value: sound['path'],
                        child: Text(sound['name']!),
                      );
                    }).toList(),
                    onChanged: enabled
                        ? _selectIqamaAnnouncementSound
                        : null,
                  ),

                  const SizedBox(height: 13),

                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed:
                          enabled ? _previewIqamaAnnouncement : null,
                      icon: Icon(
                        _isPreviewing
                            ? Icons.stop_circle_outlined
                            : Icons.play_circle_outline,
                      ),
                      label: Text(
                        _isPreviewing
                            ? 'إيقاف معاينة الصوت'
                            : 'معاينة ${_selectedIqamaSoundName()}',
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: mainPurple,
                        side: const BorderSide(color: mainPurple),
                        padding: const EdgeInsets.symmetric(
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 22),

                  const Text(
                    'وقت التنبيه قبل الإقامة',
                    style: TextStyle(
                      color: mainPurple,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Row(
                    children: [
                      const Icon(
                        Icons.access_time_rounded,
                        color: mainPurple,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          '$selectedAnnouncementMinutes دقيقة قبل الإقامة',
                          style: const TextStyle(
                            color: mainPurple,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),

                  if (maxAnnouncementMinutes > 1)
                    _styledSlider(
                      value: selectedAnnouncementMinutes.toDouble(),
                      min: 1,
                      max: maxAnnouncementMinutes.toDouble(),
                      divisions: maxAnnouncementMinutes - 1,
                      label:
                          '$selectedAnnouncementMinutes دقيقة',
                      onChanged: enabled
                          ? (value) {
                              _updateSettings(
                                _settings.copyWith(
                                  iqamaAnnouncementMinutesBefore:
                                      value.round(),
                                ),
                              );
                            }
                          : null,
                    )
                  else
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        'مدة الإقامة دقيقة واحدة؛ لذلك سيكون التنبيه عند موعد الأذان.',
                        style: TextStyle(
                          color: mutedColor,
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),
                    ),

                  const Text(
                    'حدد المدة التي تريد أن يصلك فيها التنبيه '
                    'قبل موعد الإقامة المحسوب. لا يمكن أن تتجاوز '
                    'مدة التنبيه مدة الإقامة بعد الأذان.',
                    style: TextStyle(
                      color: mutedColor,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),

                  const SizedBox(height: 14),

                  _infoBox(
                    'موعد الإقامة المستخدم في الحساب هو '
                    'موعد الأذان مضافاً إليه مدة تأخير الإقامة '
                    'المحددة أعلاه. يتم استخدام المفتاح نفسه '
                    'لتفعيل حساب الإقامة وتنبيه قد قامت الصلاة.',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // LOCATION SECTION
  // =========================================================

  Widget _buildLocationSection() {
    final cityExists = _cities.any(
      (city) => city['name'] == _settings.cityName,
    );

    return Column(
      children: [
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
        _settingsCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 45,
                height: 45,
                decoration: BoxDecoration(
                  color: goldColor.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.location_on_rounded,
                  color: mainPurple,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _settings.cityName,
                      style: const TextStyle(
                        color: mainPurple,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${_settings.countryName}\n'
                      'خط العرض: ${_settings.latitude.toStringAsFixed(4)}\n'
                      'خط الطول: ${_settings.longitude.toStringAsFixed(4)}',
                      style: const TextStyle(
                        color: mutedColor,
                        height: 1.7,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed:
                _isLocating ? null : _useCurrentLocation,
            style: OutlinedButton.styleFrom(
              foregroundColor: mainPurple,
              side: const BorderSide(color: mainPurple),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: _isLocating
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: mainPurple,
                    ),
                  )
                : const Icon(Icons.my_location),
            label: Text(
              _isLocating
                  ? 'جارٍ تحديد الموقع...'
                  : 'استخدام موقعي الحالي',
            ),
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: _settings.calculationMethod,
          decoration: _decoration(
            label: 'طريقة حساب مواقيت الصلاة',
            icon: Icons.calculate_outlined,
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
        const SizedBox(height: 12),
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
      ],
    );
  }

  // =========================================================
  // ABOUT
  // =========================================================

  Widget _buildAboutSection() {
    return _settingsCard(
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: mainPurple,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.mosque_rounded,
              color: goldColor,
              size: 29,
            ),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PRAYER AZAN',
                  style: TextStyle(
                    color: mainPurple,
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                    letterSpacing: 0.5,
                  ),
                ),
                SizedBox(height: 7),
                Text(
                  'تطبيق لمواقيت الصلاة والأذان والتذكيرات '
                  'والأذكار والمحتوى الإسلامي.',
                  style: TextStyle(
                    color: mutedColor,
                    height: 1.5,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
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

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: backgroundColor,
        appBar: AppBar(
          backgroundColor: mainPurple,
          foregroundColor: Colors.white,
          centerTitle: true,
          elevation: 0,
          title: const Text(
            'الإعدادات',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 19,
            ),
          ),
          iconTheme: const IconThemeData(
            color: Colors.white,
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 25),
          children: [
            _sectionTitle(
              'الموقع ومواقيت الصلاة',
              Icons.location_on_outlined,
            ),

            _buildLocationSection(),

            _sectionTitle(
              'الأذان والتنبيهات',
              Icons.notifications_active_outlined,
            ),

            _buildDuaSettings(),

            const SizedBox(height: 12),

            _buildApproachSettings(),

            _sectionTitle(
              'الإقامة والصوتيات',
              Icons.mosque_outlined,
            ),

            // قسم واحد فقط لحساب الإقامة وتنبيه قد قامت الصلاة.
            _buildIqamaSettings(),

            _sectionTitle(
              'الأذكار والتذكيرات',
              Icons.favorite_outline_rounded,
            ),

            _buildProphetReminderSettings(),

            const SizedBox(height: 12),

            _buildNightPrayerSettings(),

            _sectionTitle(
              'حول التطبيق',
              Icons.info_outline,
            ),

            _buildAboutSection(),

            const SizedBox(height: 28),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isSaving ? null : _saveSettings,
                icon: _isSaving
                    ? const SizedBox(
                        width: 19,
                        height: 19,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.save_rounded),
                label: Text(
                  _isSaving
                      ? 'جارٍ حفظ الإعدادات...'
                      : 'حفظ الإعدادات',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: mainPurple,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor:
                      mainPurple.withValues(alpha: 0.6),
                  padding: const EdgeInsets.symmetric(vertical: 17),
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 18),
          ],
        ),
      ),
    );
  }
}
