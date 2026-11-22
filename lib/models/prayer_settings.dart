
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

  // تنبيه قد قامت الصلاة
  final bool iqamaAnnouncementEnabled;
  final String iqamaAnnouncementSoundPath;
  final int iqamaAnnouncementMinutesBefore;

  final bool prophetReminderEnabled;
  final List<String> prophetReminderTimes;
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

    this.iqamaAnnouncementEnabled = false,
    this.iqamaAnnouncementSoundPath =
        'assets/audio/Timesalla.mp3',
    this.iqamaAnnouncementMinutesBefore = 5,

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

    bool? iqamaAnnouncementEnabled,
    String? iqamaAnnouncementSoundPath,
    int? iqamaAnnouncementMinutesBefore,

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

      iqamaAnnouncementEnabled:
          iqamaAnnouncementEnabled ??
              this.iqamaAnnouncementEnabled,
      iqamaAnnouncementSoundPath:
          iqamaAnnouncementSoundPath ??
              this.iqamaAnnouncementSoundPath,
      iqamaAnnouncementMinutesBefore:
          iqamaAnnouncementMinutesBefore ??
              this.iqamaAnnouncementMinutesBefore,

      prophetReminderEnabled:
          prophetReminderEnabled ?? this.prophetReminderEnabled,
      prophetReminderTimes:
          prophetReminderTimes ?? this.prophetReminderTimes,
      prophetReminderStartTime:
          prophetReminderStartTime ??
              this.prophetReminderStartTime,
      prophetReminderIntervalMinutes:
          prophetReminderIntervalMinutes ??
              this.prophetReminderIntervalMinutes,
      nightPrayerReminderEnabled:
          nightPrayerReminderEnabled ??
              this.nightPrayerReminderEnabled,
      nightPrayerReminderTime:
          nightPrayerReminderTime ??
              this.nightPrayerReminderTime,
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

      'iqamaAnnouncementEnabled':
          iqamaAnnouncementEnabled,
      'iqamaAnnouncementSoundPath':
          iqamaAnnouncementSoundPath,
      'iqamaAnnouncementMinutesBefore':
          iqamaAnnouncementMinutesBefore,

      'prophetReminderEnabled': prophetReminderEnabled,
      'prophetReminderTimes': prophetReminderTimes,
      'prophetReminderStartTime':
          prophetReminderStartTime,
      'prophetReminderIntervalMinutes':
          prophetReminderIntervalMinutes,
      'nightPrayerReminderEnabled':
          nightPrayerReminderEnabled,
      'nightPrayerReminderTime':
          nightPrayerReminderTime,
    };
  }

  factory PrayerSettings.fromJson(Map<String, dynamic> json) {
    final latitude =
        (json['latitude'] as num?)?.toDouble() ?? 30.0444;

    final longitude =
        (json['longitude'] as num?)?.toDouble() ?? 31.2357;

    final rawTimes = json['prophetReminderTimes'];

    final oldTimes = rawTimes is List
        ? (rawTimes
            .whereType<String>()
            .where(_isValidTime)
            .toSet()
            .toList()
          ..sort())
        : <String>[];

    final savedStart =
        json['prophetReminderStartTime'] as String?;

    final startTime =
        savedStart != null && _isValidTime(savedStart)
            ? savedStart
            : (oldTimes.isNotEmpty ? oldTimes.first : '09:00');

    final rawInterval =
        json['prophetReminderIntervalMinutes'];

    final interval =
        rawInterval is num ? rawInterval.toInt() : 60;

    final rawApproachMinutes = json['approachMinutes'];
    final rawIqamaMinutes = json['iqamaDelayMinutes'];

    final rawAnnouncementMinutes =
        json['iqamaAnnouncementMinutesBefore'];

    final rawNightTime =
        json['nightPrayerReminderTime'] as String?;

    final rawSound = json['approachSound'] as String?;

    final rawAnnouncementSound =
        json['iqamaAnnouncementSoundPath'];

    const allowedAnnouncementSounds = [
      'assets/audio/Timesalla.mp3',
      'assets/audio/Timesalla1.mp3',
      'assets/audio/Timesalla2.mp3',
    ];

    final announcementSound =
        rawAnnouncementSound is String &&
                allowedAnnouncementSounds.contains(
                  rawAnnouncementSound,
                )
            ? rawAnnouncementSound
            : 'assets/audio/Timesalla.mp3';

    return PrayerSettings(
      latitude: latitude.isFinite &&
              latitude >= -90 &&
              latitude <= 90
          ? latitude
          : 30.0444,
      longitude: longitude.isFinite &&
              longitude >= -180 &&
              longitude <= 180
          ? longitude
          : 31.2357,
      cityName: json['cityName'] as String? ?? 'القاهرة',
      countryName: json['countryName'] as String? ?? 'مصر',
      calculationMethod:
          json['calculationMethod'] as String? ?? 'egyptian',
      madhab: json['madhab'] as String? ?? 'shafi',
      approachNotificationsEnabled:
          json['approachNotificationsEnabled'] as bool? ?? true,
      approachMinutes:
          (rawApproachMinutes is num
                  ? rawApproachMinutes.toInt()
                  : 10)
              .clamp(1, 60)
              .toInt(),
      approachSound:
          rawSound == 'silent' ? 'silent' : 'custom',
      automaticIqamaEnabled:
          json['automaticIqamaEnabled'] as bool? ?? false,
      iqamaDelayMinutes:
          (rawIqamaMinutes is num
                  ? rawIqamaMinutes.toInt()
                  : 10)
              .clamp(1, 60)
              .toInt(),

      iqamaAnnouncementEnabled:
          json['iqamaAnnouncementEnabled'] as bool? ?? false,
      iqamaAnnouncementSoundPath: announcementSound,
      iqamaAnnouncementMinutesBefore:
          (rawAnnouncementMinutes is num
                  ? rawAnnouncementMinutes.toInt()
                  : 5)
              .clamp(1, 60)
              .toInt(),

      prophetReminderEnabled:
          json['prophetReminderEnabled'] as bool? ?? false,
      prophetReminderTimes: oldTimes,
      prophetReminderStartTime: startTime,
      prophetReminderIntervalMinutes:
          interval.clamp(1, 1440).toInt(),
      nightPrayerReminderEnabled:
          json['nightPrayerReminderEnabled'] as bool? ?? true,
      nightPrayerReminderTime:
          rawNightTime != null && _isValidTime(rawNightTime)
              ? rawNightTime
              : '22:00',
    );
  }

  static bool _isValidTime(String value) {
    return RegExp(
      r'^([01]\d|2[0-3]):([0-5]\d)$',
    ).hasMatch(value);
  }
}
