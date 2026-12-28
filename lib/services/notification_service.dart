
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/prayer_settings.dart';
import 'prayer_service.dart';
import 'prayer_adhan_voice_settings.dart';

class NotificationService {
  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  final PrayerService _prayerService = PrayerService();

  bool _initialized = false;
  Future<void>? _initializing;
  Future<void> _scheduleQueue = Future<void>.value();

  static const List<String> _prayerNames = [
    'الفجر',
    'الظهر',
    'العصر',
    'المغرب',
    'العشاء',
  ];

  static const List<_AdhanSound> _adhanSounds = [
    _AdhanSound(
      android: 'adhan_mohamed_refaat1',
      ios: 'adhan_mohamed_refaat1.caf',
    ),
    _AdhanSound(
      android: 'adhan_mohamed_refaat2',
      ios: 'adhan_mohamed_refaat2.caf',
    ),
    _AdhanSound(
      android: 'adhan_abed_albase',
      ios: 'adhan_Abed_Albase.caf',
    ),
    _AdhanSound(
      android: 'adhan_ahmad_nuyne3',
      ios: 'adhan_Ahmad_Nuyne3.caf',
    ),
    _AdhanSound(
      android: 'adhan_al_fajer_malek_chebae',
      ios: 'adhan_Al_fajer_Malek_chebae.caf',
    ),
    _AdhanSound(
      android: 'adhan_ghazi_a_sa_adoni',
      ios: 'adhan_Ghazi_A_Sa_adoni.caf',
    ),
    _AdhanSound(
      android: 'adhan_hamad_deghreri',
      ios: 'adhan_Hamad_Deghreri.caf',
    ),
    _AdhanSound(
      android: 'adhan_hamdan_almalki',
      ios: 'adhan_Hamdan_Almalki.caf',
    ),
    _AdhanSound(
      android: 'adhan_ibrahim_al_arkani',
      ios: 'adhan_Ibrahim_Al_Arkani.caf',
    ),
    _AdhanSound(
      android: 'adhan_majed_al_hamathani',
      ios: 'adhan_Majed_Al_hamathani.caf',
    ),
    _AdhanSound(
      android: 'adhan_makkah',
      ios: 'adhan_Makkah.caf',
    ),
    _AdhanSound(
      android: 'adhan_mansoor_az_zahrani',
      ios: 'adhan_Mansoor_Az-Zahrani.caf',
    ),
    _AdhanSound(
      android: 'adhan_mishary_alafasi',
      ios: 'adhan_Mishary_Alafasi.caf',
    ),
    _AdhanSound(
      android: 'adhan_mohammad_almenshawy',
      ios: 'adhan_Mohammad_Almenshawy.caf',
    ),
    _AdhanSound(
      android: 'adhan_nasser_alqatami',
      ios: 'adhan_Nasser_Alqatami.caf',
    ),
    _AdhanSound(
      android: 'adhan_suhaib_khatba',
      ios: 'adhan_Suhaib_Khatba.caf',
    ),
  ];

  static const String _postAdhanDuaEnabledKey =
      'post_adhan_dua_enabled';

  static const String _prophetSoundAndroid = 'allahmsally';
  static const String _prophetSoundIos = 'Allahmsally.caf';

  static const String _duaSoundAndroid = 'dua_shaarawy_30s';
  static const String _duaSoundIos = 'dua_shaarawy_30s.caf';

  static const String _baseChannelId = 'prayer_notifications_v5';

  static const int _notificationIdBase = 1000;
  static const int _approachNotificationIdBase = 2000000;
  static const int _prophetReminderIdBase = 3000000;
  static const int _nightPrayerReminderIdBase = 4000000;
  static const int _iqamaAnnouncementIdBase = 5000000;
  static const int _postAdhanDuaNotificationIdBase = 6000000;

  // iOS notification sounds are limited to under 30 seconds. The adhan alert
  // is bundled as a 29-second CAF, so schedule the dua just after that limit.
  // iOS cannot trigger a second local notification from the first sound's
  // actual completion callback while the app is terminated.
  static const int _postAdhanDuaDelaySeconds = 30;
  static const int _daysToSchedule = 2;
  static const int _maxProphetRemindersPerDay = 6;

  static const String _channelName = 'إشعارات الصلاة';

  // =========================================================
  // تهيئة الإشعارات
  // =========================================================

