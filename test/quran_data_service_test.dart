import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:islamic_app/services/quran_data_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temporaryDirectory;

  setUp(() async {
    temporaryDirectory = await Directory.systemTemp.createTemp('prayer_azan_quran_test_');
  });

  tearDown(() async {
    if (await temporaryDirectory.exists()) {
      await temporaryDirectory.delete(recursive: true);
    }
  });

  group('QuranDataService', () {
    test('caches the surah index and serves it when offline', () async {
      final surahs = List.generate(
        114,
        (index) => {
          'number': index + 1,
          'name': 'سورة ${index + 1}',
          'numberOfAyahs': 7,
        },
      );

      var online = true;
      final client = MockClient((request) async {
        if (!online) throw Exception('offline');
        return http.Response(jsonEncode({'data': surahs}), 200);
      });
      final service = QuranDataService(
        client: client,
        cacheDirectory: temporaryDirectory,
      );

      final first = await service.getSurahList();
      expect(first, hasLength(114));

      online = false;
      final second = await service.getSurahList();
      expect(second, hasLength(114));
      expect(second.first['number'], 1);

      client.close();
    });

    test('caches ayahs per surah and recitation edition', () async {
      var online = true;
      final client = MockClient((request) async {
        if (!online) throw Exception('offline');
        return http.Response(
          jsonEncode({
            'data': {
              'ayahs': [
                {
                  'numberInSurah': 1,
                  'text': 'بسم الله الرحمن الرحيم',
                  'audio': 'https://example.com/ayah.mp3',
                  'page': 1,
                },
              ],
            },
          }),
          200,
        );
      });
      final service = QuranDataService(
        client: client,
        cacheDirectory: temporaryDirectory,
      );

      final first = await service.getSurahAyahs(1, 'ar.alafasy');
      expect(first, hasLength(1));
      expect(first.first['numberInSurah'], 1);
      expect(await service.getCachedSurahNumbers(), [1]);

      online = false;
      final cached = await service.getSurahAyahs(1, 'ar.alafasy');
      expect(cached.first['text'], 'بسم الله الرحمن الرحيم');

      await expectLater(
        service.getSurahAyahs(1, 'ar.husary'),
        throwsException,
      );

      client.close();
    });

    test('rejects invalid surah numbers and unsafe editions', () async {
      final client = MockClient((_) async => http.Response('{}', 200));
      final service = QuranDataService(
        client: client,
        cacheDirectory: temporaryDirectory,
      );

      await expectLater(
        service.getSurahAyahs(0, 'ar.alafasy'),
        throwsArgumentError,
      );
      await expectLater(
        service.getSurahAyahs(1, '../outside'),
        throwsArgumentError,
      );

      client.close();
    });

    test('rejects incomplete surah index responses', () async {
      final client = MockClient((_) async => http.Response(
            jsonEncode({'data': [{'number': 1}]}),
            200,
          ));
      final service = QuranDataService(
        client: client,
        cacheDirectory: temporaryDirectory,
      );

      await expectLater(service.getSurahList(), throwsFormatException);
      client.close();
    });

    test('clears the local Quran cache', () async {
      final client = MockClient((_) async => http.Response(
            jsonEncode({
              'data': {
                'ayahs': [
                  {'numberInSurah': 1, 'text': 'آية'},
                ],
              },
            }),
            200,
          ));
      final service = QuranDataService(
        client: client,
        cacheDirectory: temporaryDirectory,
      );

      await service.getSurahAyahs(1, 'ar.alafasy');
      await service.clearCache();

      final cacheDirectory = Directory('${temporaryDirectory.path}/quran_cache');
      expect(await cacheDirectory.exists(), isFalse);

      client.close();
    });
  });
}
