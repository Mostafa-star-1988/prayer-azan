
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/prayer_settings.dart';
import 'prayer_service.dart';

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

  static const int _notificationIdBase = 1000;
  static const int _approachNotificationIdBase = 2000000;
  static const int _prophetReminderIdBase = 3000000;
  static const int _nightPrayerReminderIdBase = 4000000;
  static const int _iqamaAnnouncementIdBase = 5000000;

  // جدولة يومين لتقليل عدد الإشعارات المعلقة على iOS.
  static const int _daysToSchedule = 2;

  static const int _maxProphetRemindersPerDay = 10;

  static const String _channelId = 'prayer_notifications';
  static const String _channelName = 'إشعارات الصلاة';

  // =========================================================
  // INITIALIZATION
  // =========================================================

  Future<void> initialize() async {
    if (_initialized) return;

    final existingInitialization = _initializing;

    if (existingInitialization != null) {
      await existingInitialization;
      return;
    }

    final initialization = _initializeInternal();
    _initializing = initialization;

    try {
      await initialization;
    } finally {
      if (identical(_initializing, initialization)) {
        _initializing = null;
      }
    }
  }

  Future<void> _initializeInternal() async {
    tz_data.initializeTimeZones();

    try {
      final String timeZoneName =
          await FlutterTimezone.getLocalTimezone();

      final location = tz.getLocation(timeZoneName);
      tz.setLocalLocation(location);
    } catch (error) {
      throw StateError(
        'تعذر تحديد المنطقة الزمنية للجهاز: $error',
      );
    }

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );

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
  }

  Future<void> _ensureInitialized() async {
    if (!_initialized) {
      await initialize();
    }
  }

  // =========================================================
  // PERMISSIONS
  // =========================================================

  Future<bool> areNotificationsEnabled() async {
    await _ensureInitialized();

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final ios = _notifications
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>();

      if (ios == null) return false;

      final permissions = await ios.checkPermissions();

      if (permissions == null) return false;

      // لا نشترط تفعيل الصوت أو الشارات.
      // المهم أن تكون الإشعارات مسموحاً بعرضها.
      return permissions.isEnabled &&
          permissions.isAlertEnabled;
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _notifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();

      if (android == null) return false;

      return await android.areNotificationsEnabled() ?? false;
    }

    return false;
  }

  Future<bool> requestPermissions() async {
    await _ensureInitialized();

    final alreadyEnabled = await areNotificationsEnabled();

    if (alreadyEnabled) return true;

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

      return await areNotificationsEnabled();
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _notifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();

      if (android == null) return false;

      await android.requestNotificationsPermission();

      return await areNotificationsEnabled();
    }

    return false;
  }

  // =========================================================
  // SCHEDULING QUEUE
  // =========================================================

  Future<void> schedulePrayerNotifications({
    required PrayerSettings settings,
  }) async {
    final operation = _scheduleQueue.then((_) async {
      await _ensureInitialized();
      await _replacePrayerNotifications(settings);
    });

    // إبقاء الطابور صالحاً حتى لو فشلت عملية جدولة سابقة.
    _scheduleQueue = operation.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {},
    );

    return operation;
  }

  // =========================================================
  // REPLACE SCHEDULE
  // =========================================================

  Future<void> _replacePrayerNotifications(
    PrayerSettings settings,
  ) async {
    final now = DateTime.now();

    final scheduledDays = <_ScheduledPrayerDay>[];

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

      scheduledDays.add(
        _ScheduledPrayerDay(
          date: date,
          prayers: prayers,
        ),
      );
    }

    await _cancelPrayerNotifications();

    for (final day in scheduledDays) {
      await _scheduleDay(
        prayers: day.prayers,
        date: day.date,
        settings: settings,
      );
    }

    await _schedulePersonalReminders(settings);
  }

  // =========================================================
  // DATE HELPERS
  // =========================================================

  String _dateKey(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}'
        '${date.month.toString().padLeft(2, '0')}'
        '${date.day.toString().padLeft(2, '0')}';
  }

  int _dateNumber(DateTime date) {
    return int.parse(_dateKey(date)) % 100000;
  }

  tz.TZDateTime? _createScheduledTime(
    DateTime date,
    String time,
  ) {
    final match = RegExp(
      r'^([01]\d|2[0-3]):([0-5]\d)$',
    ).firstMatch(time);

    if (match == null) return null;

    final hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2)!);

    return tz.TZDateTime(
      tz.local,
      date.year,
      date.month,
      date.day,
      hour,
      minute,
    );
  }

  // =========================================================
  // IQAMA ANNOUNCEMENT SOUND
  // =========================================================

  String _announcementSoundName(String assetPath) {
    switch (assetPath) {
      case 'assets/audio/Timesalla1.mp3':
        return 'timesalla1';

      case 'assets/audio/Timesalla2.mp3':
        return 'timesalla2';

      case 'assets/audio/Timesalla.mp3':
      default:
        return 'timesalla';
    }
  }

  String _announcementAndroidChannelId(String assetPath) {
    return 'iqama_announcement_${_announcementSoundName(assetPath)}';
  }

  String _announcementIosSoundName(String assetPath) {
    switch (assetPath) {
      case 'assets/audio/Timesalla1.mp3':
        return 'Timesalla1.caf';

      case 'assets/audio/Timesalla2.mp3':
        return 'Timesalla2.caf';

      case 'assets/audio/Timesalla.mp3':
      default:
        return 'Timesalla.caf';
    }
  }

  // =========================================================
  // CANCEL OLD NOTIFICATIONS
  // =========================================================

  Future<void> _cancelPrayerNotifications() async {
    final pending =
        await _notifications.pendingNotificationRequests();

    for (final notification in pending) {
      final payload = notification.payload ?? '';

      if (payload.startsWith('prayer:') ||
          payload.startsWith('approach:') ||
          payload.startsWith('prophet:') ||
          payload.startsWith('night_prayer:') ||
          payload.startsWith('iqama_announcement:')) {
        await _notifications.cancel(notification.id);
      }
    }

    // معرفات قديمة من إصدارات سابقة.
    for (int id = 1; id <= 10; id++) {
      await _notifications.cancel(id);
    }
  }

  // =========================================================
  // NOTIFICATION DETAILS
  // =========================================================

  NotificationDetails _notificationDetails({
    bool approach = false,
    bool playSound = true,
    String? iqamaAnnouncementSoundPath,
  }) {
    final bool isIqamaAnnouncement =
        iqamaAnnouncementSoundPath != null;

    final String androidChannelId;
    final String androidChannelName;

    if (isIqamaAnnouncement) {
      androidChannelId =
          _announcementAndroidChannelId(
        iqamaAnnouncementSoundPath,
      );

      androidChannelName = 'تنبيه قد قامت الصلاة';
    } else if (approach) {
      androidChannelId = playSound
          ? 'prayer_approach_sound'
          : 'prayer_approach_silent';

      androidChannelName = 'تنبيهات اقتراب الصلاة';
    } else {
      androidChannelId = _channelId;
      androidChannelName = _channelName;
    }

    AndroidNotificationSound? androidSound;

    if (isIqamaAnnouncement && playSound) {
      androidSound = RawResourceAndroidNotificationSound(
        _announcementSoundName(
          iqamaAnnouncementSoundPath,
        ),
      );
    }

    final androidDetails = AndroidNotificationDetails(
      androidChannelId,
      androidChannelName,
      channelDescription: isIqamaAnnouncement
          ? 'تنبيه صوتي قبل موعد إقامة الصلاة'
          : approach
              ? 'تنبيه قبل موعد الصلاة'
              : 'تنبيهات مواقيت الصلاة والتذكيرات',
      importance: Importance.max,
      priority: Priority.high,
      playSound: playSound,
      sound: androidSound,
    );

    final String? iosSound;

    if (isIqamaAnnouncement && playSound) {
      iosSound = _announcementIosSoundName(
        iqamaAnnouncementSoundPath,
      );
    } else {
      iosSound = null;
    }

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
  // SCHEDULE IQAMA ANNOUNCEMENT
  // =========================================================

    Future<void> _scheduleIqamaAnnouncement({
    required DateTime prayerTime,
    required DateTime date,
    required String prayerName,
    required int prayerIndex,
    required PrayerSettings settings,
    required bool isFriday,
  }) async {
    // التفعيل الموحد لحساب الإقامة وتنبيه قد قامت الصلاة.
    if (!settings.automaticIqamaEnabled) return;

    final int iqamaDelayMinutes =
        settings.iqamaDelayMinutes.clamp(1, 60).toInt();

    // لا تجعل التنبيه يقع قبل الأذان.
    // إذا كانت مدة التنبيه أكبر من تأخير الإقامة،
    // فسيكون التنبيه عند موعد الأذان نفسه.
    final int minutesBefore = settings
        .iqamaAnnouncementMinutesBefore
        .clamp(1, iqamaDelayMinutes)
        .toInt();

    final soundPath = settings.iqamaAnnouncementSoundPath;

    const allowedSounds = [
      'assets/audio/Timesalla.mp3',
      'assets/audio/Timesalla1.mp3',
      'assets/audio/Timesalla2.mp3',
    ];

    final selectedSound = allowedSounds.contains(soundPath)
        ? soundPath
        : 'assets/audio/Timesalla.mp3';

    final scheduledPrayerTime = tz.TZDateTime.from(
      prayerTime,
      tz.local,
    );

    // موعد الإقامة التقديري.
    final iqamaTime = scheduledPrayerTime.add(
      Duration(minutes: iqamaDelayMinutes),
    );

    // موعد التنبيه قبل الإقامة.
    final announcementTime = iqamaTime.subtract(
      Duration(minutes: minutesBefore),
    );

    final now = tz.TZDateTime.now(tz.local);

    if (!announcementTime.isAfter(now)) return;

    final dateNumber = _dateNumber(date);

    final notificationId =
        _iqamaAnnouncementIdBase + dateNumber * 10 + prayerIndex;

    final displayPrayerName =
        isFriday && prayerName == 'الظهر'
            ? 'الجمعة'
            : prayerName;

    await _notifications.zonedSchedule(
      notificationId,
      'قد قامت الصلاة',
      'اقترب موعد إقامة صلاة $displayPrayerName',
      announcementTime,
      _notificationDetails(
        iqamaAnnouncementSoundPath: selectedSound,
      ),
      androidScheduleMode:
          AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      payload:
          'iqama_announcement:${_dateKey(date)}:$displayPrayerName',
    );
  }
  // =========================================================
  // SCHEDULE PRAYER NOTIFICATIONS
  // =========================================================

  Future<void> _scheduleDay({
    required Map<String, DateTime> prayers,
    required DateTime date,
    required PrayerSettings settings,
  }) async {
    final now = tz.TZDateTime.now(tz.local);

    final dateNumber = _dateNumber(date);
    final dateKey = _dateKey(date);

    final isFriday = date.weekday == DateTime.friday;

    final int approachMinutes =
        settings.approachMinutes.clamp(1, 60).toInt();

    for (int i = 0; i < _prayerNames.length; i++) {
      final originalPrayerName = _prayerNames[i];

      final prayerTime = prayers[originalPrayerName];

      if (prayerTime == null) continue;

      final prayerName =
          isFriday && originalPrayerName == 'الظهر'
              ? 'الجمعة'
              : originalPrayerName;

      final scheduledTime = tz.TZDateTime.from(
        prayerTime,
        tz.local,
      );

      // إشعار موعد الصلاة.
      if (scheduledTime.isAfter(now)) {
        final prayerId =
            _notificationIdBase + dateNumber * 10 + i;

        await _notifications.zonedSchedule(
          prayerId,
          'حان موعد صلاة $prayerName',
          'حافظ على صلاتك',
          scheduledTime,
          _notificationDetails(),
          androidScheduleMode:
              AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          payload: 'prayer:$dateKey:$prayerName',
        );
      }

      // تنبيه قد قامت الصلاة.
      await _scheduleIqamaAnnouncement(
        prayerTime: prayerTime,
        date: date,
        prayerName: originalPrayerName,
        prayerIndex: i,
        settings: settings,
        isFriday: isFriday,
      );

      // إشعار اقتراب الصلاة.
      if (!settings.approachNotificationsEnabled) {
        continue;
      }

      final approachTime = scheduledTime.subtract(
        Duration(minutes: approachMinutes),
      );

      if (!approachTime.isAfter(now)) {
        continue;
      }

      final approachId =
          _approachNotificationIdBase + dateNumber * 10 + i;

      final approachTitle =
          isFriday && originalPrayerName == 'الظهر'
              ? 'اقتربت صلاة الجمعة'
              : 'اقتربت صلاة $originalPrayerName';

      final playSound = settings.approachSound != 'silent';

      await _notifications.zonedSchedule(
        approachId,
        approachTitle,
        'باقي $approachMinutes دقيقة على الصلاة',
        approachTime,
        _notificationDetails(
          approach: true,
          playSound: playSound,
        ),
        androidScheduleMode:
            AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: 'approach:$dateKey:$originalPrayerName',
      );
    }
  }

  // =========================================================
  // PERSONAL REMINDERS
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

      // -----------------------------------------------------
      // SALAT ALAN NABI REMINDERS
      // -----------------------------------------------------

      if (settings.prophetReminderEnabled) {
        final startTime = _createScheduledTime(
          date,
          settings.prophetReminderStartTime,
        );

        final intervalMinutes =
            settings.prophetReminderIntervalMinutes
                .clamp(1, 1440)
                .toInt();

        if (startTime != null) {
          for (int i = 0;
              i < _maxProphetRemindersPerDay;
              i++) {
            final scheduledTime = startTime.add(
              Duration(minutes: intervalMinutes * i),
            );

            if (scheduledTime.year != date.year ||
                scheduledTime.month != date.month ||
                scheduledTime.day != date.day) {
              break;
            }

            if (!scheduledTime.isAfter(now)) {
              continue;
            }

            final notificationId =
                _prophetReminderIdBase +
                dateNumber * 20 +
                i;

            await _notifications.zonedSchedule(
              notificationId,
              'الصلاة على النبي ﷺ',
              'لا تنسَ الصلاة والسلام على رسول الله ﷺ',
              scheduledTime,
              _notificationDetails(),
              androidScheduleMode:
                  AndroidScheduleMode.inexactAllowWhileIdle,
              uiLocalNotificationDateInterpretation:
                  UILocalNotificationDateInterpretation.absoluteTime,
              payload:
                  'prophet:$dateKey:${scheduledTime.hour.toString().padLeft(2, '0')}:${scheduledTime.minute.toString().padLeft(2, '0')}',
            );
          }
        }
      }

      // -----------------------------------------------------
      // NIGHT PRAYER REMINDER
      // -----------------------------------------------------

      if (settings.nightPrayerReminderEnabled) {
        final nightTime = _createScheduledTime(
          date,
          settings.nightPrayerReminderTime,
        );

        if (nightTime != null && nightTime.isAfter(now)) {
          final notificationId =
              _nightPrayerReminderIdBase + dateNumber;

          await _notifications.zonedSchedule(
            notificationId,
            'تذكير بقيام الليل',
            'اجعل لك نصيباً من قيام الليل وذكر الله',
            nightTime,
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

  // =========================================================
  // SHOW IMMEDIATE NOTIFICATION
  // =========================================================

  Future<void> showPrayerNotification({
    required int id,
    required String prayerName,
  }) async {
    await _ensureInitialized();

    final enabled = await areNotificationsEnabled();

    if (!enabled) {
      throw StateError(
        'إشعارات التطبيق غير مسموح بها من إعدادات الجهاز.',
      );
    }

    await _notifications.show(
      id,
      'حان موعد صلاة $prayerName',
      'حافظ على صلاتك',
      _notificationDetails(),
      payload: 'prayer:manual:$prayerName',
    );
  }

  // =========================================================
  // GET PENDING NOTIFICATIONS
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
          payload.startsWith('iqama_announcement:');
    }).length;
  }

  // =========================================================
  // CANCEL ALL
  // =========================================================

  Future<void> cancelAllNotifications() async {
    await _ensureInitialized();
    await _notifications.cancelAll();
  }
}

// =============================================================
// INTERNAL SCHEDULE MODEL
// =============================================================

class _ScheduledPrayerDay {
  final DateTime date;
  final Map<String, DateTime> prayers;

  const _ScheduledPrayerDay({
    required this.date,
    required this.prayers,
  });
}
