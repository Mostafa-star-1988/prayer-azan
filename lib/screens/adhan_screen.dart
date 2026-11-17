import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/quran_audio_handler.dart';

class AdhanScreen extends StatefulWidget {
  const AdhanScreen({super.key});

  @override
  State<AdhanScreen> createState() => _AdhanScreenState();
}

class _AdhanScreenState extends State<AdhanScreen> {
  static const Color primaryPurple = Color(0xFF3A2543);
  static const Color lightPurple = Color(0xFF523559);
  static const Color accentGold = Color(0xFFE5C891);
  static const Color backgroundIvory = Color(0xFFF8F5EF);

  static const String _voicePreferenceKey = 'adhan_voice_index';

  static const List<Map<String, String>> _voices = [
    {
      'name': 'محمد رفعت - الأول',
      'file': 'assets/audio/adhan_mohamed_refaat1.mp3',
    },
    {
      'name': 'محمد رفعت - الثاني',
      'file': 'assets/audio/adhan_mohamed_refaat2.mp3',
    },
  ];

  int _selectedVoice = 0;
  bool _isPlaying = false;
  bool _isLoading = true;

  StreamSubscription<PlaybackState>? _playbackSubscription;

  @override
  void initState() {
    super.initState();

    _loadPreferences();
    _listenToPlayback();
  }

  Future<void> _loadPreferences() async {
    try {
      final preferences = await SharedPreferences.getInstance();

      final savedIndex =
          preferences.getInt(_voicePreferenceKey) ?? 0;

      if (!mounted) return;

      setState(() {
        _selectedVoice =
            savedIndex >= 0 && savedIndex < _voices.length
                ? savedIndex
                : 0;
        _isLoading = false;
      });
    } catch (error) {
      debugPrint('Adhan preferences error: $error');

      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _listenToPlayback() {
    _playbackSubscription =
        QuranAudioHandler.instance.playbackState.listen((state) {
      if (!mounted) return;

      final completed =
          state.processingState == AudioProcessingState.completed;

      setState(() {
        _isPlaying = state.playing && !completed;
      });
    });
  }

  Future<void> _saveSelectedVoice(int index) async {
    if (index < 0 || index >= _voices.length) return;

    setState(() {
      _selectedVoice = index;
    });

    final preferences = await SharedPreferences.getInstance();

    await preferences.setInt(
      _voicePreferenceKey,
      index,
    );
  }

  Future<void> _playAdhanPreview() async {
    if (_isLoading) return;

    try {
      final voice = _voices[_selectedVoice];

      setState(() {
        _isPlaying = true;
      });

      final item = MediaItem(
        id: 'asset:${voice['file']}',
        title: 'أذان ${voice['name']}',
        artist: 'PRAYER AZAN',
        album: 'معاينة الأذان',
        extras: const {
          'audio_type': 'adhan_preview',
        },
      );

      // استخدام المشغل الموحد يوقف صوت القرآن السابق
      // قبل بدء معاينة الأذان.
      await QuranAudioHandler.instance.loadPlaylist(
        items: [item],
        initialIndex: 0,
        autoPlay: true,
      );
    } catch (error) {
      debugPrint('Adhan playback error: $error');

      if (!mounted) return;

      setState(() {
        _isPlaying = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذر تشغيل الأذان. تحقق من ملف الصوت.'),
        ),
      );
    }
  }

  Future<void> _stopAudio() async {
    try {
      await QuranAudioHandler.instance.stopAllAudio();

      if (!mounted) return;

      setState(() {
        _isPlaying = false;
      });
    } catch (error) {
      debugPrint('Stop audio error: $error');
    }
  }

  @override
  void dispose() {
    _playbackSubscription?.cancel();

    // لا نوقف المشغل هنا حتى لا يتوقف صوت مستمر
    // لمجرد مغادرة الشاشة.
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundIvory,
      appBar: AppBar(
        title: const Text(
          'إعدادات الأذان',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: primaryPurple,
        foregroundColor: Colors.white,
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(
                color: primaryPurple,
              ),
            )
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  _buildHeader(),
                  const SizedBox(height: 24),
                  _buildVoiceSelection(),
                  const SizedBox(height: 24),
                  _buildPlaybackControls(),
                  const SizedBox(height: 20),
                  _buildInformation(),
                ],
              ),
            ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            primaryPurple,
            lightPurple,
          ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: const Column(
        children: [
          Icon(
            Icons.mosque_rounded,
            color: accentGold,
            size: 48,
          ),
          SizedBox(height: 12),
          Text(
            'الأذان',
            style: TextStyle(
              color: Colors.white,
              fontSize: 23,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'اختر صوت المؤذن المفضل لديك',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white70,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVoiceSelection() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: accentGold.withValues(alpha: 0.65),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'أصوات المؤذنين',
            style: TextStyle(
              color: primaryPurple,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          ...List.generate(_voices.length, (index) {
            final selected = _selectedVoice == index;

            return RadioListTile<int>(
              value: index,
              groupValue: _selectedVoice,
              activeColor: primaryPurple,
              contentPadding: EdgeInsets.zero,
              title: Text(
                _voices[index]['name']!,
                style: TextStyle(
                  color: primaryPurple,
                  fontWeight:
                      selected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
              secondary: Icon(
                Icons.volume_up_rounded,
                color: selected ? accentGold : Colors.grey,
              ),
              onChanged: (value) {
                if (value != null) {
                  _saveSelectedVoice(value);
                }
              },
            );
          }),
        ],
      ),
    );
  }

  Widget _buildPlaybackControls() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          const Text(
            'معاينة صوت الأذان',
            style: TextStyle(
              color: primaryPurple,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ElevatedButton.icon(
                onPressed:
                    _isPlaying ? _stopAudio : _playAdhanPreview,
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryPurple,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 25,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: Icon(
                  _isPlaying
                      ? Icons.stop_rounded
                      : Icons.play_arrow_rounded,
                ),
                label: Text(
                  _isPlaying ? 'إيقاف' : 'تشغيل الأذان',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInformation() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: accentGold.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: primaryPurple,
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'يتم حفظ صوت المؤذن المختار لاستخدامه '
              'في إعدادات الأذان القادمة.',
              style: TextStyle(
                color: primaryPurple,
                height: 1.6,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
