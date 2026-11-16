
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:adhan/adhan.dart';

const Color mainGreen = Color(0xFF10533F);
const Color accentGreen = Color(0xFF146B50);

class QiblaScreen extends StatelessWidget {
  final Coordinates coordinates;

  const QiblaScreen({
    super.key,
    required this.coordinates,
  });

  // حساب زاوية القبلة من الشمال الجغرافي.
  double get qiblaDirection {
    const kaabaLat = 21.4225;
    const kaabaLon = 39.8262;

    final lat1 = coordinates.latitude * pi / 180;
    final lat2 = kaabaLat * pi / 180;

    final deltaLon =
        (kaabaLon - coordinates.longitude) * pi / 180;

    final y = sin(deltaLon);

    final x = cos(lat1) * tan(lat2) -
        sin(lat1) * cos(deltaLon);

    final bearing = atan2(y, x) * 180 / pi;

    return normalize(bearing);
  }

  double normalize(double angle) {
    return (angle % 360 + 360) % 360;
  }

  bool get hasValidCoordinates {
    return coordinates.latitude.isFinite &&
        coordinates.longitude.isFinite &&
        coordinates.latitude >= -90 &&
        coordinates.latitude <= 90 &&
        coordinates.longitude >= -180 &&
        coordinates.longitude <= 180;
  }

  @override
  Widget build(BuildContext context) {
    if (!hasValidCoordinates) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('اتجاه القبلة'),
          backgroundColor: mainGreen,
          foregroundColor: Colors.white,
        ),
        body: const Center(
          child: Text('إحداثيات الموقع غير صحيحة'),
        ),
      );
    }

    final compassStream = FlutterCompass.events;

    if (compassStream == null) {
      return _buildUnavailableScreen(
        'لا يمكن الوصول إلى حساس البوصلة على هذا الجهاز.',
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('اتجاه القبلة'),
        backgroundColor: mainGreen,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<CompassEvent>(
        stream: compassStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _buildCompassMessage(
              icon: Icons.explore_off,
              title: 'حدث خطأ في البوصلة',
              message: 'تعذر قراءة اتجاه الهاتف. '
                  'أعد فتح الشاشة وحاول مرة أخرى.',
            );
          }

          final rawHeading = snapshot.data?.heading;

          if (rawHeading == null || !rawHeading.isFinite) {
            if (snapshot.connectionState ==
                ConnectionState.waiting) {
              return _buildCompassMessage(
                icon: Icons.explore,
                title: 'جاري تشغيل البوصلة',
                message: 'انتظر لحظات حتى يتم استقبال قراءة الاتجاه.',
                showProgress: true,
              );
            }

            return _buildCompassMessage(
              icon: Icons.explore_off,
              title: 'البوصلة غير متاحة',
              message: 'تأكد من أن جهازك يحتوي على حساس اتجاه '
                  'وأن إعدادات النظام تسمح باستخدامه.',
            );
          }

          final heading = normalize(rawHeading);

          // السهم يشير إلى اتجاه القبلة بالنسبة للهاتف.
          final relativeDirection =
              normalize(qiblaDirection - heading);

          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    'اتجاه القبلة',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: mainGreen,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Icon(
                    Icons.mosque,
                    size: 45,
                    color: accentGreen,
                  ),
                  const SizedBox(height: 30),

                  // البوصلة: تدور العلامات مع اتجاه الهاتف.
                  Container(
                    width: 280,
                    height: 280,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: mainGreen,
                        width: 5,
                      ),
                      color: const Color(0xFFEAF2ED),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Transform.rotate(
                          angle: -heading * pi / 180,
                          child: SizedBox.expand(
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                const Positioned(
                                  top: 15,
                                  child: Text(
                                    'شمال',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                                ),
                                Positioned(
                                  bottom: 15,
                                  child: Text(
                                    'جنوب',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      color: Colors.grey.shade700,
                                    ),
                                  ),
                                ),
                                Positioned(
                                  right: 15,
                                  child: Text(
                                    'شرق',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      color: Colors.grey.shade700,
                                    ),
                                  ),
                                ),
                                Positioned(
                                  left: 15,
                                  child: Text(
                                    'غرب',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      color: Colors.grey.shade700,
                                    ),
                                  ),
                                ),

                                // السهم يبدأ من الشمال الجغرافي
                                // ثم تدور البوصلة بمقدار اتجاه الهاتف.
                                Transform.rotate(
                                  angle: qiblaDirection * pi / 180,
                                  child: const Icon(
                                    Icons.navigation,
                                    size: 125,
                                    color: mainGreen,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // مركز البوصلة لا يدور.
                        Container(
                          width: 15,
                          height: 15,
                          decoration: const BoxDecoration(
                            color: accentGreen,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 30),

                  const Text(
                    'زاوية القبلة من الشمال الجغرافي',
                    style: TextStyle(fontSize: 17),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),

                  Text(
                    '${qiblaDirection.toStringAsFixed(1)}°',
                    style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.bold,
                      color: mainGreen,
                    ),
                  ),

                  const SizedBox(height: 15),

                  Text(
                    'اتجاه الهاتف: ${heading.toStringAsFixed(1)}°',
                    style: const TextStyle(fontSize: 16),
                  ),

                  const SizedBox(height: 20),

                  Text(
                    'اتجاه السهم بالنسبة للهاتف: '
                    '${relativeDirection.toStringAsFixed(1)}°',
                    style: const TextStyle(
                      fontSize: 15,
                      color: accentGreen,
                      fontWeight: FontWeight.w600,
                    ),
                    textAlign: TextAlign.center,
                  ),

                  const SizedBox(height: 20),

                  const Text(
                    'حرّك الهاتف حتى يتجه السهم نحو القبلة.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 15),
                  ),

                  const SizedBox(height: 15),

                  const Text(
                    'لتحسين قراءة البوصلة، أبعد الهاتف عن '
                    'المعادن والمغناطيس والأجهزة الإلكترونية. '
                    'قد تحتاج إلى معايرة البوصلة إذا كانت القراءة غير مستقرة.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey,
                    ),
                  ),

                  const SizedBox(height: 12),

                  const Text(
                    'ملاحظة: قراءة حساس الهاتف مغناطيسية، '
                    'وقد تختلف قليلًا عن الشمال الجغرافي.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildUnavailableScreen(String message) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('اتجاه القبلة'),
        backgroundColor: mainGreen,
        foregroundColor: Colors.white,
      ),
      body: _buildCompassMessage(
        icon: Icons.explore_off,
        title: 'البوصلة غير متاحة',
        message: message,
      ),
    );
  }

  Widget _buildCompassMessage({
    required IconData icon,
    required String title,
    required String message,
    bool showProgress = false,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 75,
              color: Colors.grey,
            ),
            const SizedBox(height: 20),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
            ),
            if (showProgress) ...[
              const SizedBox(height: 24),
              const CircularProgressIndicator(
                color: mainGreen,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
