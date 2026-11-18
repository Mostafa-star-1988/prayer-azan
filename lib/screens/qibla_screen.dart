
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:adhan/adhan.dart';

const Color mainGreen = Color(0xFF10533F);
const Color accentGreen = Color(0xFF146B50);
const Color goldColor = Color(0xFFC49A45);
const Color backgroundColor = Color(0xFFF5F8F5);

class QiblaScreen extends StatelessWidget {
  final Coordinates coordinates;

  const QiblaScreen({
    super.key,
    required this.coordinates,
  });

  // حساب زاوية القبلة من الشمال الجغرافي.
  double get qiblaDirection {
    const double kaabaLat = 21.4225;
    const double kaabaLon = 39.8262;

    final double lat1 = coordinates.latitude * pi / 180;
    final double lat2 = kaabaLat * pi / 180;

    final double deltaLon =
        (kaabaLon - coordinates.longitude) * pi / 180;

    final double y = sin(deltaLon);

    final double x = cos(lat1) * tan(lat2) -
        sin(lat1) * cos(deltaLon);

    final double bearing = atan2(y, x) * 180 / pi;

    return normalize(bearing);
  }

  // حساب المسافة بين الموقع الحالي والكعبة.
  double get distanceToKaaba {
    const double earthRadius = 6371.0;
    const double kaabaLat = 21.4225;
    const double kaabaLon = 39.8262;

    final double lat1 = coordinates.latitude * pi / 180;
    final double lat2 = kaabaLat * pi / 180;

    final double deltaLat =
        (kaabaLat - coordinates.latitude) * pi / 180;

    final double deltaLon =
        (kaabaLon - coordinates.longitude) * pi / 180;

    final double a = pow(sin(deltaLat / 2), 2).toDouble() +
        cos(lat1) *
            cos(lat2) *
            pow(sin(deltaLon / 2), 2).toDouble();

    final double c = 2 * atan2(sqrt(a), sqrt(1 - a));

    return earthRadius * c;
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
        backgroundColor: backgroundColor,
        appBar: _buildAppBar(),
        body: const Center(
          child: Text(
            'إحداثيات الموقع غير صحيحة',
            style: TextStyle(fontSize: 16),
          ),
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
      backgroundColor: backgroundColor,
      appBar: _buildAppBar(),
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

          final double heading = normalize(rawHeading);

          final double relativeDirection =
              normalize(qiblaDirection - heading);

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                const SizedBox(height: 10),

                const Icon(
                  Icons.mosque,
                  size: 48,
                  color: mainGreen,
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
                    color: Colors.black54,
                  ),
                ),

                const SizedBox(height: 28),

                // بطاقة البوصلة.
                Container(
                  width: 300,
                  height: 300,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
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
                      // دوران تدريجات البوصلة حسب اتجاه الهاتف.
                      Transform.rotate(
                        angle: -heading * pi / 180,
                        child: SizedBox.expand(
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              const Positioned(
                                top: 18,
                                child: Text(
                                  'شمال',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                    color: mainGreen,
                                  ),
                                ),
                              ),

                              Positioned(
                                bottom: 18,
                                child: Text(
                                  'جنوب',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                              ),

                              Positioned(
                                right: 18,
                                child: Text(
                                  'شرق',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                              ),

                              Positioned(
                                left: 18,
                                child: Text(
                                  'غرب',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                              ),

                              // سهم القبلة.
                              Transform.rotate(
                                angle: qiblaDirection * pi / 180,
                                child: const Icon(
                                  Icons.navigation,
                                  size: 125,
                                  color: goldColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // مركز البوصلة.
                      Container(
                        width: 18,
                        height: 18,
                        decoration: const BoxDecoration(
                          color: mainGreen,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 28),

                // بطاقة زاوية القبلة.
                _buildInfoCard(
                  icon: Icons.explore,
                  title: 'زاوية القبلة من الشمال الجغرافي',
                  value: '${qiblaDirection.toStringAsFixed(1)}°',
                ),

                const SizedBox(height: 12),

                // بطاقة اتجاه الهاتف.
                _buildInfoCard(
                  icon: Icons.phone_android,
                  title: 'اتجاه الهاتف الحالي',
                  value: '${heading.toStringAsFixed(1)}°',
                ),

                const SizedBox(height: 12),

                // بطاقة المسافة إلى الكعبة.
                _buildInfoCard(
                  icon: Icons.location_on,
                  title: 'المسافة التقريبية إلى الكعبة',
                  value: distanceToKaaba >= 1
                      ? '${distanceToKaaba.toStringAsFixed(1)} كم'
                      : '${(distanceToKaaba * 1000).toStringAsFixed(0)} متر',
                ),

                const SizedBox(height: 18),

                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF2ED),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: mainGreen.withOpacity(0.15),
                    ),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.navigation,
                        color: accentGreen,
                        size: 30,
                      ),

                      const SizedBox(height: 8),

                      const Text(
                        'اتجاه السهم بالنسبة للهاتف',
                        style: TextStyle(
                          fontSize: 15,
                          color: mainGreen,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 6),

                      Text(
                        '${relativeDirection.toStringAsFixed(1)}°',
                        style: const TextStyle(
                          fontSize: 27,
                          color: mainGreen,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 8),

                      const Text(
                        'حرّك الهاتف حتى يتجه السهم نحو القبلة.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 14),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                const Text(
                  'لتحسين دقة البوصلة، أبعد الهاتف عن المعادن '
                  'والمغناطيس والأجهزة الإلكترونية. '
                  'قد تحتاج إلى معايرة البوصلة إذا كانت القراءة غير مستقرة.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey,
                  ),
                ),

                const SizedBox(height: 10),

                const Text(
                  'ملاحظة: تعتمد قراءة الاتجاه على حساس الهاتف '
                  'المغناطيسي، وقد تختلف قليلًا عن الشمال الجغرافي. '
                  'المسافة المعروضة تقريبية.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                  ),
                ),

                const SizedBox(height: 20),
              ],
            ),
          );
        },
      ),
    );
  }

  // شريط عنوان الشاشة.
  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      title: const Text(
        'اتجاه القبلة',
        style: TextStyle(fontWeight: FontWeight.bold),
      ),
      centerTitle: true,
      backgroundColor: mainGreen,
      foregroundColor: Colors.white,
      elevation: 0,
    );
  }

  // بطاقة المعلومات.
  Widget _buildInfoCard({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: 16,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(
            icon,
            size: 28,
            color: accentGreen,
          ),

          const SizedBox(width: 14),

          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 14,
                color: Colors.black87,
              ),
            ),
          ),

          const SizedBox(width: 8),

          Text(
            value,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
              color: mainGreen,
            ),
          ),
        ],
      ),
    );
  }

  // شاشة عدم توفر البوصلة.
  Widget _buildUnavailableScreen(String message) {
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: _buildAppBar(),
      body: _buildCompassMessage(
        icon: Icons.explore_off,
        title: 'البوصلة غير متاحة',
        message: message,
      ),
    );
  }

  // رسائل حالة البوصلة.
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
                color: mainGreen,
              ),
            ),

            const SizedBox(height: 12),

            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15),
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
