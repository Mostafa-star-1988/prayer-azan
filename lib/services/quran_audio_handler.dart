
import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';

class QuranAudioHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  static late QuranAudioHandler instance;

  final AudioPlayer _player = AudioPlayer();

  StreamSubscription<int?>? _indexSubscription;
  StreamSubscription<PlaybackEvent>? _eventSubscription;
  StreamSubscription<PlayerState>? _playerStateSubscription;

  bool _disposed = false;
  bool _isLoadingPlaylist = false;

  Future<void> _operation = Future<void>.value();

  AudioPlayer get player => _player;

  QuranAudioHandler() {
    _indexSubscription =
        _player.currentIndexStream.listen(_updateCurrentMediaItem);

    _eventSubscription =
        _player.playbackEventStream.listen((_) {
      _broadcastState();
    });

    _playerStateSubscription =
        _player.playerStateStream.listen((_) {
      _broadcastState();
    });
  }

  // --------------------------------------------------
  // تسلسل العمليات لمنع تعارض تحميل الصوتيات
  // --------------------------------------------------

  Future<T> _serialize<T>(Future<T> Function() action) {
    final result = _operation.then((_) => action());

    _operation = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {},
    );

    return result;
  }

  // --------------------------------------------------
  // تحميل قائمة تشغيل
  // --------------------------------------------------

  Future<void> loadPlaylist({
    required List<MediaItem> items,
    required int initialIndex,
    Duration initialPosition = Duration.zero,
    bool autoPlay = true,
  }) {
    _checkDisposed();

    if (items.isEmpty) {
      throw ArgumentError('قائمة التشغيل فارغة');
    }

    if (initialIndex < 0 || initialIndex >= items.length) {
      throw ArgumentError('رقم المقطع غير صحيح');
    }

    return _serialize(() async {
      _checkDisposed();

      if (_isLoadingPlaylist) {
        throw StateError('هناك قائمة تشغيل قيد التحميل');
      }

      _isLoadingPlaylist = true;

      try {
        final sources = items
            .map(_createAudioSource)
            .toList(growable: false);

        await _player.stop();

        await _player.setAudioSources(
          sources,
          initialIndex: initialIndex,
          initialPosition: initialPosition,
        );

        queue.add(List<MediaItem>.unmodifiable(items));

        _updateCurrentMediaItem(initialIndex);
        _broadcastState();

        if (autoPlay) {
          // لا ننتظر انتهاء التلاوة.
          unawaited(_startPlayback());
        }
      } finally {
        _isLoadingPlaylist = false;
      }
    });
  }

  Future<void> _startPlayback() async {
    if (_disposed) return;

    try {
      await _player.play();
    } catch (error) {
      _broadcastState();
    }
  }

  // --------------------------------------------------
  // إنشاء مصدر صوت
  // --------------------------------------------------

  AudioSource _createAudioSource(MediaItem item) {
    final id = item.id.trim();

    if (id.startsWith('asset:')) {
      final path = id.substring('asset:'.length).trim();

      if (path.isEmpty) {
        throw ArgumentError('مسار الملف الصوتي غير صحيح');
      }

      return AudioSource.asset(path, tag: item);
    }

    final uri = Uri.tryParse(id);

    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw ArgumentError('رابط الملف الصوتي غير صحيح: $id');
    }

    return AudioSource.uri(uri, tag: item);
  }

  // --------------------------------------------------
  // تشغيل الأذان ثم الدعاء
  // --------------------------------------------------

  Future<void> playPrayerAudio({
    required String adhanAssetPath,
    String? duaAssetPath,
    bool autoPlay = true,
  }) async {
    _checkDisposed();

    if (adhanAssetPath.trim().isEmpty) {
      throw ArgumentError('مسار ملف الأذان غير موجود');
    }

    final items = <MediaItem>[
      MediaItem(
        id: 'asset:${_normalizeAssetPath(adhanAssetPath)}',
        title: 'الأذان',
        artist: 'PRAYER AZAN',
        album: 'أوقات الصلاة',
        extras: const {'audio_type': 'adhan'},
      ),
    ];

    if (duaAssetPath != null && duaAssetPath.trim().isNotEmpty) {
      items.add(
        MediaItem(
          id: 'asset:${_normalizeAssetPath(duaAssetPath)}',
          title: 'دعاء الشيخ الشعراوي',
          artist: 'PRAYER AZAN',
          album: 'بعد الأذان',
          extras: const {'audio_type': 'dua'},
        ),
      );
    }

    await loadPlaylist(
      items: items,
      initialIndex: 0,
      autoPlay: autoPlay,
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
  // تحديث المقطع الحالي
  // --------------------------------------------------

  void _updateCurrentMediaItem(int? index) {
    if (_disposed) return;

    final items = queue.value;

    if (index == null || index < 0 || index >= items.length) {
      return;
    }

    mediaItem.add(items[index]);
    _broadcastState();
  }

  // --------------------------------------------------
  // تحديث حالة الصوت
  // --------------------------------------------------

  void _broadcastState() {
    if (_disposed) return;

    final playing = _player.playing;

    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          if (playing) MediaControl.pause else MediaControl.play,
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
  Future<void> play() async {
    _checkDisposed();
    await _player.play();
  }

  @override
  Future<void> pause() async {
    _checkDisposed();
    await _player.pause();
  }

  @override
  Future<void> stop() async {
    if (_disposed) return;

    await _serialize(() async {
      await _player.stop();
      await super.stop();
      _broadcastState();
    });
  }

  @override
  Future<void> seek(Duration position) async {
    _checkDisposed();
    await _player.seek(position);
  }

  @override
  Future<void> skipToNext() async {
    _checkDisposed();

    if (_player.hasNext) {
      await _player.seekToNext();
    }
  }

  @override
  Future<void> skipToPrevious() async {
    _checkDisposed();

    if (_player.hasPrevious) {
      await _player.seekToPrevious();
    }
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    _checkDisposed();

    if (index < 0 || index >= queue.value.length) {
      return;
    }

    await _player.seek(Duration.zero, index: index);
  }

  // --------------------------------------------------
  // إيقاف جميع الصوتيات
  // --------------------------------------------------

  Future<void> stopAllAudio() async {
    if (_disposed) return;

    await _serialize(() async {
      await _player.stop();
      await _player.clearAudioSources();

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

    await _serialize(() async {
      _disposed = true;

      await _indexSubscription?.cancel();
      await _eventSubscription?.cancel();
      await _playerStateSubscription?.cancel();

      await _player.dispose();
    });
  }

  @override
  Future<void> onTaskRemoved() async {
    await stop();
  }
}