  Future<void> initialize() async {
    if (_initialized) return;

    final existing = _initializing;

    if (existing != null) {
      await existing;
      return;
    }

    final future = _initializeInternal();
    _initializing = future;

    try {
      await future;
    } finally {
      if (identical(_initializing, future)) {
        _initializing = null;
      }
    }
  }

  Future<void> _initializeInternal() async {
    tz_data.initializeTimeZones();

    final timeZoneInfo =
        await FlutterTimezone.getLocalTimezone();

    tz.setLocalLocation(
      tz.getLocation(timeZoneInfo.identifier),
    );

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _notifications.initialize(settings);

    _initialized = true;

    // Remove delayed dua notifications left by older Android builds.
    // Android now plays the full dua directly after the native adhan;
    // keeping the legacy 4-minute notification causes a second playback.
    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        final pending =
            await _notifications.pendingNotificationRequests();

        for (final notification in pending) {
          final payload = notification.payload ?? '';
          if (payload.startsWith('post_adhan_dua:')) {
            await _notifications.cancel(notification.id);
          }
        }
      } catch (error) {
        debugPrint(
          'PRAYER AZAN: Could not clear legacy Android dua notifications: $error',
        );
      }
    }

    try {
      await requestPermissions();
    } catch (error) {
      debugPrint('Notification permission error: $error');
    }
  }

  Future<void> _ensureInitialized() async {
    if (!_initialized) {
      await initialize();
    }
  }

  // =========================================================
  // أذونات الإشعارات
  // =========================================================

  Future<bool> areNotificationsEnabled() async {
    await _ensureInitialized();

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final ios = _notifications
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>();

      final permissions = await ios?.checkPermissions();

      return permissions?.isEnabled == true &&
          permissions?.isAlertEnabled == true;
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _notifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();

      return await android?.areNotificationsEnabled() ?? false;
    }

    return false;
  }

  Future<bool> requestPermissions() async {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final ios = _notifications
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>();

      if (ios == null) return false;

      await ios.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );

      final permissions = await ios.checkPermissions();

      return permissions?.isEnabled == true &&
          permissions?.isAlertEnabled == true;
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _notifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();

      if (android == null) return false;

      await android.requestNotificationsPermission();

      return await android.areNotificationsEnabled() ?? false;
    }

    return false;
  }

  // =========================================================
  // اختيار صوت الأذان
  // =========================================================


  String _adhanAndroidChannelId(int index) {
    return '${_baseChannelId}_adhan_$index';
  }

  // =========================================================
  // أصوات الإقامة
  // =========================================================

  String _announcementSoundName(String assetPath) {
    switch (assetPath) {
      case 'assets/audio/Timesalla1.mp3':
        return 'timesalla1';

      case 'assets/audio/Timesalla2.mp3':
        return 'timesalla2';

      default:
        return 'timesalla';
    }
  }

  String _announcementIosSoundName(String assetPath) {
    switch (assetPath) {
      case 'assets/audio/Timesalla1.mp3':
        return 'Timesalla1.caf';

      case 'assets/audio/Timesalla2.mp3':
        return 'Timesalla2.caf';

      default:
        return 'Timesalla.caf';
    }
  }

  // =========================================================
  // جدولة الإشعارات
  // =========================================================

  Future<void> schedulePrayerNotifications({
    required PrayerSettings settings,
  }) async {
    final operation = _scheduleQueue.then((_) async {
      await _ensureInitialized();
      await _replacePrayerNotifications(settings);
    });

    _scheduleQueue = operation.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {
        debugPrint(
          'Prayer notification scheduling error: $error',
        );
      },
    );

    return operation;
  }

  Future<void> _replacePrayerNotifications(
    PrayerSettings settings,
  ) async {
    await _cancelPrayerNotifications();

    final now = DateTime.now();

    final preferences =
        await SharedPreferences.getInstance();

    final duaEnabled =
        preferences.getBool(_postAdhanDuaEnabledKey) ?? false;

    final voiceIndexes = await PrayerAdhanVoiceSettings.loadAll();

    final dayJobs = <Future<void>>[];

    for (int day = 0; day < _daysToSchedule; day++) {
      final date = DateTime(
        now.year,
        now.month,
        now.day + day,
      );

      final prayers = _prayerService.getPrayerSchedule(
        settings: settings,
        date: date,
      );

      dayJobs.add(
        _scheduleDay(
          prayers: prayers,
          date: date,
          settings: settings,
          postAdhanDuaEnabled: duaEnabled,
          adhanVoiceIndexes: voiceIndexes,
        ),
      );
    }

    // Day schedules and personal reminders use separate notification IDs;
    // run them together to reduce save latency without dropping any alerts.
    dayJobs.add(_schedulePersonalReminders(settings));
    await Future.wait(dayJobs);
  }

  // =========================================================
  // مفاتيح التاريخ
  // =========================================================

  String _dateKey(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}'
        '${date.month.toString().padLeft(2, '0')}'
        '${date.day.toString().padLeft(2, '0')}';
  }

  int _dateNumber(DateTime date) {
    return int.parse(_dateKey(date)) % 100000;
  }

  // =========================================================
  // تحويل الوقت
  // =========================================================

  tz.TZDateTime? _createScheduledTime(
    DateTime date,
    String time,
  ) {
    final match = RegExp(
      r'^([01]\d|2[0-3]):([0-5]\d)$',
    ).firstMatch(time);

    if (match == null) return null;

    return tz.TZDateTime(
      tz.local,
      date.year,
      date.month,
      date.day,
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
    );
  }

  // =========================================================
  // إلغاء إشعارات الصلاة القديمة
  // =========================================================

  Future<void> _cancelPrayerNotifications() async {
    final pending =
        await _notifications.pendingNotificationRequests();

    final idsToCancel = <int>[];

    for (final notification in pending) {
      final payload = notification.payload ?? '';

      if (payload.startsWith('prayer:') ||
          payload.startsWith('approach:') ||
          payload.startsWith('prophet:') ||
          payload.startsWith('night_prayer:') ||
          payload.startsWith('iqama_announcement:') ||
          payload.startsWith('post_adhan_dua:')) {
        idsToCancel.add(notification.id);
      }
    }

    idsToCancel.addAll(List<int>.generate(10, (index) => index + 1));

    // Cancel independent notifications concurrently instead of awaiting
    // each platform-channel round trip one by one.
    await Future.wait(idsToCancel.map(_notifications.cancel));
  }

  // =========================================================
  // أصوات تنبيه اقتراب كل صلاة
  // =========================================================

  String _approachSoundName(String prayerName) {
    switch (prayerName) {
      case 'الفجر':
        return 'iqtrabfajr';
      case 'الظهر':
        return 'iqtrabdhur';
      case 'الجمعة':
        return 'iqtrabgom3a';
      case 'العصر':
        return 'iqtrab3asr';
      case 'المغرب':
        return 'iqtrabmagrieb';
      case 'العشاء':
        return 'iqtrabisha';
      default:
        return 'iqtrabfajr';
    }
  }

  String _approachIosSoundName(String prayerName) {
    switch (prayerName) {
      case 'الفجر':
        return 'Iqtrabfajr.caf';
      case 'الظهر':
        return 'Iqtrabdhur.caf';
      case 'الجمعة':
        return 'Iqtrabgom3a.caf';
      case 'العصر':
        return 'Iqtrab3asr.caf';
      case 'المغرب':
        return 'Iqtrabmagrieb.caf';
      case 'العشاء':
        return 'Iqtrabisha.caf';
      default:
        return 'Iqtrabfajr.caf';
    }
  }

  // =========================================================
  // إعدادات صوت الإشعارات
  // =========================================================

  NotificationDetails _notificationDetails({
    bool approach = false,
    String? approachPrayerName,
    bool playSound = true,
    int? adhanVoiceIndex,
    bool prophetReminder = false,
    String? iqamaAnnouncementSoundPath,
    bool postAdhanDua = false,
  }) {
    final isIqama = iqamaAnnouncementSoundPath != null;

    String channelId;
    String channelName;
    String channelDescription;

    AndroidNotificationSound? androidSound;
    String? iosSound;

    if (postAdhanDua) {
      channelId = 'post_adhan_dua_audio_v5';
      channelName = 'دعاء الشيخ الشعراوي';
      channelDescription = 'دعاء بعد الأذان';

      if (playSound) {
        androidSound =
            const RawResourceAndroidNotificationSound(
          _duaSoundAndroid,
        );

        iosSound = _duaSoundIos;
      }
    } else if (prophetReminder) {
      channelId = 'prophet_reminder_audio_v3';
      channelName = 'الصلاة على النبي ﷺ';
      channelDescription = 'تذكير بالصلاة والسلام على النبي';

      if (playSound) {
        androidSound =
            const RawResourceAndroidNotificationSound(
          _prophetSoundAndroid,
        );

        iosSound = _prophetSoundIos;
      }
    } else if (isIqama) {
      final soundName =
          _announcementSoundName(iqamaAnnouncementSoundPath);

      channelId = 'iqama_announcement_${soundName}_v3';
      channelName = 'تنبيه قد قامت الصلاة';
      channelDescription = 'تنبيه صوتي عند موعد الإقامة';

      if (playSound) {
        androidSound =
            RawResourceAndroidNotificationSound(soundName);

        iosSound =
            _announcementIosSoundName(iqamaAnnouncementSoundPath);
      }
    } else if (adhanVoiceIndex != null) {
      final safeIndex =
          adhanVoiceIndex.clamp(0, _adhanSounds.length - 1);

      final sound = _adhanSounds[safeIndex];

      channelId = _adhanAndroidChannelId(safeIndex);
      channelName = 'الأذان';
      channelDescription = 'صوت المؤذن المختار';

      if (playSound) {
        androidSound =
            RawResourceAndroidNotificationSound(sound.android);

        iosSound = sound.ios;
      }
    } else if (approach) {
      final soundName = approachPrayerName == null
          ? null
          : _approachSoundName(approachPrayerName);

      // Use a new, prayer-specific channel ID so Android replaces the old
      // default-device-sound channel with the selected bundled sound.
      channelId = playSound && soundName != null
          ? 'prayer_approach_${soundName}_v4'
          : 'prayer_approach_silent_v4';

      channelName = 'تنبيهات اقتراب الصلاة';
      channelDescription = 'صوت مخصص لكل صلاة قبل الأذان';

      if (playSound && soundName != null) {
        androidSound =
            RawResourceAndroidNotificationSound(soundName);
        iosSound = _approachIosSoundName(approachPrayerName!);
      }
    } else {
      channelId = 'general_prayer_notifications_v3';
      channelName = _channelName;
      channelDescription = 'تنبيهات مواقيت الصلاة';
    }

    final androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDescription,
      importance: Importance.max,
      priority: Priority.high,
      playSound: playSound,
      sound: androidSound,
    );

    final iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: playSound,
      sound: iosSound,
    );

    return NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );
  }

  // =========================================================
  // دعاء الشيخ الشعراوي بعد الأذان
  // =========================================================

  Future<void> _schedulePostAdhanDua({
    required DateTime prayerTime,
    required DateTime date,
    required String prayerName,
    required int prayerIndex,
  }) async {
    final scheduledPrayerTime =
        tz.TZDateTime.from(prayerTime, tz.local);

    final duaTime = scheduledPrayerTime.add(
      const Duration(seconds: _postAdhanDuaDelaySeconds),
    );

    if (!duaTime.isAfter(tz.TZDateTime.now(tz.local))) {
      return;
    }

    final id = _postAdhanDuaNotificationIdBase +
        _dateNumber(date) * 10 +
        prayerIndex;

    await _notifications.zonedSchedule(
      id,
      'دعاء الشيخ الشعراوي',
      'اللهم تقبل صلاتنا ودعاءنا',
      duaTime,
      _notificationDetails(
        postAdhanDua: true,
        playSound: true,
      ),
      androidScheduleMode:
          AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      payload: 'post_adhan_dua:${_dateKey(date)}:$prayerName',
    );
  }

  // =========================================================
  // إشعار الإقامة
  // =========================================================

  Future<void> _scheduleIqamaAnnouncement({
    required DateTime prayerTime,
    required DateTime date,
    required String prayerName,
    required int prayerIndex,
    required PrayerSettings settings,
    required bool isFriday,
  }) async {
    if (!settings.automaticIqamaEnabled) return;

    final delay =
        settings.iqamaDelayMinutes.clamp(1, 60).toInt();

    const allowedSounds = [
      'assets/audio/Timesalla.mp3',
      'assets/audio/Timesalla1.mp3',
      'assets/audio/Timesalla2.mp3',
    ];

    final selected = allowedSounds.contains(
      settings.iqamaAnnouncementSoundPath,
    )
        ? settings.iqamaAnnouncementSoundPath
        : 'assets/audio/Timesalla.mp3';

    final announcementTime = tz.TZDateTime.from(
      prayerTime,
      tz.local,
    ).add(Duration(minutes: delay));

    if (!announcementTime.isAfter(tz.TZDateTime.now(tz.local))) {
      return;
    }

    final id = _iqamaAnnouncementIdBase +
        _dateNumber(date) * 10 +
        prayerIndex;

    final displayName =
        isFriday && prayerName == 'الظهر'
            ? 'الجمعة'
            : prayerName;

    await _notifications.zonedSchedule(
      id,
      'قد قامت الصلاة، قد قامت الصلاة',
      'حان الآن موعد إقامة صلاة $displayName',
      announcementTime,
      _notificationDetails(
        iqamaAnnouncementSoundPath: selected,
      ),
      androidScheduleMode:
          AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      payload:
          'iqama_announcement:${_dateKey(date)}:$displayName',
    );
  }

  // =========================================================
  // جدولة صلوات اليوم
  // =========================================================

  Future<void> _scheduleDay({
    required Map<String, DateTime> prayers,
    required DateTime date,
    required PrayerSettings settings,
    required bool postAdhanDuaEnabled,
    required Map<String, int> adhanVoiceIndexes,
  }) async {
    final now = tz.TZDateTime.now(tz.local);

    final dateNumber = _dateNumber(date);
    final dateKey = _dateKey(date);

    final isFriday = date.weekday == DateTime.friday;

    final approachMinutes =
        settings.approachMinutes.clamp(1, 60).toInt();

    for (int i = 0; i < _prayerNames.length; i++) {
      final originalName = _prayerNames[i];

      final prayerTime = prayers[originalName];

      if (prayerTime == null) continue;

      final prayerName =
          isFriday && originalName == 'الظهر'
              ? 'الجمعة'
              : originalName;

      final scheduledTime =
          tz.TZDateTime.from(prayerTime, tz.local);

      final prayerId = PrayerAdhanVoiceSettings.prayers[i]['id']!;
      final adhanVoiceIndex = adhanVoiceIndexes[prayerId] ?? 0;

      // إشعار موعد الصلاة.
      // الأذان الفعلي في Android تشغله خدمة Android الأصلية.
      // لذلك يكون إشعار موعد الصلاة صامتًا على Android.
      // iOS يستمر في استخدام صوت المؤذن المختار.
      if (scheduledTime.isAfter(now)) {
        final id =
            _notificationIdBase + dateNumber * 10 + i;

        final notificationPlaysSound =
            defaultTargetPlatform != TargetPlatform.android;

        await _notifications.zonedSchedule(
          id,
          'حان موعد صلاة $prayerName',
          'حافظ على صلاتك',
          scheduledTime,
          _notificationDetails(
            adhanVoiceIndex: adhanVoiceIndex,
            playSound: notificationPlaysSound,
          ),
          androidScheduleMode:
              AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          payload: 'prayer:$dateKey:$prayerName',
        );
      }

      // دعاء الشيخ الشعراوي.
      //
      // Android:
      // لا ننشئ إشعار دعاء مستقلًا؛ لأن AdhanPlaybackService
      // تشغل الدعاء تلقائيًا بعد انتهاء الأذان.
      //
      // iOS:
      // يحتفظ بجدولة إشعار الدعاء وفق الإعداد الحالي.
      if (postAdhanDuaEnabled &&
          defaultTargetPlatform != TargetPlatform.android) {
        await _schedulePostAdhanDua(
          prayerTime: prayerTime,
          date: date,
          prayerName: prayerName,
          prayerIndex: i,
        );
      }

      // إعلان الإقامة.
      await _scheduleIqamaAnnouncement(
        prayerTime: prayerTime,
        date: date,
        prayerName: originalName,
        prayerIndex: i,
        settings: settings,
        isFriday: isFriday,
      );

      // تنبيه اقتراب الصلاة.
      if (!settings.approachNotificationsEnabled) {
        continue;
      }

      final approachTime = scheduledTime.subtract(
        Duration(minutes: approachMinutes),
      );

      if (!approachTime.isAfter(now)) continue;

      final approachId =
          _approachNotificationIdBase + dateNumber * 10 + i;

      final title =
          isFriday && originalName == 'الظهر'
              ? 'اقتربت صلاة الجمعة'
              : 'اقتربت صلاة $originalName';

      final playSound = settings.approachSound != 'silent';

      await _notifications.zonedSchedule(
        approachId,
        title,
        'باقي $approachMinutes دقيقة على الصلاة',
        approachTime,
        _notificationDetails(
          approach: true,
          approachPrayerName: isFriday && originalName == 'الظهر'
              ? 'الجمعة'
              : originalName,
          playSound: playSound,
        ),
        androidScheduleMode:
            AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: 'approach:$dateKey:$originalName',
      );
    }
  }

  // =========================================================
  // التذكيرات الشخصية
  // =========================================================

  Future<void> _schedulePersonalReminders(
    PrayerSettings settings,
  ) async {
    final now = tz.TZDateTime.now(tz.local);

    for (int day = 0; day < _daysToSchedule; day++) {
      final date = DateTime(
        now.year,
        now.month,
        now.day + day,
      );

      final dateNumber = _dateNumber(date);
      final dateKey = _dateKey(date);

      // الصلاة على النبي ﷺ.
      if (settings.prophetReminderEnabled) {
        final start = _createScheduledTime(
          date,
          settings.prophetReminderStartTime,
        );

        final interval = settings
            .prophetReminderIntervalMinutes
            .clamp(1, 1440)
            .toInt();

        if (start != null) {
          for (int i = 0;
              i < _maxProphetRemindersPerDay;
              i++) {
            final time = start.add(
              Duration(minutes: interval * i),
            );

            if (time.year != date.year ||
                time.month != date.month ||
                time.day != date.day) {
              break;
            }

            final scheduled = tz.TZDateTime.from(
              time,
              tz.local,
            );

            if (!scheduled.isAfter(now)) continue;

            final id =
                _prophetReminderIdBase + dateNumber * 20 + i;

            await _notifications.zonedSchedule(
              id,
              'الصلاة على النبي ﷺ',
              'لا تنسَ الصلاة والسلام على رسول الله ﷺ',
              scheduled,
              _notificationDetails(
                prophetReminder: true,
              ),
              androidScheduleMode:
                  AndroidScheduleMode.inexactAllowWhileIdle,
              uiLocalNotificationDateInterpretation:
                  UILocalNotificationDateInterpretation.absoluteTime,
              payload:
                  'prophet:$dateKey:${scheduled.hour}:${scheduled.minute}',
            );
          }
        }
      }

      // تذكير قيام الليل.
      if (settings.nightPrayerReminderEnabled) {
        final nightTime = _createScheduledTime(
          date,
          settings.nightPrayerReminderTime,
        );

        if (nightTime != null) {
          final scheduled = tz.TZDateTime.from(
            nightTime,
            tz.local,
          );

          if (scheduled.isAfter(now)) {
            final id =
                _nightPrayerReminderIdBase + dateNumber;

            await _notifications.zonedSchedule(
              id,
              'تذكير بقيام الليل',
              'اجعل لك نصيباً من قيام الليل وذكر الله',
              scheduled,
              _notificationDetails(),
              androidScheduleMode:
                  AndroidScheduleMode.inexactAllowWhileIdle,
              uiLocalNotificationDateInterpretation:
                  UILocalNotificationDateInterpretation.absoluteTime,
              payload: 'night_prayer:$dateKey',
            );
          }
        }
      }
    }
  }

  // =========================================================
  // اختبار إشعار الأذان الفوري
  // =========================================================

  Future<void> showPrayerNotification({
    required int id,
    required String prayerName,
  }) async {
    await _ensureInitialized();

    if (!await areNotificationsEnabled()) {
      throw StateError(
        'إشعارات التطبيق غير مسموح بها من إعدادات الجهاز.',
      );
    }

    final prayerId = switch (prayerName) {
      'الفجر' => 'fajr',
      'الظهر' => 'dhuhr',
      'العصر' => 'asr',
      'المغرب' => 'maghrib',
      'العشاء' => 'isha',
      _ => 'fajr',
    };
    final voiceIndex =
        await PrayerAdhanVoiceSettings.loadForPrayer(prayerId);

    await _notifications.show(
      id,
      'حان موعد صلاة $prayerName',
      'حافظ على صلاتك',
      _notificationDetails(
        adhanVoiceIndex: voiceIndex,
      ),
      payload: 'prayer:manual:$prayerName',
    );
  }

  // =========================================================
  // عدد الإشعارات المعلقة
  // =========================================================

  Future<int> getPendingNotificationsCount() async {
    await _ensureInitialized();

    final pending =
        await _notifications.pendingNotificationRequests();

    return pending.where((notification) {
      final payload = notification.payload ?? '';

      return payload.startsWith('prayer:') ||
          payload.startsWith('approach:') ||
          payload.startsWith('prophet:') ||
          payload.startsWith('night_prayer:') ||
          payload.startsWith('iqama_announcement:') ||
          payload.startsWith('post_adhan_dua:');
    }).length;
  }

  // =========================================================
  // إلغاء جميع الإشعارات
  // =========================================================

  Future<void> cancelAllNotifications() async {
    await _ensureInitialized();
    await _notifications.cancelAll();
  }
}

class _AdhanSound {
  final String android;
  final String ios;

  const _AdhanSound({
    required this.android,
    required this.ios,
  });
}
