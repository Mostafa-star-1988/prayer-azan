
import 'package:flutter/services.dart';

class AndroidAdhanService {
  AndroidAdhanService._();

  static final AndroidAdhanService instance = AndroidAdhanService._();

  static const MethodChannel _channel =
      MethodChannel('com.prayerazan/adhan_background');

  /// طلب صلاحية المنبهات الدقيقة على Android 12 وما بعده.
  Future<bool> requestExactAlarmPermission() async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'requestExactAlarmPermission',
      );
      return result ?? false;
    } on PlatformException catch (e) {
      print('Exact alarm permission error: ${e.message}');
      return false;
    } on MissingPluginException {
      print('Android alarm channel is unavailable.');
      return false;
    }
  }

  /// جدولة مواعيد الأذان.
  ///
  /// alarms مثال:
  /// [
  ///   {
  ///     'id': 1,
  ///     'timeMillis': 1796120000000,
  ///     'assetPath': 'assets/audio/adhan_mohamed_refaat1.mp3'
  ///   }
  /// ]
  Future<bool> schedulePrayerAlarms({
    required List<Map<String, dynamic>> alarms,
  }) async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'schedulePrayerAlarms',
        {'alarms': alarms},
      );

      return result ?? false;
    } on PlatformException catch (e) {
      print('Schedule prayer alarms error: ${e.message}');
      return false;
    } on MissingPluginException {
      print('Android alarm channel is unavailable.');
      return false;
    }
  }

  /// إلغاء جميع المنبهات المجدولة.
  Future<bool> cancelPrayerAlarms() async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'cancelPrayerAlarms',
      );

      return result ?? false;
    } on PlatformException catch (e) {
      print('Cancel prayer alarms error: ${e.message}');
      return false;
    } on MissingPluginException {
      print('Android alarm channel is unavailable.');
      return false;
    }
  }

  /// إيقاف تشغيل الأذان الجاري.
  Future<bool> stopAdhan() async {
    try {
      final result = await _channel.invokeMethod<bool>('stopAdhan');
      return result ?? false;
    } on PlatformException catch (e) {
      print('Stop adhan error: ${e.message}');
      return false;
    } on MissingPluginException {
      print('Android alarm channel is unavailable.');
      return false;
    }
  }
}
