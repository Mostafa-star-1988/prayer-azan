
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:adhan/adhan.dart';

const Color mainGreen = Color(0xFF10533F);
const Color accentGreen = Color(0xFF146B50);
const Color lightGreen = Color(0xFFEAF2ED);
const Color goldColor = Color(0xFFE8D5A5);

class QiblaScreen extends StatelessWidget {
  final Coordinates coordinates;

  const QiblaScreen({
    super.key,
    required this.coordinates,
  });

  static const double kaabaLat = 21.4225;
  static const double kaabaLon = 39.8262;
  static const double earthRadiusKm = 6371.0;

  bool get hasValidCoordinates {
    return coordinates.latitude.isFinite &&
        coordinates.longitude.isFinite &&
        coordinates.latitude >= -90 &&
        coordinates.latitude <= 90 &&
        coordinates.longitude >= -180 &&
        coordinates.longitude <= 180;
  }

  double normalize(double angle) {
    return (angle % 360 + 360) % 360;
  }

  // حساب اتجاه القبلة من الشمال الجغرافي.
  double get qiblaDirection {
    final lat1 = coordinates.latitude * pi / 180;
    final lat2 = kaabaLat * pi / 180;

    final deltaLon =
        (kaabaLon - coordinates.longitude) * pi / 180;

    final y = sin(deltaLon);

    final x = cos(lat1) * tan(lat2) -
        sin(lat1) * cos(deltaLon);

    return normalize(atan2(y, x) * 180 / pi);
  }

  // حساب المسافة التقريبية إلى الكعبة باستخدام Haversine.
  double get distanceToKaaba {
    final lat1 = coordinates.latitude * pi / 180;
    final lat2 = kaabaLat * pi / 180;

    final deltaLat =
        (kaabaLat - coordinates.latitude) * pi / 180;

    final deltaLon =
        (kaabaLon - coordinates.longitude) * pi / 180;

    final a = pow(sin(deltaLat / 2), 2) +
        cos(lat1) *
            cos(lat2) *
            pow(sin(deltaLon / 2), 2);

    final clampedA = a.clamp(0.0, 1.0);

    final c = 2 * atan2(
      sqrt(clampedA),
      sqrt(1 - clampedA),
    );

    return earthRadiusKm * c;
  }

  String get formattedDistance {
    if (distanceToKaaba < 1) {
      return '${(distanceToKaaba * 1000).round()} متر';
    }

    return '${distanceToKaaba.toStringAsFixed(1)} كم';
  }

  @override
  Widget build(BuildContext context) {
    if (!hasValidCoordinates) {
      return _buildMessageScreen(
        icon: Icons.location_off,
        title: 'الموقع غير صحيح',
        message: 'يرجى تحديث موقعك الجغرافي والمحاولة مرة أخرى.',
      );
    }

    final compassStream = FlutterCompass.events;

    if (compassStream == null) {
      return _buildMessageScreen(
        icon: Icons.explore_off,
        title: 'البوصلة غير متاحة',
        message: 'لا يمكن الوصول إلى حساس البوصلة على هذا الجهاز.',
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'اتجاه القبلة',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        backgroundColor: mainGreen,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: StreamBuilder<CompassEvent>(
        stream: compassStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _buildMessageScreen(
              icon: Icons.explore_off,
              title: 'حدث خطأ في البوصلة',
              message: 'تعذر قراءة اتجاه الهاتف. حاول مرة أخرى.',
            ).body!,
          }

          final rawHeading = snapshot.data?.heading;

          if (rawHeading == null || !rawHeading.isFinite) {
            return _buildLoadingScreen(
              waiting: snapshot.connectionState ==
                  ConnectionState.waiting,
            );
          }

          final heading = normalize(rawHeading);

          final relativeDirection =
              normalize(qiblaDirection - heading);

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const SizedBox(height: 8),

                  const Icon(
                    Icons.mosque,
                    size: 48,
                    color: accentGreen,
                  ),

                  const SizedBox(height: 12),

                  const Text(
                    'اتجاه القبلة',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: mainGreen,
                    ),
                  ),

                  const SizedBox(height: 8),

                  const Text(
                    'وجّه هاتفك لمعرفة اتجاه الكعبة المشرفة',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey,
                    ),
                  ),

                  const SizedBox(height: 30),

                  // البوصلة الرئيسية.
                  Container(
                    width: 290,
                    height: 290,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: lightGreen,
                      border: Border.all(
                        color: mainGreen,
                        width: 5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: mainGreen.withOpacity(0.12),
                          blurRadius: 18,
                          spreadRadius: 3,
                        ),
                      ],
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Transform.rotate(
                          angle: -heading * pi / 180,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              const Positioned(
                                top: 17,
                                child: Text(
                                  'شمال',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: mainGreen,
                                  ),
                                ),
                              ),

                              const Positioned(
                                bottom: 17,
                                child: Text(
                                  'جنوب',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                              ),

                              const Positioned(
                                left: 17,
                                child: Text(
                                  'غرب',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                              ),

                              const Positioned(
                                right: 17,
                                child: Text(
                                  'شرق',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                              ),

                              // سهم القبلة.
                              Transform.rotate(
                                angle: qiblaDirection * pi / 180,
                                child: const Icon(
                                  Icons.navigation,
                                  size: 135,
                                  color: mainGreen,
                                ),
                              ),
                            ],
                          ),
                        ),

                        // مركز البوصلة.
                        Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: goldColor,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: mainGreen,
                              width: 3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 30),

