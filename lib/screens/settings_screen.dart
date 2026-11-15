
import 'package:flutter/material.dart';

import '../models/prayer_settings.dart';
import '../services/settings_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final SettingsService _settingsService = SettingsService();

  PrayerSettings _settings = const PrayerSettings();
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final settings = await _settingsService.loadSettings();

    if (!mounted) return;

    setState(() {
      _settings = settings;
      _isLoading = false;
    });
  }

  Future<void> _saveSettings() async {
    setState(() => _isSaving = true);

    try {
      await _settingsService.saveSettings(_settings);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم حفظ الإعدادات بنجاح'),
        ),
      );
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذر حفظ الإعدادات'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  void _updateSettings(PrayerSettings updated) {
    setState(() => _settings = updated);
  }

  @override
  Widget build(BuildContext context) {
    const mainGreen = Color(0xFF10533F);

    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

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

          ListTile(
            title: const Text('المدينة'),
            subtitle: Text(
              '${_settings.cityName} - ${_settings.countryName}',
            ),
            leading: const Icon(Icons.location_city),
          ),

          const Divider(),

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
                  _settings.copyWith(calculationMethod: value),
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
