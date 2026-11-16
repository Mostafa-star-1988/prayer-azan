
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

  // حساب اتجاه القبلة من الموقع الجغرافي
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
        ),
        body: const Center(
          child: Text('إحداثيات الموقع غير صحيحة'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('اتجاه القبلة'),
        backgroundColor: mainGreen,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<CompassEvent>(
        stream: FlutterCompass.events,
        builder: (context, snapshot) {
          final heading = snapshot.data?.heading;

          if (snapshot.hasError || heading == null ||
              !heading.isFinite) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.explore_off,
                      size: 75,
                      color: Colors.grey,
                    ),
                    SizedBox(height: 20),
                    Text(
                      'البوصلة غير متاحة',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 12),
                    Text(
                      'تأكد من دعم جهازك لحساس الاتجاه '
                      'ومن تفعيل خدمات الموقع.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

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

                  // بوصلة القبلة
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

                        // سهم القبلة
                        Transform.rotate(
                          angle: relativeDirection * pi / 180,
                          child: const Icon(
                            Icons.navigation,
                            size: 125,
                            color: mainGreen,
                          ),
                        ),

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
                    'زاوية القبلة من الشمال',
                    style: TextStyle(fontSize: 17),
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

                  const Text(
                    'حرّك الهاتف حتى يتجه السهم نحو القبلة.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 15),
                  ),

                  const SizedBox(height: 15),

                  const Text(
                    'لأفضل دقة، أبعد الهاتف عن المعادن '
                    'والأجهزة الإلكترونية، وعاير البوصلة '
                    'إذا كانت القراءة غير مستقرة.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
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
}
