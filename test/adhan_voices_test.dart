import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/data/adhan_voices.dart';

void main() {
  group('AdhanVoices', () {
    test('every voice has a unique ID and a valid asset path', () {
      final ids = AdhanVoices.all.map((voice) => voice.id).toList();

      expect(AdhanVoices.all, isNotEmpty);
      expect(ids.toSet().length, ids.length);

      for (final voice in AdhanVoices.all) {
        expect(voice.name.trim(), isNotEmpty);
        expect(voice.assetPath, startsWith('assets/audio/'));
        expect(voice.assetPath, endsWith('.mp3'));
      }
    });

    test('selected voice index is safely bounded', () {
      expect(AdhanVoices.atIndex(-1), AdhanVoices.all.first);
      expect(AdhanVoices.atIndex(999), AdhanVoices.all.last);
    });
  });
}
