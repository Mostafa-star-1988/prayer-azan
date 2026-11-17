class PrayerSettings {
  final double latitude;
  final double longitude;
  final String cityName;
  final String countryName;
  final String calculationMethod;
  final String madhab;

  // إعدادات إشعارات الصلاة
  final bool prayerNotificationsEnabled;
  final bool approachNotificationsEnabled;
  final int approachMinutes;
  final String approachSound;

  const PrayerSettings({
    this.latitude = 30.0444,
    this.longitude = 31.2357,
    this.cityName = 'القاهرة',
    this.countryName = 'مصر',
    this.calculationMethod = 'egyptian',
    this.madhab = 'shafi',
    this.prayerNotificationsEnabled = true,
    this.approachNotificationsEnabled = true,
    this.approachMinutes = 10,
    this.approachSound = 'system',
  });

  PrayerSettings copyWith({
    double? latitude,
    double? longitude,
    String? cityName,
    String? countryName,
    String? calculationMethod,
    String? madhab,
    bool? prayerNotificationsEnabled,
    bool? approachNotificationsEnabled,
    int? approachMinutes,
    String? approachSound,
  }) {
    return PrayerSettings(
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      cityName: cityName ?? this.cityName,
      countryName: countryName ?? this.countryName,
      calculationMethod:
          calculationMethod ?? this.calculationMethod,
      madhab: madhab ?? this.madhab,
      prayerNotificationsEnabled:
          prayerNotificationsEnabled ?? this.prayerNotificationsEnabled,
      approachNotificationsEnabled:
          approachNotificationsEnabled ??
              this.approachNotificationsEnabled,
      approachMinutes:
          approachMinutes ?? this.approachMinutes,
      approachSound: approachSound ?? this.approachSound,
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
      'prayerNotificationsEnabled': prayerNotificationsEnabled,
      'approachNotificationsEnabled':
          approachNotificationsEnabled,
      'approachMinutes': approachMinutes,
      'approachSound': approachSound,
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

    return PrayerSettings(
      latitude: validLatitude ? latitude : 30.0444,
      longitude: validLongitude ? longitude : 31.2357,
      cityName: json['cityName'] as String? ?? 'القاهرة',
      countryName: json['countryName'] as String? ?? 'مصر',
      calculationMethod:
          validMethods.contains(method) ? method! : 'egyptian',
      madhab:
          madhabValue == 'hanafi' ? 'hanafi' : 'shafi',
      prayerNotificationsEnabled:
          json['prayerNotificationsEnabled'] as bool? ?? true,
      approachNotificationsEnabled:
          json['approachNotificationsEnabled'] as bool? ?? true,
      approachMinutes: minutes.clamp(1, 60).toInt(),
      approachSound:
          soundValue == 'silent' ? 'silent' : 'system',
    );
  }
}
