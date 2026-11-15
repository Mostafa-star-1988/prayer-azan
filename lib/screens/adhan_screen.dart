
import 'dart:async';

import 'package:flutter/material.dart';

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
  bool isPlaying = false;

  StreamSubscription<void>? completionSubscription;

  @override
  void initState() {
    super.initState();

    completionSubscription =
        audioService.player.onPlayerComplete.listen((_) {
      if (!mounted) return;

      setState(() {
        isPlaying = false;
      });
    });
  }

  Future<void> playAdhan() async {
    try {
      await audioService.playAdhan(selectedVoice);

      if (!mounted) return;

      setState(() {
        isPlaying = true;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isPlaying = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذر تشغيل الأذان: $e'),
        ),
      );
    }
  }

  Future<void> stopAdhan() async {
    await audioService.stop();

    if (!mounted) return;

    setState(() {
      isPlaying = false;
    });
  }

  @override
  void dispose() {
    completionSubscription?.cancel();
    audioService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final voices = AudioService.adhanVoices;

    return Scaffold(
      appBar: AppBar(
        title: const Text('الأذان'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Icon(
            Icons.mosque,
            size: 90,
            color: _adhanGreen,
          ),
          const SizedBox(height: 15),
          const Text(
            'اختر صوت الأذان',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 20),

          ...List.generate(voices.length, (index) {
            return Card(
              child: RadioListTile<int>(
                value: index,
                groupValue: selectedVoice,
                title: Text(voices[index]['name']!),
                activeColor: _adhanGreen,
                onChanged: (value) async {
                  if (value == null) return;

                  await stopAdhan();

                  if (!mounted) return;

                  setState(() {
                    selectedVoice = value;
                  });
                },
              ),
            );
          }),

          const SizedBox(height: 20),

          ElevatedButton.icon(
            onPressed: isPlaying ? stopAdhan : playAdhan,
            icon: Icon(
              isPlaying ? Icons.stop : Icons.play_arrow,
            ),
            label: Text(
              isPlaying ? 'إيقاف الأذان' : 'تشغيل الأذان',
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: _adhanGreen,
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 55),
            ),
          ),
        ],
      ),
    );
  }
}
