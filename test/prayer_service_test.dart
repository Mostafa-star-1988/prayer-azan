import 'package:adhan/adhan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/models/prayer_settings.dart';
import 'package:islamic_app/services/prayer_service.dart';

void main() {
  group('PrayerService', () {
    const settings = PrayerSettings(
      latitude: 30.0444,
      longitude: 31.2357,
      cityName: 'القاهرة',
      countryName: 'مصر',
      calculationMethod: 'egyptian',
      madhab: 'shafi',
    );

    final service = PrayerService();

    test('maps supported calculation methods', () {
      expect(
        service.getCalculationMethod('egyptian'),
        CalculationMethod.egyptian,
      );
      expect(
        service.getCalculationMethod('muslim_world_league'),
        CalculationMethod.muslim_world_league,
      );
      expect(
        service.getCalculationMethod('karachi'),
        CalculationMethod.karachi,
      );
      expect(
        service.getCalculationMethod('umm_al_qura'),
        CalculationMethod.umm_al_qura,
      );
      expect(
        service.getCalculationMethod('north_america'),
        CalculationMethod.north_america,
      );
      expect(
        service.getCalculationMethod('unknown'),
        CalculationMethod.egyptian,
      );
    });

    test('returns all six daily prayer-related times in order', () {
      final schedule = service.getPrayerSchedule(
        settings: settings,
        date: DateTime(2026, 11, 17),
      );

      expect(
        schedule.keys,
        containsAll([
          'الفجر',
          'الشروق',
          'الظهر',
          'العصر',
          'المغرب',
          'العشاء',
        ]),
      );

      final orderedTimes = [
        schedule['الفجر']!,
        schedule['الشروق']!,
        schedule['الظهر']!,
        schedule['العصر']!,
        schedule['المغرب']!,
        schedule['العشاء']!,
      ];

      for (var index = 1; index < orderedTimes.length; index++) {
        expect(
          orderedTimes[index].isAfter(orderedTimes[index - 1]),
          isTrue,
          reason: 'Prayer times should be chronological',
        );
      }
    });

    test('rejects invalid latitude and longitude', () {
      expect(
        () => service.calculatePrayerTimes(
          settings: const PrayerSettings(latitude: 91),
          date: DateTime(2026, 11, 17),
        ),
        throwsArgumentError,
      );

      expect(
        () => service.calculatePrayerTimes(
          settings: const PrayerSettings(longitude: 181),
          date: DateTime(2026, 11, 17),
        ),
        throwsArgumentError,
      );
    });

    test('next prayer is always later than the supplied time', () {
      final now = DateTime(2026, 11, 17, 23, 59);

      final nextPrayer = service.getNextPrayer(
        settings: settings,
        date: now,
      );

      expect(nextPrayer['name'], 'الفجر');
      expect(nextPrayer['time'], isA<DateTime>());
      expect((nextPrayer['time'] as DateTime).isAfter(now), isTrue);
    });

    test('supports Hanafi madhab for Asr calculation', () {
      final hanafiSettings = settings.copyWith(madhab: 'hanafi');

      final times = service.calculatePrayerTimes(
        settings: hanafiSettings,
        date: DateTime(2026, 11, 17),
      );

      expect(times.asr, isA<DateTime>());
    });
  });
}
