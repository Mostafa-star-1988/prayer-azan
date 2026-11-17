import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';

import 'quran_audio_handler.dart';

/// شريط تحكم عام يظهر أسفل التطبيق عند وجود مقطع صوتي محمّل.
class GlobalAudioControls extends StatefulWidget {
  const GlobalAudioControls({super.key});

  @override
  State<GlobalAudioControls> createState() => _GlobalAudioControlsState();
}

class _GlobalAudioControlsState extends State<GlobalAudioControls> {
  StreamSubscription<MediaItem?>? _mediaSubscription;
  StreamSubscription<PlaybackState>? _playbackSubscription;

  MediaItem? _item;
  bool _playing = false;
  bool _busy = false;

  QuranAudioHandler get _handler => QuranAudioHandler.instance;

  @override
  void initState() {
    super.initState();
    _item = _handler.mediaItem.value;
    _playing = _handler.playbackState.value.playing;

    _mediaSubscription = _handler.mediaItem.listen((item) {
      if (!mounted) return;
      setState(() => _item = item);
    });

    _playbackSubscription = _handler.playbackState.listen((state) {
      if (!mounted) return;
      setState(() => _playing = state.playing);
    });
  }

  Future<void> _togglePlayback() async {
    if (_busy || _item == null) return;
    setState(() => _busy = true);
    try {
      if (_playing) {
        await _handler.pause();
      } else {
        await _handler.play();
      }
    } catch (error) {
      debugPrint('Global audio playback control error: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _stop() async {
    if (_busy || _item == null) return;
    setState(() => _busy = true);
    try {
      await _handler.stopAllAudio();
    } catch (error) {
      debugPrint('Global audio stop error: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _mediaSubscription?.cancel();
    _playbackSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = _item;
    if (item == null) return const SizedBox.shrink();

    final title = item.title.trim().isEmpty ? 'الصوت قيد التشغيل' : item.title;

    return Material(
      color: const Color(0xFF3A2543),
      elevation: 12,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 10, 8),
          child: Row(
            children: [
              const Icon(Icons.graphic_eq_rounded, color: Color(0xFFE5C891)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                tooltip: _playing ? 'إيقاف مؤقت' : 'استئناف التشغيل',
                onPressed: _busy ? null : _togglePlayback,
                color: const Color(0xFFE5C891),
                icon: Icon(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
              ),
              IconButton(
                tooltip: 'إيقاف الصوت نهائياً',
                onPressed: _busy ? null : _stop,
                color: Colors.white,
                icon: const Icon(Icons.stop_circle_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
