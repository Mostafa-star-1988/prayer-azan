
import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/adhan_voices.dart';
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

  static const String _voicePreferenceKey = AdhanVoices.preferenceKey;

  int _selectedVoice = 0;

  bool _isPlaying = false;
  bool _isLoading = true;
  bool _isStartingPreview = false;
  bool _isAdhanPreview = false;

  StreamSubscription<PlaybackState>? _playbackSubscription;
  StreamSubscription<MediaItem?>? _mediaItemSubscription;

  QuranAudioHandler get _handler => QuranAudioHandler.instance;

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
            savedIndex >= 0 && savedIndex < AdhanVoices.all.length
                ? savedIndex
                : 0;
        _isLoading = false;
      });
    } catch (error) {
      debugPrint('Adhan preferences error: $error');

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });
    }
  }

  void _listenToPlayback() {
    _mediaItemSubscription = _handler.mediaItem.listen((item) {
      if (!mounted) return;

      final audioType = item?.extras?['audio_type'];
      final isPreview = audioType == 'adhan_preview';

      setState(() {
        _isAdhanPreview = isPreview;
        _isPlaying = isPreview && _handler.player.playing;

        if (!isPreview) {
          _isPlaying = false;
          _isStartingPreview = false;
        }
      });
    });

    _playbackSubscription =
        _handler.playbackState.listen((state) {
      if (!mounted) return;

      final currentItem = _handler.mediaItem.value;
      final isPreview =
          currentItem?.extras?['audio_type'] == 'adhan_preview';
      final completed =
          state.processingState == AudioProcessingState.completed;

      setState(() {
        _isAdhanPreview = isPreview;
        _isPlaying = isPreview && state.playing && !completed;

        if (completed || !isPreview) {
          _isStartingPreview = false;
        }
      });
    });
  }

  Future<void> _saveSelectedVoice(int index) async {
    if (index < 0 || index >= AdhanVoices.all.length) return;

    setState(() {
      _selectedVoice = index;
    });

    try {
      final preferences = await SharedPreferences.getInstance();

      await preferences.setInt(
        _voicePreferenceKey,
        index,
      );
    } catch (error) {
      debugPrint('Save adhan voice error: $error');

      if (!mounted) return;

      _showMessage('تعذر حفظ اختيار المؤذن');
    }
  }

  Future<void> _playAdhanPreview() async {
    if (_isLoading || _isStartingPreview) return;

    setState(() {
      _isStartingPreview = true;
      _isPlaying = false;
    });

    try {
      final voice = AdhanVoices.atIndex(_selectedVoice);

      final item = MediaItem(
        id: 'asset:${voice.assetPath}',
        title: 'أذان ${voice.name}',
        artist: 'PRAYER AZAN',
        album: 'معاينة الأذان',
        extras: const {
          'audio_type': 'adhan_preview',
        },
      );

      // المشغل موحد مع القرآن والأذان والدعاء.
      // تحميل المعاينة يوقف الصوت السابق أولاً.
      await _handler.loadPlaylist(
        items: [item],
        initialIndex: 0,
        autoPlay: true,
      );

      if (!mounted) return;

      setState(() {
        _isAdhanPreview = true;
        _isPlaying = _handler.player.playing;
        _isStartingPreview = false;
      });
    } catch (error) {
      debugPrint('Adhan playback error: $error');

      if (!mounted) return;

      setState(() {
        _isAdhanPreview = false;
        _isPlaying = false;
        _isStartingPreview = false;
      });

      _showMessage('تعذر تشغيل الأذان. تحقق من ملف الصوت.');
    }
  }

  Future<void> _stopAudio() async {
    try {
      // Stop is intentionally idempotent: it must work even if the UI's
      // preview flag is briefly out of sync with the shared audio service.
      await _handler.stopAllAudio();

      if (!mounted) return;

      setState(() {
        _isPlaying = false;
        _isAdhanPreview = false;
        _isStartingPreview = false;
      });
    } catch (error) {
      debugPrint('Stop adhan preview error: $error');

      if (mounted) {
        _showMessage('تعذر إيقاف الأذان');
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  void dispose() {
    _playbackSubscription?.cancel();
    _mediaItemSubscription?.cancel();

    // لا نوقف المشغل عند مغادرة الشاشة.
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
          ...List.generate(AdhanVoices.all.length, (index) {
            final selected = _selectedVoice == index;

            return RadioListTile<int>(
              value: index,
              groupValue: _selectedVoice,
              activeColor: primaryPurple,
              contentPadding: EdgeInsets.zero,
              title: Text(
                AdhanVoices.all[index].name,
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
              onChanged: _isStartingPreview
                  ? null
                  : (value) {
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
    final busy = _isStartingPreview;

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
                onPressed: busy
                    ? null
                    : _isPlaying && _isAdhanPreview
                        ? _stopAudio
                        : _playAdhanPreview,
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryPurple,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor:
                      primaryPurple.withValues(alpha: 0.5),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 25,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(
                        _isPlaying && _isAdhanPreview
                            ? Icons.stop_rounded
                            : Icons.play_arrow_rounded,
                      ),
                label: Text(
                  busy
                      ? 'جارٍ التحميل'
                      : _isPlaying && _isAdhanPreview
                          ? 'إيقاف'
                          : 'تشغيل الأذان',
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
