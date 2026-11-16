
import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:adhan/adhan.dart';

import '../models/prayer_settings.dart';
import '../services/prayer_service.dart';
import '../services/settings_service.dart';
import '../services/location_service.dart';
import '../services/notification_service.dart';

import 'adhan_screen.dart';
import 'adhkar_screen.dart';
import 'hadith_screen.dart';
import 'qibla_screen.dart';
import 'quran_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with WidgetsBindingObserver {
  static const Color mainGreen = Color(0xFF10533F);

  final PrayerService _prayerService = PrayerService();
  final SettingsService _settingsService = SettingsService();
  final LocationService _locationService = LocationService();
  final NotificationService _notificationService =
      NotificationService();

  PrayerSettings _settings = const PrayerSettings();

  Map<String, DateTime> _prayerTimes = {};

  String _nextPrayerName = '';
  DateTime? _nextPrayerTime;

  bool _isLoading = true;
  bool _isUpdatingLocation = false;
  bool _notificationsInitialized = false;
  bool _isSchedulingNotifications = false;
  bool _scheduleAgain = false;
  bool _isRefreshingSettings = false;

  String? _locationMessage;

  Timer? _countdownTimer;
  DateTime? _lastCalculatedDate;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    _initializeHome();
    _startCountdownTimer();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_isLoading) {
      unawaited(_refreshSettings());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _countdownTimer?.cancel();
    super.dispose();
  }

  // تحميل الإعدادات وحساب مواقيت الصلاة.
  Future<void> _initializeHome() async {
    try {
      final settings = await _settingsService.loadSettings();

      if (!mounted) return;

      _settings = settings;
      _updatePrayerTimes();

      setState(() {
        _isLoading = false;
      });

      await _initializeNotifications();
    } catch (error) {
      debugPrint('Home initialization error: $error');

      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _locationMessage = 'تعذر تحميل بيانات التطبيق.';
      });
    }
  }

  // تهيئة الإشعارات وطلب الأذونات.
  // فشل الإشعارات لا يمنع استخدام بقية التطبيق.
  Future<void> _initializeNotifications() async {
    try {
      await _notificationService.initialize();

      if (!mounted) return;

      _notificationsInitialized = true;

      await _notificationService.requestPermissions();

      if (!mounted) return;

      await _schedulePrayerNotifications();
    } catch (error) {
      debugPrint('Notification initialization error: $error');
    }
  }

  // جدولة إشعارات الصلاة مع منع تداخل عمليات الجدولة.
  Future<void> _schedulePrayerNotifications() async {
    if (!_notificationsInitialized || !mounted) return;

    if (_isSchedulingNotifications) {
      _scheduleAgain = true;
      return;
    }

    _isSchedulingNotifications = true;

    try {
      do {
        _scheduleAgain = false;

        await _notificationService.schedulePrayerNotifications(
          settings: _settings,
        );
      } while (_scheduleAgain && mounted);
    } catch (error) {
      debugPrint('Prayer notification scheduling error: $error');
    } finally {
      _isSchedulingNotifications = false;
    }
  }

  // تحديث مواقيت الصلاة والصلاة القادمة.
  void _updatePrayerTimes() {
    final now = DateTime.now();

    _prayerTimes = _prayerService.getPrayerSchedule(
      settings: _settings,
      date: now,
    );

    final nextPrayer = _prayerService.getNextPrayer(
      settings: _settings,
      date: now,
    );

    _nextPrayerName =
        nextPrayer['name'] as String? ?? '';

    _nextPrayerTime =
        nextPrayer['time'] as DateTime?;

    _lastCalculatedDate = DateTime(
      now.year,
      now.month,
      now.day,
    );
  }

  // مقارنة الإعدادات لمعرفة هل تغيرت فعلًا.
  bool _settingsChanged(
    PrayerSettings oldSettings,
    PrayerSettings newSettings,
  ) {
    return oldSettings.latitude != newSettings.latitude ||
        oldSettings.longitude != newSettings.longitude ||
        oldSettings.cityName != newSettings.cityName ||
        oldSettings.countryName != newSettings.countryName ||
        oldSettings.calculationMethod !=
            newSettings.calculationMethod ||
        oldSettings.madhab != newSettings.madhab;
  }

  // تحديث العد التنازلي ومواقيت اليوم الجديد.
  void _startCountdownTimer() {
    _countdownTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) {
        if (!mounted || _isLoading) return;

        final now = DateTime.now();

        final currentDate = DateTime(
          now.year,
          now.month,
          now.day,
        );

        // إعادة حساب المواقيت عند بداية يوم جديد.
        if (_lastCalculatedDate == null ||
            currentDate != _lastCalculatedDate) {
          try {
            _updatePrayerTimes();
            unawaited(_schedulePrayerNotifications());
          } catch (error) {
            debugPrint('Prayer time update error: $error');
          }
        } else if (_nextPrayerTime != null &&
            !now.isBefore(_nextPrayerTime!)) {
          // الانتقال للصلاة التالية بعد حلول موعد الصلاة.
          try {
            _updatePrayerTimes();
          } catch (error) {
            debugPrint('Next prayer update error: $error');
          }
        }

        if (mounted) {
          setState(() {});
        }
      },
    );
  }

  // تحديث الموقع الحالي.
  Future<void> _updateLocation() async {
    if (_isUpdatingLocation) return;

    setState(() {
      _isUpdatingLocation = true;
      _locationMessage = 'جارٍ تحديد موقعك...';
    });

    try {
      final position =
          await _locationService.getCurrentPosition();

      final updatedSettings = _settings.copyWith(
        latitude: position.latitude,
        longitude: position.longitude,
        cityName: 'موقعي الحالي',
      );

      await _settingsService.saveSettings(updatedSettings);

      if (!mounted) return;

      _settings = updatedSettings;
      _updatePrayerTimes();

      setState(() {
        _locationMessage =
            'تم تحديث موقعك ومواقيت الصلاة بنجاح.';
        _isUpdatingLocation = false;
      });

      await _schedulePrayerNotifications();
    } catch (error) {
      debugPrint('Location update error: $error');

      if (!mounted) return;

      setState(() {
        _locationMessage =
            'تعذر تحديد الموقع. تحقق من إذن الموقع وحاول مرة أخرى.';
        _isUpdatingLocation = false;
      });
    }
  }

  // تحويل الوقت إلى نظام 12 ساعة.
  String _formatTime(DateTime? time) {
    if (time == null) return '--:--';

    final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.hour >= 12 ? 'م' : 'ص';

    return '$hour:$minute $period';
  }

  // حساب الوقت المتبقي للصلاة القادمة.
  String _formatCountdown() {
    if (_nextPrayerTime == null) return '--:--:--';

    final difference =
        _nextPrayerTime!.difference(DateTime.now());

    final remaining = difference.isNegative
        ? Duration.zero
        : difference;

    final hours = remaining.inHours.toString().padLeft(2, '0');

    final minutes =
        (remaining.inMinutes % 60).toString().padLeft(2, '0');

    final seconds =
        (remaining.inSeconds % 60).toString().padLeft(2, '0');

    return '$hours:$minutes:$seconds';
  }

  // فتح شاشة من شاشات التطبيق.
  // تحديث الإعدادات يحدث فقط عند الرجوع من شاشة الإعدادات.
  Future<void> _openScreen(
    Widget screen, {
    bool refreshSettingsOnReturn = false,
  }) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );

    if (!mounted) return;

    if (refreshSettingsOnReturn && result == true) {
      await _refreshSettings();
    }
  }

  // إعادة تحميل الإعدادات بعد حفظها أو عند العودة للتطبيق.
  Future<void> _refreshSettings() async {
    if (_isRefreshingSettings || !mounted) return;

    _isRefreshingSettings = true;

    try {
      final updatedSettings =
          await _settingsService.loadSettings();

      if (!mounted) return;

      final changed = _settingsChanged(
        _settings,
        updatedSettings,
      );

      _settings = updatedSettings;
      _updatePrayerTimes();

      setState(() {});

      // لا نعيد جدولة الإشعارات إلا إذا تغيرت الإعدادات.
      if (changed) {
        await _schedulePrayerNotifications();
      }
    } catch (error) {
      debugPrint('Settings refresh error: $error');

      if (!mounted) return;

      setState(() {
        _locationMessage = 'تعذر تحديث الإعدادات.';
      });
    } finally {
      _isRefreshingSettings = false;
    }
  }

  // تصميم بطاقة وقت الصلاة.
  Widget _buildPrayerTile(String name, DateTime? time) {
    final isNext = name == _nextPrayerName;

    return Card(
      elevation: 1,
      child: ListTile(
        leading: Icon(
          Icons.access_time,
          color: isNext ? Colors.orange : mainGreen,
        ),
        title: Text(
          name,
          style: TextStyle(
            fontWeight:
                isNext ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        trailing: Text(
          _formatTime(time),
          style: TextStyle(
            fontSize: 16,
            fontWeight:
                isNext ? FontWeight.bold : FontWeight.w500,
            color: isNext ? Colors.orange : mainGreen,
          ),
        ),
      ),
    );
  }

  // تصميم بطاقة الخدمات الإسلامية.
  Widget _buildServiceCard({
    required String title,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: 20,
            horizontal: 8,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 32, color: mainGreen),
              const SizedBox(height: 10),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('PRAYER AZAN'),
        backgroundColor: mainGreen,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'الإعدادات',
            icon: const Icon(Icons.settings),
            onPressed: () {
              unawaited(
                _openScreen(
                  const SettingsScreen(),
                  refreshSettingsOnReturn: true,
                ),
              );
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshSettings,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // بطاقة الصلاة القادمة.
            Card(
              color: mainGreen,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Text(
                      'الصلاة القادمة',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _nextPrayerName.isEmpty
                          ? 'غير متاح'
                          : _nextPrayerName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _formatTime(_nextPrayerTime),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 23,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'الوقت المتبقي',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _formatCountdown(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                        fontFeatures: [
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            // عنوان مواقيت الصلاة وزر تحديث الموقع.
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'مواقيت الصلاة',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  tooltip: 'تحديث الموقع',
                  onPressed:
                      _isUpdatingLocation ? null : _updateLocation,
                  icon: _isUpdatingLocation
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(
                          Icons.my_location,
                          color: mainGreen,
                        ),
                ),
              ],
            ),

            if (_locationMessage != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _locationMessage!,
                  style: const TextStyle(fontSize: 13),
                ),
              ),

            _buildPrayerTile('الفجر', _prayerTimes['الفجر']),
            _buildPrayerTile('الشروق', _prayerTimes['الشروق']),
            _buildPrayerTile('الظهر', _prayerTimes['الظهر']),
            _buildPrayerTile('العصر', _prayerTimes['العصر']),
            _buildPrayerTile('المغرب', _prayerTimes['المغرب']),
            _buildPrayerTile('العشاء', _prayerTimes['العشاء']),

            const SizedBox(height: 20),

            const Text(
              'الخدمات الإسلامية',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 10),

            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _buildServiceCard(
                  title: 'القرآن الكريم',
                  icon: Icons.menu_book,
                  onTap: () {
                    unawaited(
                      _openScreen(const QuranScreen()),
                    );
                  },
                ),
                _buildServiceCard(
                  title: 'الأذان',
                  icon: Icons.volume_up,
                  onTap: () {
                    unawaited(
                      _openScreen(const AdhanScreen()),
                    );
                  },
                ),
                _buildServiceCard(
                  title: 'الأذكار والسبحة',
                  icon: Icons.auto_awesome,
                  onTap: () {
                    unawaited(
                      _openScreen(const AdhkarScreen()),
                    );
                  },
                ),
                _buildServiceCard(
                  title: 'الأحاديث النبوية',
                  icon: Icons.menu_book_outlined,
                  onTap: () {
                    unawaited(
                      _openScreen(const HadithScreen()),
                    );
                  },
                ),
                _buildServiceCard(
                  title: 'اتجاه القبلة',
                  icon: Icons.explore,
                  onTap: () {
                    unawaited(
                      _openScreen(
                        QiblaScreen(
                          coordinates: Coordinates(
                            _settings.latitude,
                            _settings.longitude,
                          ),
                        ),
                      ),
                    );
                  },
                ),
                _buildServiceCard(
                  title: 'الإعدادات',
                  icon: Icons.settings,
                  onTap: () {
                    unawaited(
                      _openScreen(
                        const SettingsScreen(),
                        refreshSettingsOnReturn: true,
                      ),
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
