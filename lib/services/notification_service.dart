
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
    required PrayerSettings settings,
  }) async {
    await _ensureInitialized();

    await _cancelPrayerNotifications();

    final now = DateTime.now();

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

      await _scheduleDay(
        prayers: prayers,
        date: date,
      );
    }
  }

  Future<void> _cancelPrayerNotifications() async {
    final pending =
        await _notifications.pendingNotificationRequests();

    // إلغاء إشعارات الصلاة الجديدة باستخدام payload.
    for (final notification in pending) {
      if (notification.payload?.startsWith('prayer:') == true) {
        await _notifications.cancel(notification.id);
      }
    }

    // إلغاء الإشعارات القديمة التي كانت تستخدم IDs من 1 إلى 10.
    for (int id = 1; id <= 10; id++) {
      await _notifications.cancel(id);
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

    final dateKey =
        '${date.year.toString().padLeft(4, '0')}'
        '${date.month.toString().padLeft(2, '0')}'
        '${date.day.toString().padLeft(2, '0')}';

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
          (int.parse(dateKey) % 100000) * 10 +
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
        payload: 'prayer:$dateKey:$prayerName',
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
