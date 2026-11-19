
import 'package:audioplayers/audioplayers.dart';

class AudioService {
  final AudioPlayer _player = AudioPlayer();

  bool _disposed = false;

  AudioPlayer get player => _player;

  Stream<PlayerState> get onPlayerStateChanged =>
      _player.onPlayerStateChanged;

  Stream<void> get onPlayerComplete =>
      _player.onPlayerComplete;

  PlayerState get playerState => _player.state;

  bool get isDisposed => _disposed;

  // جميع أصوات الأذان الموجودة في assets/audio.
  // أول صوتين محفوظان بنفس الترتيب القديم.
  static const List<Map<String, String>> adhanVoices = [
    {
      'name': 'محمد رفعت - الأول',
      'file': 'audio/adhan_mohamed_refaat1.mp3',
    },
    {
      'name': 'محمد رفعت - الثاني',
      'file': 'audio/adhan_mohamed_refaat2.mp3',
    },
    {
      'name': 'عبد الباسط - Abed Albase6',
      'file': 'audio/adhan_Abed Albase6.mp3',
    },
    {
      'name': 'أحمد نعينع - Ahmad Nuyne3',
      'file': 'audio/adhan_Ahmad Nuyne3.mp3',
    },
    {
      'name': 'أذان الفجر - Malek Chebae',
      'file': 'audio/adhan_Al-fajer - Malek chebae.mp3',
    },
    {
      'name': 'غازي السعدوني',
      'file': "audio/adhan_Ghazi A-Sa'adoni.mp3",
    },
    {
      'name': 'حمد دغريري',
      'file': 'audio/adhan_Hamad Deghreri.mp3',
    },
    {
      'name': 'حمدان المالكي',
      'file': 'audio/adhan_Hamdan Almalki.mp3',
    },
    {
      'name': 'إبراهيم الأركاني',
      'file': 'audio/adhan_Ibrahim Al-Arkani.mp3',
    },
    {
      'name': 'ماجد الحمثاني',
      'file': 'audio/adhan_Majed Al-hamathani.mp3',
    },
    {
      'name': 'أذان مكة',
      'file': 'audio/adhan_Makkah.mp3',
    },
    {
      'name': 'منصور الزهراني',
      'file': 'audio/adhan_Mansoor Az-Zahrani.mp3',
    },
    {
      'name': 'مشاري العفاسي',
      'file': 'audio/adhan_Mishary Alafasi.mp3',
    },
    {
      'name': 'محمد المنشاوي',
      'file': 'audio/adhan_Mohammad Almenshawy.mp3',
    },
    {
      'name': 'ناصر القطامي',
      'file': 'audio/adhan_Nasser Alqatami.mp3',
    },
    {
      'name': 'صهيب خطبة',
      'file': 'audio/adhan_Suhaib Khatba.mp3',
    },
  ];

  // دعاء الشيخ الشعراوي بعد الأذان.
  static const String duaAssetPath =
      'audio/dua_shaarawy.mp3';

  void _checkNotDisposed() {
    if (_disposed) {
      throw StateError(
        'AudioService has already been disposed',
      );
    }
  }

  // --------------------------------------------------
  // تشغيل الأذان بالصوت المحدد
  // --------------------------------------------------

  Future<void> playAdhan(int voiceIndex) async {
    _checkNotDisposed();

    if (voiceIndex < 0 || voiceIndex >= adhanVoices.length) {
      throw ArgumentError('رقم صوت الأذان غير صحيح');
    }

    final file = adhanVoices[voiceIndex]['file']!;

    await playAsset(file);
  }

  // --------------------------------------------------
  // تشغيل دعاء الشيخ الشعراوي
  // --------------------------------------------------

  Future<void> playDua() async {
    _checkNotDisposed();

    await playAsset(duaAssetPath);
  }

  // --------------------------------------------------
  // تشغيل أي ملف صوتي من مجلد assets/audio
  // --------------------------------------------------

  Future<void> playAsset(String assetPath) async {
    _checkNotDisposed();

    if (assetPath.trim().isEmpty) {
      throw ArgumentError('مسار الملف الصوتي فارغ');
    }

    await _player.stop();

    await _player.setReleaseMode(ReleaseMode.stop);

    await _player.play(
      AssetSource(assetPath),
    );
  }

  // --------------------------------------------------
  // إيقاف مؤقت
  // --------------------------------------------------

  Future<void> pause() async {
    _checkNotDisposed();
    await _player.pause();
  }

  // --------------------------------------------------
  // استكمال التشغيل
  // --------------------------------------------------

  Future<void> resume() async {
    _checkNotDisposed();
    await _player.resume();
  }

  // --------------------------------------------------
  // إيقاف الصوت الحالي
  // --------------------------------------------------

  Future<void> stop() async {
    _checkNotDisposed();
    await _player.stop();
  }

  // --------------------------------------------------
  // التحكم في مستوى الصوت
  // --------------------------------------------------

  Future<void> setVolume(double volume) async {
    _checkNotDisposed();

    if (!volume.isFinite) {
      throw ArgumentError('مستوى الصوت غير صحيح');
    }

    await _player.setVolume(
      volume.clamp(0.0, 1.0).toDouble(),
    );
  }

  // --------------------------------------------------
  // التخلص من موارد مشغل الصوت
  // --------------------------------------------------

  Future<void> dispose() async {
    if (_disposed) return;

    _disposed = true;

    await _player.dispose();
  }
}
