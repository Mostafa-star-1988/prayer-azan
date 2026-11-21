
class PrayerSettings {
  final double latitude;
  final double longitude;
  final String cityName;
  final String countryName;
  final String calculationMethod;
  final String madhab;

  final bool approachNotificationsEnabled;
  final int approachMinutes;
  final String approachSound;

  final bool automaticIqamaEnabled;
  final int iqamaDelayMinutes;

  // التذكير بالصلاة على النبي ﷺ
  final bool prophetReminderEnabled;
  final List<String> prophetReminderTimes;

  // تذكير قيام الليل
  final bool nightPrayerReminderEnabled;
  final String nightPrayerReminderTime;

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
    this.prophetReminderEnabled = false,
    this.prophetReminderTimes = const [],
    this.nightPrayerReminderEnabled = true,
    this.nightPrayerReminderTime = '22:00',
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
    bool? prophetReminderEnabled,
    List<String>? prophetReminderTimes,
    bool? nightPrayerReminderEnabled,
    String? nightPrayerReminderTime,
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
      prophetReminderEnabled:
          prophetReminderEnabled ?? this.prophetReminderEnabled,
      prophetReminderTimes:
          prophetReminderTimes ?? this.prophetReminderTimes,
      nightPrayerReminderEnabled:
          nightPrayerReminderEnabled ??
              this.nightPrayerReminderEnabled,
      nightPrayerReminderTime:
          nightPrayerReminderTime ?? this.nightPrayerReminderTime,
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
      'prophetReminderEnabled': prophetReminderEnabled,
      'prophetReminderTimes': prophetReminderTimes,
      'nightPrayerReminderEnabled': nightPrayerReminderEnabled,
      'nightPrayerReminderTime': nightPrayerReminderTime,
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
        longitude.isFinite &&
            longitude >= -180 &&
            longitude <= 180;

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

    final rawTimes = json['prophetReminderTimes'];

    final reminderTimes = rawTimes is List
        ? (rawTimes
            .whereType<String>()
            .where(_isValidTime)
            .toSet()
            .toList()
          ..sort())
        : <String>[];

    final rawNightTime =
        json['nightPrayerReminderTime'] as String?;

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
          soundValue == 'silent' || soundValue == 'custom'
              ? soundValue!
              : 'system',
      automaticIqamaEnabled:
          json['automaticIqamaEnabled'] as bool? ?? false,
      iqamaDelayMinutes:
          iqamaDelay.clamp(1, 60).toInt(),
      prophetReminderEnabled:
          json['prophetReminderEnabled'] as bool? ?? false,
      prophetReminderTimes: reminderTimes,
      nightPrayerReminderEnabled:
          json['nightPrayerReminderEnabled'] as bool? ?? true,
      nightPrayerReminderTime:
          rawNightTime != null && _isValidTime(rawNightTime)
              ? rawNightTime
              : '22:00',
    );
  }

  static bool _isValidTime(String value) {
    final match = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$')
        .firstMatch(value);

    return match != null;
  }
}