                  // زاوية القبلة.
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: lightGreen,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      children: [
                        const Text(
                          'زاوية القبلة من الشمال الجغرافي',
                          style: TextStyle(
                            fontSize: 15,
                            color: mainGreen,
                          ),
                        ),

                        const SizedBox(height: 8),

                        Text(
                          '${qiblaDirection.toStringAsFixed(1)}°',
                          style: const TextStyle(
                            fontSize: 38,
                            fontWeight: FontWeight.bold,
                            color: mainGreen,
                          ),
                        ),

                        const Divider(height: 22),

                        Text(
                          'اتجاه الهاتف: ${heading.toStringAsFixed(1)}°',
                          style: const TextStyle(fontSize: 15),
                        ),

                        const SizedBox(height: 10),

                        Text(
                          'زاوية السهم بالنسبة للهاتف: '
                          '${relativeDirection.toStringAsFixed(1)}°',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: accentGreen,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // المسافة إلى الكعبة.
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: lightGreen,
                        width: 2,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.location_on,
                          color: accentGreen,
                          size: 30,
                        ),

                        const SizedBox(width: 12),

                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'المسافة إلى الكعبة المشرفة',
                              style: TextStyle(
                                color: Colors.grey,
                                fontSize: 13,
                              ),
                            ),

                            Text(
                              formattedDistance,
                              style: const TextStyle(
                                color: mainGreen,
                                fontSize: 23,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.check_circle,
                        color: accentGreen,
                        size: 20,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'البوصلة تعمل',
                        style: TextStyle(
                          color: accentGreen,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 18),

                  const Text(
                    'حرّك الهاتف حتى يتجه السهم نحو القبلة.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  const SizedBox(height: 15),

                  const Text(
                    'للحصول على قراءة أفضل، أبعد الهاتف عن المعادن '
                    'والمغناطيس والأجهزة الإلكترونية. '
                    'قد تحتاج إلى معايرة البوصلة إذا كانت القراءة غير مستقرة.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey,
                      height: 1.6,
                    ),
                  ),

                  const SizedBox(height: 10),

                  const Text(
                    'ملاحظة: حساس الهاتف يستخدم الاتجاه المغناطيسي، '
                    'وقد تختلف قراءته قليلًا عن الشمال الجغرافي.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey,
                      height: 1.5,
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

  Widget _buildLoadingScreen({required bool waiting}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.explore,
              size: 75,
              color: mainGreen,
            ),
            const SizedBox(height: 20),
            Text(
              waiting
                  ? 'جاري تشغيل البوصلة'
                  : 'البوصلة غير متاحة حاليًا',
              style: const TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 20),
            if (waiting)
              const CircularProgressIndicator(
                color: mainGreen,
              ),
          ],
        ),
      ),
    );
  }

  Scaffold _buildMessageScreen({
    required IconData icon,
    required String title,
    required String message,
  }) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('اتجاه القبلة'),
        backgroundColor: mainGreen,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 70,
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
                style: const TextStyle(fontSize: 15),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
