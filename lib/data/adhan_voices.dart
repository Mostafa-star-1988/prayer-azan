/// Single source of truth for the adhan voices available in PRAYER AZAN.
class AdhanVoice {
  final String id;
  final String name;
  final String assetPath;

  const AdhanVoice({
    required this.id,
    required this.name,
    required this.assetPath,
  });
}

abstract final class AdhanVoices {
  static const String preferenceKey = 'adhan_voice_index';

  static const List<AdhanVoice> all = [
    AdhanVoice(
      id: 'refaat_1',
      name: 'محمد رفعت - الأول',
      assetPath: 'assets/audio/adhan_mohamed_refaat1.mp3',
    ),
    AdhanVoice(
      id: 'refaat_2',
      name: 'محمد رفعت - الثاني',
      assetPath: 'assets/audio/adhan_mohamed_refaat2.mp3',
    ),
  ];

  static AdhanVoice atIndex(int index) {
    final safeIndex = index.clamp(0, all.length - 1).toInt();
    return all[safeIndex];
  }
}
