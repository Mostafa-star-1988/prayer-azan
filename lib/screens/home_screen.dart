
import 'package:flutter/material.dart';
import 'package:adhan/adhan.dart';

import '../models/prayer_settings.dart';
import '../services/prayer_service.dart';
import '../services/settings_service.dart';
import '../services/location_service.dart';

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

class _HomeScreenState extends State<HomeScreen> {
  static const Color mainGreen = Color(0xFF10533F);

  final PrayerService _prayerService = PrayerService();
  final SettingsService _settingsService = SettingsService();
  final LocationService _locationService = LocationService();

  PrayerSettings _settings = const PrayerSettings();
  Map<String, DateTime> _prayerTimes = {};
  String _nextPrayerName = '';
  DateTime? _nextPrayerTime;

  bool _isLoading = true;
  String? _locationMessage;

  @override
  void initState() {
    super.initState();
    _initializeHome();
  }

  Future<void> _initializeHome() async {
    try {
      _settings = await _settingsService.loadSettings();

      _updatePrayerTimes();

      if (mounted) {
        setState(() => _isLoading = false);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _locationMessage = 'تعذر تحميل الإعدادات.';
        });
      }
    }
  }

  void _updatePrayerTimes() {
    _prayerTimes = _prayerService.getPrayerSchedule(
      settings: _settings,
    );

    final nextPrayer = _prayerService.getNextPrayer(
      settings: _settings,
    );

    _nextPrayerName = nextPrayer['name'] as String;
    _nextPrayerTime = nextPrayer['time'] as DateTime;
  }

  Future<void> _updateLocation() async {
    setState(() {
      _locationMessage = 'جارٍ تحديد موقعك...';
    });

    try {
      final position =
          await _locationService.getCurrentPosition();

      _settings = _settings.copyWith(
        latitude: position.latitude,
        longitude: position.longitude,
      );

      await _settingsService.saveSettings(_settings);

      _updatePrayerTimes();

      if (!mounted) return;

      setState(() {
        _locationMessage = 'تم تحديث موقعك بنجاح.';
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _locationMessage = 'تعذر تحديد الموقع: $error';
      });
    }
  }

  String _formatTime(DateTime? time) {
    if (time == null) return '--:--';

    final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.hour >= 12 ? 'م' : 'ص';

    return '$hour:$minute $period';
  }

  void _openScreen(Widget screen) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => screen),
    ).then((_) {
      if (mounted) {
        _refreshSettings();
      }
    });
  }

  Future<void> _refreshSettings() async {
    final settings = await _settingsService.loadSettings();

    if (!mounted) return;

    setState(() {
      _settings = settings;
      _updatePrayerTimes();
    });
  }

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
        body: Center(child: CircularProgressIndicator()),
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
              _openScreen(const SettingsScreen());
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshSettings,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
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
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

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
                  onPressed: _updateLocation,
                  icon: const Icon(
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
                  onTap: () => _openScreen(
                    const QuranScreen(),
                  ),
                ),
                _buildServiceCard(
                  title: 'الأذان',
                  icon: Icons.volume_up,
                  onTap: () => _openScreen(
                    const AdhanScreen(),
                  ),
                ),
                _buildServiceCard(
                  title: 'الأذكار والسبحة',
                  icon: Icons.auto_awesome,
                  onTap: () => _openScreen(
                    const AdhkarScreen(),
                  ),
                ),
                _buildServiceCard(
                  title: 'الأحاديث النبوية',
                  icon: Icons.menu_book_outlined,
                  onTap: () => _openScreen(
                    const HadithScreen(),
                  ),
                ),
                _buildServiceCard(
                  title: 'اتجاه القبلة',
                  icon: Icons.explore,
                  onTap: () => _openScreen(
                    QiblaScreen(
                      coordinates: Coordinates(
                        _settings.latitude,
                        _settings.longitude,
                      ),
                    ),
                  ),
                ),
                _buildServiceCard(
                  title: 'الإعدادات',
                  icon: Icons.settings,
                  onTap: () => _openScreen(
                    const SettingsScreen(),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
