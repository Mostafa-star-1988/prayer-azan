
class PrayerSettings {
  final double latitude;
  final double longitude;
  final String cityName;
  final String countryName;
  final String calculationMethod;
  final String madhab;

  const PrayerSettings({
    this.latitude = 30.0444,
    this.longitude = 31.2357,
    this.cityName = 'القاهرة',
    this.countryName = 'مصر',
    this.calculationMethod = 'egyptian',
    this.madhab = 'shafi',
  });

  PrayerSettings copyWith({
    double? latitude,
    double? longitude,
    String? cityName,
    String? countryName,
    String? calculationMethod,
    String? madhab,
  }) {
    return PrayerSettings(
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      cityName: cityName ?? this.cityName,
      countryName: countryName ?? this.countryName,
      calculationMethod:
          calculationMethod ?? this.calculationMethod,
      madhab: madhab ?? this.madhab,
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
    };
  }

  factory PrayerSettings.fromJson(Map<String, dynamic> json) {
    return PrayerSettings(
      latitude: (json['latitude'] as num?)?.toDouble() ?? 30.0444,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 31.2357,
      cityName: json['cityName'] as String? ?? 'القاهرة',
      countryName: json['countryName'] as String? ?? 'مصر',
      calculationMethod:
          json['calculationMethod'] as String? ?? 'egyptian',
      madhab: json['madhab'] as String? ?? 'shafi',
    );
  }
}
