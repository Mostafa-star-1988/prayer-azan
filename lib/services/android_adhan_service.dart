
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class AndroidAdhanService {
  AndroidAdhanService._();

  static final AndroidAdhanService instance =
      AndroidAdhanService._();

  static const MethodChannel _channel =
      MethodChannel('com.prayerazan/adhan_background');

  /// آخر سبب معروف لفشل فحص الصلاحية أو جدولة الأذان.
  String? lastScheduleError;

  /// التحقق من صلاحية المنبهات الدقيقة.
  Future<bool> canScheduleExactAlarms() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    lastScheduleError = null;
    try {
      final result = await _channel.invokeMethod<bool>(
        'canScheduleExactAlarms',
      );

      return result ?? false;
    } on PlatformException catch (e) {
      lastScheduleError = 'فشل فحص صلاحية المنبهات (${e.code}): ${e.message ?? 'لا توجد تفاصيل'}';
      debugPrint(lastScheduleError!);
      return false;
    } on MissingPluginException {
      lastScheduleError = 'قناة الأذان في Android غير متاحة عند فحص الصلاحية.';
      debugPrint(lastScheduleError!);
      return false;
    } catch (e) {
      lastScheduleError = 'خطأ غير متوقع أثناء فحص الصلاحية: $e';
      debugPrint(lastScheduleError!);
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

    try {
      final result = await _channel.invokeMethod<bool>(
        'schedulePrayerAlarms',
        <String, dynamic>{
          'alarms': alarms,
        },
      );

      return result ?? false;
    } on PlatformException catch (e) {
      lastScheduleError = 'فشل جدولة الأذان (${e.code}): ${e.message ?? 'لا توجد تفاصيل'}';
      debugPrint(lastScheduleError!);
      return false;
    } on MissingPluginException {
      lastScheduleError = 'قناة الأذان في Android غير متاحة عند الجدولة.';
      debugPrint(lastScheduleError!);
      return false;
    } catch (e) {
      lastScheduleError = 'خطأ غير متوقع أثناء جدولة الأذان: $e';
      debugPrint(lastScheduleError!);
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
