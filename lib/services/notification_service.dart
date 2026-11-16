
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  Future<void>? _initializing;

  static const List<String> _prayerNames = [
    'الفجر',
    'الظهر',
    'العصر',
    'المغرب',
    'العشاء',
  ];

  static const int _notificationIdBase = 1000;
  static const int _daysToSchedule = 7;

  static const String _channelId = 'prayer_notifications';
  static const String _channelName = 'إشعارات الصلاة';

  Future<void> initialize() async {
    if (_initialized) return;

    if (_initializing != null) {
      await _initializing;
      return;
    }

    _initializing = _initializeInternal();

    try {
      await _initializing;
    } finally {
      _initializing = null;
    }
  }

  Future<void> _initializeInternal() async {
    tz_data.initializeTimeZones();

    final String timeZoneName =
        await FlutterTimezone.getLocalTimezone();

    tz.setLocalLocation(tz.getLocation(timeZoneName));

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

  Future<void> requestPermissions() async {
    await _ensureInitialized();

    final ios = _notifications
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();

    await ios?.requestPermissions(
      alert: true,
      badge: true,
      sound: true,
    );

    final android = _notifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();

    await android?.requestNotificationsPermission();
  }

  Future<void> schedulePrayerNotifications({
    required Map<String, DateTime> todayPrayers,
    required Map<String, DateTime> tomorrowPrayers,
  }) async {
    await _ensureInitialized();

    // إلغاء إشعارات الصلاة السابقة فقط.
    await _cancelPrayerNotifications();

    final today = DateTime.now();

    for (int day = 0; day < _daysToSchedule; day++) {
      final date = DateTime(
        today.year,
        today.month,
        today.day + day,
      );

      final Map<String, DateTime> prayers;

      if (day == 0) {
        prayers = todayPrayers;
      } else if (day == 1) {
        prayers = tomorrowPrayers;
      } else {
        // الواجهة الحالية تمرر مواقيت اليوم وغدًا فقط.
        // لا يمكن حساب الأيام التالية دون تمرير إعدادات الصلاة.
        break;
      }

      await _scheduleDay(
        prayers: prayers,
        date: date,
      );
    }
  }

  Future<void> _cancelPrayerNotifications() async {
    final pending = await _notifications.pendingNotificationRequests();

    for (final notification in pending) {
      if (notification.id >= _notificationIdBase &&
          notification.id < _notificationIdBase + 1000) {
        await _notifications.cancel(notification.id);
      }
    }
  }

  Future<void> _scheduleDay({
    required Map<String, DateTime> prayers,
    required DateTime date,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: 'تنبيهات مواقيت الصلاة',
      importance: Importance.max,
      priority: Priority.high,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    final now = tz.TZDateTime.now(tz.local);

    for (int i = 0; i < _prayerNames.length; i++) {
      final prayerName = _prayerNames[i];
      final prayerTime = prayers[prayerName];

      if (prayerTime == null) continue;

      final scheduledTime = tz.TZDateTime.from(
        prayerTime,
        tz.local,
      );

      if (!scheduledTime.isAfter(now)) continue;

      final id = _notificationIdBase +
          (date.year * 10000) +
          (date.month * 100) +
          (date.day * 10) +
          i;

      await _notifications.zonedSchedule(
        id,
        'حان موعد صلاة $prayerName',
        'حافظ على صلاتك',
        scheduledTime,
        details,
        androidScheduleMode:
            AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    }
  }

  Future<void> showPrayerNotification({
    required int id,
    required String prayerName,
  }) async {
    await _ensureInitialized();

    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: 'تنبيهات مواقيت الصلاة',
      importance: Importance.max,
      priority: Priority.high,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _notifications.show(
      id,
      'حان موعد صلاة $prayerName',
      'حافظ على صلاتك',
      details,
    );
  }

  Future<void> cancelAllNotifications() async {
    await _ensureInitialized();
    await _notifications.cancelAll();
  }
}
