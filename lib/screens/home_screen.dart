
import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/material.dart';
import '../services/prayer_theme_service.dart';
import '../services/prayer_adhan_voice_settings.dart';
import 'package:flutter/services.dart';
import 'package:adhan/adhan.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/prayer_settings.dart';
import '../services/prayer_service.dart';
import '../services/settings_service.dart';
import '../services/location_service.dart';
import '../services/notification_service.dart';
import '../services/prayer_audio_scheduler.dart';

import 'adhan_screen.dart';
import 'adhkar_screen.dart';
import 'hadith_screen.dart';
import 'qibla_screen.dart';
import 'quran_screen.dart';
import 'settings_screen.dart';
import 'imsakiah_screen.dart';
import 'hijri_calendar_screen.dart';

Color get _background => PrayerThemeService.instance.background;

Color get _purple => PrayerThemeService.instance.palette.primary;
Color get _purpleLight =>
    Color.lerp(PrayerThemeService.instance.palette.primary, Colors.white, 0.16)!;
Color get _gold => PrayerThemeService.instance.palette.accent;
Color get _darkText => ThemeData.estimateBrightnessForColor(
      Theme.of(_homeThemeContext).scaffoldBackgroundColor,
    ) == Brightness.dark
        ? const Color(0xFFF4EFF6)
        : const Color(0xFF34233B);
Color get _mutedText => ThemeData.estimateBrightnessForColor(
      Theme.of(_homeThemeContext).scaffoldBackgroundColor,
    ) == Brightness.dark
        ? const Color(0xFFB9AFBF)
        : const Color(0xFF847581);
Color get _cardWhite => ThemeData.estimateBrightnessForColor(
      Theme.of(_homeThemeContext).scaffoldBackgroundColor,
    ) == Brightness.dark
        ? const Color(0xFF211D27)
        : const Color(0xFFFFFDFA);

