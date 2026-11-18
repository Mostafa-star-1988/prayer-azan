```dart
class PrayerSettings {
  final double latitude;
  final double longitude;
  final String cityName;
  final String countryName;
  final String calculationMethod;
  final String madhab;

  // تنبيهات اقتراب الصلاة
  final bool approachNotificationsEnabled;
  final int approachMinutes;
  final String approachSound;

  // إعدادات الإقامة التلقائية
  final bool automaticIqamaEnabled;
  final int iqamaDelayMinutes;

  const PrayerSettings({
    this.latitude = 30.0444,
    this.longitude = 31.2357,
    this.cityName = 'القاهرة',
    this.countryName = 'مصر',
    this.calculationMethod = 'egyptian',
    this.madhab = 'shafi',
    this.approachNotificationsEnabled = true,
    this.approachMinutes = 10,
    this.approachSound = 'system',
    this.automaticIqamaEnabled = false,
    this.iqamaDelayMinutes = 10,
  });

  PrayerSettings copyWith({
    double? latitude,
    double? longitude,
    String? cityName,
    String? countryName,
    String? calculationMethod,
    String? madhab,
    bool? approachNotificationsEnabled,
    int? approachMinutes,
    String? approachSound,
    bool? automaticIqamaEnabled,
    int? iqamaDelayMinutes,
  }) {
    return PrayerSettings(
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      cityName: cityName ?? this.cityName,
      countryName: countryName ?? this.countryName,
      calculationMethod:
          calculationMethod ?? this.calculationMethod,
      madhab: madhab ?? this.madhab,
      approachNotificationsEnabled:
          approachNotificationsEnabled ??
              this.approachNotificationsEnabled,
      approachMinutes:
          approachMinutes ?? this.approachMinutes,
      approachSound: approachSound ?? this.approachSound,
      automaticIqamaEnabled:
          automaticIqamaEnabled ?? this.automaticIqamaEnabled,
      iqamaDelayMinutes:
          iqamaDelayMinutes ?? this.iqamaDelayMinutes,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'latitude': latitude,
      'longitude': longitude,
      'cityName': cityName,
      'countryName': countryName,
      'calculationMethod': calculationMethod,
      'madhab': madhab,
      'approachNotificationsEnabled':
          approachNotificationsEnabled,
      'approachMinutes': approachMinutes,
      'approachSound': approachSound,
      'automaticIqamaEnabled': automaticIqamaEnabled,
      'iqamaDelayMinutes': iqamaDelayMinutes,
    };
  }

  factory PrayerSettings.fromJson(Map<String, dynamic> json) {
    final latitude =
        (json['latitude'] as num?)?.toDouble() ?? 30.0444;

    final longitude =
        (json['longitude'] as num?)?.toDouble() ?? 31.2357;

    final validLatitude =
        latitude.isFinite && latitude >= -90 && latitude <= 90;

    final validLongitude =
        longitude.isFinite && longitude >= -180 && longitude <= 180;

    const validMethods = {
      'egyptian',
      'muslim_world_league',
      'karachi',
      'umm_al_qura',
      'north_america',
    };

    final method = json['calculationMethod'] as String?;
    final madhabValue = json['madhab'] as String?;

    final minutesValue = json['approachMinutes'];
    final minutes = minutesValue is num
        ? minutesValue.toInt()
        : 10;

    final soundValue = json['approachSound'] as String?;

    final iqamaDelayValue = json['iqamaDelayMinutes'];
    final iqamaDelay = iqamaDelayValue is num
        ? iqamaDelayValue.toInt()
        : 10;

    return PrayerSettings(
      latitude: validLatitude ? latitude : 30.0444,
      longitude: validLongitude ? longitude : 31.2357,
      cityName: json['cityName'] as String? ?? 'القاهرة',
      countryName: json['countryName'] as String? ?? 'مصر',
      calculationMethod:
          validMethods.contains(method) ? method! : 'egyptian',
      madhab:
          madhabValue == 'hanafi' ? 'hanafi' : 'shafi',
      approachNotificationsEnabled:
          json['approachNotificationsEnabled'] as bool? ?? true,
      approachMinutes: minutes.clamp(1, 60).toInt(),
      approachSound:
          soundValue == 'silent' ? 'silent' : 'system',
      automaticIqamaEnabled:
          json['automaticIqamaEnabled'] as bool? ?? false,
      iqamaDelayMinutes:
          iqamaDelay.clamp(1, 60).toInt(),
    );
  }
}
```
