import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/models/prayer_settings.dart';

void main() {
  group('PrayerSettings', () {
    test('prayer notifications are enabled by default', () {
      const settings = PrayerSettings();

      expect(settings.prayerNotificationsEnabled, isTrue);
      expect(settings.approachNotificationsEnabled, isTrue);
    });

    test('notification preference survives JSON round trip', () {
      const settings = PrayerSettings(
        prayerNotificationsEnabled: false,
        approachNotificationsEnabled: true,
      );

      final restored = PrayerSettings.fromJson(settings.toJson());

      expect(restored.prayerNotificationsEnabled, isFalse);
      expect(restored.approachNotificationsEnabled, isTrue);
    });

    test('older saved settings default prayer alerts to enabled', () {
      final restored = PrayerSettings.fromJson({
        'latitude': 30.0444,
        'longitude': 31.2357,
        'cityName': 'القاهرة',
        'countryName': 'مصر',
      });

      expect(restored.prayerNotificationsEnabled, isTrue);
    });

    test('copyWith changes only the requested notification preference', () {
      const original = PrayerSettings();

      final updated = original.copyWith(
        prayerNotificationsEnabled: false,
      );

      expect(updated.prayerNotificationsEnabled, isFalse);
      expect(updated.approachNotificationsEnabled, isTrue);
      expect(original.prayerNotificationsEnabled, isTrue);
    });
  });
}
