
import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';

class QuranAudioHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  static late QuranAudioHandler instance;

  final AudioPlayer _player = AudioPlayer();

  StreamSubscription<PlaybackEvent>? _playbackSubscription;
  StreamSubscription<int?>? _indexSubscription;
  StreamSubscription<PlayerState>? _playerStateSubscription;

  bool _disposed = false;
  bool _isLoading = false;

  QuranAudioHandler() {
    _playbackSubscription = _player.playbackEventStream.listen(
      (_) => _broadcastState(),
      onError: (Object error, StackTrace stackTrace) {
        _broadcastState();
      },
    );

    _indexSubscription = _player.currentIndexStream.listen(
      _updateCurrentMediaItem,
    );

    _playerStateSubscription = _player.playerStateStream.listen(
      (_) => _broadcastState(),
      onError: (Object error, StackTrace stackTrace) {
        _broadcastState();
      },
    );
  }

  AudioPlayer get player => _player;

  bool get isDisposed => _disposed;

  bool get isPlaying => _player.playing;

  void _checkNotDisposed() {
    if (_disposed) {
      throw StateError(
        'QuranAudioHandler has already been disposed',
      );
    }
  }

  // =========================================================
  // AUDIO SOURCE
  // يدعم ملفات القرآن من الإنترنت وملفات الأذان من assets.
  // =========================================================

  AudioSource _createSource(MediaItem item) {
    final id = item.id.trim();

    if (id.startsWith('asset:')) {
      final assetPath = id.substring('asset:'.length).trim();

      if (assetPath.isEmpty) {
        throw FormatException('مسار الملف الصوتي فارغ');
      }

      return AudioSource.asset(
        assetPath,
        tag: item,
      );
    }

    final uri = Uri.tryParse(id);

    if (uri == null ||
        !uri.hasScheme ||
        (uri.scheme != 'https' && uri.scheme != 'http')) {
      throw FormatException(
        'رابط الملف الصوتي غير صالح: $id',
      );
    }

    return AudioSource.uri(
      uri,
      tag: item,
    );
  }

  // =========================================================
  // LOAD PLAYLIST
  // يستخدم لتشغيل القرآن الكريم.
  // =========================================================

  Future<void> loadPlaylist({
    required List<MediaItem> items,
    required int initialIndex,
    Duration initialPosition = Duration.zero,
    bool autoPlay = true,
  }) async {
    _checkNotDisposed();

    if (items.isEmpty) {
      throw ArgumentError('قائمة التشغيل فارغة');
    }

    if (initialIndex < 0 || initialIndex >= items.length) {
      throw RangeError.index(initialIndex, items);
    }

    if (initialPosition.isNegative) {
      throw ArgumentError('موضع التشغيل غير صحيح');
    }

    if (_isLoading) {
      throw StateError('يوجد تحميل صوتي جارٍ بالفعل');
    }

    _isLoading = true;

    try {
      final playlist = List<MediaItem>.unmodifiable(items);

      final sources = playlist.map(_createSource).toList();

      await _player.stop();

      queue.add(playlist);

      await _player.setAudioSources(
        sources,
        initialIndex: initialIndex,
        initialPosition: initialPosition,
      );

      await _updateCurrentMediaItem(initialIndex);

      _broadcastState();

      if (autoPlay) {
        await _playSafely();
      }
    } finally {
      _isLoading = false;
    }
  }

  // =========================================================
  // PRAYER AUDIO
  // الأذان أولاً ثم الدعاء بعد انتهائه.
  // كلاهما في قائمة واحدة، وبالتالي لا يتداخل الصوتان.
  // =========================================================

  Future<void> playPrayerAudio({
    required String adhanAssetPath,
    String? duaAssetPath,
    bool autoPlay = true,
  }) async {
    _checkNotDisposed();

    if (adhanAssetPath.trim().isEmpty) {
      throw ArgumentError('ملف الأذان غير محدد');
    }

    final items = <MediaItem>[
      MediaItem(
        id: 'asset:${adhanAssetPath.trim()}',
        title: 'الأذان',
        album: 'PRAYER AZAN',
        extras: const {
          'audioType': 'adhan',
        },
      ),
    ];

    if (duaAssetPath != null &&
        duaAssetPath.trim().isNotEmpty) {
      items.add(
        MediaItem(
          id: 'asset:${duaAssetPath.trim()}',
          title: 'دعاء بعد الأذان - الشيخ الشعراوي',
          album: 'PRAYER AZAN',
          extras: const {
            'audioType': 'post_adhan_dua',
          },
        ),
      );
    }

    await loadPlaylist(
      items: items,
      initialIndex: 0,
      initialPosition: Duration.zero,
      autoPlay: autoPlay,
    );
  }

  // =========================================================
  // STOP ALL AUDIO
  // =========================================================

  Future<void> stopAllAudio() async {
    _checkNotDisposed();
    await stop();
  }

  // =========================================================
  // SAFE PLAY
  // =========================================================

  Future<void> _playSafely() async {
    if (_disposed) return;

    try {
      await _player.play();
    } catch (error, stackTrace) {
      _broadcastState();
    }
  }

  // =========================================================
  // CURRENT MEDIA ITEM
  // =========================================================

  Future<void> _updateCurrentMediaItem(int? index) async {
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

  // =========================================================
  // PLAYBACK STATE
  // =========================================================

  void _broadcastState() {
    if (_disposed) return;

    final processingState = switch (_player.processingState) {
      ProcessingState.idle => AudioProcessingState.idle,
      ProcessingState.loading => AudioProcessingState.loading,
      ProcessingState.buffering => AudioProcessingState.buffering,
      ProcessingState.ready => AudioProcessingState.ready,
      ProcessingState.completed => AudioProcessingState.completed,
    };

    final controls = <MediaControl>[
      if (_player.hasPrevious)
        MediaControl.skipToPrevious,
      if (_player.playing)
        MediaControl.pause
      else
        MediaControl.play,
      if (_player.hasNext)
        MediaControl.skipToNext,
      MediaControl.stop,
    ];

    final compactCount =
        controls.length < 3 ? controls.length : 3;

    playbackState.add(
      PlaybackState(
        controls: controls,
        systemActions: const {
          MediaAction.seek,
        },
        androidCompactActionIndices: List.generate(
          compactCount,
          (index) => index,
        ),
        processingState: processingState,
        playing: _player.playing,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
        queueIndex: _player.currentIndex,
      ),
    );
  }

  // =========================================================
  // AUDIO SERVICE CONTROLS
  // =========================================================

  @override
  Future<void> play() async {
    _checkNotDisposed();
    await _player.play();
  }

  @override
  Future<void> pause() async {
    _checkNotDisposed();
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
    _checkNotDisposed();

    if (position.isNegative) return;

    await _player.seek(position);
  }

  @override
  Future<void> skipToNext() async {
    _checkNotDisposed();

    if (_player.hasNext) {
      await _player.seekToNext();
    }
  }

  @override
  Future<void> skipToPrevious() async {
    _checkNotDisposed();

    if (_player.hasPrevious) {
      await _player.seekToPrevious();
    }
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    _checkNotDisposed();

    if (index < 0 || index >= queue.value.length) {
      return;
    }

    await _player.seek(
      Duration.zero,
      index: index,
    );
  }

  // =========================================================
  // DISPOSE
  // =========================================================

  Future<void> disposePlayer() async {
    if (_disposed) return;

    _disposed = true;

    await _playbackSubscription?.cancel();
    await _indexSubscription?.cancel();
    await _playerStateSubscription?.cancel();

    await _player.dispose();
  }
}
