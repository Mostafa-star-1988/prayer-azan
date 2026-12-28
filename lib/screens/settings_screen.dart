
import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';

import '../models/prayer_settings.dart';
import '../services/app_language_service.dart';
import '../services/location_service.dart';
import '../services/notification_service.dart';
import '../services/prayer_audio_scheduler.dart';
import '../services/settings_service.dart';
import '../services/prayer_theme_service.dart';
import '../services/android_adhan_service.dart';
import '../services/android_adhan_scheduler.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> with WidgetsBindingObserver {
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
  bool _exactAlarmAllowed = false;
  bool _checkingExactAlarm = false;
  bool _requestingExactAlarm = false;

  Color get _purple => PrayerThemeService.instance.primary;
  Color get _ivory => PrayerThemeService.instance.background;
  Color get _gold => PrayerThemeService.instance.accent;
  Color get _card => PrayerThemeService.instance.cardBackground;
  Color get _muted => PrayerThemeService.instance.secondaryText;
  Color get _softPurple => PrayerThemeService.instance.softPrimary;
  Color get _softGold => PrayerThemeService.instance.softAccent;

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

  bool get _isArabic => AppLanguageService.isArabic;

  String _tr(String ar, String en) => _isArabic ? ar : en;

  String _cityLabel(String arabicName) {
    const translations = {
      'القاهرة': 'Cairo',
      'الإسكندرية': 'Alexandria',
      'الجيزة': 'Giza',
      'مدينة الشروق': 'El Shorouk City',
      'طنطا': 'Tanta',
      'المنصورة': 'Mansoura',
      'دمنهور': 'Damanhur',
      'أسيوط': 'Assiut',
      'الأقصر': 'Luxor',
      'أسوان': 'Aswan',
      'بورسعيد': 'Port Said',
      'السويس': 'Suez',
      'موقعي الحالي': 'My current location',
      'غير محدد': 'Not specified',
    };

    return _isArabic ? arabicName : (translations[arabicName] ?? arabicName);
  }

  String _iqamaSoundName(String? path) {
    final index = _iqamaSounds.indexWhere((sound) => sound['path'] == path);

    switch (index) {
      case 0:
        return _tr('التسجيل الأول', 'Recording 1');
      case 1:
        return _tr('التسجيل الثاني', 'Recording 2');
      case 2:
        return _tr('التسجيل الثالث', 'Recording 3');
      default:
        return _tr('التسجيل الأول', 'Recording 1');
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshExactAlarmPermission();

    _previewCompleteSubscription =
        _previewPlayer.onPlayerComplete.listen((_) {
      if (!mounted) return;
      setState(() => _isPreviewing = false);
    });

    _loadSettings();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _previewCompleteSubscription?.cancel();
    _previewPlayer.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshExactAlarmPermission();
    }
  }

  Future<void> _refreshExactAlarmPermission() async {
    if (defaultTargetPlatform != TargetPlatform.android || !mounted) return;
    if (_checkingExactAlarm) return;

    _checkingExactAlarm = true;
    try {
      final allowed =
          await AndroidAdhanService.instance.canScheduleExactAlarms();
      if (!mounted) return;

      // Permission checks must stay lightweight. Do not rebuild the
      // complete 30-day alarm queue whenever the settings page resumes.
      // The queue is refreshed once, explicitly, after saving settings.
      if (mounted) setState(() => _exactAlarmAllowed = allowed);
    } catch (error, stackTrace) {
      debugPrint('PRAYER AZAN: Exact alarm refresh failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    } finally {
      _checkingExactAlarm = false;
    }
  }

  Future<void> _requestExactAlarmPermission() async {
    if (_requestingExactAlarm) return;
    setState(() => _requestingExactAlarm = true);
    try {
      final allowed =
          await AndroidAdhanScheduler.instance.requestPermission();
      if (!mounted) return;
      if (allowed) {
        setState(() => _exactAlarmAllowed = true);
        final scheduled =
            await AndroidAdhanScheduler.instance.scheduleNextTwoDays(
          settings: _settings,
        );
        if (mounted) {
          _showMessage(
            scheduled
                ? _tr(
                    'تم تفعيل المنبهات الدقيقة وجدولة مواقيت الصلاة.',
                    'Exact alarms enabled and prayer times scheduled.',
                  )
                : _tr(
                    'تم منح الصلاحية، لكن تعذرت جدولة الأذان. حاول حفظ الإعدادات.',
                    'Permission granted, but prayer alarms could not be scheduled. Try saving settings.',
                  ),
            isError: !scheduled,
          );
        }
      } else if (mounted) {
        _showMessage(
          _tr(
            'فعّل خيار السماح بالمنبهات الدقيقة من صفحة إعدادات Android، ثم ارجع للتطبيق.',
            'Enable Allow setting alarms and reminders in Android settings, then return to the app.',
          ),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _requestingExactAlarm = false);
    }
  }

  Widget _buildExactAlarmSection() {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return const SizedBox.shrink();
    }

    final allowed = _exactAlarmAllowed;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: allowed
              ? Colors.green.withValues(alpha: 0.30)
              : _gold.withValues(alpha: 0.65),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: (allowed ? Colors.green : _gold)
                      .withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  allowed
                      ? Icons.alarm_on_rounded
                      : Icons.alarm_off_rounded,
                  color: allowed ? Colors.green : _purple,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _tr(
                        'المنبهات الدقيقة للأذان',
                        'Exact alarms for Adhan',
                      ),
                      style: TextStyle(
                        color: _purple,
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      allowed
                          ? _tr(
                              'الصلاحية مفعّلة — يمكن جدولة الأذان في موعده المحدد.',
                              'Permission enabled — Adhan can be scheduled at its exact time.',
                            )
                          : _tr(
                              'الصلاحية مطلوبة حتى لا يتأخر الأذان بسبب توفير البطارية.',
                              'Required to prevent Adhan delays caused by battery restrictions.',
                            ),
                      style: TextStyle(
                        color: _muted,
                        fontSize: 11,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                allowed ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
                color: allowed ? Colors.green : Colors.orange,
              ),
            ],
          ),
          const SizedBox(height: 13),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _requestingExactAlarm
                  ? null
                  : allowed
                      ? _refreshExactAlarmPermission
                      : _requestExactAlarmPermission,
              style: ElevatedButton.styleFrom(
                backgroundColor: _purple,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: _requestingExactAlarm || _checkingExactAlarm
                  ? const SizedBox(
                      width: 17,
                      height: 17,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Icon(
                      allowed
                          ? Icons.refresh_rounded
                          : Icons.settings_rounded,
                    ),
              label: Text(
                allowed
                    ? _tr('التحقق من الصلاحية', 'Check permission')
                    : _tr('تفعيل المنبهات الدقيقة', 'Enable exact alarms'),
              ),
            ),
          ),
        ],
      ),
    );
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

      _showMessage(
        _tr(
          'تعذر تحميل الإعدادات. حاول إعادة التحميل.',
          'Could not load settings. Please try again.',
        ),
        isError: true,
      );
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

  Future<void> _changeLanguage(String languageCode) async {
    if (_isSaving) return;

    await AppLanguageService.changeLanguage(languageCode);

    if (!mounted) return;

    setState(() {});

    _showMessage(
      languageCode == 'ar'
          ? 'تم تغيير اللغة إلى العربية.'
          : 'Language changed to English.',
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

      await _notificationService.schedulePrayerNotifications(
        settings: _settings,
      );

      // Android plays Adhan through its native exact-alarm service.
      // Update that queue here (once per save), not during every permission
      // refresh/resume. This also prevents reporting a false success when
      // the native scheduler did not accept the alarms.
      if (defaultTargetPlatform == TargetPlatform.android) {
        final exactAllowed =
            await AndroidAdhanService.instance.canScheduleExactAlarms();
        if (!exactAllowed) {
          if (mounted) {
            _showMessage(
              _tr(
                'تم حفظ الإعدادات، لكن صلاحية المنبهات الدقيقة غير مفعّلة. فعّلها لتشغيل الأذان في موعده.',
                'Settings saved, but exact-alarm permission is disabled. Enable it to play Adhan on time.',
              ),
              isError: true,
            );
          }
          return;
        }

        final alarmsUpdated =
            await AndroidAdhanScheduler.instance.scheduleNextTwoDays(
          settings: _settings,
        );
        if (!alarmsUpdated) {
          throw StateError(
            AndroidAdhanScheduler.instance.lastScheduleError ??
                'تعذر تحديث منبهات الأذان على Android.',
          );
        }
      }

      notificationsUpdated = true;

      if (!mounted) return;

      if (!notificationsAllowed) {
        _showMessage(
          _tr(
            'تم حفظ الإعدادات، لكن إذن الإشعارات غير متاح. فعّله من إعدادات iPhone لاستقبال التنبيهات.',
            'Settings were saved, but notification permission is unavailable. Enable it in iPhone Settings to receive alerts.',
          ),
          isError: true,
        );
        return;
      }

      if (notificationsUpdated) {
        _showMessage(
          _tr(
            'تم حفظ الإعدادات وتحديث التنبيهات بنجاح.',
            'Settings saved and notifications updated successfully.',
          ),
        );
      }

      Navigator.of(context).pop(true);
    } catch (error, stackTrace) {
      debugPrint('Settings saving error: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      if (!settingsSaved) {
        _showMessage(
          _tr(
            'تعذر حفظ الإعدادات. لم يتم اعتماد التغييرات.',
            'Could not save settings. Changes were not applied.',
          ),
          isError: true,
        );
      } else if (!duaSaved) {
        _showMessage(
          _tr(
            'تم حفظ إعدادات الصلاة، لكن تعذر حفظ إعداد دعاء ما بعد الأذان.',
            'Prayer settings were saved, but the post-Adhan dua setting could not be saved.',
          ),
          isError: true,
        );
      } else {
        final detail = defaultTargetPlatform == TargetPlatform.android
            ? AndroidAdhanScheduler.instance.lastScheduleError
            : null;
        _showMessage(
          detail == null || detail.trim().isEmpty
              ? _tr(
                  'تم حفظ الإعدادات، لكن تعذر تحديث بعض التنبيهات. حاول الحفظ مرة أخرى.',
                  'Settings were saved, but some notifications could not be updated. Please try again.',
                )
              : _tr(
                  'تم حفظ الإعدادات، لكن تعذر تحديث منبهات الأذان: $detail',
                  'Settings were saved, but Adhan alarms could not be updated: $detail',
                ),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // Location and prayer calculation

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

      _showMessage(
        _tr(
          'تم تحديد موقعك. احفظ الإعدادات لاعتماد الموقع الجديد.',
          'Your location was detected. Save settings to apply the new location.',
        ),
      );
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

  // Time selection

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
    final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final minute = time.minute.toString().padLeft(2, '0');

    final period = _isArabic
        ? (time.period == DayPeriod.am ? 'صباحاً' : 'مساءً')
        : (time.period == DayPeriod.am ? 'AM' : 'PM');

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
      cancelText: _tr('إلغاء', 'Cancel'),
      confirmText: _tr('اختيار', 'Select'),
      hourLabelText: _tr('الساعة', 'Hour'),
      minuteLabelText: _tr('الدقيقة', 'Minute'),
      builder: (context, child) {
        return Directionality(
          textDirection:
              _isArabic ? TextDirection.rtl : TextDirection.ltr,
          child: Theme(
            data: Theme.of(context).copyWith(
              colorScheme: ColorScheme.light(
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
      helpText: _tr(
        'اختر بداية التذكير بالصلاة على النبي ﷺ',
        'Choose when the Prophet reminder starts',
      ),
    );

    if (selected == null || !mounted) return;

    _updateSettings(
      _settings.copyWith(
        prophetReminderStartTime: _timeToString(selected),
      ),
    );
  }

  Future<void> _selectNightPrayerTime() async {
    final selected = await _pickTime(
      initialTime: _parseTime(_settings.nightPrayerReminderTime),
      helpText: _tr(
        'اختر موعد تذكير قيام الليل',
        'Choose the night prayer reminder time',
      ),
    );

    if (selected == null || !mounted) return;

    _updateSettings(
      _settings.copyWith(
        nightPrayerReminderTime: _timeToString(selected),
      ),
    );
  }

  // Iqama announcement audio preview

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
        _tr(
          'تعذر تشغيل التسجيل. تأكد من إضافة الملف إلى assets/audio/ في pubspec.yaml.',
          'Could not play the recording. Make sure the file is included in assets/audio/ in pubspec.yaml.',
        ),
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
    return _iqamaSoundName(_settings.iqamaAnnouncementSoundPath);
  }

  // Reusable design components

  Widget _heroHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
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
                      border: Border.all(
                        color: _gold.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Icon(Icons.tune_rounded, color: _gold),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _tr('خصص تجربتك', 'Customize your experience'),
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Text(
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
              SizedBox(height: 15),
              Text(
                _tr(
                  'اضبط مواقيت الصلاة والأصوات والتنبيهات بالطريقة المناسبة لك.',
                  'Set prayer times, sounds and notifications the way you prefer.',
                ),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.82),
                  fontSize: 13,
                  height: 1.7,
                ),
              ),
              SizedBox(height: 17),
              Row(
                children: [
                  _heroTag(
                    Icons.location_on_outlined,
                    _cityLabel(_settings.cityName),
                  ),
                  SizedBox(width: 8),
                  _heroTag(
                    Icons.notifications_active_outlined,
                    _settings.automaticIqamaEnabled
                        ? _tr('الإقامة مفعلة', 'Iqama enabled')
                        : _tr('الإقامة متوقفة', 'Iqama disabled'),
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
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.10),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: _gold, size: 14),
            SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                ),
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
          SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: _purple,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: _muted,
                    fontSize: 11,
                  ),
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

  Widget _buildCard({
    required Widget child,
    EdgeInsets padding = const EdgeInsets.all(16),
  }) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(
          color: _gold.withValues(alpha: 0.48),
        ),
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
      labelStyle: TextStyle(
        color: _muted,
        fontSize: 13,
      ),
      prefixIcon: Icon(icon, color: _purple, size: 21),
      filled: true,
      fillColor: _ivory,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 15,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(
          color: _purple.withValues(alpha: 0.10),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(
          color: _purple,
          width: 1.4,
        ),
      ),
    );
  }

  Widget _note(
    String text, {
    IconData icon = Icons.info_outline_rounded,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _softGold,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _gold.withValues(alpha: 0.55),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: _purple, size: 18),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: _purple,
                fontSize: 11,
                height: 1.65,
              ),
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
        style: TextStyle(
          color: _purple,
          fontSize: 13,
          fontWeight: FontWeight.w800,
        ),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          subtitle,
          style: TextStyle(
            color: _muted,
            fontSize: 11,
            height: 1.45,
          ),
        ),
      ),
      onChanged: _isSaving ? null : onChanged,
    );
  }

  Widget _valueRow({
    required String title,
    required String value,
    IconData icon = Icons.tune_rounded,
  }) {
    return Row(
      children: [
        Icon(icon, color: _purple, size: 18),
        SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              color: _purple,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: _purple,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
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
        padding: const EdgeInsets.symmetric(
          horizontal: 13,
          vertical: 13,
        ),
        decoration: BoxDecoration(
          color: _ivory,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: _purple.withValues(alpha: 0.08),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: _softGold,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: _purple, size: 20),
            ),
            SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: _purple,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    _formatTime(time),
                    style: TextStyle(
                      color: _muted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.edit_calendar_outlined,
              color: _purple,
              size: 19,
            ),
          ],
        ),
      ),
    );
  }

  // Language section

  Widget _buildLanguageSection() {
    return _buildCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: _softPurple,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  Icons.language_rounded,
                  color: _purple,
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _tr('لغة التطبيق', 'App language'),
                      style: TextStyle(
                        color: _purple,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      _tr(
                        'اختر اللغة التي تريد استخدامها في التطبيق.',
                        'Choose the language you want to use in the app.',
                      ),
                      style: TextStyle(
                        color: _muted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 12),
          RadioListTile<String>(
            contentPadding: EdgeInsets.zero,
            value: 'ar',
            groupValue: AppLanguageService.currentLocale.languageCode,
            activeColor: _purple,
            title: Text(
              'العربية',
              style: TextStyle(
                color: _purple,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: Text(
              'Arabic',
              style: TextStyle(color: _muted, fontSize: 11),
            ),
            onChanged: _isSaving
                ? null
                : (value) {
                    if (value != null) _changeLanguage(value);
                  },
          ),
          RadioListTile<String>(
            contentPadding: EdgeInsets.zero,
            value: 'en',
            groupValue: AppLanguageService.currentLocale.languageCode,
            activeColor: _purple,
            title: Text(
              'English',
              style: TextStyle(
                color: _purple,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: Text(
              'English language',
              style: TextStyle(color: _muted, fontSize: 11),
            ),
            onChanged: _isSaving
                ? null
                : (value) {
                    if (value != null) _changeLanguage(value);
                  },
          ),
        ],
      ),
    );
  }

  // Section: Location and prayer calculation

  Widget _buildLocationSection() {
    final cityExists =
        _cities.any((city) => city['name'] == _settings.cityName);

    final validCalculationMethods = <String>{
      'egyptian',
      'muslim_world_league',
      'karachi',
      'umm_al_qura',
      'north_america',
    };

    final calculationMethod =
        validCalculationMethods.contains(_settings.calculationMethod)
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
            decoration: _inputDecoration(
              label: _tr('المدينة', 'City'),
              icon: Icons.location_city_rounded,
            ),
            hint: Text(_tr('اختر المدينة', 'Choose a city')),
            items: _cities.map((city) {
              final name = city['name'] as String;

              return DropdownMenuItem<String>(
                value: name,
                child: Text(_cityLabel(name)),
              );
            }).toList(),
            onChanged: _isSaving ? null : _selectCity,
          ),
          SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: _softPurple,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.my_location_rounded,
                  color: _purple,
                  size: 22,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _cityLabel(_settings.cityName),
                        style: TextStyle(
                          color: _purple,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        '${_settings.latitude.toStringAsFixed(4)}, ${_settings.longitude.toStringAsFixed(4)}',
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                          color: _muted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_isLocating)
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: _purple,
                    ),
                  )
                else
                  IconButton(
                    tooltip: _tr(
                      'تحديد موقعي الحالي',
                      'Detect my current location',
                    ),
                    onPressed: _isSaving ? null : _useCurrentLocation,
                    icon: Icon(
                      Icons.gps_fixed_rounded,
                      color: _purple,
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(height: 15),
          DropdownButtonFormField<String>(
            value: calculationMethod,
            isExpanded: true,
            decoration: _inputDecoration(
              label: _tr(
                'طريقة حساب مواقيت الصلاة',
                'Prayer time calculation method',
              ),
              icon: Icons.calculate_outlined,
            ),
            items: [
              DropdownMenuItem(
                value: 'egyptian',
                child: Text(
                  _tr(
                    'الهيئة المصرية العامة للمساحة',
                    'Egyptian General Authority of Survey',
                  ),
                ),
              ),
              DropdownMenuItem(
                value: 'muslim_world_league',
                child: Text(
                  _tr('رابطة العالم الإسلامي', 'Muslim World League'),
                ),
              ),
              DropdownMenuItem(
                value: 'karachi',
                child: Text(
                  _tr(
                    'جامعة العلوم الإسلامية - كراتشي',
                    'University of Islamic Sciences - Karachi',
                  ),
                ),
              ),
              DropdownMenuItem(
                value: 'umm_al_qura',
                child: Text(_tr('أم القرى', 'Umm Al-Qura')),
              ),
              DropdownMenuItem(
                value: 'north_america',
                child: Text(_tr('أمريكا الشمالية', 'North America')),
              ),
            ],
            onChanged: _isSaving
                ? null
                : (value) {
                    if (value != null) {
                      _updateSettings(
                        _settings.copyWith(calculationMethod: value),
                      );
                    }
                  },
          ),
          SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: madhab,
            isExpanded: true,
            decoration: _inputDecoration(
              label: _tr(
                'طريقة حساب صلاة العصر',
                'Asr calculation method',
              ),
              icon: Icons.menu_book_rounded,
            ),
            items: [
              DropdownMenuItem(
                value: 'shafi',
                child: Text(_tr('الشافعي', 'Shafi')),
              ),
              DropdownMenuItem(
                value: 'hanafi',
                child: Text(_tr('الحنفي', 'Hanafi')),
              ),
            ],
            onChanged: _isSaving
                ? null
                : (value) {
                    if (value != null) {
                      _updateSettings(_settings.copyWith(madhab: value));
                    }
                  },
          ),
          SizedBox(height: 12),
          _note(
            _tr(
              'اختيار المدينة أو استخدام الموقع الحالي يغيّر إحداثيات حساب المواقيت. احفظ التعديلات لتحديث المواقيت والتنبيهات.',
              'Choosing a city or using your current location changes the coordinates used for prayer calculations. Save your changes to update prayer times and notifications.',
            ),
          ),
        ],
      ),
    );
  }

  // Section: Adhan and post-Adhan dua

  Widget _buildAdhanSection() {
    return _buildCard(
      child: Column(
        children: [
          _switchTile(
            title: _tr(
              'دعاء الشيخ الشعراوي بعد الأذان',
              'Sheikh Al-Shaarawy dua after Adhan',
            ),
            subtitle: _tr(
              'تشغيل الدعاء تلقائياً بعد انتهاء الأذان.',
              'Automatically play the dua after the Adhan ends.',
            ),
            icon: Icons.record_voice_over_rounded,
            value: _postAdhanDuaEnabled,
            onChanged: (value) {
              setState(() => _postAdhanDuaEnabled = value);
            },
          ),
          Divider(height: 24, color: _softPurple),
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _softGold,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.music_note_rounded,
                  color: _purple,
                ),
              ),
              SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _tr('ملف الدعاء', 'Dua audio file'),
                      style: TextStyle(
                        color: _purple,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'dua_shaarawy.mp3',
                      style: TextStyle(color: _muted, fontSize: 11),
                    ),
                  ],
                ),
              ),
              Icon(
                _postAdhanDuaEnabled
                    ? Icons.check_circle_rounded
                    : Icons.pause_circle_outline_rounded,
                color: _postAdhanDuaEnabled ? _purple : _muted,
              ),
            ],
          ),
          SizedBox(height: 12),
          _note(
            _tr(
              'يتم استخدام ملف الدعاء الموجود في assets/audio/dua_shaarawy.mp3. اختيار المؤذن الأساسي يتم من قسم الأذان في التطبيق.',
              'The app uses assets/audio/dua_shaarawy.mp3. The main muezzin is selected from the Adhan section of the app.',
            ),
          ),
        ],
      ),
    );
  }

  // Section: Prayer approach notification

  Widget _buildApproachSection() {
    final soundValue =
        _settings.approachSound == 'silent' ? 'silent' : 'custom';

    final minutes = _settings.approachMinutes.clamp(1, 60).toInt();

    return _buildCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _switchTile(
            title: _tr('تنبيه اقتراب الصلاة', 'Upcoming prayer reminder'),
            subtitle: _tr(
              'إشعار يذكّرك بقرب موعد الصلاة قبل الأذان.',
              'A notification reminding you that prayer time is approaching before Adhan.',
            ),
            icon: Icons.notifications_active_rounded,
            value: _settings.approachNotificationsEnabled,
            onChanged: (value) {
              _updateSettings(
                _settings.copyWith(
                  approachNotificationsEnabled: value,
                ),
              );
            },
          ),
          AnimatedOpacity(
            opacity: _settings.approachNotificationsEnabled ? 1 : 0.42,
            duration: const Duration(milliseconds: 180),
            child: IgnorePointer(
              ignoring:
                  !_settings.approachNotificationsEnabled || _isSaving,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Divider(height: 24, color: _softPurple),
                  _valueRow(
                    title: _tr('التنبيه قبل الصلاة', 'Remind before prayer'),
                    value: _tr('$minutes دقيقة', '$minutes minutes'),
                    icon: Icons.timer_outlined,
                  ),
                  _slider(
                    value: minutes.toDouble(),
                    min: 1,
                    max: 60,
                    divisions: 59,
                    label: _tr('$minutes دقيقة', '$minutes minutes'),
                    onChanged: (value) {
                      _updateSettings(
                        _settings.copyWith(
                          approachMinutes: value.round(),
                        ),
                      );
                    },
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _tr('دقيقة واحدة', '1 minute'),
                        style: TextStyle(
                          color: _muted,
                          fontSize: 10,
                        ),
                      ),
                      Text(
                        _tr('60 دقيقة', '60 minutes'),
                        style: TextStyle(
                          color: _muted,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    value: soundValue,
                    isExpanded: true,
                    decoration: _inputDecoration(
                      label: _tr(
                        'صوت تنبيه الاقتراب',
                        'Reminder sound',
                      ),
                      icon: Icons.volume_up_rounded,
                    ),
                    items: [
                      DropdownMenuItem(
                        value: 'custom',
                        child: Text(
                          _tr(
                            'الصوت المخصص لكل صلاة',
                            'Custom sound for each prayer',
                          ),
                        ),
                      ),
                      DropdownMenuItem(
                        value: 'silent',
                        child: Text(_tr('بدون صوت', 'Silent')),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        _updateSettings(
                          _settings.copyWith(approachSound: value),
                        );
                      }
                    },
                  ),
                  SizedBox(height: 12),
                  _note(
                    _tr(
                      'في يوم الجمعة يظهر تنبيه اقتراب صلاة الجمعة بدلاً من تنبيه الظهر، وفق آلية التنبيهات الموجودة في التطبيق.',
                      'On Fridays, the app displays a reminder for the upcoming Friday prayer instead of the Dhuhr reminder, according to the app notification system.',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Section: Iqama and Qad Qamatis-Salah

  Widget _buildIqamaSection() {
    final enabled = _settings.automaticIqamaEnabled;

    final delay = _settings.iqamaDelayMinutes.clamp(1, 60).toInt();

    final maxAnnouncement = delay;

    final announcementMinutes =
        _settings.iqamaAnnouncementMinutesBefore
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
            title: _tr(
              'تفعيل حساب وقت الإقامة',
              'Enable Iqama time calculation',
            ),
            subtitle: _tr(
              'مفتاح واحد لتفعيل حساب موعد الإقامة وتنبيه «قد قامت الصلاة».',
              'Enable estimated Iqama time calculation and the Qad Qamatis-Salah reminder.',
            ),
            icon: Icons.mosque_rounded,
            value: enabled,
            onChanged: (value) async {
              if (!value && _isPreviewing) {
                await _stopIqamaPreview();
              }

              if (!mounted) return;

              _updateSettings(
                _settings.copyWith(automaticIqamaEnabled: value),
              );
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
                  Divider(height: 24, color: _softPurple),
                  _valueRow(
                    title: _tr('المدة بعد الأذان', 'Delay after Adhan'),
                    value: _tr('$delay دقيقة', '$delay minutes'),
                    icon: Icons.hourglass_bottom_rounded,
                  ),
                  _slider(
                    value: delay.toDouble(),
                    min: 1,
                    max: 60,
                    divisions: 59,
                    label: _tr('$delay دقيقة', '$delay minutes'),
                    onChanged: (value) {
                      final newDelay = value.round();

                      final newAnnouncement =
                          _settings.iqamaAnnouncementMinutesBefore
                              .clamp(1, newDelay)
                              .toInt();

                      _updateSettings(
                        _settings.copyWith(
                          iqamaDelayMinutes: newDelay,
                          iqamaAnnouncementMinutesBefore:
                              newAnnouncement,
                        ),
                      );
                    },
                  ),
                  _note(
                    _tr(
                      'هذا وقت تقديري يُحسب بإضافة مدة التأخير إلى موعد الأذان، ولا يستبدل وقت الإقامة الرسمي الذي يحدده المسجد.',
                      'This is an estimated time calculated by adding the delay to Adhan time. It does not replace the official Iqama time set by the mosque.',
                    ),
                  ),
                  SizedBox(height: 17),
                  Text(
                    _tr(
                      'تنبيه قد قامت الصلاة',
                      'Qad Qamatis-Salah reminder',
                    ),
                    style: TextStyle(
                      color: _purple,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 5),
                  Text(
                    _tr(
                      'اختر التسجيل الصوتي وحدد موعد التنبيه قبل الإقامة المحسوبة.',
                      'Choose the audio recording and set when the reminder should play before the estimated Iqama time.',
                    ),
                    style: TextStyle(
                      color: _muted,
                      fontSize: 11,
                      height: 1.5,
                    ),
                  ),
                  SizedBox(height: 13),
                  DropdownButtonFormField<String>(
                    value: selectedSound,
                    isExpanded: true,
                    decoration: _inputDecoration(
                      label: _tr('صوت التنبيه', 'Reminder audio'),
                      icon: Icons.record_voice_over_rounded,
                    ),
                    items: _iqamaSounds.map((sound) {
                      return DropdownMenuItem<String>(
                        value: sound['path'],
                        child: Text(_iqamaSoundName(sound['path'])),
                      );
                    }).toList(),
                    onChanged: _selectIqamaSound,
                  ),
                  SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _isSaving ? null : _previewIqamaSound,
                    icon: Icon(
                      _isPreviewing
                          ? Icons.stop_circle_outlined
                          : Icons.play_circle_outline_rounded,
                    ),
                    label: Text(
                      _isPreviewing
                          ? _tr('إيقاف المعاينة', 'Stop preview')
                          : _tr(
                              'معاينة ${_selectedIqamaSoundName()}',
                              'Preview ${_selectedIqamaSoundName()}',
                            ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _purple,
                      side: BorderSide(color: _purple),
                      minimumSize: const Size(double.infinity, 47),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  SizedBox(height: 18),
                  _valueRow(
                    title: _tr(
                      'التنبيه قبل موعد الإقامة',
                      'Reminder before Iqama',
                    ),
                    value: _tr(
                      '$announcementMinutes دقيقة',
                      '$announcementMinutes minutes',
                    ),
                    icon: Icons.notifications_none_rounded,
                  ),
                  if (maxAnnouncement > 1)
                    _slider(
                      value: announcementMinutes.toDouble(),
                      min: 1,
                      max: maxAnnouncement.toDouble(),
                      divisions: maxAnnouncement - 1,
                      label: _tr(
                        '$announcementMinutes دقيقة',
                        '$announcementMinutes minutes',
                      ),
                      onChanged: (value) {
                        _updateSettings(
                          _settings.copyWith(
                            iqamaAnnouncementMinutesBefore:
                                value.round(),
                          ),
                        );
                      },
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        _tr(
                          'مدة التأخير دقيقة واحدة؛ لذلك لا توجد مدة فاصلة قبل الإقامة.',
                          'The delay is one minute, so there is no separate interval before Iqama.',
                        ),
                        style: TextStyle(
                          color: _muted,
                          fontSize: 11,
                          height: 1.5,
                        ),
                      ),
                    ),
                  _note(
                    _tr(
                      'يتم استخدام المفتاح نفسه لتفعيل حساب الإقامة وتنبيه «قد قامت الصلاة». يظل موعد تشغيل ملف الإقامة الفعلي مرتبطاً بآلية تشغيل الصوت داخل التطبيق وقيود عمل iOS في الخلفية.',
                      'The same switch enables Iqama calculation and the Qad Qamatis-Salah reminder. Actual audio playback remains subject to the app audio system and iOS background restrictions.',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Section: Prophet reminder

  Widget _buildProphetReminderSection() {
    final interval =
        _settings.prophetReminderIntervalMinutes.clamp(1, 1440).toInt();

    final intervalLabel = interval < 60
        ? _tr('$interval دقيقة', '$interval minutes')
        : interval == 60
            ? _tr('ساعة واحدة', '1 hour')
            : interval % 60 == 0
                ? _tr(
                    '${interval ~/ 60} ساعات',
                    '${interval ~/ 60} hours',
                  )
                : _tr('$interval دقيقة', '$interval minutes');

    return _buildCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _switchTile(
            title: _tr(
              'التذكير بالصلاة على النبي ﷺ',
              'Salawat reminder',
            ),
            subtitle: _tr(
              'تذكير متكرر يبدأ من الوقت الذي تحدده.',
              'A recurring reminder that starts at the time you choose.',
            ),
            icon: Icons.favorite_rounded,
            value: _settings.prophetReminderEnabled,
            onChanged: (value) {
              _updateSettings(
                _settings.copyWith(prophetReminderEnabled: value),
              );
            },
          ),
          AnimatedOpacity(
            opacity: _settings.prophetReminderEnabled ? 1 : 0.40,
            duration: const Duration(milliseconds: 180),
            child: IgnorePointer(
              ignoring:
                  !_settings.prophetReminderEnabled || _isSaving,
              child: Column(
                children: [
                  Divider(height: 24, color: _softPurple),
                  _timeButton(
                    title: _tr('بداية التذكير', 'Reminder start time'),
                    time: _settings.prophetReminderStartTime,
                    icon: Icons.play_circle_outline_rounded,
                    onTap: _selectProphetStartTime,
                  ),
                  SizedBox(height: 17),
                  _valueRow(
                    title: _tr(
                      'الفاصل بين التذكيرات',
                      'Interval between reminders',
                    ),
                    value: intervalLabel,
                    icon: Icons.repeat_rounded,
                  ),
                  _slider(
                    value: interval.toDouble(),
                    min: 1,
                    max: 1440,
                    divisions: 1439,
                    label: _tr('$interval دقيقة', '$interval minutes'),
                    onChanged: (value) {
                      _updateSettings(
                        _settings.copyWith(
                          prophetReminderIntervalMinutes:
                              value.round(),
                        ),
                      );
                    },
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _tr('دقيقة واحدة', '1 minute'),
                        style: TextStyle(
                          color: _muted,
                          fontSize: 10,
                        ),
                      ),
                      Text(
                        _tr('24 ساعة', '24 hours'),
                        style: TextStyle(
                          color: _muted,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 12),
                  _note(
                    _tr(
                      'يتم جدولة عدد محدود من التذكيرات مسبقاً لمراعاة قيود إشعارات iPhone. اختيار فاصل قصير لا يضمن إشعاراً كل دقيقة طوال اليوم.',
                      'A limited number of reminders are scheduled in advance to respect iPhone notification limits. Choosing a short interval does not guarantee a notification every minute throughout the day.',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Section: Night prayer reminder

  Widget _buildNightPrayerSection() {
    return _buildCard(
      child: Column(
        children: [
          _switchTile(
            title: _tr('تذكير قيام الليل', 'Night prayer reminder'),
            subtitle: _tr(
              'تنبيه يومي بالقيام والذكر والدعاء في الموعد الذي تختاره.',
              'A daily reminder for night prayer, remembrance and supplication at your chosen time.',
            ),
            icon: Icons.nightlight_round,
            value: _settings.nightPrayerReminderEnabled,
            onChanged: (value) {
              _updateSettings(
                _settings.copyWith(
                  nightPrayerReminderEnabled: value,
                ),
              );
            },
          ),
          AnimatedOpacity(
            opacity: _settings.nightPrayerReminderEnabled ? 1 : 0.40,
            duration: const Duration(milliseconds: 180),
            child: IgnorePointer(
              ignoring:
                  !_settings.nightPrayerReminderEnabled || _isSaving,
              child: Column(
                children: [
                  Divider(height: 24, color: _softPurple),
                  _timeButton(
                    title: _tr(
                      'موعد تذكير قيام الليل',
                      'Night prayer reminder time',
                    ),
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

  Widget _buildAppearanceSection() {
    final service = PrayerThemeService.instance;
    final palette = service.palette;
    return _buildCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _tr('نظام الألوان', 'Color palette'),
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _purple),
          ),
          SizedBox(height: 12),
          AnimatedBuilder(
            animation: service.paletteId,
            builder: (context, child) => Wrap(
              spacing: 10,
              runSpacing: 10,
              children: PrayerThemePalette.palettes.map((item) {
                final selected = service.paletteId.value == item.id;
                return InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: _isSaving ? null : () async {
                    await service.setPalette(item.id);
                    if (mounted) setState(() {});
                  },
                  child: Container(
                    width: 92,
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: _card,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: selected ? item.primary : const Color(0xFFE7E0E5),
                        width: selected ? 2 : 1,
                      ),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _themeDot(item.primary),
                            SizedBox(width: 5),
                            _themeDot(item.accent),
                          ],
                        ),
                        SizedBox(height: 7),
                        Text(
                          _isArabic ? item.nameAr : item.nameEn,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: selected ? item.primary : _muted,
                          ),
                        ),
                        if (selected)
                          Icon(Icons.check_circle, size: 16, color: item.primary),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          Divider(height: 28),
          Text(
            _tr('مظهر التطبيق', 'App appearance'),
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _purple),
          ),
          SizedBox(height: 10),
          AnimatedBuilder(
            animation: service.mode,
            builder: (context, child) => SegmentedButton<PrayerThemeMode>(
              showSelectedIcon: true,
              segments: [
                ButtonSegment(
                  value: PrayerThemeMode.system,
                  label: Text(_tr('تلقائي', 'System')),
                  icon: Icon(Icons.brightness_auto_rounded),
                ),
                ButtonSegment(
                  value: PrayerThemeMode.light,
                  label: Text(_tr('فاتح', 'Light')),
                  icon: Icon(Icons.light_mode_rounded),
                ),
                ButtonSegment(
                  value: PrayerThemeMode.dark,
                  label: Text(_tr('داكن', 'Dark')),
                  icon: Icon(Icons.dark_mode_rounded),
                ),
              ],
              selected: {service.mode.value},
              onSelectionChanged: _isSaving ? null : (values) async {
                await service.setMode(values.first);
              },
            ),
          ),
          SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: palette.lightBackground,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: palette.primary.withValues(alpha: 0.18)),
            ),
            child: Row(
              children: [
                Icon(Icons.palette_outlined, color: palette.primary),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _tr('يتم تطبيق اختيارك فوراً وحفظه تلقائياً.', 'Your choice is applied immediately and saved automatically.'),
                    style: TextStyle(fontSize: 11, color: palette.primary, height: 1.5),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _themeDot(Color color) => Container(
    width: 17,
    height: 17,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );

  Widget _buildAboutSection() {
    return _buildCard(
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: _purple,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              Icons.mosque_rounded,
              color: _gold,
              size: 28,
            ),
          ),
          SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PRAYER AZAN',
                  style: TextStyle(
                    color: _purple,
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                    letterSpacing: 0.4,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  _tr(
                    'مواقيت الصلاة والأذان والقرآن والأذكار والتذكيرات في مكان واحد.',
                    'Prayer times, Adhan, Quran, Azkar and reminders in one place.',
                  ),
                  style: TextStyle(
                    color: _muted,
                    fontSize: 11,
                    height: 1.55,
                  ),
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
            onPressed:
                _isSaving || _isLoading ? null : _saveSettings,
            icon: _isSaving
                ? SizedBox(
                    width: 19,
                    height: 19,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Icon(Icons.check_circle_outline_rounded),
            label: Text(
              _isSaving
                  ? _tr('جارٍ حفظ الإعدادات...', 'Saving settings...')
                  : _tr('حفظ التغييرات', 'Save changes'),
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 14,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: _purple,
              foregroundColor: Colors.white,
              disabledBackgroundColor:
                  _purple.withValues(alpha: 0.55),
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingScreen() {
    return Scaffold(
      backgroundColor: _ivory,
      body: Center(
        child: CircularProgressIndicator(color: _purple),
      ),
    );
  }

  Widget _buildErrorScreen() {
    return Directionality(
      textDirection:
          _isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: _ivory,
        appBar: AppBar(
          title: Text(_tr('الإعدادات', 'Settings')),
          backgroundColor: _purple,
          foregroundColor: Colors.white,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.error_outline_rounded,
                  color: _purple,
                  size: 48,
                ),
                SizedBox(height: 12),
                Text(
                  _tr(
                    'تعذر تحميل الإعدادات',
                    'Could not load settings',
                  ),
                  style: TextStyle(
                    color: _purple,
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  _tr(
                    'تحقق من الاتصال وحاول مرة أخرى.',
                    'Check your connection and try again.',
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _muted),
                ),
                SizedBox(height: 18),
                ElevatedButton.icon(
                  onPressed: () {
                    setState(() {
                      _isLoading = true;
                      _hasLoadError = false;
                    });
                    _loadSettings();
                  },
                  icon: Icon(Icons.refresh_rounded),
                  label: Text(_tr('إعادة المحاولة', 'Retry')),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _purple,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSettingsContent() {
    return Directionality(
      textDirection:
          _isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: _ivory,
        appBar: AppBar(
          backgroundColor: _ivory,
          foregroundColor: _purple,
          elevation: 0,
          centerTitle: true,
          title: Text(
            _tr('الإعدادات', 'Settings'),
            style: TextStyle(
              color: _purple,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
          iconTheme: IconThemeData(color: _purple),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
          children: [
            _heroHeader(),

            _sectionHeading(
              title: _tr('اللغة', 'Language'),
              subtitle: _tr(
                'اختر لغة التطبيق',
                'Choose your app language',
              ),
              icon: Icons.language_rounded,
            ),
            _buildLanguageSection(),

            _sectionHeading(
              title: _tr('المظهر والثيم', 'Appearance and theme'),
              subtitle: _tr('اختر ألوان وشكل التطبيق', 'Choose app colors and appearance'),
              icon: Icons.palette_outlined,
            ),
            _buildAppearanceSection(),

            _sectionHeading(
              title: _tr('دقة مواعيد الأذان', 'Adhan timing accuracy'),
              subtitle: _tr(
                'اسمح للتطبيق بتشغيل الأذان في موعده بدقة',
                'Allow the app to play Adhan at its exact scheduled time',
              ),
              icon: Icons.alarm_rounded,
            ),
            _buildExactAlarmSection(),

            _sectionHeading(
              title: _tr(
                'الموقع وحساب المواقيت',
                'Location and prayer calculation',
              ),
              subtitle: _tr(
                'حدد موقعك وطريقة حساب الصلاة',
                'Set your location and prayer calculation method',
              ),
              icon: Icons.public_rounded,
            ),
            _buildLocationSection(),

            _sectionHeading(
              title: _tr('الأذان وما بعده', 'Adhan and after'),
              subtitle: _tr(
                'إعدادات الدعاء والتنبيه قبل الصلاة',
                'Dua and prayer reminder settings',
              ),
              icon: Icons.volume_up_rounded,
            ),
            _buildAdhanSection(),
            SizedBox(height: 12),
            _buildApproachSection(),

            _sectionHeading(
              title: _tr('الإقامة', 'Iqama'),
              subtitle: _tr(
                'موعد الإقامة والتنبيه الصوتي',
                'Iqama time and audio reminder',
              ),
              icon: Icons.mosque_outlined,
            ),
            _buildIqamaSection(),

            _sectionHeading(
              title: _tr('التذكيرات اليومية', 'Daily reminders'),
              subtitle: _tr(
                'الصلاة على النبي ﷺ وقيام الليل',
                'Salawat and night prayer',
              ),
              icon: Icons.favorite_outline_rounded,
            ),
            _buildProphetReminderSection(),
            SizedBox(height: 12),
            _buildNightPrayerSection(),

            _sectionHeading(
              title: _tr('عن التطبيق', 'About the app'),
              subtitle: _tr(
                'معلومات عن PRAYER AZAN',
                'About PRAYER AZAN',
              ),
              icon: Icons.info_outline_rounded,
            ),
            _buildAboutSection(),

            SizedBox(height: 16),
          ],
        ),
        bottomNavigationBar: _buildSaveButton(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: AppLanguageService.localeNotifier,
      builder: (context, locale, child) {
        if (_isLoading) {
          return _buildLoadingScreen();
        }

        if (_hasLoadError) {
          return _buildErrorScreen();
        }

        return _buildSettingsContent();
      },
    );
  }
}
