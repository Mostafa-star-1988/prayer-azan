import 'package:flutter/foundation.dart';
import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/android_adhan_scheduler.dart';
import '../services/android_adhan_service.dart';
import '../services/settings_service.dart';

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

  final AudioPlayer _previewPlayer = AudioPlayer();

  StreamSubscription<void>? _previewCompleteSubscription;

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
      'name': 'عبد الباسط - Abed Albase',
      'file': 'assets/audio/adhan_Abed Albase.mp3',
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

  @override
  void initState() {
    super.initState();

    _loadPreferences();

    _previewCompleteSubscription =
        _previewPlayer.onPlayerComplete.listen((_) {
      if (!mounted) return;

      setState(() {
        _isPlaying = false;
        _isPreviewAudio = false;
        _isStartingPreview = false;
        _activeVoiceIndex = null;
        _loadingVoiceIndex = null;
        _previewType = '';
      });
    });
  }

  // تحميل الصوت المحفوظ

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

  // حفظ اختيار المؤذن وتحديث منبهات Android

  Future<void> _saveSelectedVoice(int index) async {
    if (index < 0 || index >= _voices.length) return;

    setState(() {
      _selectedVoice = index;
    });

    try {
      final preferences = await SharedPreferences.getInstance();

      final saved = await preferences.setInt(
        _voicePreferenceKey,
        index,
      );

      if (!saved) {
        throw Exception('Could not save selected adhan voice.');
      }

      // تحديث المنبهات حتى تستخدم الصوت الجديد.
      if (defaultTargetPlatform == TargetPlatform.android) {
        try {
          final settings =
              await SettingsService().loadSettings();

          final scheduled =
              await AndroidAdhanScheduler.instance
                  .scheduleNextTwoDays(
            settings: settings,
          );

          debugPrint(
            scheduled
                ? 'PRAYER AZAN: Prayer alarms updated with the selected adhan voice.'
                : 'PRAYER AZAN: Could not update prayer alarms after changing the adhan voice.',
          );

          if (!scheduled && mounted) {
            final exactAlarmPermission =
                await AndroidAdhanService.instance
                    .canScheduleExactAlarms();

            final scheduleError =
                AndroidAdhanScheduler.instance.lastScheduleError ??
                AndroidAdhanService.instance.lastScheduleError;

            _showMessage(
              exactAlarmPermission
                  ? 'تم حفظ صوت المؤذن، لكن تعذر تحديث مواعيد الأذان.'
                    '${scheduleError == null ? '' : '\\nالسبب: $scheduleError'}'
                  : 'تم حفظ صوت المؤذن، لكن صلاحية المنبهات الدقيقة '
                    'غير مفعّلة. فعّلها من إعدادات التطبيق.',
            );
          }
        } catch (error, stackTrace) {
          debugPrint(
            'PRAYER AZAN: Error refreshing alarms after voice change: $error',
          );
          debugPrintStack(stackTrace: stackTrace);

          if (mounted) {
            _showMessage(
              'تم حفظ الصوت، لكن تعذر تحديث مواعيد الأذان.',
            );
          }
        }
      }
    } catch (error) {
      debugPrint('Save adhan voice error: $error');

      if (!mounted) return;

      _showMessage('تعذر حفظ اختيار المؤذن');
    }
  }

  // تشغيل معاينة الأذان أو الدعاء بمشغل مستقل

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
      await _previewPlayer.stop();

      final assetName = assetPath.replaceFirst('assets/', '');

      await _previewPlayer.play(
        AssetSource(assetName),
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
      debugPrint('Audio preview error: $error');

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

  // تشغيل أو إيقاف صوت المؤذن

  Future<void> _toggleVoicePreview(int index) async {
    if (index < 0 ||
        index >= _voices.length ||
        _isStartingPreview) {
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

  // تشغيل دعاء الشيخ الشعراوي

  Future<void> _playDuaPreview() async {
    await _playPreview(
      assetPath: _duaAssetPath,
      title: 'دعاء الشيخ الشعراوي',
      audioType: 'dua_preview',
    );
  }

  // إيقاف المعاينة فقط دون التأثير على القرآن

  Future<void> _stopAudio() async {
    if (!_isPreviewAudio && !_isPlaying) return;

    try {
      await _previewPlayer.stop();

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

  // الرسائل

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // إغلاق الشاشة

  @override
  void dispose() {
    _previewCompleteSubscription?.cancel();
    _previewPlayer.dispose();
    super.dispose();
  }

  // الواجهة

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

  // رأس الشاشة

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

  // قائمة أصوات المؤذنين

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

            final isActive =
                _activeVoiceIndex == index &&
                _previewType == 'adhan_preview' &&
                _isPlaying;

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
                  fontWeight: selected
                      ? FontWeight.bold
                      : FontWeight.normal,
                ),
              ),
              secondary: IconButton(
                tooltip: _loadingVoiceIndex == index
                    ? 'جارٍ تحميل الأذان'
                    : isActive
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
                        isActive
                            ? Icons.stop_circle_rounded
                            : Icons.play_circle_fill_rounded,
                        color: isActive
                            ? Colors.redAccent
                            : (selected
                                ? accentGold
                                : primaryPurple),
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

  // دعاء الشيخ الشعراوي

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

  // معلومات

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
