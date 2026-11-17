import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:islamic_app/services/quran_audio_download_service.dart';

void main() {
  late Directory temporaryDirectory;

  setUp(() async {
    temporaryDirectory =
        await Directory.systemTemp.createTemp('prayer_azan_audio_test_');
  });

  tearDown(() async {
    if (await temporaryDirectory.exists()) {
      await temporaryDirectory.delete(recursive: true);
    }
  });

  group('QuranAudioDownloadService', () {
    test('downloads a surah to a local file and reports progress', () async {
      final bytes = List<int>.generate(1024, (index) => index % 256);
      final client = MockClient((request) async {
        expect(request.url.host, 'cdn.islamic.network');
        expect(request.url.path, '/quran/audio-surah/64/ar.alafasy/1.mp3');
        return http.Response.bytes(bytes, 200);
      });
      final service = QuranAudioDownloadService(
        client: client,
        storageDirectory: temporaryDirectory,
      );
      var progressCalls = 0;

      final file = await service.downloadSurah(
        surahNumber: 1,
        edition: 'ar.alafasy',
        onProgress: (received, total) {
          progressCalls++;
          expect(received, greaterThan(0));
          expect(total, 1024);
        },
      );

      expect(await file.exists(), isTrue);
      expect(await file.readAsBytes(), bytes);
      expect(progressCalls, greaterThan(0));
      expect(await service.isDownloaded(
        surahNumber: 1,
        edition: 'ar.alafasy',
      ), isTrue);

      client.close();
    });

    test('reuses an existing download without another network request', () async {
      var requestCount = 0;
      final client = MockClient((request) async {
        requestCount++;
        return http.Response.bytes([1, 2, 3, 4], 200);
      });
      final service = QuranAudioDownloadService(
        client: client,
        storageDirectory: temporaryDirectory,
      );

      final first = await service.downloadSurah(
        surahNumber: 2,
        edition: 'ar.alafasy',
      );
      final second = await service.downloadSurah(
        surahNumber: 2,
        edition: 'ar.alafasy',
      );

      expect(second.path, first.path);
      expect(requestCount, 1);
      client.close();
    });

    test('rejects invalid surah, edition, and bitrate values', () async {
      final client = MockClient((_) async => http.Response.bytes([1], 200));
      final service = QuranAudioDownloadService(
        client: client,
        storageDirectory: temporaryDirectory,
      );

      await expectLater(
        service.downloadSurah(surahNumber: 0, edition: 'ar.alafasy'),
        throwsArgumentError,
      );
      await expectLater(
        service.downloadSurah(surahNumber: 1, edition: '../unsafe'),
        throwsArgumentError,
      );
      await expectLater(
        service.downloadSurah(
          surahNumber: 1,
          edition: 'ar.alafasy',
          bitrate: 999,
        ),
        throwsArgumentError,
      );

      client.close();
    });

    test('removes partial files after an HTTP error', () async {
      final client = MockClient(
        (_) async => http.Response('not found', 404),
      );
      final service = QuranAudioDownloadService(
        client: client,
        storageDirectory: temporaryDirectory,
      );

      await expectLater(
        service.downloadSurah(surahNumber: 3, edition: 'ar.alafasy'),
        throwsA(isA<HttpException>()),
      );

      final directory = Directory('${temporaryDirectory.path}/quran_audio');
      final files = await directory.list().toList();
      expect(files, isEmpty);
      client.close();
    });

    test('lists and deletes downloaded recitations', () async {
      final client = MockClient(
        (_) async => http.Response.bytes([7, 8, 9], 200),
      );
      final service = QuranAudioDownloadService(
        client: client,
        storageDirectory: temporaryDirectory,
      );

      await service.downloadSurah(surahNumber: 4, edition: 'ar.husary');
      final files = await service.getDownloadedFiles();
      expect(files, hasLength(1));

      await service.deleteSurah(
        surahNumber: 4,
        edition: 'ar.husary',
      );
      expect(await service.getDownloadedFiles(), isEmpty);
      client.close();
    });
  });
}
