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

  final bool prophetReminderEnabled;
  final List<String> prophetReminderTimes; // توافق مع الإصدارات السابقة
  final String prophetReminderStartTime;
  final int prophetReminderIntervalMinutes;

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
    this.approachSound = 'custom',
    this.automaticIqamaEnabled = false,
    this.iqamaDelayMinutes = 10,
    this.prophetReminderEnabled = false,
    this.prophetReminderTimes = const [],
    this.prophetReminderStartTime = '09:00',
    this.prophetReminderIntervalMinutes = 60,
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
    String? prophetReminderStartTime,
    int? prophetReminderIntervalMinutes,
    bool? nightPrayerReminderEnabled,
    String? nightPrayerReminderTime,
  }) {
    return PrayerSettings(
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      cityName: cityName ?? this.cityName,
      countryName: countryName ?? this.countryName,
      calculationMethod: calculationMethod ?? this.calculationMethod,
      madhab: madhab ?? this.madhab,
      approachNotificationsEnabled: approachNotificationsEnabled ?? this.approachNotificationsEnabled,
      approachMinutes: approachMinutes ?? this.approachMinutes,
      approachSound: approachSound ?? this.approachSound,
      automaticIqamaEnabled: automaticIqamaEnabled ?? this.automaticIqamaEnabled,
      iqamaDelayMinutes: iqamaDelayMinutes ?? this.iqamaDelayMinutes,
      prophetReminderEnabled: prophetReminderEnabled ?? this.prophetReminderEnabled,
      prophetReminderTimes: prophetReminderTimes ?? this.prophetReminderTimes,
      prophetReminderStartTime: prophetReminderStartTime ?? this.prophetReminderStartTime,
      prophetReminderIntervalMinutes: prophetReminderIntervalMinutes ?? this.prophetReminderIntervalMinutes,
      nightPrayerReminderEnabled: nightPrayerReminderEnabled ?? this.nightPrayerReminderEnabled,
      nightPrayerReminderTime: nightPrayerReminderTime ?? this.nightPrayerReminderTime,
    );
  }

  Map<String, dynamic> toJson() => {
    'latitude': latitude,
    'longitude': longitude,
    'cityName': cityName,
    'countryName': countryName,
    'calculationMethod': calculationMethod,
    'madhab': madhab,
    'approachNotificationsEnabled': approachNotificationsEnabled,
    'approachMinutes': approachMinutes,
    'approachSound': approachSound,
    'automaticIqamaEnabled': automaticIqamaEnabled,
    'iqamaDelayMinutes': iqamaDelayMinutes,
    'prophetReminderEnabled': prophetReminderEnabled,
    'prophetReminderTimes': prophetReminderTimes,
    'prophetReminderStartTime': prophetReminderStartTime,
    'prophetReminderIntervalMinutes': prophetReminderIntervalMinutes,
    'nightPrayerReminderEnabled': nightPrayerReminderEnabled,
    'nightPrayerReminderTime': nightPrayerReminderTime,
  };

  factory PrayerSettings.fromJson(Map<String, dynamic> json) {
    final lat = (json['latitude'] as num?)?.toDouble() ?? 30.0444;
    final lon = (json['longitude'] as num?)?.toDouble() ?? 31.2357;
    final validLat = lat.isFinite && lat >= -90 && lat <= 90;
    final validLon = lon.isFinite && lon >= -180 && lon <= 180;
    const methods = {'egyptian', 'muslim_world_league', 'karachi', 'umm_al_qura', 'north_america'};
    final method = json['calculationMethod'] as String?;
    final rawTimes = json['prophetReminderTimes'];
    final legacyTimes = rawTimes is List
        ? (rawTimes.whereType<String>().where(_isValidTime).toSet().toList()..sort())
        : <String>[];
    final oldStart = legacyTimes.isNotEmpty ? legacyTimes.first : '09:00';
    final start = json['prophetReminderStartTime'] as String?;
    final intervalValue = json['prophetReminderIntervalMinutes'];
    final interval = intervalValue is num ? intervalValue.toInt() : 60;
    final approachValue = json['approachMinutes'];
    final iqamaValue = json['iqamaDelayMinutes'];
    final rawNight = json['nightPrayerReminderTime'] as String?;
    final sound = json['approachSound'] as String?;

    return PrayerSettings(
      latitude: validLat ? lat : 30.0444,
      longitude: validLon ? lon : 31.2357,
      cityName: json['cityName'] as String? ?? 'القاهرة',
      countryName: json['countryName'] as String? ?? 'مصر',
      calculationMethod: methods.contains(method) ? method! : 'egyptian',
      madhab: json['madhab'] == 'hanafi' ? 'hanafi' : 'shafi',
      approachNotificationsEnabled: json['approachNotificationsEnabled'] as bool? ?? true,
      approachMinutes: (approachValue is num ? approachValue.toInt() : 10).clamp(1, 60).toInt(),
      approachSound: sound == 'silent' ? 'silent' : 'custom',
      automaticIqamaEnabled: json['automaticIqamaEnabled'] as bool? ?? false,
      iqamaDelayMinutes: (iqamaValue is num ? iqamaValue.toInt() : 10).clamp(1, 60).toInt(),
      prophetReminderEnabled: json['prophetReminderEnabled'] as bool? ?? false,
      prophetReminderTimes: legacyTimes,
      prophetReminderStartTime: start != null && _isValidTime(start) ? start : oldStart,
      prophetReminderIntervalMinutes: interval.clamp(1, 1440).toInt(),
      nightPrayerReminderEnabled: json['nightPrayerReminderEnabled'] as bool? ?? true,
      nightPrayerReminderTime: rawNight != null && _isValidTime(rawNight) ? rawNight : '22:00',
    );
  }

  static bool _isValidTime(String value) =>
      RegExp(r'^([01]\\d|2[0-3]):([0-5]\\d)$').hasMatch(value);
}
