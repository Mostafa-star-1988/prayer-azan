
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  static const List<String> _prayerNames = [
    'الفجر',
    'الظهر',
    'العصر',
    'المغرب',
    'العشاء',
  ];

  Future<void> initialize() async {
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
  }

  Future<void> requestPermissions() async {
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
    // إلغاء الإشعارات السابقة.
    for (int id = 1; id <= 10; id++) {
      await _notifications.cancel(id);
    }

    await _scheduleDay(
      prayers: todayPrayers,
      firstId: 1,
    );

    await _scheduleDay(
      prayers: tomorrowPrayers,
      firstId: 6,
    );
  }

  Future<void> _scheduleDay({
    required Map<String, DateTime> prayers,
    required int firstId,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      'prayer_notifications',
      'إشعارات الصلاة',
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

      await _notifications.zonedSchedule(
        firstId + i,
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
    const androidDetails = AndroidNotificationDetails(
      'prayer_notifications',
      'إشعارات الصلاة',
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
    await _notifications.cancelAll();
  }
}
