import 'package:shared_preferences/shared_preferences.dart';

/// Stores an independent adhan voice selection for every obligatory prayer.
/// The legacy global preference is kept as the fallback for existing users.
class PrayerAdhanVoiceSettings {
  PrayerAdhanVoiceSettings._();

  static const String legacyPreferenceKey = 'adhan_voice_index';
  static const String preferencePrefix = 'adhan_voice_';

  static const List<Map<String, String>> voices = [
    {'name': 'محمد رفعت - الأول', 'file': 'assets/audio/adhan_mohamed_refaat1.mp3'},
    {'name': 'محمد رفعت - الثاني', 'file': 'assets/audio/adhan_mohamed_refaat2.mp3'},
    {'name': 'عبد الباسط - Abed Albase', 'file': 'assets/audio/adhan_Abed Albase.mp3'},
    {'name': 'أحمد نعينع - Ahmad Nuyne3', 'file': 'assets/audio/adhan_Ahmad Nuyne3.mp3'},
    {'name': 'أذان الفجر - Malek Chebae', 'file': 'assets/audio/adhan_Al-fajer - Malek chebae.mp3'},
    {'name': 'غازي السعدوني', 'file': "assets/audio/adhan_Ghazi A-Sa'adoni.mp3"},
    {'name': 'حمد دغريري', 'file': 'assets/audio/adhan_Hamad Deghreri.mp3'},
    {'name': 'حمدان المالكي', 'file': 'assets/audio/adhan_Hamdan Almalki.mp3'},
    {'name': 'إبراهيم الأركاني', 'file': 'assets/audio/adhan_Ibrahim Al-Arkani.mp3'},
    {'name': 'ماجد الحمثاني', 'file': 'assets/audio/adhan_Majed Al-hamathani.mp3'},
    {'name': 'أذان مكة', 'file': 'assets/audio/adhan_Makkah.mp3'},
    {'name': 'منصور الزهراني', 'file': 'assets/audio/adhan_Mansoor Az-Zahrani.mp3'},
    {'name': 'مشاري العفاسي', 'file': 'assets/audio/adhan_Mishary Alafasi.mp3'},
    {'name': 'محمد المنشاوي', 'file': 'assets/audio/adhan_Mohammad Almenshawy.mp3'},
    {'name': 'ناصر القطامي', 'file': 'assets/audio/adhan_Nasser Alqatami.mp3'},
    {'name': 'صهيب خطبة', 'file': 'assets/audio/adhan_Suhaib Khatba.mp3'},
  ];

  static const List<Map<String, String>> prayers = [
    {'id': 'fajr', 'name': 'الفجر'},
    {'id': 'dhuhr', 'name': 'الظهر'},
    {'id': 'asr', 'name': 'العصر'},
    {'id': 'maghrib', 'name': 'المغرب'},
    {'id': 'isha', 'name': 'العشاء'},
  ];

  static String preferenceKey(String prayerId) =>
      '$preferencePrefix$prayerId';

  static Future<Map<String, int>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final fallback = (prefs.getInt(legacyPreferenceKey) ?? 0)
        .clamp(0, voices.length - 1)
        .toInt();
    return {
      for (final prayer in prayers)
        prayer['id']!: (prefs.getInt(preferenceKey(prayer['id']!)) ?? fallback)
            .clamp(0, voices.length - 1)
            .toInt(),
    };
  }

  static Future<int> loadForPrayer(String prayerId) async {
    final prefs = await SharedPreferences.getInstance();
    final fallback = prefs.getInt(legacyPreferenceKey) ?? 0;
    return (prefs.getInt(preferenceKey(prayerId)) ?? fallback)
        .clamp(0, voices.length - 1)
        .toInt();
  }

  static Future<bool> saveForPrayer(String prayerId, int voiceIndex) async {
    if (!prayers.any((prayer) => prayer['id'] == prayerId)) return false;
    if (voiceIndex < 0 || voiceIndex >= voices.length) return false;
    final prefs = await SharedPreferences.getInstance();
    return prefs.setInt(preferenceKey(prayerId), voiceIndex);
  }
}
