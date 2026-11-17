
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

  // يمنع تداخل عمليات الجدولة.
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

  // 6 أيام × 5 صلوات × إشعارين = 60 إشعارًا كحد أقصى.
  // مناسب لحد إشعارات iOS المعلّقة.
  static const int _daysToSchedule = 6;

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

    // لا نستخدم UTC تلقائيًا عند فشل تحديد المنطقة الزمنية،
    // لأن ذلك قد يؤدي إلى إرسال الإشعارات في أوقات خاطئة.
    final String timeZoneName;

    try {
      timeZoneName = await FlutterTimezone.getLocalTimezone();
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

  // طلب الأذونات عند الحاجة فقط، مثل صفحة الإعدادات.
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

  // جدولة الإشعارات مع منع تداخل عمليات الجدولة.
  Future<void> schedulePrayerNotifications({
    required PrayerSettings settings,
  }) async {
    final operation = _scheduleQueue.then((_) async {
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
          settings: settings,
        );
      }
    });

    // لا نسمح لفشل عملية سابقة بإيقاف طابور الجدولة نهائيًا.
    _scheduleQueue = operation.catchError((Object error) {
      // الخطأ سيصل إلى مستدعي العملية الأصلية.
    });

    return operation;
  }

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

    // إلغاء الإشعارات القديمة من الإصدارات السابقة.
    for (int id = 1; id <= 10; id++) {
      await _notifications.cancel(id);
    }
  }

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

    final approachMinutes =
        settings.approachMinutes.clamp(1, 60);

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

      // إشعار موعد الصلاة الفعلي.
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

      // لا ننشئ تنبيه الاقتراب إذا كان مغلقًا.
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
        tz.TZDateTime.from(approachTime, tz.local),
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

  Future<void> showPrayerNotification({
    required int id,
    required String prayerName,
  }) async {
    await _ensureInitialized();

    await _notifications.show(
      id,
      'حان موعد صلاة $prayerName',
      'حافظ على صلاتك',
      _notificationDetails(),
    );
  }

  Future<void> cancelAllNotifications() async {
    await _ensureInitialized();
    await _notifications.cancelAll();
  }
}