// The active BuildContext is updated on every homepage rebuild so text and
// card colors follow the selected palette and light/dark appearance.
late BuildContext _homeThemeContext;

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with WidgetsBindingObserver {
  final PrayerService _prayerService = PrayerService();
  final SettingsService _settingsService = SettingsService();
  final LocationService _locationService = LocationService();
  final NotificationService _notificationService =
      NotificationService();

  PrayerSettings _settings = const PrayerSettings();

  Map<String, DateTime> _prayerTimes = {};

  String _nextPrayerName = '';
  DateTime? _nextPrayerTime;

  bool _isLoading = true;
  bool _isUpdatingLocation = false;
  bool _notificationsInitialized = false;
  bool _isSchedulingNotifications = false;
  bool _scheduleAgain = false;
  bool _isRefreshingSettings = false;
  bool _isLoadingHijriDate = false;
  bool _isCheckingPrayerAudio = false;

  // إذا وصل طلب فحص جديد أثناء فحص قائم، نعيد الفحص بعد انتهائه.
  bool _prayerAudioCheckAgain = false;

  // جميع المستدعين ينتظرون نفس عملية تهيئة الإشعارات.
  Future<void>? _notificationsInitializationFuture;

  int _selectedAdhanVoiceIndex = 0;
  Map<String, int> _selectedPrayerVoiceIndexes = <String, int>{};

  final Set<String> _audioTriggeredEvents = <String>{};

  String? _locationMessage;

  String _hijriDateText = 'جارٍ تحميل التاريخ الهجري...';

  Timer? _countdownTimer;
  final ValueNotifier<int> _clockTick = ValueNotifier<int>(0);
  DateTime? _lastCalculatedDate;
  DateTime? _lastHijriDateLoaded;

  static const String _adhanVoicePreferenceKey =
      'adhan_voice_index';

  static const List<String> _prayerNames = [
    'الفجر',
    'الشروق',
    'الظهر',
    'العصر',
    'المغرب',
    'العشاء',
  ];

  static const List<String> _obligatoryPrayerNames = [
    'الفجر',
    'الظهر',
    'العصر',
    'المغرب',
    'العشاء',
  ];

  static const Map<String, String> _prayerIds = {
    'الفجر': 'fajr',
    'الظهر': 'dhuhr',
    'العصر': 'asr',
    'المغرب': 'maghrib',
    'العشاء': 'isha',
  };

  // قائمة المؤذنين الموحدة مع شاشة إعدادات الأذان.
  // حافظنا على ترتيب الأصوات ومساراتها كما هي.
  static const List<Map<String, String>> _adhanVoices = [
    {
      'name': 'محمد رفعت - الأول',
      'file': 'assets/audio/adhan_mohamed_refaat1.mp3',
    },
    {
      'name': 'محمد رفعت - الثاني',
      'file': 'assets/audio/adhan_mohamed_refaat2.mp3',
    },
    {
  'name': 'عبد الباسط',
  'file': 'assets/audio/adhan_Abed Albase.mp3',
},
    {
      'name': 'أحمد نعينع - Ahmad Nuyne3',
      'file': 'assets/audio/adhan_Ahmad Nuyne3.mp3',
    },
    {
      'name': 'أذان الفجر - Malek Chebae',
      'file': 'assets/audio/adhan_Al-fajer - Malek chebae.mp3',
    },
    {
      'name': 'غازي السعدوني',
      'file': "assets/audio/adhan_Ghazi A-Sa'adoni.mp3",
    },
    {
      'name': 'حمد دغريري',
      'file': 'assets/audio/adhan_Hamad Deghreri.mp3',
    },
    {
      'name': 'حمدان المالكي',
      'file': 'assets/audio/adhan_Hamdan Almalki.mp3',
    },
    {
      'name': 'إبراهيم الأركاني',
      'file': 'assets/audio/adhan_Ibrahim Al-Arkani.mp3',
    },
    {
      'name': 'ماجد الحمثاني',
      'file': 'assets/audio/adhan_Majed Al-hamathani.mp3',
    },
    {
      'name': 'أذان مكة',
      'file': 'assets/audio/adhan_Makkah.mp3',
    },
    {
      'name': 'منصور الزهراني',
      'file': 'assets/audio/adhan_Mansoor Az-Zahrani.mp3',
    },
    {
      'name': 'مشاري العفاسي',
      'file': 'assets/audio/adhan_Mishary Alafasi.mp3',
    },
    {
      'name': 'محمد المنشاوي',
      'file': 'assets/audio/adhan_Mohammad Almenshawy.mp3',
    },
    {
      'name': 'ناصر القطامي',
      'file': 'assets/audio/adhan_Nasser Alqatami.mp3',
    },
    {
      'name': 'صهيب خطبة',
      'file': 'assets/audio/adhan_Suhaib Khatba.mp3',
    },
  ];

  static const List<String> _arabicWeekdays = [
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];

  static const List<String> _arabicMonths = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);
    PrayerThemeService.instance.paletteId.addListener(_onPrayerThemeChanged);
    PrayerThemeService.instance.mode.addListener(_onPrayerThemeChanged);

    _initializeHome();
    _startCountdownTimer();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_isLoading) {
      unawaited(_refreshSettings());
      unawaited(_loadHijriDate());

      // تحميل اختيار المؤذن أولاً، ثم فحص موعد الأذان.
      unawaited(_refreshAudioPreferencesAndCheck());
    }
  }

  void _onPrayerThemeChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    PrayerThemeService.instance.paletteId.removeListener(_onPrayerThemeChanged);
    PrayerThemeService.instance.mode.removeListener(_onPrayerThemeChanged);
    _countdownTimer?.cancel();
    _clockTick.dispose();
    super.dispose();
  }

  Future<void> _initializeHome() async {
    try {
      final settings = await _settingsService.loadSettings();

      if (!mounted) return;

      _settings = settings;

      await _loadAudioPreferences();

      if (!mounted) return;

      _updatePrayerTimes();

      setState(() {
        _isLoading = false;
      });

      unawaited(_loadHijriDate());

      // الجدولة نفسها تتولى انتظار اكتمال التهيئة.
      unawaited(_schedulePrayerNotifications());

      unawaited(_checkAndPlayDuePrayerAudio());
    } catch (error) {
      debugPrint('Home initialization error: $error');

      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _locationMessage = 'تعذر تحميل بيانات التطبيق.';
      });
    }
  }

  Future<void> _loadAudioPreferences() async {
    try {
      final preferences = await SharedPreferences.getInstance();

      if (!mounted) return;

      final savedIndex =
          preferences.getInt(_adhanVoicePreferenceKey) ?? 0;
      final prayerVoiceIndexes =
          await PrayerAdhanVoiceSettings.loadAll();

      if (!mounted) return;
      setState(() {
        _selectedAdhanVoiceIndex = savedIndex
            .clamp(0, _adhanVoices.length - 1)
            .toInt();
        _selectedPrayerVoiceIndexes = prayerVoiceIndexes;
      });
    } catch (error) {
      debugPrint('Audio preferences error: $error');
    }
  }

  Future<void> _refreshAudioPreferencesAndCheck() async {
    await _loadAudioPreferences();

    if (!mounted) return;

    await _checkAndPlayDuePrayerAudio();
  }

  // =========================================================
  // AUTOMATIC PRAYER AUDIO
  // =========================================================

  Future<void> _checkAndPlayDuePrayerAudio() async {
    if (!mounted || _isLoading || _prayerTimes.isEmpty) {
      return;
    }

    // لا نهمل طلب الفحص الجديد؛ نضع علامة لإعادة الفحص.
    if (_isCheckingPrayerAudio) {
      _prayerAudioCheckAgain = true;
      return;
    }

    _isCheckingPrayerAudio = true;

    try {
      do {
        _prayerAudioCheckAgain = false;

        if (!mounted || _isLoading) break;

        final now = DateTime.now();

        for (final prayerName in _obligatoryPrayerNames) {
          if (!mounted) break;

          final prayerTime = _prayerTimes[prayerName];
          final prayerId = _prayerIds[prayerName];

          if (prayerTime == null || prayerId == null) {
            continue;
          }

          final voiceIndex = (_selectedPrayerVoiceIndexes[prayerId] ??
                  _selectedAdhanVoiceIndex)
              .clamp(0, _adhanVoices.length - 1)
              .toInt();
          final selectedVoice = _adhanVoices[voiceIndex];
          final adhanPath = selectedVoice['file']!;

          final difference = now.difference(prayerTime);

          if (difference.isNegative ||
              difference > const Duration(minutes: 2)) {
            continue;
          }

          final dateKey =
              '${prayerTime.year.toString().padLeft(4, '0')}'
              '${prayerTime.month.toString().padLeft(2, '0')}'
              '${prayerTime.day.toString().padLeft(2, '0')}';

          final eventKey = '${prayerId}_$dateKey';

          if (_audioTriggeredEvents.contains(eventKey)) {
            continue;
          }

          final played =
              await PrayerAudioScheduler.instance.checkAndPlay(
            prayerId: prayerId,
            prayerTime: prayerTime,
            adhanAssetPath: adhanPath,
          );

          if (played) {
            _audioTriggeredEvents.add(eventKey);

            debugPrint(
              'PRAYER AZAN: Adhan started for $prayerName '
              'using ${selectedVoice['name']}',
            );
          }
        }
      } while (_prayerAudioCheckAgain && mounted && !_isLoading);
    } catch (error, stackTrace) {
      debugPrint('Prayer audio check error: $error');
      debugPrintStack(stackTrace: stackTrace);
    } finally {
      _isCheckingPrayerAudio = false;
    }

    // إذا وصل طلب في اللحظة الأخيرة أثناء إنهاء الفحص،
    // ننفذ فحصاً إضافياً بعد تحرير القفل.
    if (_prayerAudioCheckAgain && mounted && !_isLoading) {
      _prayerAudioCheckAgain = false;
      unawaited(_checkAndPlayDuePrayerAudio());
    }
  }

  // =========================================================
  // NOTIFICATIONS
  // =========================================================

  Future<void> _initializeNotifications() async {
    if (_notificationsInitialized) return;

    // إذا كانت هناك تهيئة جارية، انتظر نفس العملية.
    final existingFuture = _notificationsInitializationFuture;

    if (existingFuture != null) {
      await existingFuture;
      return;
    }

    final initializationFuture = _notificationService.initialize();

    _notificationsInitializationFuture = initializationFuture;

    try {
      await initializationFuture;

      _notificationsInitialized = true;
    } catch (error) {
      debugPrint('Notification initialization error: $error');
      rethrow;
    } finally {
      if (identical(
        _notificationsInitializationFuture,
        initializationFuture,
      )) {
        _notificationsInitializationFuture = null;
      }
    }
  }

  Future<void> _schedulePrayerNotifications() async {
    if (!mounted) return;

    try {
      // لا تبدأ الجدولة قبل انتهاء التهيئة.
      await _initializeNotifications();

      if (!mounted || !_notificationsInitialized) return;

      // إذا كانت الجدولة جارية، اطلب إعادة تشغيلها
      // بعد انتهاء العملية الحالية بأحدث الإعدادات.
      if (_isSchedulingNotifications) {
        _scheduleAgain = true;
        return;
      }

      _isSchedulingNotifications = true;

      try {
        do {
          _scheduleAgain = false;

          await _notificationService.schedulePrayerNotifications(
            settings: _settings,
          );
        } while (_scheduleAgain && mounted);
      } finally {
        _isSchedulingNotifications = false;
      }
    } catch (error) {
      debugPrint('Notification scheduling error: $error');
    }
  }

  // =========================================================
  // HIJRI DATE
  // =========================================================

  Future<void> _loadHijriDate() async {
    if (_isLoadingHijriDate || !mounted) return;

    final now = DateTime.now();

    final today = DateTime(
      now.year,
      now.month,
      now.day,
    );

    if (_lastHijriDateLoaded == today &&
        _hijriDateText != 'جارٍ تحميل التاريخ الهجري...' &&
        _hijriDateText != 'التاريخ الهجري غير متاح') {
      return;
    }

    _isLoadingHijriDate = true;

    setState(() {
      _hijriDateText = 'جارٍ تحميل التاريخ الهجري...';
    });

    try {
      final dateString =
          '${now.day.toString().padLeft(2, '0')}-'
          '${now.month.toString().padLeft(2, '0')}-'
          '${now.year}';

      final uri = Uri.parse(
        'https://api.aladhan.com/v1/gToH/$dateString',
      );

      final response = await http
          .get(uri)
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        throw Exception('تعذر الحصول على التاريخ الهجري');
      }

      final decoded = jsonDecode(response.body);

      if (decoded is! Map ||
          decoded['data'] is! Map ||
          decoded['data']['hijri'] is! Map) {
        throw Exception('بيانات التاريخ الهجري غير صالحة');
      }

      final hijri = decoded['data']['hijri'] as Map;

      final day = hijri['day']?.toString();
      final year = hijri['year']?.toString();
      final monthData = hijri['month'];

      if (monthData is! Map) {
        throw Exception('اسم الشهر الهجري غير متاح');
      }

      final monthName = monthData['ar']?.toString();

      if (day == null || year == null || monthName == null) {
        throw Exception('بيانات التاريخ الهجري ناقصة');
      }

      if (!mounted) return;

      setState(() {
        _hijriDateText = '$day $monthName $year هـ';
        _lastHijriDateLoaded = today;
      });
    } catch (error) {
      debugPrint('Hijri date error: $error');

      if (!mounted) return;

      setState(() {
        _hijriDateText = 'التاريخ الهجري غير متاح';
        _lastHijriDateLoaded = today;
      });
    } finally {
      _isLoadingHijriDate = false;
    }
  }

  // =========================================================
  // PRAYER TIMES
  // =========================================================

  void _updatePrayerTimes() {
    final now = DateTime.now();

    _prayerTimes = _prayerService.getPrayerSchedule(
      settings: _settings,
      date: now,
    );

    final nextPrayer = _prayerService.getNextPrayer(
      settings: _settings,
      date: now,
    );

    _nextPrayerName = nextPrayer['name'] as String? ?? '';
    _nextPrayerTime = nextPrayer['time'] as DateTime?;

    _lastCalculatedDate = DateTime(
      now.year,
      now.month,
      now.day,
    );
  }

 bool _settingsChanged(
  PrayerSettings oldSettings,
  PrayerSettings newSettings,
) {
  return oldSettings.latitude != newSettings.latitude ||
      oldSettings.longitude != newSettings.longitude ||
      oldSettings.cityName != newSettings.cityName ||
      oldSettings.countryName != newSettings.countryName ||
      oldSettings.calculationMethod !=
          newSettings.calculationMethod ||
      oldSettings.madhab != newSettings.madhab ||
      oldSettings.approachNotificationsEnabled !=
          newSettings.approachNotificationsEnabled ||
      oldSettings.approachMinutes !=
          newSettings.approachMinutes ||
      oldSettings.approachSound != newSettings.approachSound ||
      oldSettings.automaticIqamaEnabled !=
          newSettings.automaticIqamaEnabled ||
      oldSettings.iqamaDelayMinutes !=
          newSettings.iqamaDelayMinutes ||
      oldSettings.iqamaAnnouncementSoundPath !=
          newSettings.iqamaAnnouncementSoundPath ||
      oldSettings.iqamaAnnouncementMinutesBefore !=
          newSettings.iqamaAnnouncementMinutesBefore ||
      oldSettings.prophetReminderEnabled !=
          newSettings.prophetReminderEnabled ||
      oldSettings.prophetReminderTimes.toString() !=
          newSettings.prophetReminderTimes.toString() ||
      oldSettings.prophetReminderStartTime !=
          newSettings.prophetReminderStartTime ||
      oldSettings.prophetReminderIntervalMinutes !=
          newSettings.prophetReminderIntervalMinutes ||
      oldSettings.nightPrayerReminderEnabled !=
          newSettings.nightPrayerReminderEnabled ||
      oldSettings.nightPrayerReminderTime !=
          newSettings.nightPrayerReminderTime;
}
  // =========================================================
  // COUNTDOWN TIMER
  // =========================================================

  void _startCountdownTimer() {
    _countdownTimer?.cancel();

    _countdownTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) {
        if (!mounted || _isLoading) return;

        unawaited(_checkAndPlayDuePrayerAudio());

        final now = DateTime.now();

        final currentDate = DateTime(
          now.year,
          now.month,
          now.day,
        );

        final dateChanged = _lastCalculatedDate == null ||
            currentDate != _lastCalculatedDate;

        final hijriDateChanged = _lastHijriDateLoaded == null ||
            currentDate != _lastHijriDateLoaded;

        final nextPrayerPassed = _nextPrayerTime != null &&
            !now.isBefore(_nextPrayerTime!);

        if (dateChanged || nextPrayerPassed) {
          try {
            _updatePrayerTimes();

            if (dateChanged) {
              _audioTriggeredEvents.clear();
              unawaited(_schedulePrayerNotifications());
            }
          } catch (error) {
            debugPrint('Prayer time update error: $error');
          }
        }

        if (hijriDateChanged && !_isLoadingHijriDate) {
          unawaited(_loadHijriDate());
        }

        if (mounted) {
          // تحديث أجزاء الساعة والعد التنازلي فقط، دون إعادة بناء
          // الصفحة الرئيسية بالكامل كل ثانية.
          _clockTick.value++;
        }
      },
    );
  }

  // =========================================================
  // LOCATION
  // =========================================================

  Future<void> _updateLocation() async {
    if (_isUpdatingLocation || !mounted) return;

    setState(() {
      _isUpdatingLocation = true;
      _locationMessage = 'جارٍ تحديد موقعك...';
    });

    try {
      final position =
          await _locationService.getCurrentPosition();

      final updatedSettings = _settings.copyWith(
        latitude: position.latitude,
        longitude: position.longitude,
        cityName: 'موقعي الحالي',
      );

      await _settingsService.saveSettings(updatedSettings);

      if (!mounted) return;

      _settings = updatedSettings;
      _updatePrayerTimes();

      setState(() {
        _locationMessage = 'تم تحديث موقعك ومواقيت الصلاة بنجاح.';
        _isUpdatingLocation = false;
      });

      await _schedulePrayerNotifications();
    } catch (error) {
      debugPrint('Location update error: $error');

      if (!mounted) return;

      setState(() {
        _locationMessage =
            'تعذر تحديد الموقع. تحقق من إذن الموقع وحاول مرة أخرى.';
        _isUpdatingLocation = false;
      });
    }
  }

  // =========================================================
  // DATE AND TIME FORMATTING
  // =========================================================

  String _formatTime(DateTime? time) {
    if (time == null) return '--:--';

    final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.hour >= 12 ? 'م' : 'ص';

    return '$hour:$minute $period';
  }

  String _formatCurrentTime() {
    return _formatTime(DateTime.now());
  }

  String _formatGregorianDate() {
    final now = DateTime.now();

    final weekday = _arabicWeekdays[now.weekday - 1];
    final month = _arabicMonths[now.month - 1];

    return '$weekday، ${now.day} $month ${now.year}';
  }

  String _formatCountdown() {
    if (_nextPrayerTime == null) {
      return '--:--:--';
    }

    final difference =
        _nextPrayerTime!.difference(DateTime.now());

    final remaining =
        difference.isNegative ? Duration.zero : difference;

    final hours = remaining.inHours.toString().padLeft(2, '0');

    final minutes =
        (remaining.inMinutes % 60).toString().padLeft(2, '0');

    final seconds =
        (remaining.inSeconds % 60).toString().padLeft(2, '0');

    return '$hours:$minutes:$seconds';
  }

  // =========================================================
  // PREVIOUS PRAYER
  // =========================================================

  DateTime? _getPreviousPrayerTime() {
    final now = DateTime.now();

    final previousTimes = _obligatoryPrayerNames
        .map((name) => _prayerTimes[name])
        .whereType<DateTime>()
        .where((time) => !time.isAfter(now))
        .toList()
      ..sort();

    if (previousTimes.isNotEmpty) {
      return previousTimes.last;
    }

    try {
      final yesterday = DateTime(
        now.year,
        now.month,
        now.day - 1,
      );

      final yesterdaySchedule =
          _prayerService.getPrayerSchedule(
        settings: _settings,
        date: yesterday,
      );

      return yesterdaySchedule['العشاء'];
    } catch (error) {
      debugPrint('Previous prayer calculation error: $error');
      return null;
    }
  }

  // =========================================================
  // PRAYER PROGRESS
  // =========================================================

  double _getPrayerProgress() {
    if (_nextPrayerTime == null) return 0;

    final now = DateTime.now();
    final previousPrayer = _getPreviousPrayerTime();

    if (previousPrayer == null) return 0;

    final totalSeconds =
        _nextPrayerTime!.difference(previousPrayer).inSeconds;

    if (totalSeconds <= 0) return 0;

    final elapsedSeconds =
        now.difference(previousPrayer).inSeconds;

    if (elapsedSeconds <= 0) return 0;

    final progress = elapsedSeconds / totalSeconds;

    return progress.clamp(0.0, 1.0).toDouble();
  }

  String _previousPrayerLabel() {
    final previousTime = _getPreviousPrayerTime();

    if (previousTime == null) {
      return 'بداية اليوم';
    }

    final now = DateTime.now();

    final today = DateTime(
      now.year,
      now.month,
      now.day,
    );

    final previousDate = DateTime(
      previousTime.year,
      previousTime.month,
      previousTime.day,
    );

    final name = previousDate == today
        ? _getPreviousPrayerName(previousTime)
        : 'العشاء';

    return '$name ${_formatTime(previousTime)}';
  }

  String _getPreviousPrayerName(DateTime previousTime) {
    for (final name in _obligatoryPrayerNames) {
      final time = _prayerTimes[name];

      if (time != null && time.isAtSameMomentAs(previousTime)) {
        return name;
      }
    }

    return 'الصلاة السابقة';
  }

  String _nextPrayerLabel() {
    if (_nextPrayerName.isEmpty) {
      return 'الصلاة القادمة';
    }

    return '$_nextPrayerName ${_formatTime(_nextPrayerTime)}';
  }

  // =========================================================
  // NAVIGATION
  // =========================================================

  Future<void> _openScreen(
    Widget screen, {
    bool refreshSettingsOnReturn = false,
  }) async {
    await Navigator.push<bool>(
      context,
      PageRouteBuilder<bool>(
        pageBuilder: (_, __, ___) => screen,
        transitionDuration: const Duration(milliseconds: 180),
        reverseTransitionDuration: const Duration(milliseconds: 160),
        transitionsBuilder: (_, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.025, 0),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );

    if (!mounted) return;

    if (refreshSettingsOnReturn) {
      await _refreshSettings();
    }

    await _loadAudioPreferences();

    if (!mounted) return;

    await _checkAndPlayDuePrayerAudio();
  }

  Future<void> _refreshSettings() async {
    if (_isRefreshingSettings || !mounted) return;

    _isRefreshingSettings = true;

    try {
      final updatedSettings =
          await _settingsService.loadSettings();

      if (!mounted) return;

      final changed = _settingsChanged(
        _settings,
        updatedSettings,
      );

      _settings = updatedSettings;
      _updatePrayerTimes();

      setState(() {
        if (changed) {
          _locationMessage = 'تم تحديث الإعدادات ومواقيت الصلاة.';
        }
      });

      // أعد الجدولة عند وجود تغيير في الإعدادات.
      if (changed) {
        await _schedulePrayerNotifications();
      }
    } catch (error) {
      debugPrint('Settings refresh error: $error');

      if (!mounted) return;

      setState(() {
        _locationMessage = 'تعذر تحديث الإعدادات.';
      });
    } finally {
      _isRefreshingSettings = false;
    }
  }

  Future<void> _openQibla() {
    return _openScreen(
      QiblaScreen(
        coordinates: Coordinates(
          _settings.latitude,
          _settings.longitude,
        ),
      ),
    );
  }

  // =========================================================
  // SECTION TITLE
  // =========================================================

  Widget _sectionTitle(
    String title, {
    String? subtitle,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          title,
          style: TextStyle(
            color: _darkText,
            fontSize: 19,
            fontWeight: FontWeight.bold,
          ),
        ),
        if (subtitle != null)
          Text(
            subtitle,
            style: TextStyle(
              color: _mutedText,
              fontSize: 11,
            ),
          ),
      ],
    );
  }

  // =========================================================
  // HEADER
  // =========================================================

  Widget _buildHeader() {
    final location = [
      _settings.cityName,
      _settings.countryName,
    ].where((value) => value.trim().isNotEmpty).join('، ');

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PRAYER AZAN',
                  style: TextStyle(
                    color: _darkText,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2.2,
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: 15,
                      color: _mutedText,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        location.isEmpty ? 'حدد موقعك' : location,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _mutedText,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    InkWell(
                      onTap: _isUpdatingLocation
                          ? null
                          : _updateLocation,
                      child: Icon(
                        _isUpdatingLocation
                            ? Icons.hourglass_top
                            : Icons.refresh,
                        size: 15,
                        color: _purple,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(
                      Icons.access_time_rounded,
                      size: 16,
                      color: _purple,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _formatCurrentTime(),
                      style: TextStyle(
                        color: _purple,
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        fontFeatures: [
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    Icon(
                      Icons.calendar_month_outlined,
                      size: 14,
                      color: _mutedText,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        _formatGregorianDate(),
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _mutedText,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(
                      Icons.nights_stay_outlined,
                      size: 14,
                      color: _purple,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        _hijriDateText,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _purple,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            decoration: BoxDecoration(
              color: _cardWhite,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: _mutedText.withValues(alpha: 0.22),
              ),
            ),
            child: IconButton(
              tooltip: 'الإعدادات',
              onPressed: () {
                unawaited(
                  _openScreen(
                    const SettingsScreen(),
                    refreshSettingsOnReturn: true,
                  ),
                );
              },
              icon: Icon(
                Icons.tune_rounded,
                color: _darkText,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // NEXT PRAYER CARD
  // =========================================================

  Widget _buildNextPrayerCard() {
    return Container(
      height: 238,
      margin: const EdgeInsets.symmetric(horizontal: 24),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            _purpleLight,
            Color(0xFF2C1C34),
          ],
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _MihrabPainter(),
            ),
          ),
          Positioned(
            top: 19,
            right: 24,
            child: Row(
              children: [
                Icon(
                  Icons.volume_up_rounded,
                  color: _gold,
                  size: 19,
                ),
                const SizedBox(width: 7),
                Text(
                  'الصلاة القادمة',
                  style: TextStyle(
                    color: _gold,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            top: 52,
            right: 24,
            child: Text(
              _nextPrayerName.isEmpty ? 'غير متاح' : _nextPrayerName,
              style: TextStyle(
                color: Color(0xFFFFF9F0),
                fontSize: 29,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Positioned(
            top: 57,
            left: 24,
            child: Text(
              _formatTime(_nextPrayerTime),
              style: TextStyle(
                color: Color(0xFFFFF9F0),
                fontSize: 25,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Positioned(
            top: 106,
            left: 0,
            right: 0,
            child: Text(
              _formatCountdown(),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFFFFF9F0),
                fontSize: 43,
                fontWeight: FontWeight.w500,
                fontFeatures: [
                  FontFeature.tabularFigures(),
                ],
              ),
            ),
          ),
          const Positioned(
            top: 165,
            left: 0,
            right: 0,
            child: Text(
              'متبقي حتى الأذان',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFFD6C5D7),
                fontSize: 12,
              ),
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            top: 204,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: _getPrayerProgress(),
                minHeight: 3,
                backgroundColor: const Color(0xFF654D69),
                valueColor:
                    AlwaysStoppedAnimation<Color>(_gold),
              ),
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            top: 213,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _previousPrayerLabel(),
                  style: TextStyle(
                    color: Color(0xFFD8CBD8),
                    fontSize: 10,
                  ),
                ),
                Text(
                  _nextPrayerLabel(),
                  style: TextStyle(
                    color: Color(0xFFD8CBD8),
                    fontSize: 10,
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
  // PRAYER TIME CARD
  // =========================================================

  Widget _buildPrayerCard(String name) {
    final time = _prayerTimes[name];
    final isNext = name == _nextPrayerName;

    IconData icon;

    switch (name) {
      case 'الفجر':
        icon = Icons.nightlight_round;
        break;
      case 'الشروق':
        icon = Icons.wb_sunny_outlined;
        break;
      case 'الظهر':
        icon = Icons.wb_sunny_rounded;
        break;
      case 'العصر':
        icon = Icons.wb_cloudy_outlined;
        break;
      case 'المغرب':
        icon = Icons.wb_twilight_rounded;
        break;
      default:
        icon = Icons.nights_stay_outlined;
    }

    return Container(
      width: 65,
      height: 112,
      margin: const EdgeInsets.only(left: 7),
      decoration: BoxDecoration(
        color: isNext ? _purple : _cardWhite,
        borderRadius: BorderRadius.circular(17),
        border: isNext
            ? null
            : Border.all(
                color: _mutedText.withValues(alpha: 0.24),
              ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: 22,
            color: isNext ? _gold : _mutedText,
          ),
          const SizedBox(height: 10),
          Text(
            name,
            style: TextStyle(
              color: isNext
                  ? const Color(0xFFFFF9F0)
                  : _mutedText,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _formatTime(time)
                .replaceAll(' ص', '')
                .replaceAll(' م', ''),
            style: TextStyle(
              color: isNext
                  ? const Color(0xFFFFF9F0)
                  : _darkText,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (isNext) ...[
            const SizedBox(height: 7),
            Container(
              width: 4,
              height: 4,
              decoration: BoxDecoration(
                color: _gold,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // =========================================================
  // PRAYER TIMES SECTION
  // =========================================================

  Widget _buildPrayerTimes() {
    final now = DateTime.now();

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 25, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(
            'مواقيت اليوم',
            subtitle: '${now.day}/${now.month}/${now.year}',
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 116,
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: _prayerNames.map(_buildPrayerCard).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // SERVICE CARD
  // =========================================================

  Widget _buildServiceCard({
    required String title,
    required IconData icon,
    required VoidCallback onTap,
    String? subtitle,
  }) {
    return Material(
      color: _cardWhite,
      borderRadius: BorderRadius.circular(19),
      child: InkWell(
        borderRadius: BorderRadius.circular(19),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(19),
            border: Border.all(
              color: const Color(0xFFEAE3E7),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 43,
                height: 43,
                decoration: BoxDecoration(
                  color: const Color(0xFFF1EAF2),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  icon,
                  color: _purple,
                  size: 23,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: TextStyle(
                  color: _darkText,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: _mutedText,
                    fontSize: 10,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================
  // SERVICES
  // =========================================================

  Widget _buildServices() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 25, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('رفيق يومك'),
          const SizedBox(height: 13),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 11,
            mainAxisSpacing: 11,
            childAspectRatio: 1.32,
            children: [
              _buildServiceCard(
                title: 'التقويم الهجري',
                subtitle: 'الشهور والأيام والمناسبات الإسلامية',
                icon: Icons.calendar_month_rounded,
                onTap: () => unawaited(
                  _openScreen(const HijriCalendarScreen()),
                ),
              ),
              _buildServiceCard(
                title: 'إمساكية رمضان',
                subtitle: 'جدول الشهر ومواعيد الإمساك والإفطار',
                icon: Icons.calendar_month_rounded,
                onTap: () => unawaited(
                  _openScreen(const ImsakiahScreen()),
                ),
              ),
              _buildServiceCard(
                title: 'القرآن الكريم',
                subtitle: 'اقرأ واستمع للقرآن',
                icon: Icons.menu_book_rounded,
                onTap: () => unawaited(
                  _openScreen(const QuranScreen()),
                ),
              ),
              _buildServiceCard(
                title: 'الأذان',
                subtitle: 'اختر صوت المؤذن',
                icon: Icons.volume_up_rounded,
                onTap: () => unawaited(
                  _openScreen(const AdhanScreen()),
                ),
              ),
              _buildServiceCard(
                title: 'الأذكار والسبحة',
                subtitle: 'اجعل لسانك عامراً بالذكر',
                icon: Icons.auto_awesome_rounded,
                onTap: () => unawaited(
                  _openScreen(const AdhkarScreen()),
                ),
              ),
              _buildServiceCard(
                title: 'الأحاديث النبوية',
                subtitle: 'من هدي النبي ﷺ',
                icon: Icons.library_books_rounded,
                onTap: () => unawaited(
                  _openScreen(const HadithScreen()),
                ),
              ),
              _buildServiceCard(
                title: 'اتجاه القبلة',
                subtitle: 'اعرف اتجاه الكعبة',
                icon: Icons.explore_rounded,
                onTap: _openQibla,
              ),
              _buildServiceCard(
                title: 'الإعدادات',
                subtitle: 'خصص تجربتك',
                icon: Icons.settings_rounded,
                onTap: () => unawaited(
                  _openScreen(
                    const SettingsScreen(),
                    refreshSettingsOnReturn: true,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // =========================================================
  // AYAH CARD
  // =========================================================

  Widget _buildAyahCard() {
    return Container(
      margin: const EdgeInsets.fromLTRB(24, 25, 24, 25),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFF0E9F0),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: const Color(0xFFE4D9E5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.auto_awesome,
                color: _purple,
                size: 17,
              ),
              SizedBox(width: 7),
              Text(
                'آية تطمئن بها',
                style: TextStyle(
                  color: _purple,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          Text(
            'فَإِنَّ مَعَ الْعُسْرِ يُسْرًا',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _darkText,
              fontSize: 23,
              fontWeight: FontWeight.w600,
              height: 1.8,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'سورة الشرح - الآية ٥',
            style: TextStyle(
              color: _mutedText,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // BOTTOM NAVIGATION
  // =========================================================

  Widget _buildBottomNavigation() {
    return Container(
      decoration: BoxDecoration(
        color: _cardWhite,
        border: Border(
          top: BorderSide(
            color: Color(0xFFEAE3E7),
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 9,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _bottomItem(
                icon: Icons.home_rounded,
                title: 'الرئيسية',
                selected: true,
                onTap: () {},
              ),
              _bottomItem(
                icon: Icons.menu_book_rounded,
                title: 'القرآن',
                onTap: () => unawaited(
                  _openScreen(const QuranScreen()),
                ),
              ),
              _bottomItem(
                icon: Icons.auto_awesome_rounded,
                title: 'الأذكار',
                onTap: () => unawaited(
                  _openScreen(const AdhkarScreen()),
                ),
              ),
              _bottomItem(
                icon: Icons.explore_rounded,
                title: 'القبلة',
                onTap: _openQibla,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bottomItem({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    bool selected = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 4,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 23,
              color: selected ? _purple : _mutedText,
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: TextStyle(
                fontSize: 10,
                color: selected ? _purple : _mutedText,
                fontWeight:
                    selected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // COPYRIGHT / DEVELOPER SIGNATURE
  // =========================================================

  Widget _buildCopyright() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
      child: Column(
        children: [
          Container(
            width: 45,
            height: 1,
            color: _gold,
          ),
          const SizedBox(height: 14),
          Text(
            'PRAYER AZAN',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _purple,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Designed & Developed by Mostafa Mohamed',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _mutedText,
              fontSize: 10,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '© 2026 Mostafa Mohamed. All Rights Reserved.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _mutedText,
              fontSize: 9,
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // MAIN BUILD
  // =========================================================

  @override
  Widget build(BuildContext context) {
    _homeThemeContext = context;
    final palette = PrayerThemeService.instance.palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pageBackground = isDark ? palette.darkBackground : palette.lightBackground;
    if (_isLoading) {
      return Scaffold(
        backgroundColor: pageBackground,
        body: Center(
          child: CircularProgressIndicator(
            color: palette.primary,
          ),
        ),
      );
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: pageBackground,
        body: RefreshIndicator(
          color: palette.primary,
          onRefresh: _refreshSettings,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              ValueListenableBuilder<int>(
                valueListenable: _clockTick,
                builder: (context, tick, child) => child!,
                child: _buildHeader(),
              ),
              ValueListenableBuilder<int>(
                valueListenable: _clockTick,
                builder: (context, tick, child) => _buildNextPrayerCard(),
              ),
              _buildPrayerTimes(),
              _buildServices(),
              _buildAyahCard(),
              _buildCopyright(),
              if (_locationMessage != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    24,
                    0,
                    24,
                    15,
                  ),
                  child: Text(
                    _locationMessage!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _mutedText,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
        ),
        bottomNavigationBar: _buildBottomNavigation(),
      ),
    );
  }
}

// =============================================================
// MIHRAB BACKGROUND PAINTER
// =============================================================

class _MihrabPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.055)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;

    for (int i = 0; i < 4; i++) {
      final inset = 18.0 + (i * 17.0);

      final rect = Rect.fromLTWH(
        inset,
        -105 + inset * 0.45,
        size.width - (inset * 2),
        size.height + 90 - (inset * 0.7),
      );

      final path = Path()
        ..moveTo(rect.left, rect.bottom)
        ..lineTo(
          rect.left,
          rect.top + rect.width * 0.48,
        )
        ..quadraticBezierTo(
          rect.center.dx,
          rect.top - rect.width * 0.15,
          rect.right,
          rect.top + rect.width * 0.48,
        )
        ..lineTo(rect.right, rect.bottom);

      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _MihrabPainter oldDelegate) {
    return false;
  }
}
