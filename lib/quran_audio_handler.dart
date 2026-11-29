```dart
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

      // إيقاف التكرار لضمان الانتقال الطبيعي بين الأذان والدعاء.
      await _player.setLoopMode(LoopMode.off);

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

  Future<void> playFromUri(
    Uri uri, {
    String title = 'القرآن الكريم',
  }) async {
    _checkDisposed();

    if ((uri.scheme != 'https' && uri.scheme != 'http') ||
        uri.host.isEmpty) {
      throw ArgumentError('رابط التلاوة غير صالح: $uri');
    }

    final item = MediaItem(
      id: uri.toString(),
      title: title,
      artist: 'PRAYER AZAN',
      album: 'تلاوة القرآن الكريم',
      extras: const {
        'audio_type': 'quran',
      },
    );

    await loadPlaylist(
      items: [item],
      initialIndex: 0,
      autoPlay: true,
    );
  }

  // --------------------------------------------------
  // إنشاء مصدر الصوت
  // --------------------------------------------------

  AudioSource _createAudioSource(MediaItem item) {
    final id = item.id.trim();

    if (id.startsWith('asset:')) {
      final path = id.substring('asset:'.length).trim();

      if (path.isEmpty) {
        throw ArgumentError(
          'مسار الملف الصوتي غير صحيح',
        );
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
        (uri.scheme != 'http' &&
            uri.scheme != 'https') ||
        uri.host.isEmpty) {
      throw ArgumentError(
        'رابط الملف الصوتي غير صحيح: $id',
      );
    }

    return AudioSource.uri(
      uri,
      tag: item,
    );
  }

  // --------------------------------------------------
  // تشغيل الأذان ثم الدعاء ثم الإقامة
  // --------------------------------------------------

  Future<void> playPrayerAudio({
    required String adhanAssetPath,
    String? duaAssetPath,
    String? iqamaAssetPath,
    Duration iqamaDelay = Duration.zero,
    bool autoPlay = true,
  }) async {
    _checkDisposed();

    if (adhanAssetPath.trim().isEmpty) {
      throw ArgumentError(
        'مسار ملف الأذان غير موجود',
      );
    }

    if (iqamaDelay.isNegative) {
      throw ArgumentError(
        'مدة تأخير الإقامة غير صحيحة',
      );
    }

    final normalizedAdhan =
        _normalizeAssetPath(adhanAssetPath);

    final normalizedDua =
        duaAssetPath == null ||
                duaAssetPath.trim().isEmpty
            ? null
            : _normalizeAssetPath(duaAssetPath);

    final normalizedIqama =
        iqamaAssetPath == null ||
                iqamaAssetPath.trim().isEmpty
            ? null
            : _normalizeAssetPath(iqamaAssetPath);

    // القائمة مرتبة: الأذان أولًا.
    final items = <MediaItem>[
      MediaItem(
        id: 'asset:$normalizedAdhan',
        title: 'الأذان',
        artist: 'PRAYER AZAN',
        album: 'أوقات الصلاة',
        extras: const {
          'audio_type': 'adhan',
        },
      ),
    ];

    // الدعاء عنصر مستقل يأتي بعد انتهاء الأذان.
    if (normalizedDua != null) {
      items.add(
        MediaItem(
          id: 'asset:$normalizedDua',
          title: 'دعاء الشيخ الشعراوي',
          artist: 'الشيخ محمد متولي الشعراوي',
          album: 'الدعاء بعد الأذان',
          extras: const {
            'audio_type': 'dua',
          },
        ),
      );
    }

    // تحميل القائمة بالترتيب وتشغيلها.
    // لا نستخدم مؤقتًا لتحديد موعد الدعاء.
    // المشغل ينتقل للدعاء بعد اكتمال ملف الأذان.
    await loadPlaylist(
      items: items,
      initialIndex: 0,
      autoPlay: autoPlay,
    );

    // تجهيز الإقامة بعد تحميل قائمة الأذان والدعاء.
    if (normalizedIqama != null) {
      _pendingIqamaAssetPath = normalizedIqama;
      _pendingIqamaDelay = iqamaDelay;
      _iqamaScheduled = false;

      // في حالة انتهاء القائمة قبل تسجيل الإقامة.
      if (_player.processingState ==
          ProcessingState.completed) {
        _scheduleIqamaAfterAdhan();
      }
    }
  }

  // --------------------------------------------------
  // تشغيل الإقامة تلقائياً
  // --------------------------------------------------

  Future<void> _playIqamaAudio(String assetPath) async {
    if (_disposed) return;

    final item = MediaItem(
      id: 'asset:$assetPath',
      title: 'الإقامة',
      artist: 'PRAYER AZAN',
      album: 'الإقامة',
      extras: const {
        'audio_type': 'iqama',
      },
    );

    await loadPlaylist(
      items: [item],
      initialIndex: 0,
      autoPlay: true,
    );
  }

  // --------------------------------------------------
  // توحيد مسارات الملفات
  // --------------------------------------------------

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

  // --------------------------------------------------
  // متابعة حالة المشغل
  // --------------------------------------------------

  void _handlePlayerState(PlayerState state) {
    if (_disposed) return;

    final currentItem = mediaItem.value;
    final audioType = currentItem?.extras?['audio_type'];

    // لا تبدأ الإقامة عند الانتقال من الأذان إلى الدعاء.
    // تبدأ فقط بعد اكتمال آخر عنصر في القائمة.
    if (state.processingState == ProcessingState.completed &&
        (audioType == 'adhan' || audioType == 'dua')) {
      _scheduleIqamaAfterAdhan();
    }

    _broadcastState();
  }

  void _updateCurrentMediaItem(int? index) {
    if (_disposed) return;

    final items = queue.value;

    if (index == null ||
        index < 0 ||
        index >= items.length) {
      return;
    }

    mediaItem.add(items[index]);
    _broadcastState();
  }

  void _updateMediaItemDuration(Duration? duration) {
    if (_disposed || duration == null) return;

    final currentItem = mediaItem.value;

    if (currentItem == null ||
        currentItem.duration == duration) {
      return;
    }

    mediaItem.add(
      currentItem.copyWith(duration: duration),
    );
  }

  // --------------------------------------------------
  // تحديث حالة التشغيل
  // --------------------------------------------------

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

  // --------------------------------------------------
  // أوامر التحكم
  // --------------------------------------------------

  @override
  Future<void> play() {
    _checkDisposed();

    final generation = _playbackGeneration;

    return _serialize(() async {
      if (generation != _playbackGeneration) return;

      unawaited(
        _player.play().catchError(
          (Object error, StackTrace stackTrace) {
            debugPrint(
              'Audio playback command error: $error',
            );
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
      if (index < 0 ||
          index >= queue.value.length) {
        return;
      }

      await _player.seek(
        Duration.zero,
        index: index,
      );
    });
  }

  // --------------------------------------------------
  // إيقاف جميع الصوتيات
  // --------------------------------------------------

  Future<void> stopAllAudio() {
    if (_disposed) return Future<void>.value();

    _cancelPendingIqama();

    // إبطال أي تحميل أو تشغيل سابق.
    final generation = ++_playbackGeneration;

    return _serialize(() async {
      if (generation != _playbackGeneration) return;

      await _player.stop();
      await _player.clearAudioSources();

      if (generation != _playbackGeneration) return;

      queue.add(const <MediaItem>[]);
      mediaItem.add(null);
      _broadcastState();
    });
  }

  // --------------------------------------------------
  // فحص الخدمة
  // --------------------------------------------------

  void _checkDisposed() {
    if (_disposed) {
      throw StateError(
        'QuranAudioHandler has already been disposed',
      );
    }
  }

  // --------------------------------------------------
  // إغلاق الخدمة
  // --------------------------------------------------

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
    // لا توقف التلاوة إذا أغلق المستخدم واجهة التطبيق
    // بينما الصوت يعمل؛ اترك خدمة الصوت الخلفية تكمل التشغيل.
    if (!_player.playing) {
      await stop();
    }
  }
}
```
