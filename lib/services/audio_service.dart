
import 'package:audioplayers/audioplayers.dart';

class AudioService {
  final AudioPlayer _player = AudioPlayer();

  AudioService() {
    _player.setReleaseMode(ReleaseMode.stop);
  }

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

  Future<void> playAdhan(int voiceIndex) async {
    if (voiceIndex < 0 || voiceIndex >= adhanVoices.length) {
      throw ArgumentError('رقم صوت الأذان غير صحيح');
    }

    await _player.stop();
    await _player.setVolume(1.0);

    final file = adhanVoices[voiceIndex]['file']!;

    await _player.play(AssetSource(file));
  }

  Future<void> pause() async {
    await _player.pause();
  }

  Future<void> resume() async {
    await _player.resume();
  }

  Future<void> stop() async {
    await _player.stop();
  }

  Future<void> setVolume(double volume) async {
    await _player.setVolume(
      volume.clamp(0.0, 1.0).toDouble(),
    );
  }

  Future<void> dispose() async {
    await _player.dispose();
  }
}
