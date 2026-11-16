
import 'package:geolocator/geolocator.dart';

class LocationService {
  Future<Position> getCurrentPosition() async {
    // التحقق من تشغيل خدمة الموقع.
    final serviceEnabled =
        await Geolocator.isLocationServiceEnabled();

    if (!serviceEnabled) {
      throw Exception(
        'خدمة الموقع غير مفعّلة. يرجى تشغيل الموقع من إعدادات الجهاز.',
      );
    }

    // التحقق من صلاحية الوصول للموقع.
    LocationPermission permission =
        await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      throw Exception(
        'لم يتم السماح للتطبيق باستخدام الموقع.',
      );
    }

    if (permission == LocationPermission.deniedForever) {
      throw Exception(
        'إذن الموقع مرفوض نهائيًا. يرجى تفعيله من إعدادات الجهاز.',
      );
    }

    // الحصول على الموقع مع مهلة زمنية.
    try {
      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 20),
      );
    } catch (error) {
      throw Exception(
        'تعذر تحديد موقعك حاليًا. حاول مرة أخرى. التفاصيل: $error',
      );
    }
  }
}
