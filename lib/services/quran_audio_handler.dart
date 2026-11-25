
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
  StreamSubscription<ProcessingState>? _prayerCompletionSubscription;

  Timer? _iqamaTimer;

  String? _pendingIqamaAssetPath;
  Duration _pendingIqamaDelay = Duration.zero;

  bool _disposed = false;
  bool _iqamaScheduled = false;

  int _playbackGeneration = 0;
  int? _prayerPlaybackGeneration;

  Future<void> _operation = Future<void>.value();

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
      (_) => _broadcastState(),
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

  // ==================================================
  // تنظيم العمليات المتتابعة
  // ==================================================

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

  // ==================================================
  // إلغاء الإقامة المؤجلة
  // ==================================================

  void _cancelPendingIqama() {
    _iqamaTimer?.cancel();
    _iqamaTimer = null;

    final subscription = _prayerCompletionSubscription;
    _prayerCompletionSubscription = null;

    if (subscription != null) {
      unawaited(subscription.cancel());
    }

    _pendingIqamaAssetPath = null;
    _pendingIqamaDelay = Duration.zero;
    _prayerPlaybackGeneration = null;
    _iqamaScheduled = false;
  }

  // ==================================================
  // تحميل قائمة التشغيل
  // ==================================================

  Future<void> loadPlaylist({
    required List<MediaItem> items,
    required int initialIndex,
    Duration initialPosition = Duration.zero,
    bool autoPlay = true,
    bool preserveIqamaSchedule = false,
  }) {
    _checkDisposed();

    if (items.isEmpty) {
      return Future.error(
        ArgumentError('قائمة التشغيل فارغة'),
      );
    }

    if (initialIndex < 0 || initialIndex >= items.length) {
      return Future.error(
        ArgumentError('رقم المقطع غير صحيح'),
      );
    }

    if (initialPosition.isNegative) {
      return Future.error(
        ArgumentError('موضع التشغيل غير صحيح'),
      );
    }

    if (preserveIqamaSchedule) {
      final containsPrayerAudio = items.any((item) {
        final type = item.extras?['audio_type'];
        return type == 'adhan' || type == 'dua';
      });

      if (!containsPrayerAudio) {
        _cancelPendingIqama();

        return Future.error(
          ArgumentError(
            'لا يمكن الاحتفاظ بجدولة الإقامة مع قائمة غير خاصة بالأذان',
          ),
        );
      }
    } else {
      _cancelPendingIqama();
    }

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

      if (autoPlay && generation == _playbackGeneration) {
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

  // ==================================================
  // إنشاء مصدر الصوت
  // ==================================================

  AudioSource _createAudioSource(MediaItem item) {
    final id = item.id.trim();

    if (id.startsWith('asset:')) {
      final path = id.substring('asset:'.length).trim();

      if (path.isEmpty) {
        throw ArgumentError('مسار الملف الصوتي غير صحيح');
      }

      return AudioSource.asset(
        path,
        tag: item,
      );
    }

    final uri = Uri.tryParse(id);

    if (uri != null && uri.scheme == 'file') {
      return AudioSource.file(
        uri.toFilePath(),
        tag: item,
      );
    }

    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw ArgumentError('رابط الملف الصوتي غير صحيح: $id');
    }

    return AudioSource.uri(
      uri,
      tag: item,
    );
  }

  // ==================================================
  // تشغيل الأذان والدعاء والإقامة
  // ==================================================

  Future<void> playPrayerAudio({
    required String adhanAssetPath,
    String? duaAssetPath,
    String? iqamaAssetPath,
    Duration iqamaDelay = Duration.zero,
    bool autoPlay = true,
  }) async {
    _checkDisposed();

    if (adhanAssetPath.trim().isEmpty) {
      throw ArgumentError('مسار ملف الأذان غير موجود');
    }

    if (iqamaDelay.isNegative) {
      throw ArgumentError('مدة تأخير الإقامة غير صحيحة');
    }

    _cancelPendingIqama();

    final items = <MediaItem>[
      MediaItem(
        id: 'asset:${_normalizeAssetPath(adhanAssetPath)}',
        title: 'الأذان',
        artist: 'PRAYER AZAN',
        album: 'أوقات الصلاة',
        extras: const {
          'audio_type': 'adhan',
        },
      ),
    ];

    if (duaAssetPath != null && duaAssetPath.trim().isNotEmpty) {
      items.add(
        MediaItem(
          id: 'asset:${_normalizeAssetPath(duaAssetPath)}',
          title: 'دعاء الشيخ الشعراوي',
          artist: 'PRAYER AZAN',
          album: 'بعد الأذان',
          extras: const {
            'audio_type': 'dua',
          },
        ),
      );
    }

    final shouldScheduleIqama =
        autoPlay &&
        iqamaAssetPath != null &&
        iqamaAssetPath.trim().isNotEmpty;

    if (shouldScheduleIqama) {
      _pendingIqamaAssetPath = _normalizeAssetPath(iqamaAssetPath);
      _pendingIqamaDelay = iqamaDelay;

      final expectedGeneration = _playbackGeneration + 1;

      _prayerPlaybackGeneration = expectedGeneration;

      bool playbackStarted = false;

      _prayerCompletionSubscription =
          _player.processingStateStream.listen(
        (state) {
          if (_disposed) return;

          if (_prayerPlaybackGeneration != expectedGeneration ||
              _playbackGeneration != expectedGeneration) {
            return;
          }

          if (state == ProcessingState.loading ||
              state == ProcessingState.buffering ||
              state == ProcessingState.ready) {
            playbackStarted = true;
          }

          if (state == ProcessingState.completed &&
              playbackStarted) {
            _scheduleIqama(expectedGeneration);
          }
        },
        onError: (Object error) {
          debugPrint('Prayer completion stream error: $error');
          _cancelPendingIqama();
        },
      );
    }

    try {
      await loadPlaylist(
        items: items,
        initialIndex: 0,
        autoPlay: autoPlay,
        preserveIqamaSchedule: shouldScheduleIqama,
      );
    } catch (_) {
      _cancelPendingIqama();
      rethrow;
    }
  }

  // ==================================================
  // جدولة الإقامة بعد انتهاء الأذان والدعاء
  // ==================================================

  void _scheduleIqama(int generation) {
    if (_disposed) return;

    if (generation != _playbackGeneration) return;

    if (_iqamaScheduled) return;

    final iqamaPath = _pendingIqamaAssetPath;

    if (iqamaPath == null || iqamaPath.isEmpty) return;

    final currentItems = queue.value;

    final isPrayerPlaylist = currentItems.any((item) {
      final type = item.extras?['audio_type'];
      return type == 'adhan' || type == 'dua';
    });

    if (!isPrayerPlaylist) return;

    _iqamaScheduled = true;

    final delay = _pendingIqamaDelay;

    final subscription = _prayerCompletionSubscription;
    _prayerCompletionSubscription = null;

    if (subscription != null) {
      unawaited(subscription.cancel());
    }

    debugPrint(
      'Iqama scheduled after ${delay.inMinutes} minutes',
    );

    _iqamaTimer = Timer(delay, () {
      if (_disposed) return;

      if (generation != _playbackGeneration) return;

      unawaited(
        _playScheduledIqama(
          iqamaPath,
          generation,
        ),
      );
    });
  }

  // ==================================================
  // تشغيل الإقامة
  // ==================================================

  Future<void> _playScheduledIqama(
    String iqamaPath,
    int generation,
  ) async {
    if (_disposed) return;

    if (generation != _playbackGeneration) return;

    _iqamaTimer?.cancel();
    _iqamaTimer = null;

    _pendingIqamaAssetPath = null;
    _pendingIqamaDelay = Duration.zero;
    _prayerPlaybackGeneration = null;
    _iqamaScheduled = false;

    try {
      debugPrint('Starting scheduled iqama');

      await loadPlaylist(
        items: [
          MediaItem(
            id: 'asset:$iqamaPath',
            title: 'الإقامة',
            artist: 'PRAYER AZAN',
            album: 'إقامة الصلاة',
            extras: const {
              'audio_type': 'iqama',
            },
          ),
        ],
        initialIndex: 0,
        autoPlay: true,
      );
    } catch (error, stackTrace) {
      debugPrint('Scheduled iqama error: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  // ==================================================
  // توحيد مسارات الملفات
  // ==================================================

  String _normalizeAssetPath(String path) {
    final cleaned = path.trim().replaceAll('\\', '/');

    if (cleaned.startsWith('assets/')) {
      return cleaned;
    }

    if (cleaned.startsWith('audio/')) {
      return 'assets/$cleaned';
    }

    return 'assets/audio/$cleaned';
  }

  // ==================================================
  // تحديث الآية أو المقطع الحالي
  // ==================================================

  void _updateCurrentMediaItem(int? index) {
    if (_disposed) return;

    final items = queue.value;

    if (index == null || index < 0 || index >= items.length) {
      return;
    }

    mediaItem.add(items[index]);
    _broadcastState();
  }

  void _updateMediaItemDuration(Duration? duration) {
    if (_disposed || duration == null) return;

    final currentItem = mediaItem.value;

    if (currentItem == null || currentItem.duration == duration) {
      return;
    }

    mediaItem.add(
      currentItem.copyWith(duration: duration),
    );
  }

  // ==================================================
  // تحديث حالة التشغيل
  // ==================================================

  void _broadcastState() {
    if (_disposed) return;

    final playing = _player.playing;

    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          if (playing)
            MediaControl.pause
          else
            MediaControl.play,
          MediaControl.stop,
          MediaControl.skipToNext,
        ],
        androidCompactActionIndices: const [0, 1, 2],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        processingState: _mapProcessingState(
          _player.processingState,
        ),
        playing: playing,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
        queueIndex: _player.currentIndex,
      ),
    );
  }

  AudioProcessingState _mapProcessingState(
    ProcessingState state,
  ) {
    switch (state) {
      case ProcessingState.idle:
        return AudioProcessingState.idle;
      case ProcessingState.loading:
        return AudioProcessingState.loading;
      case ProcessingState.buffering:
        return AudioProcessingState.buffering;
      case ProcessingState.ready:
        return AudioProcessingState.ready;
      case ProcessingState.completed:
        return AudioProcessingState.completed;
    }
  }

  // ==================================================
  // أوامر التحكم
  // ==================================================

  @override
  Future<void> play() {
    _checkDisposed();

    final generation = _playbackGeneration;

    return _serialize(() async {
      if (generation != _playbackGeneration) return;

      unawaited(
        _player.play().catchError(
          (Object error, StackTrace stackTrace) {
            debugPrint('Audio playback command error: $error');
            debugPrintStack(stackTrace: stackTrace);
            _broadcastState();
          },
        ),
      );
    });
  }

  @override
  Future<void> pause() {
    return _serialize(() async {
      await _player.pause();
      _broadcastState();
    });
  }

  @override
  Future<void> stop() async {
    if (_disposed) return;

    await stopAllAudio();
    await super.stop();
  }

  @override
  Future<void> seek(Duration position) {
    return _serialize(() async {
      await _player.seek(position);
    });
  }

  @override
  Future<void> skipToNext() {
    return _serialize(() async {
      if (_player.hasNext) {
        await _player.seekToNext();
      }
    });
  }

  @override
  Future<void> skipToPrevious() {
    return _serialize(() async {
      if (_player.hasPrevious) {
        await _player.seekToPrevious();
      }
    });
  }

  @override
  Future<void> skipToQueueItem(int index) {
    return _serialize(() async {
      if (index < 0 || index >= queue.value.length) {
        return;
      }

      await _player.seek(
        Duration.zero,
        index: index,
      );
    });
  }

  // ==================================================
  // إيقاف جميع الصوتيات
  // ==================================================

  Future<void> stopAllAudio() async {
    if (_disposed) return;

    _cancelPendingIqama();

    // إبطال أي تحميل أو تشغيل سابق.
    final generation = ++_playbackGeneration;

    // الإيقاف والتنظيف داخل طابور واحد لمنع التعارض.
    await _serialize(() async {
      if (generation != _playbackGeneration) return;

      await _player.stop();

      if (generation != _playbackGeneration) return;

      await _player.clearAudioSources();

      if (generation != _playbackGeneration) return;

      queue.add(const <MediaItem>[]);
      mediaItem.add(null);

      _broadcastState();
    });
  }

  // ==================================================
  // فحص الخدمة
  // ==================================================

  void _checkDisposed() {
    if (_disposed) {
      throw StateError(
        'QuranAudioHandler has already been disposed',
      );
    }
  }

  // ==================================================
  // إغلاق الخدمة
  // ==================================================

  Future<void> dispose() async {
    if (_disposed) return;

    _cancelPendingIqama();

    await _serialize(() async {
      await _indexSubscription?.cancel();
      await _eventSubscription?.cancel();
      await _playerStateSubscription?.cancel();
      await _durationSubscription?.cancel();

      _disposed = true;

      await _player.dispose();
    });
  }

  @override
  Future<void> onTaskRemoved() async {
    await stop();
  }
}
