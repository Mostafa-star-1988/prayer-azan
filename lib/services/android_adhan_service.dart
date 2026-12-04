
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class AndroidAdhanService {
  AndroidAdhanService._();

  static final AndroidAdhanService instance =
      AndroidAdhanService._();

  static const MethodChannel _channel =
      MethodChannel('com.prayerazan/adhan_background');

  String? lastScheduleError;

  Future<bool> canScheduleExactAlarms() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    lastScheduleError = null;

    try {
      final result = await _channel.invokeMethod<bool>(
        'canScheduleExactAlarms',
      );

      if (result != true) {
        lastScheduleError =
            'صلاحية المنبهات الدقيقة غير متاحة.';
      }

      return result == true;
    } on PlatformException catch (e) {
      lastScheduleError =
          'فشل فحص صلاحية المنبهات (${e.code}): '
          '${e.message ?? 'لا توجد تفاصيل'}';

      debugPrint('PRAYER AZAN: $lastScheduleError');
      return false;
    } on MissingPluginException {
      lastScheduleError =
          'قناة الأذان في Android غير مسجلة.';

      debugPrint('PRAYER AZAN: $lastScheduleError');
      return false;
    } catch (e, stackTrace) {
      lastScheduleError =
          'خطأ أثناء فحص صلاحية الأذان: $e';

      debugPrint('PRAYER AZAN: $lastScheduleError');
      debugPrintStack(stackTrace: stackTrace);
      return false;
    }
  }

  Future<bool> requestExactAlarmPermission() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    lastScheduleError = null;

    try {
      final result = await _channel.invokeMethod<bool>(
        'requestExactAlarmPermission',
      );

      return result == true;
    } on PlatformException catch (e) {
      lastScheduleError =
          'تعذر طلب صلاحية المنبهات: ${e.message ?? e.code}';

      debugPrint('PRAYER AZAN: $lastScheduleError');
      return false;
    } on MissingPluginException {
      lastScheduleError =
          'قناة الأذان غير متاحة لطلب الصلاحية.';

      debugPrint('PRAYER AZAN: $lastScheduleError');
      return false;
    } catch (e, stackTrace) {
      lastScheduleError =
          'خطأ أثناء طلب الصلاحية: $e';

      debugPrint('PRAYER AZAN: $lastScheduleError');
      debugPrintStack(stackTrace: stackTrace);
      return false;
    }
  }

  Future<bool> schedulePrayerAlarms({
    required List<Map<String, dynamic>> alarms,
  }) async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    lastScheduleError = null;

    if (alarms.isEmpty) {
      lastScheduleError =
          'لا توجد مواعيد أذان لإرسالها إلى Android.';
      return false;
    }

    for (final alarm in alarms) {
      final id = alarm['id'];
      final timeMillis = alarm['timeMillis'];
      final assetPath = alarm['assetPath'];

      if (id is! int || timeMillis is! int) {
        lastScheduleError =
            'بيانات موعد الأذان غير صحيحة: $alarm';
        return false;
      }

      if (assetPath is! String ||
          assetPath.trim().isEmpty) {
        lastScheduleError =
            'مسار ملف الأذان فارغ للمنبه رقم $id.';
        return false;
      }

      if (!assetPath.trim().startsWith('assets/')) {
        lastScheduleError =
            'مسار ملف الأذان غير صحيح: $assetPath';
        return false;
      }
    }

    try {
      final result = await _channel.invokeMethod<bool>(
        'schedulePrayerAlarms',
        <String, dynamic>{
          'alarms': alarms,
        },
      );

      if (result != true) {
        lastScheduleError =
            'خدمة Android أعادت فشل جدولة ${alarms.length} موعدًا دون تفاصيل إضافية.';
        debugPrint('PRAYER AZAN: $lastScheduleError');
        return false;
      }

      debugPrint(
        'PRAYER AZAN: Successfully sent ${alarms.length} alarms to Android.',
      );

      return true;
    } on PlatformException catch (e) {
      lastScheduleError =
          'فشل جدولة الأذان (${e.code}): '
          '${e.message ?? 'لا توجد تفاصيل'}';

      debugPrint('PRAYER AZAN: $lastScheduleError');
      return false;
    } on MissingPluginException {
      lastScheduleError =
          'قناة الأذان في Android غير متاحة أثناء الجدولة.';

      debugPrint('PRAYER AZAN: $lastScheduleError');
      return false;
    } catch (e, stackTrace) {
      lastScheduleError =
          'خطأ غير متوقع أثناء جدولة الأذان: $e';

      debugPrint('PRAYER AZAN: $lastScheduleError');
      debugPrintStack(stackTrace: stackTrace);
      return false;
    }
  }

  Future<bool> cancelPrayerAlarms() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    try {
      final result = await _channel.invokeMethod<bool>(
        'cancelPrayerAlarms',
      );

      return result == true;
    } on PlatformException catch (e) {
      debugPrint(
        'PRAYER AZAN: Cancel alarms error: ${e.message}',
      );
      return false;
    } on MissingPluginException {
      debugPrint(
        'PRAYER AZAN: Android adhan channel unavailable.',
      );
      return false;
    }
  }

  Future<bool> stopAdhan() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    try {
      final result = await _channel.invokeMethod<bool>(
        'stopAdhan',
      );

      return result == true;
    } on PlatformException catch (e) {
      debugPrint(
        'PRAYER AZAN: Stop adhan error: ${e.message}',
      );
      return false;
    } on MissingPluginException {
      debugPrint(
        'PRAYER AZAN: Android adhan channel unavailable.',
      );
      return false;
    }
  }
}
