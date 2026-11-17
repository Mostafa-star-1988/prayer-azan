
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';

import '../services/audio_service.dart';

const Color _adhanGreen = Color(0xFF10533F);

class AdhanScreen extends StatefulWidget {
  const AdhanScreen({super.key});

  @override
  State<AdhanScreen> createState() => _AdhanScreenState();
}

class _AdhanScreenState extends State<AdhanScreen> {
  final AudioService audioService = AudioService();

  int selectedVoice = 0;
  bool isLoading = false;
  bool isChangingVolume = false;

  double volume = 1.0;

  PlayerState playerState = PlayerState.stopped;

  StreamSubscription<void>? completionSubscription;
  StreamSubscription<PlayerState>? stateSubscription;

  bool get isPlaying => playerState == PlayerState.playing;

  bool get isPaused => playerState == PlayerState.paused;

  @override
  void initState() {
    super.initState();

    playerState = audioService.playerState;

    completionSubscription =
        audioService.onPlayerComplete.listen((_) {
      if (!mounted) return;

      setState(() {
        playerState = PlayerState.stopped;
      });
    });

    stateSubscription =
        audioService.onPlayerStateChanged.listen((state) {
      if (!mounted) return;

      setState(() {
        playerState = state;
      });
    });
  }

  // تشغيل الأذان.
  Future<void> playAdhan() async {
    if (isLoading || isChangingVolume) return;

    setState(() {
      isLoading = true;
    });

    try {
      // تطبيق مستوى الصوت قبل بدء التشغيل.
      await audioService.setVolume(volume);

      await audioService.playAdhan(selectedVoice);
    } catch (error) {
      if (mounted) {
        _showMessage('تعذر تشغيل الأذان: $error');
      }
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  // إيقاف مؤقت.
  Future<void> pauseAdhan() async {
    if (isLoading) return;

    try {
      await audioService.pause();
    } catch (error) {
      if (mounted) {
        _showMessage('تعذر إيقاف الأذان مؤقتًا: $error');
      }
    }
  }

  // استكمال التشغيل.
  Future<void> resumeAdhan() async {
    if (isLoading) return;

    try {
      await audioService.resume();
    } catch (error) {
      if (mounted) {
        _showMessage('تعذر استكمال الأذان: $error');
      }
    }
  }

  // إيقاف الأذان بالكامل.
  Future<void> stopAdhan() async {
    if (isLoading) return;

    try {
      await audioService.stop();

      if (!mounted) return;

      setState(() {
        playerState = PlayerState.stopped;
      });
    } catch (error) {
      if (mounted) {
        _showMessage('تعذر إيقاف الأذان: $error');
      }
    }
  }

  // تغيير صوت المؤذن.
  void changeVoice(int? value) {
    if (value == null ||
        isLoading ||
        isPlaying ||
        isPaused) {
      return;
    }

    if (value < 0 ||
        value >= AudioService.adhanVoices.length) {
      return;
    }

    setState(() {
      selectedVoice = value;
    });
  }

  // تغيير مستوى الصوت.
  Future<void> changeVolume(double value) async {
    if (!mounted || isChangingVolume) return;

    setState(() {
      volume = value;
      isChangingVolume = true;
    });

    try {
      await audioService.setVolume(value);
    } catch (error) {
      if (mounted) {
        _showMessage('تعذر تغيير مستوى الصوت.');
      }
    } finally {
      if (mounted) {
        setState(() {
          isChangingVolume = false;
        });
      }
    }
  }

  // عرض رسالة للمستخدم.
  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  // إغلاق مشغل الصوت بأمان.
  Future<void> _disposeAudioService() async {
    try {
      await audioService.dispose();
    } catch (error) {
      debugPrint('Audio disposal error: $error');
    }
  }

  @override
  void dispose() {
    completionSubscription?.cancel();
    stateSubscription?.cancel();

    // هذه الشاشة تملك نسخة مستقلة من AudioService.
    // عند تحويل الخدمة إلى خدمة مشتركة للتشغيل التلقائي،
    // يجب نقل مسؤولية التخلص منها إلى مستوى التطبيق.
    unawaited(_disposeAudioService());

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final voices = AudioService.adhanVoices;

    return Scaffold(
      appBar: AppBar(
        title: const Text('الأذان'),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const SizedBox(height: 15),

          const Icon(
            Icons.mosque,
            size: 95,
            color: _adhanGreen,
          ),

          const SizedBox(height: 20),

          const Text(
            'الأذان بأصوات المؤذنين',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: _adhanGreen,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            voices[selectedVoice]['name']!,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 17,
              color: Colors.black54,
            ),
          ),

          const SizedBox(height: 25),

          const Text(
            'اختر صوت المؤذن',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 10),

          ...List.generate(voices.length, (index) {
            return Card(
              child: RadioListTile<int>(
                value: index,
                groupValue: selectedVoice,
                title: Text(voices[index]['name']!),
                activeColor: _adhanGreen,
                onChanged:
                    (isPlaying || isPaused || isLoading)
                        ? null
                        : changeVoice,
              ),
            );
          }),

          const SizedBox(height: 20),

          const Text(
            'مستوى الصوت',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),

          Row(
            children: [
              const Icon(Icons.volume_down),
              Expanded(
                child: Slider(
                  value: volume,
                  min: 0,
                  max: 1,
                  activeColor: _adhanGreen,
                  onChanged: changeVolume,
                ),
              ),
              const Icon(Icons.volume_up),
            ],
          ),

          Center(
            child: Text(
              '${(volume * 100).round()}%',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),

          const SizedBox(height: 15),

          Center(
            child: Text(
              isLoading
                  ? 'جارٍ تحميل الأذان...'
                  : isPlaying
                      ? 'الأذان يعمل الآن'
                      : isPaused
                          ? 'الأذان متوقف مؤقتًا'
                          : 'جاهز للتشغيل',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),

          const SizedBox(height: 20),

          if (isLoading)
            const Center(
              child: CircularProgressIndicator(
                color: _adhanGreen,
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: isPlaying
                        ? pauseAdhan
                        : isPaused
                            ? resumeAdhan
                            : playAdhan,
                    icon: Icon(
                      isPlaying
                          ? Icons.pause
                          : Icons.play_arrow,
                    ),
                    label: Text(
                      isPlaying
                          ? 'إيقاف مؤقت'
                          : isPaused
                              ? 'استكمال'
                              : 'تشغيل الأذان',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _adhanGreen,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 55),
                    ),
                  ),
                ),

                const SizedBox(width: 10),

                IconButton.filled(
                  onPressed: stopAdhan,
                  icon: const Icon(Icons.stop),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(55, 55),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
