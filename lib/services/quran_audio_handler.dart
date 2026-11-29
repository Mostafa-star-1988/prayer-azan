
import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

class QuranAudioHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  static late QuranAudioHandler instance;

  final AudioPlayer _player = AudioPlayer();

  StreamSubscription<int?>? _indexSubscription;
  StreamSubscription<PlaybackEvent>? _eventSubscription;
  StreamSubscription<PlayerState>? _playerStateSubscription;
  StreamSubscription<Duration?>? _durationSubscription;

  bool _disposed = false;
  int _playbackGeneration = 0;

  Future<void> _operation = Future<void>.value();

  Timer? _iqamaTimer;
  String? _pendingIqamaAssetPath;
  Duration _pendingIqamaDelay = Duration.zero;
  bool _iqamaScheduled = false;

  AudioPlayer get player => _player;

  QuranAudioHandler() {
    _indexSubscription = _player.currentIndexStream.listen(
      _updateCurrentMediaItem,
      onError: (Object error) {
        debugPrint('Audio index stream error: $error');
      },
    );

    _eventSubscription = _player.playbackEventStream.listen(
      (_) => _broadcastState(),
      onError: (Object error) {
        debugPrint('Playback event error: $error');
        _broadcastState();
      },
    );

    _playerStateSubscription = _player.playerStateStream.listen(
      _handlePlayerState,
      onError: (Object error) {
        debugPrint('Player state error: $error');
        _broadcastState();
      },
    );

    _durationSubscription = _player.durationStream.listen(
      _updateMediaItemDuration,
      onError: (Object error) {
        debugPrint('Audio duration error: $error');
      },
    );
  }

  // --------------------------------------------------
  // تنظيم العمليات المتتابعة
  // --------------------------------------------------

  Future<T> _serialize<T>(
    Future<T> Function() action,
  ) {
    final result = _operation.then((_) {
      _checkDisposed();
      return action();
    });

    _operation = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('Audio operation error: $error');
      },
    );

    return result;
  }

  // --------------------------------------------------
  // إلغاء الإقامة المعلقة
  // --------------------------------------------------

  void _cancelPendingIqama() {
    _iqamaTimer?.cancel();
    _iqamaTimer = null;

    _pendingIqamaAssetPath = null;
    _pendingIqamaDelay = Duration.zero;
    _iqamaScheduled = false;
  }

  // --------------------------------------------------
  // جدولة الإقامة بعد انتهاء الأذان والدعاء
  // --------------------------------------------------

  void _scheduleIqamaAfterAdhan() {
    if (_disposed ||
        _iqamaScheduled ||
        _pendingIqamaAssetPath == null) {
      return;
    }

    _iqamaScheduled = true;

    final generation = _playbackGeneration;
    final iqamaPath = _pendingIqamaAssetPath!;
    final delay = _pendingIqamaDelay;

    _iqamaTimer?.cancel();

    _iqamaTimer = Timer(delay, () {
      if (_disposed ||
          generation != _playbackGeneration) {
        return;
      }

      _pendingIqamaAssetPath = null;
      _pendingIqamaDelay = Duration.zero;
      _iqamaTimer = null;
      _iqamaScheduled = false;

      unawaited(
        _playIqamaAudio(iqamaPath).catchError(
          (Object error, StackTrace stackTrace) {
            debugPrint(
              'Automatic iqama playback error: $error',
            );
            debugPrintStack(stackTrace: stackTrace);
          },
        ),
      );
    });
  }

  // --------------------------------------------------
  // تحميل قائمة القرآن أو الصوتيات
  // --------------------------------------------------

  Future<void> loadPlaylist({
    required List<MediaItem> items,
    required int initialIndex,
    Duration initialPosition = Duration.zero,
    bool autoPlay = true,
  }) {
    _checkDisposed();

    if (items.isEmpty) {
      return Future.error(
        ArgumentError('قائمة التشغيل فارغة'),
      );
    }

    if (initialIndex < 0 ||
        initialIndex >= items.length) {
      return Future.error(
        ArgumentError('رقم المقطع غير صحيح'),
      );
    }

    if (initialPosition.isNegative) {
      return Future.error(
        ArgumentError('موضع التشغيل غير صحيح'),
      );
    }

    // أي قائمة جديدة تلغي الإقامة القديمة.
    _cancelPendingIqama();

    final playlist = List<MediaItem>.unmodifiable(items);
    final generation = ++_playbackGeneration;

    return _serialize(() async {
      if (generation != _playbackGeneration) return;

      final sources = playlist
          .map(_createAudioSource)
          .toList(growable: false);

      await _player.stop();

      if (generation != _playbackGeneration) return;

      mediaItem.add(null);
      queue.add(const <MediaItem>[]);

      await _player.setAudioSources(
        sources,
        initialIndex: initialIndex,
        initialPosition: initialPosition,
      );

      if (generation != _playbackGeneration) {
        await _player.stop();
        return;
      }

      queue.add(playlist);

      _updateCurrentMediaItem(_player.currentIndex);
      _broadcastState();

      if (autoPlay &&
          generation == _playbackGeneration) {
        unawaited(
          _player.play().catchError(
            (Object error, StackTrace stackTrace) {
              debugPrint('Audio playback error: $error');
              debugPrintStack(stackTrace: stackTrace);
              _broadcastState();
            },
          ),
        );
      }
    });
  }

  // --------------------------------------------------
  // تشغيل رابط تلاوة آية من شاشة المصحف
  // --------------------------------------------------

 
  @override
  Future<void> playFromUri(
    Uri uri, [
    Map<String, dynamic>? extras,
  ]) async {
    _checkDisposed();

    if ((uri.scheme != 'https' && uri.scheme != 'http') ||
        uri.host.isEmpty) {
      throw ArgumentError('رابط التلاوة غير صالح: $uri');
    }

    final title = extras?['title']?.toString() ?? 'القرآن الكريم';

    final item = MediaItem(
      id: uri.toString(),
      title: title,
      artist: 'PRAYER AZAN',
      album: 'تلاوة القرآن الكريم',
      extras: {
        'audio_type': 'quran',
        ...?extras,
      },
    );

    await loadPlaylist(
      items: [item],
      initialIndex: 0,
      autoPlay: true,
    );
  }
