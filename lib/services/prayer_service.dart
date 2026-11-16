
import 'package:adhan/adhan.dart';

import '../models/prayer_settings.dart';

class PrayerService {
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

  PrayerTimes calculatePrayerTimes({
    required PrayerSettings settings,
    DateTime? date,
  }) {
    final coordinates = Coordinates(
      settings.latitude,
      settings.longitude,
    );

    final params = getCalculationMethod(
      settings.calculationMethod,
    ).getParameters();

    params.madhab = settings.madhab == 'hanafi'
        ? Madhab.hanafi
        : Madhab.shafi;

    return PrayerTimes(
      coordinates,
      DateComponents.from(date ?? DateTime.now()),
      params,
    );
  }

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

    final tomorrow = getPrayerSchedule(
      settings: settings,
      date: DateTime(now.year, now.month, now.day + 1),
    );

    return {
      'name': 'الفجر',
      'time': tomorrow['الفجر']!,
    };
  }
}
