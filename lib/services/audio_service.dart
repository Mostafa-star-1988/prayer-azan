
import 'package:audioplayers/audioplayers.dart';

class AudioService {
  final AudioPlayer _player = AudioPlayer();

  bool _disposed = false;

  AudioPlayer get player => _player;

  Stream<PlayerState> get onPlayerStateChanged =>
      _player.onPlayerStateChanged;

  PlayerState get playerState => _player.state;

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

  // التحقق من أن مشغل الصوت ما زال متاحًا.
  void _checkNotDisposed() {
    if (_disposed) {
      throw StateError('AudioService has already been disposed');
    }
  }

  // تشغيل الأذان بالصوت المحدد.
  Future<void> playAdhan(int voiceIndex) async {
    _checkNotDisposed();

    if (voiceIndex < 0 || voiceIndex >= adhanVoices.length) {
      throw ArgumentError('رقم صوت الأذان غير صحيح');
    }

    await _player.setReleaseMode(ReleaseMode.stop);

    await _player.stop();

    await _player.setVolume(1.0);

    final file = adhanVoices[voiceIndex]['file']!;

    await _player.play(
      AssetSource(file),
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

  // إيقاف الأذان.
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
