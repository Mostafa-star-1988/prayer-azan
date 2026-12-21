import 'package:flutter/foundation.dart';
import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/android_adhan_scheduler.dart';
import '../services/settings_service.dart';
import '../services/prayer_adhan_voice_settings.dart';
import '../services/notification_service.dart';
import '../services/prayer_theme_service.dart';

class AdhanScreen extends StatefulWidget {
  const AdhanScreen({super.key});

  @override
  State<AdhanScreen> createState() => _AdhanScreenState();
}

class _AdhanScreenState extends State<AdhanScreen> {
  Color get primaryPurple => PrayerThemeService.instance.primary;
  Color get lightPurple => Color.lerp(PrayerThemeService.instance.primary, Colors.white, 0.16)!;
  Color get accentGold => PrayerThemeService.instance.accent;
  Color get backgroundIvory => PrayerThemeService.instance.background;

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
  String _selectedPrayerId = 'fajr';
  Map<String, int> _prayerVoiceIndexes = <String, int>{};
  bool _isSavingVoice = false;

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
          preferences.getInt(PrayerAdhanVoiceSettings.legacyPreferenceKey) ?? 0;
      final voiceIndexes = await PrayerAdhanVoiceSettings.loadAll();

      if (!mounted) return;

      setState(() {
        _prayerVoiceIndexes = voiceIndexes;
        _selectedVoice = voiceIndexes[_selectedPrayerId] ?? savedIndex;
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

  Future<void> _saveSelectedVoice(String prayerId, int index) async {
    if (index < 0 || index >= _voices.length || _isSavingVoice) return;

    setState(() => _isSavingVoice = true);

    try {
      final saved = await PrayerAdhanVoiceSettings.saveForPrayer(
        prayerId,
        index,
      );
      if (!saved) throw Exception('تعذر حفظ صوت الصلاة المحددة.');

      if (!mounted) return;
      setState(() {
        _prayerVoiceIndexes = {
          ..._prayerVoiceIndexes,
          prayerId: index,
        };
      });

      final settings = await SettingsService().loadSettings();
      if (defaultTargetPlatform == TargetPlatform.android) {
        final scheduled = await AndroidAdhanScheduler.instance
            .scheduleNextTwoDays(settings: settings);
        if (!scheduled) {
          final reason = AndroidAdhanScheduler.instance.lastScheduleError;
          _showMessage(
            reason == null
                ? 'تم حفظ الصوت، لكن تعذر تحديث مواعيد الأذان.'
                : 'تم حفظ الصوت، لكن تعذر تحديث المواعيد. السبب: $reason',
          );
        } else {
          final prayerName = PrayerAdhanVoiceSettings.prayers
              .firstWhere((prayer) => prayer['id'] == prayerId)['name'];
          _showMessage('تم حفظ صوت أذان $prayerName بنجاح.');
        }
      } else {
        await NotificationService().schedulePrayerNotifications(
          settings: settings,
        );
        _showMessage('تم حفظ الصوت وتحديث مواعيد الصلاة.');
      }
    } catch (error, stackTrace) {
      debugPrint('Save per-prayer adhan voice error: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) _showMessage('تعذر تحديث صوت الصلاة: $error');
    } finally {
      if (mounted) setState(() => _isSavingVoice = false);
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
          title: Text(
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
            ? Center(
                child: CircularProgressIndicator(
                  color: primaryPurple,
                ),
              )
            : SafeArea(
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    _buildHeader(),
                    SizedBox(height: 24),
                    _buildVoiceSelection(),
                    SizedBox(height: 20),
                    _buildDuaSection(),
                    SizedBox(height: 20),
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
        gradient: LinearGradient(
          colors: [
            primaryPurple,
            lightPurple,
          ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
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
            'خصص صوت الأذان لكل صلاة بشكل مستقل',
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'اختر مؤذناً مستقلاً لكل صلاة',
          style: TextStyle(
            color: primaryPurple,
            fontSize: 19,
            fontWeight: FontWeight.bold,
          ),
        ),
        SizedBox(height: 8),
        Text(
          'اختيار صوت صلاة لا يغيّر أصوات الصلوات الأخرى. استخدم زر التشغيل لمعاينة الصوت قبل اختياره.',
          style: TextStyle(
            color: Colors.black54,
            height: 1.5,
          ),
        ),
        SizedBox(height: 14),
        ...PrayerAdhanVoiceSettings.prayers.map((prayer) {
          final prayerId = prayer['id']!;
          final selectedIndex = (_prayerVoiceIndexes[prayerId] ?? 0)
              .clamp(0, _voices.length - 1)
              .toInt();
          final selectedVoice = _voices[selectedIndex];
          final isActive = _activeVoiceIndex == selectedIndex &&
              _previewType == 'adhan_preview' &&
              _isPlaying;

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: accentGold.withValues(alpha: 0.65),
              ),
              boxShadow: [
                BoxShadow(
                  color: primaryPurple.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: accentGold.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.mosque_rounded,
                        color: primaryPurple,
                      ),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        prayer['name']!,
                        style: TextStyle(
                          color: primaryPurple,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (_isSavingVoice)
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: primaryPurple,
                        ),
                      )
                    else
                      Icon(
                        Icons.check_circle_rounded,
                        color: PrayerThemeService.instance.accent,
                        size: 20,
                      ),
                  ],
                ),
                SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  value: selectedIndex,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'المؤذن',
                    filled: true,
                    fillColor: backgroundIvory,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                  items: List.generate(_voices.length, (index) {
                    return DropdownMenuItem<int>(
                      value: index,
                      child: Text(
                        _voices[index]['name']!,
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }),
                  onChanged: _isSavingVoice
                      ? null
                      : (value) {
                          if (value != null) {
                            _saveSelectedVoice(prayerId, value);
                          }
                        },
                ),
                SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: (_isStartingPreview || _isSavingVoice)
                        ? null
                        : () => _toggleVoicePreview(selectedIndex),
                    icon: Icon(
                      isActive
                          ? Icons.stop_circle_rounded
                          : Icons.play_circle_fill_rounded,
                      color: isActive ? Colors.redAccent : primaryPurple,
                    ),
                    label: Text(
                      isActive ? 'إيقاف المعاينة' : 'استمع للصوت المختار',
                      style: TextStyle(color: primaryPurple),
                    ),
                  ),
                ),
                Text(
                  'الصوت الحالي: ${selectedVoice['name']}',
                  style: TextStyle(
                    color: Colors.black54,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          );
        }),
      ],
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
          Icon(
            Icons.volunteer_activism_rounded,
            color: primaryPurple,
            size: 35,
          ),
          SizedBox(height: 10),
          Text(
            'دعاء الشيخ الشعراوي',
            style: TextStyle(
              color: primaryPurple,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'معاينة ملف الدعاء بعد الأذان',
            style: TextStyle(
              color: Colors.black54,
            ),
          ),
          SizedBox(height: 15),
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
      child: Row(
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
