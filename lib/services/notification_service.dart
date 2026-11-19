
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

  // تنظيم عمليات الجدولة ومنع تداخلها.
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

  // 6 أيام × 5 صلوات × إشعارين = 60 إشعاراً.
  // مناسب لحد iOS البالغ 64 إشعاراً معلّقاً.
  static const int _daysToSchedule = 6;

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
  // CHECK NOTIFICATION PERMISSIONS
  // =========================================================

  /// يتحقق هل التطبيق يستطيع إرسال إشعارات الصلاة بصوت وتنبيه.
  ///
  /// على iOS يشترط السماح بالتنبيهات والصوت.
  /// على Android يتحقق من السماح بإرسال الإشعارات.
  Future<bool> areNotificationsEnabled() async {
    await _ensureInitialized();

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final ios = _notifications
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>();

      if (ios == null) return false;

      final permissions = await ios.checkPermissions();

      if (permissions == null) return false;

      return permissions.isEnabled &&
          permissions.isAlertEnabled &&
          permissions.isSoundEnabled;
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

  // =========================================================
  // REQUEST PERMISSIONS
  // =========================================================

  /// يطلب إذن الإشعارات من المستخدم.
  ///
  /// يجب استدعاء هذه الدالة من تفاعل المستخدم،
  /// مثل الضغط على زر حفظ الإعدادات.
  ///
  /// ترجع true إذا كانت الإشعارات والتنبيهات الصوتية مسموحة.
  Future<bool> requestPermissions() async {
    await _ensureInitialized();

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

    // لا تسمح لفشل عملية سابقة بتعطيل عمليات الجدولة القادمة.
    _scheduleQueue = operation.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {
        // الخطأ يصل إلى مستدعي العملية الأصلية.
      },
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

    // نحسب الجدول الجديد قبل إلغاء الجدول القديم.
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

    // إلغاء الإشعارات القديمة التابعة لهذا التطبيق.
    await _cancelPrayerNotifications();

    // إنشاء الجدول الجديد.
    for (final day in scheduledDays) {
      await _scheduleDay(
        prayers: day.prayers,
        date: day.date,
        settings: settings,
      );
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
          payload.startsWith('approach:')) {
        await _notifications.cancel(notification.id);
      }
    }

    // إلغاء المعرفات القديمة من الإصدارات السابقة.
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
  }) {
    final androidChannelId = approach
        ? (playSound
            ? 'prayer_approach_sound'
            : 'prayer_approach_silent')
        : _channelId;

    final androidChannelName = approach
        ? 'تنبيهات اقتراب الصلاة'
        : _channelName;

    final androidDetails = AndroidNotificationDetails(
      androidChannelId,
      androidChannelName,
      channelDescription: approach
          ? 'تنبيه قبل موعد الصلاة'
          : 'تنبيهات مواقيت الصلاة',
      importance: Importance.max,
      priority: Priority.high,
      playSound: playSound,
    );

    final iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: playSound,
    );

    return NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );
  }

  // =========================================================
  // SCHEDULE ONE DAY
  // =========================================================

  Future<void> _scheduleDay({
    required Map<String, DateTime> prayers,
    required DateTime date,
    required PrayerSettings settings,
  }) async {
    final now = tz.TZDateTime.now(tz.local);

    final dateKey =
        '${date.year.toString().padLeft(4, '0')}'
        '${date.month.toString().padLeft(2, '0')}'
        '${date.day.toString().padLeft(2, '0')}';

    final dateNumber = int.parse(dateKey) % 100000;

    final isFriday = date.weekday == DateTime.friday;

    // تحويل النتيجة إلى int لتوافق Duration.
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

      // -----------------------------------------------------
      // PRAYER NOTIFICATION
      // -----------------------------------------------------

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

      // -----------------------------------------------------
      // APPROACH NOTIFICATION
      // -----------------------------------------------------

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
        'إشعارات التطبيق أو صوتها غير مسموح بها من إعدادات الجهاز.',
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

  /// عدد الإشعارات التي ما زالت مجدولة ولم يصل موعدها.
  Future<int> getPendingNotificationsCount() async {
    await _ensureInitialized();

    final pending =
        await _notifications.pendingNotificationRequests();

    return pending.where((notification) {
      final payload = notification.payload ?? '';

      return payload.startsWith('prayer:') ||
          payload.startsWith('approach:');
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
