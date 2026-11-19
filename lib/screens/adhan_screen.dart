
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

  static const String _duaAssetPath =
      'assets/audio/dua_shaarawy.mp3';

  // أول صوتين كما كانا سابقاً للحفاظ على الاختيار المحفوظ.
  static const List<Map<String, String>> _voices = [
    {
      'name': 'محمد رفعت - الأول',
      'file': 'assets/audio/adhan_mohamed_refaat1.mp3',
    },
    {
      'name': 'محمد رفعت - الثاني',
      'file': 'assets/audio/adhan_mohamed_refaat2.mp3',
    },
    {
      'name': 'عبد الباسط - Abed Albase6',
      'file': 'assets/audio/adhan_Abed Albase6.mp3',
    },
    {
      'name': 'أحمد نعينع - Ahmad Nuyne3',
      'file': 'assets/audio/adhan_Ahmad Nuyne3.mp3',
    },
    {
      'name': 'أذان الفجر - Malek Chebae',
      'file': 'assets/audio/adhan_Al-fajer - Malek chebae.mp3',
    },
    {
      'name': 'غازي السعدوني',
      'file': "assets/audio/adhan_Ghazi A-Sa'adoni.mp3",
    },
    {
      'name': 'حمد دغريري',
      'file': 'assets/audio/adhan_Hamad Deghreri.mp3',
    },
    {
      'name': 'حمدان المالكي',
      'file': 'assets/audio/adhan_Hamdan Almalki.mp3',
    },
    {
      'name': 'إبراهيم الأركاني',
      'file': 'assets/audio/adhan_Ibrahim Al-Arkani.mp3',
    },
    {
      'name': 'ماجد الحمثاني',
      'file': 'assets/audio/adhan_Majed Al-hamathani.mp3',
    },
    {
      'name': 'أذان مكة',
      'file': 'assets/audio/adhan_Makkah.mp3',
    },
    {
      'name': 'منصور الزهراني',
      'file': 'assets/audio/adhan_Mansoor Az-Zahrani.mp3',
    },
    {
      'name': 'مشاري العفاسي',
      'file': 'assets/audio/adhan_Mishary Alafasi.mp3',
    },
    {
      'name': 'محمد المنشاوي',
      'file': 'assets/audio/adhan_Mohammad Almenshawy.mp3',
    },
    {
      'name': 'ناصر القطامي',
      'file': 'assets/audio/adhan_Nasser Alqatami.mp3',
    },
    {
      'name': 'صهيب خطبة',
      'file': 'assets/audio/adhan_Suhaib Khatba.mp3',
    },
  ];

  int _selectedVoice = 0;

  bool _isPlaying = false;
  bool _isLoading = true;
  bool _isStartingPreview = false;
  bool _isPreviewAudio = false;

  int? _activeVoiceIndex;
  int? _loadingVoiceIndex;

  String _previewType = '';

  StreamSubscription<PlaybackState>? _playbackSubscription;
  StreamSubscription<MediaItem?>? _mediaItemSubscription;

  QuranAudioHandler get _handler => QuranAudioHandler.instance;

  @override
  void initState() {
    super.initState();

    _loadPreferences();
    _listenToPlayback();
  }

  // --------------------------------------------------
  // تحميل الصوت المحفوظ
  // --------------------------------------------------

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

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });
    }
  }

  // --------------------------------------------------
  // متابعة حالة مشغل الصوت الموحد
  // --------------------------------------------------

  void _listenToPlayback() {
    _mediaItemSubscription = _handler.mediaItem.listen((item) {
      if (!mounted) return;

      final audioType = item?.extras?['audio_type'];
      final voiceIndexValue = item?.extras?['voice_index'];

      final isPreview =
          audioType == 'adhan_preview' ||
          audioType == 'dua_preview';

      setState(() {
        _isPreviewAudio = isPreview;

        if (!isPreview) {
          _isPlaying = false;
          _isStartingPreview = false;
          _activeVoiceIndex = null;
          _loadingVoiceIndex = null;
          _previewType = '';
        } else {
          _previewType = audioType.toString();
          _activeVoiceIndex =
              voiceIndexValue is int ? voiceIndexValue : null;
        }
      });
    });

    _playbackSubscription =
        _handler.playbackState.listen((state) {
      if (!mounted || !_isPreviewAudio) return;

      final completed =
          state.processingState ==
              AudioProcessingState.completed;

      setState(() {
        _isPlaying = state.playing && !completed;

        if (completed) {
          _isStartingPreview = false;
          _activeVoiceIndex = null;
          _loadingVoiceIndex = null;
        }
      });
    });
  }

  // --------------------------------------------------
  // حفظ اختيار المؤذن
  // --------------------------------------------------

  Future<void> _saveSelectedVoice(int index) async {
    if (index < 0 || index >= _voices.length) return;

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

  // --------------------------------------------------
  // تشغيل صوت من قائمة المؤذنين
  // --------------------------------------------------

  Future<void> _playPreview({
    required String assetPath,
    required String title,
    required String audioType,
    int? voiceIndex,
  }) async {
    if (_isLoading || _isStartingPreview) return;

    setState(() {
      _isStartingPreview = true;
      _isPlaying = false;
      _loadingVoiceIndex = voiceIndex;
    });

    try {
      final item = MediaItem(
        id: 'asset:$assetPath',
        title: title,
        artist: 'PRAYER AZAN',
        album: audioType == 'dua_preview'
            ? 'دعاء بعد الأذان'
            : 'الأذان',
        extras: {
          'audio_type': audioType,
          if (voiceIndex != null) 'voice_index': voiceIndex,
        },
      );

      // نستخدم نفس مشغل القرآن والأذان والدعاء.
      // تشغيل صوت جديد يستبدل الصوت السابق تلقائياً.
      await _handler.loadPlaylist(
        items: [item],
        initialIndex: 0,
        autoPlay: true,
      );

      if (!mounted) return;

      setState(() {
        _isPreviewAudio = true;
        _previewType = audioType;
        _activeVoiceIndex = voiceIndex;
        _loadingVoiceIndex = null;
        _isStartingPreview = false;
        _isPlaying = true;
      });
    } catch (error) {
      debugPrint('Audio playback error: $error');

      if (!mounted) return;

      setState(() {
        _isPreviewAudio = false;
        _isPlaying = false;
        _isStartingPreview = false;
        _activeVoiceIndex = null;
        _loadingVoiceIndex = null;
        _previewType = '';
      });

      _showMessage(
        'تعذر تشغيل الملف الصوتي. تأكد من وجود الملف في assets/audio.',
      );
    }
  }

  // --------------------------------------------------
  // تشغيل أو إيقاف صوت المؤذن من نفس السطر
  // --------------------------------------------------

  Future<void> _toggleVoicePreview(int index) async {
    if (index < 0 || index >= _voices.length || _isStartingPreview) {
      return;
    }

    if (_activeVoiceIndex == index &&
        _previewType == 'adhan_preview' &&
        _isPlaying) {
      await _stopAudio();
      return;
    }

    final voice = _voices[index];

    await _playPreview(
      assetPath: voice['file']!,
      title: 'أذان ${voice['name']}',
      audioType: 'adhan_preview',
      voiceIndex: index,
    );
  }

  // --------------------------------------------------
  // تشغيل دعاء الشيخ الشعراوي
  // --------------------------------------------------

  Future<void> _playDuaPreview() async {
    await _playPreview(
      assetPath: _duaAssetPath,
      title: 'دعاء الشيخ الشعراوي',
      audioType: 'dua_preview',
    );
  }

  // --------------------------------------------------
  // إيقاف الصوت
  // --------------------------------------------------

  Future<void> _stopAudio() async {
    if (!_isPreviewAudio) return;

    try {
      await _handler.stopAllAudio();

      if (!mounted) return;

      setState(() {
        _isPlaying = false;
        _isPreviewAudio = false;
        _isStartingPreview = false;
        _activeVoiceIndex = null;
        _loadingVoiceIndex = null;
        _previewType = '';
      });
    } catch (error) {
      debugPrint('Stop preview error: $error');

      if (mounted) {
        _showMessage('تعذر إيقاف الصوت');
      }
    }
  }

  // --------------------------------------------------
  // الرسائل
  // --------------------------------------------------

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // --------------------------------------------------
  // إغلاق الشاشة
  // --------------------------------------------------

  @override
  void dispose() {
    _playbackSubscription?.cancel();
    _mediaItemSubscription?.cancel();

    // لا نوقف المشغل عند مغادرة الشاشة.
    super.dispose();
  }

  // --------------------------------------------------
  // الواجهة
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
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
                    const SizedBox(height: 20),
                    _buildDuaSection(),
                    const SizedBox(height: 20),
                    _buildInformation(),
                  ],
                ),
              ),
      ),
    );
  }

  // --------------------------------------------------
  // رأس الشاشة
  // --------------------------------------------------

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

  // --------------------------------------------------
  // قائمة أصوات المؤذنين
  // --------------------------------------------------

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
          const SizedBox(height: 8),
          Text(
            '${_voices.length} صوتاً متاحاً',
            style: const TextStyle(
              color: Colors.black54,
              fontSize: 12,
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
              dense: true,
              title: Text(
                _voices[index]['name']!,
                style: TextStyle(
                  color: primaryPurple,
                  fontWeight:
                      selected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
              secondary: IconButton(
                tooltip: _loadingVoiceIndex == index
                    ? 'جارٍ تحميل الأذان'
                    : (_activeVoiceIndex == index &&
                            _previewType == 'adhan_preview' &&
                            _isPlaying)
                        ? 'إيقاف الأذان'
                        : 'استماع للأذان',
                onPressed: _isStartingPreview
                    ? null
                    : () => _toggleVoicePreview(index),
                icon: _loadingVoiceIndex == index
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: primaryPurple,
                        ),
                      )
                    : Icon(
                        _activeVoiceIndex == index &&
                                _previewType == 'adhan_preview' &&
                                _isPlaying
                            ? Icons.stop_circle_rounded
                            : Icons.play_circle_fill_rounded,
                        color: _activeVoiceIndex == index &&
                                _previewType == 'adhan_preview' &&
                                _isPlaying
                            ? Colors.redAccent
                            : (selected ? accentGold : primaryPurple),
                        size: 30,
                      ),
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

  // --------------------------------------------------
  // دعاء الشيخ الشعراوي
  // --------------------------------------------------

  Widget _buildDuaSection() {
    final playingDua =
        _isPlaying && _previewType == 'dua_preview';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFF3EBD9),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: accentGold,
        ),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.volunteer_activism_rounded,
            color: primaryPurple,
            size: 35,
          ),
          const SizedBox(height: 10),
          const Text(
            'دعاء الشيخ الشعراوي',
            style: TextStyle(
              color: primaryPurple,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'معاينة ملف الدعاء بعد الأذان',
            style: TextStyle(
              color: Colors.black54,
            ),
          ),
          const SizedBox(height: 15),
          ElevatedButton.icon(
            onPressed: _isStartingPreview
                ? null
                : playingDua
                    ? _stopAudio
                    : _playDuaPreview,
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryPurple,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(
                horizontal: 22,
                vertical: 13,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: Icon(
              playingDua
                  ? Icons.stop_rounded
                  : Icons.play_arrow_rounded,
            ),
            label: Text(
              playingDua
                  ? 'إيقاف الدعاء'
                  : 'تشغيل الدعاء',
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // معلومات
  // --------------------------------------------------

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
              'في تشغيل الأذان وقت الصلاة. ويمكنك الاستماع '
              'إلى كل صوت من الزر الموجود بجانبه، كما يمكنك '
              'معاينة دعاء الشيخ الشعراوي بشكل منفصل.',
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
