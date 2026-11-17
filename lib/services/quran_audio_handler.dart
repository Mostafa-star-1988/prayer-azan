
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

  AudioPlayer get player => _player;

  QuranAudioHandler() {
    _indexSubscription =
        _player.currentIndexStream.listen(
      _updateCurrentMediaItem,
    );

    _eventSubscription =
        _player.playbackEventStream.listen(
      (_) => _broadcastState(),
      onError: (Object error, StackTrace stackTrace) {
        _broadcastState();
      },
    );

    _playerStateSubscription =
        _player.playerStateStream.listen(
      (_) => _broadcastState(),
    );
  }

  // --------------------------------------------------
  // تحميل قائمة تشغيل القرآن أو الصوتيات
  // --------------------------------------------------

  Future<void> loadPlaylist({
    required List<MediaItem> items,
    required int initialIndex,
    Duration initialPosition = Duration.zero,
    bool autoPlay = true,
  }) async {
    _checkDisposed();

    if (items.isEmpty) {
      throw ArgumentError('قائمة التشغيل فارغة');
    }

    if (initialIndex < 0 || initialIndex >= items.length) {
      throw ArgumentError('رقم المقطع غير صحيح');
    }

    if (_isLoadingPlaylist) {
      throw StateError('هناك قائمة تشغيل أخرى قيد التحميل');
    }

    _isLoadingPlaylist = true;

    try {
      final sources = items
          .map(_createAudioSource)
          .toList(growable: false);

      // إيقاف أي صوت سابق قبل تحميل القائمة الجديدة.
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
        await _player.play();
      }
    } catch (error) {
      await _clearPlaylistAfterError();
      rethrow;
    } finally {
      _isLoadingPlaylist = false;
    }
  }

  // --------------------------------------------------
  // إنشاء مصدر صوت محلي أو عبر الإنترنت
  // --------------------------------------------------

  AudioSource _createAudioSource(MediaItem item) {
    final id = item.id.trim();

    if (id.startsWith('asset:')) {
      final assetPath = id.substring('asset:'.length).trim();

      if (assetPath.isEmpty) {
        throw ArgumentError('مسار الملف الصوتي غير صحيح');
      }

      return AudioSource.asset(
        assetPath,
        tag: item,
      );
    }

    final uri = Uri.tryParse(id);

    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw ArgumentError('رابط الملف الصوتي غير صحيح: $id');
    }

    return AudioSource.uri(
      uri,
      tag: item,
    );
  }

  // --------------------------------------------------
  // تشغيل الأذان ثم دعاء الشيخ الشعراوي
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

    final adhanPath =
        _normalizeAssetPath(adhanAssetPath);

    final items = <MediaItem>[
      MediaItem(
        id: 'asset:$adhanPath',
        title: 'الأذان',
        artist: 'PRAYER AZAN',
        album: 'أوقات الصلاة',
        extras: const {
          'audio_type': 'adhan',
        },
      ),
    ];

    if (duaAssetPath != null &&
        duaAssetPath.trim().isNotEmpty) {
      final duaPath =
          _normalizeAssetPath(duaAssetPath);

      items.add(
        MediaItem(
          id: 'asset:$duaPath',
          title: 'دعاء الشيخ الشعراوي',
          artist: 'PRAYER AZAN',
          album: 'بعد الأذان',
          extras: const {
            'audio_type': 'dua',
          },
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
    var cleaned = path.trim().replaceAll('\\', '/');

    cleaned = cleaned.replaceFirst(
      RegExp(r'^/+'),
      '',
    );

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

    if (index == null ||
        index < 0 ||
        index >= items.length) {
      return;
    }

    mediaItem.add(items[index]);
    _broadcastState();
  }

  // --------------------------------------------------
  // تحديث حالة المشغل
  // --------------------------------------------------

  void _broadcastState() {
    if (_disposed) return;

    final playing = _player.playing;

    final controls = <MediaControl>[
      MediaControl.skipToPrevious,
      if (playing)
        MediaControl.pause
      else
        MediaControl.play,
      MediaControl.stop,
      MediaControl.skipToNext,
    ];

    playbackState.add(
      PlaybackState(
        controls: controls,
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

  // --------------------------------------------------
  // تحويل حالة just_audio إلى audio_service
  // --------------------------------------------------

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
  // أوامر التشغيل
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

    await _player.stop();

    await super.stop();

    _broadcastState();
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

    final items = queue.value;

    if (index < 0 || index >= items.length) {
      return;
    }

    await _player.seek(
      Duration.zero,
      index: index,
    );
  }

  // --------------------------------------------------
  // إيقاف جميع الصوتيات ومسح قائمة التشغيل
  // --------------------------------------------------

  Future<void> stopAllAudio() async {
    if (_disposed) return;

    await _player.stop();
    await _player.clearAudioSources();

    queue.add(const <MediaItem>[]);
    mediaItem.add(null);

    _broadcastState();
  }

  // --------------------------------------------------
  // تنظيف القائمة بعد حدوث خطأ
  // --------------------------------------------------

  Future<void> _clearPlaylistAfterError() async {
    try {
      await _player.stop();
      await _player.clearAudioSources();

      queue.add(const <MediaItem>[]);
      mediaItem.add(null);

      _broadcastState();
    } catch (error) {
      // الاحتفاظ بالخطأ الأصلي الذي أدى إلى فشل التحميل.
    }
  }

  // --------------------------------------------------
  // فحص حالة الخدمة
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

    _disposed = true;

    await _indexSubscription?.cancel();
    await _eventSubscription?.cancel();
    await _playerStateSubscription?.cancel();

    await _player.dispose();
  }

  // --------------------------------------------------
  // عند إزالة التطبيق من قائمة المهام
  // --------------------------------------------------

  @override
  Future<void> onTaskRemoved() async {
    await stop();
  }
}
