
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

  static const List<Map<String, String>> adhanVoices = [
    {
      'name': 'محمد رفعت - الأول',
      'file': 'audio/adhan_mohamed_refaat1.mp3',
    },
    {
      'name': 'محمد رفعت - الثاني',
      'file': 'audio/adhan_mohamed_refaat2.mp3',
    },
  ];

  void _checkNotDisposed() {
    if (_disposed) {
      throw StateError(
        'AudioService has already been disposed',
      );
    }
  }

  // تشغيل الأذان بالصوت المحدد.
  Future<void> playAdhan(int voiceIndex) async {
    _checkNotDisposed();

    if (voiceIndex < 0 || voiceIndex >= adhanVoices.length) {
      throw ArgumentError('رقم صوت الأذان غير صحيح');
    }

    final file = adhanVoices[voiceIndex]['file']!;

    await playAsset(file);
  }

  // تشغيل أي ملف صوتي من مجلد assets/audio.
  // تستخدم لاحقاً لتشغيل دعاء الشيخ الشعراوي.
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

  // إيقاف مؤقت.
  Future<void> pause() async {
    _checkNotDisposed();
    await _player.pause();
  }

  // استكمال التشغيل.
  Future<void> resume() async {
    _checkNotDisposed();
    await _player.resume();
  }

  // إيقاف الصوت الحالي.
  Future<void> stop() async {
    _checkNotDisposed();
    await _player.stop();
  }

  // التحكم في مستوى الصوت.
  Future<void> setVolume(double volume) async {
    _checkNotDisposed();

    if (!volume.isFinite) {
      throw ArgumentError('مستوى الصوت غير صحيح');
    }

    await _player.setVolume(
      volume.clamp(0.0, 1.0).toDouble(),
    );
  }

  // التخلص من موارد مشغل الصوت.
  Future<void> dispose() async {
    if (_disposed) return;

    _disposed = true;

    await _player.dispose();
  }
}
