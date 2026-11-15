
import 'package:flutter/material.dart';

import '../models/prayer_settings.dart';
import '../services/settings_service.dart';
import '../services/location_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final SettingsService _settingsService = SettingsService();
  final LocationService _locationService = LocationService();

  PrayerSettings _settings = const PrayerSettings();

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isLocating = false;

  static const Color mainGreen = Color(0xFF10533F);

  final List<Map<String, dynamic>> _cities = [
    {
      'name': 'القاهرة',
      'latitude': 30.0444,
      'longitude': 31.2357,
    },
    {
      'name': 'الإسكندرية',
      'latitude': 31.2001,
      'longitude': 29.9187,
    },
    {
      'name': 'الجيزة',
      'latitude': 30.0131,
      'longitude': 31.2089,
    },
    {
      'name': 'مدينة الشروق',
      'latitude': 30.1392,
      'longitude': 31.6285,
    },
    {
      'name': 'طنطا',
      'latitude': 30.7865,
      'longitude': 31.0004,
    },
    {
      'name': 'المنصورة',
      'latitude': 31.0409,
      'longitude': 31.3785,
    },
    {
      'name': 'دمنهور',
      'latitude': 31.0341,
      'longitude': 30.4682,
    },
    {
      'name': 'أسيوط',
      'latitude': 27.1809,
      'longitude': 31.1837,
    },
    {
      'name': 'الأقصر',
      'latitude': 25.6872,
      'longitude': 32.6396,
    },
    {
      'name': 'أسوان',
      'latitude': 24.0889,
      'longitude': 32.8998,
    },
    {
      'name': 'بورسعيد',
      'latitude': 31.2653,
      'longitude': 32.3019,
    },
    {
      'name': 'السويس',
      'latitude': 29.9668,
      'longitude': 32.5498,
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final settings = await _settingsService.loadSettings();

      if (!mounted) return;

      setState(() {
        _settings = settings;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showMessage('تعذر تحميل الإعدادات');
    }
  }

  Future<void> _saveSettings() async {
    setState(() => _isSaving = true);

    try {
      await _settingsService.saveSettings(_settings);

      if (!mounted) return;

      _showMessage('تم حفظ الإعدادات بنجاح');
    } catch (_) {
      if (!mounted) return;

      _showMessage('تعذر حفظ الإعدادات');
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  void _updateSettings(PrayerSettings updated) {
    setState(() {
      _settings = updated;
    });
  }

  void _selectCity(String? cityName) {
    if (cityName == null) return;

    final city = _cities.firstWhere(
      (item) => item['name'] == cityName,
    );

    _updateSettings(
      _settings.copyWith(
        cityName: city['name'] as String,
        countryName: 'مصر',
        latitude: city['latitude'] as double,
        longitude: city['longitude'] as double,
      ),
    );
  }

  Future<void> _useCurrentLocation() async {
    setState(() => _isLocating = true);

    try {
      final position =
          await _locationService.getCurrentPosition();

      if (!mounted) return;

      _updateSettings(
        _settings.copyWith(
          latitude: position.latitude,
          longitude: position.longitude,
          cityName: 'موقعي الحالي',
          countryName: 'مصر',
        ),
      );

      _showMessage('تم تحديث موقعك بنجاح');
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
      );
    } finally {
      if (mounted) {
        setState(() => _isLocating = false);
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final cityExists = _cities.any(
      (city) => city['name'] == _settings.cityName,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('الإعدادات'),
        backgroundColor: mainGreen,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'إعدادات مواقيت الصلاة',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 16),

          DropdownButtonFormField<String>(
            value: cityExists ? _settings.cityName : null,
            decoration: const InputDecoration(
              labelText: 'اختر المدينة',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.location_city),
            ),
            items: _cities.map((city) {
              return DropdownMenuItem<String>(
                value: city['name'] as String,
                child: Text(city['name'] as String),
              );
            }).toList(),
            onChanged: _selectCity,
          ),

          const SizedBox(height: 12),

          Card(
            child: ListTile(
              leading: const Icon(
                Icons.location_on,
                color: mainGreen,
              ),
              title: Text(_settings.cityName),
              subtitle: Text(
                '${_settings.countryName}\n'
                'خط العرض: ${_settings.latitude.toStringAsFixed(4)}\n'
                'خط الطول: ${_settings.longitude.toStringAsFixed(4)}',
              ),
              isThreeLine: true,
            ),
          ),

          OutlinedButton.icon(
            onPressed: _isLocating ? null : _useCurrentLocation,
            icon: _isLocating
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                    ),
                  )
                : const Icon(Icons.my_location),
            label: Text(
              _isLocating
                  ? 'جارٍ تحديد الموقع...'
                  : 'استخدام موقعي الحالي',
            ),
          ),

          const Divider(height: 32),

          const Text(
            'طريقة حساب مواقيت الصلاة',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),

          const SizedBox(height: 8),

          DropdownButtonFormField<String>(
            value: _settings.calculationMethod,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(
                value: 'egyptian',
                child: Text('الهيئة المصرية العامة للمساحة'),
              ),
              DropdownMenuItem(
                value: 'muslim_world_league',
                child: Text('رابطة العالم الإسلامي'),
              ),
              DropdownMenuItem(
                value: 'karachi',
                child: Text('جامعة العلوم الإسلامية - كراتشي'),
              ),
              DropdownMenuItem(
                value: 'umm_al_qura',
                child: Text('أم القرى'),
              ),
              DropdownMenuItem(
                value: 'north_america',
                child: Text('أمريكا الشمالية'),
              ),
            ],
            onChanged: (value) {
              if (value != null) {
                _updateSettings(
                  _settings.copyWith(
                    calculationMethod: value,
                  ),
                );
              }
            },
          ),

          const SizedBox(height: 20),

          const Text(
            'المذهب لحساب صلاة العصر',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),

          const SizedBox(height: 8),

          DropdownButtonFormField<String>(
            value: _settings.madhab,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(
                value: 'shafi',
                child: Text('الشافعي'),
              ),
              DropdownMenuItem(
                value: 'hanafi',
                child: Text('الحنفي'),
              ),
            ],
            onChanged: (value) {
              if (value != null) {
                _updateSettings(
                  _settings.copyWith(madhab: value),
                );
              }
            },
          ),

          const SizedBox(height: 24),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isSaving ? null : _saveSettings,
              icon: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.save),
              label: const Text('حفظ الإعدادات'),
              style: ElevatedButton.styleFrom(
                backgroundColor: mainGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
