import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/data/adhkar_data.dart';

void main() {
  group('PRAYER AZAN adhkar data', () {
    test('all dhikr IDs are unique across every category', () {
      final ids = <String>[];

      for (final category in adhkarCategories) {
        for (final item in category.items) {
          ids.add(item.id);
        }
      }

      expect(ids, isNotEmpty);
      expect(ids.toSet().length, ids.length);
    });

    test('every dhikr has text, title, and a source', () {
      for (final category in adhkarCategories) {
        expect(category.id, isNotEmpty);
        expect(category.title, isNotEmpty);

        for (final item in category.items) {
          expect(item.id, isNotEmpty);
          expect(item.title.trim(), isNotEmpty);
          expect(item.text.trim(), isNotEmpty);
          expect(item.source.trim(), isNotEmpty);
        }
      }
    });

    test('repetition settings are internally consistent', () {
      for (final category in adhkarCategories) {
        for (final item in category.items) {
          expect(item.repetitions, greaterThanOrEqualTo(0));

          if (item.hasFixedRepetitions) {
            expect(item.repetitions, greaterThan(0));
          } else {
            expect(item.repetitions, 0);
          }
        }
      }
    });

    test('bathroom and food sections are present', () {
      expect(bathroomAdhkar.length, 2);
      expect(foodAdhkar.length, greaterThanOrEqualTo(4));
      expect(
        adhkarCategories.any((category) => category.id == 'bathroom'),
        isTrue,
      );
    });

    test('morning and evening sections are populated', () {
      expect(morningAdhkar.length, greaterThanOrEqualTo(20));
      expect(eveningAdhkar.length, greaterThanOrEqualTo(15));
    });
  });
}
