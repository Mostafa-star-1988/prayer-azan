
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class AndroidAdhanService {
  AndroidAdhanService._();

  static final AndroidAdhanService instance =
      AndroidAdhanService._();

  static const MethodChannel _channel =
      MethodChannel('com.prayerazan/adhan_background');

  /// آخر سبب فشل معروف من Android عند تحديث مواعيد الأذان.
  String? lastScheduleError;

  /// التحقق من صلاحية المنبهات الدقيقة.
  Future<bool> canScheduleExactAlarms() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    try {
      final result = await _channel.invokeMethod<bool>(
        'canScheduleExactAlarms',
      );

      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Check exact alarm permission: ${e.message}');
      return false;
    } on MissingPluginException {
      debugPrint('Android adhan channel is unavailable.');
      return false;
    }
  }

  /// طلب صلاحية المنبهات الدقيقة.
  Future<bool> requestExactAlarmPermission() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    try {
      final result = await _channel.invokeMethod<bool>(
        'requestExactAlarmPermission',
      );

      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Request exact alarm permission: ${e.message}');
      return false;
    } on MissingPluginException {
      debugPrint('Android adhan channel is unavailable.');
      return false;
    }
  }

  /// جدولة مواعيد الأذان.
  ///
  /// كل موعد يحتوي على:
  /// id: رقم فريد للمنبه.
  /// timeMillis: وقت الصلاة بالميلي ثانية.
  /// assetPath: مسار ملف الأذان داخل assets.
  Future<bool> schedulePrayerAlarms({
    required List<Map<String, dynamic>> alarms,
  }) async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    lastScheduleError = null;

    try {
      final result = await _channel.invokeMethod<bool>(
        'schedulePrayerAlarms',
        <String, dynamic>{
          'alarms': alarms,
        },
      );

      if (result != true) {
        lastScheduleError = 'لم يؤكد Android نجاح جدولة المنبهات.';
      }

      return result ?? false;
    } on PlatformException catch (e) {
      lastScheduleError =
          '${e.code}: ${e.message ?? 'لا توجد تفاصيل إضافية'}';
      debugPrint('Schedule prayer alarms failed: $lastScheduleError');
      return false;
    } on MissingPluginException {
      lastScheduleError =
          'قناة الأذان في Android غير متاحة داخل هذه النسخة.';
      debugPrint(lastScheduleError);
      return false;
    } catch (e) {
      lastScheduleError = e.toString();
      debugPrint('Schedule prayer alarms unexpected error: $lastScheduleError');
      return false;
    }
  }

  /// إلغاء جميع مواعيد الأذان.
  Future<bool> cancelPrayerAlarms() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    try {
      final result = await _channel.invokeMethod<bool>(
        'cancelPrayerAlarms',
      );

      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Cancel prayer alarms: ${e.message}');
      return false;
    } on MissingPluginException {
      debugPrint('Android adhan channel is unavailable.');
      return false;
    }
  }

  /// إيقاف الأذان الجاري تشغيله في خدمة Android.
  Future<bool> stopAdhan() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    try {
      final result = await _channel.invokeMethod<bool>(
        'stopAdhan',
      );

      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Stop adhan: ${e.message}');
      return false;
    } on MissingPluginException {
      debugPrint('Android adhan channel is unavailable.');
      return false;
    }
  }
}
