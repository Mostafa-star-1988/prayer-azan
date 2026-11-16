
import 'package:adhan/adhan.dart';

import '../models/prayer_settings.dart';

class PrayerService {
  // اختيار طريقة حساب مواقيت الصلاة.
  CalculationMethod getCalculationMethod(String method) {
    switch (method) {
      case 'muslim_world_league':
        return CalculationMethod.muslim_world_league;

      case 'karachi':
        return CalculationMethod.karachi;

      case 'umm_al_qura':
        return CalculationMethod.umm_al_qura;

      case 'north_america':
        return CalculationMethod.north_america;

      case 'egyptian':
      default:
        return CalculationMethod.egyptian;
    }
  }

  // حساب مواقيت الصلاة ليوم محدد.
  PrayerTimes calculatePrayerTimes({
    required PrayerSettings settings,
    DateTime? date,
  }) {
    // التحقق من صحة الإحداثيات.
    final latitude = settings.latitude;
    final longitude = settings.longitude;

    if (!latitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        !longitude.isFinite ||
        longitude < -180 ||
        longitude > 180) {
      throw ArgumentError('إحداثيات الموقع غير صحيحة');
    }

    final coordinates = Coordinates(
      latitude,
      longitude,
    );

    // إعداد طريقة الحساب.
    final params = getCalculationMethod(
      settings.calculationMethod,
    ).getParameters();

    // تحديد المذهب لحساب صلاة العصر.
    params.madhab = settings.madhab == 'hanafi'
        ? Madhab.hanafi
        : Madhab.shafi;

    // استخدام التاريخ المحلي للجهاز.
    final calculationDate = date ?? DateTime.now();

    return PrayerTimes(
      coordinates,
      DateComponents.from(calculationDate),
      params,
    );
  }

  // إنشاء جدول مواقيت الصلاة.
  Map<String, DateTime> getPrayerSchedule({
    required PrayerSettings settings,
    DateTime? date,
  }) {
    final times = calculatePrayerTimes(
      settings: settings,
      date: date,
    );

    return {
      'الفجر': times.fajr,
      'الشروق': times.sunrise,
      'الظهر': times.dhuhr,
      'العصر': times.asr,
      'المغرب': times.maghrib,
      'العشاء': times.isha,
    };
  }

  // تحديد الصلاة القادمة مع استبعاد الشروق.
  Map<String, dynamic> getNextPrayer({
    required PrayerSettings settings,
    DateTime? date,
  }) {
    final now = date ?? DateTime.now();

    final schedule = getPrayerSchedule(
      settings: settings,
      date: now,
    );

    const prayerNames = [
      'الفجر',
      'الظهر',
      'العصر',
      'المغرب',
      'العشاء',
    ];

    for (final name in prayerNames) {
      final prayerTime = schedule[name]!;

      if (prayerTime.isAfter(now)) {
        return {
          'name': name,
          'time': prayerTime,
        };
      }
    }

    // إذا انتهت صلوات اليوم، ننتقل إلى فجر اليوم التالي.
    final tomorrow = DateTime(
      now.year,
      now.month,
      now.day + 1,
    );

    final tomorrowSchedule = getPrayerSchedule(
      settings: settings,
      date: tomorrow,
    );

    return {
      'name': 'الفجر',
      'time': tomorrowSchedule['الفجر']!,
    };
  }
}
