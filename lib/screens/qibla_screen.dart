
import 'dart:math';

import 'package:flutter/material.dart';
import '../services/prayer_theme_service.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:adhan/adhan.dart';

// =============================================================
// PRAYER AZAN - QIBLA SCREEN THEME
// نفس ألوان الشاشة الرئيسية
// =============================================================

Color get _background => PrayerThemeService.instance.background;
Color get _purple => PrayerThemeService.instance.primary;
Color get _purpleLight => Color.lerp(PrayerThemeService.instance.primary, Colors.white, 0.16)!;
Color get _gold => PrayerThemeService.instance.accent;
Color get _darkText => PrayerThemeService.instance.primaryText;
Color get _mutedText => PrayerThemeService.instance.secondaryText;
Color get _cardWhite => PrayerThemeService.instance.cardBackground;

class QiblaScreen extends StatelessWidget {
  final Coordinates coordinates;

  const QiblaScreen({
    super.key,
    required this.coordinates,
  });

  // =========================================================
  // VALIDATE COORDINATES
  // =========================================================

  bool get hasValidCoordinates {
    return coordinates.latitude.isFinite &&
        coordinates.longitude.isFinite &&
        coordinates.latitude >= -90 &&
        coordinates.latitude <= 90 &&
        coordinates.longitude >= -180 &&
        coordinates.longitude <= 180;
  }

  // =========================================================
  // NORMALIZE ANGLE
  // =========================================================

  double normalize(double angle) {
    return (angle % 360 + 360) % 360;
  }

  // =========================================================
  // QIBLA DIRECTION
  // =========================================================

  double get qiblaDirection {
    const double kaabaLat = 21.4225;
    const double kaabaLon = 39.8262;

    final double lat1 =
        coordinates.latitude * pi / 180;

    final double lat2 =
        kaabaLat * pi / 180;

    final double deltaLon =
        (kaabaLon - coordinates.longitude) * pi / 180;

    final double y = sin(deltaLon);

    final double x =
        cos(lat1) * tan(lat2) -
        sin(lat1) * cos(deltaLon);

    final double bearing =
        atan2(y, x) * 180 / pi;

    return normalize(bearing);
  }

  // =========================================================
  // DISTANCE TO KAABA - HAVERSINE
  // =========================================================

  double get distanceToKaaba {
    const double earthRadius = 6371.0;
    const double kaabaLat = 21.4225;
    const double kaabaLon = 39.8262;

    final double lat1 =
        coordinates.latitude * pi / 180;

    final double lat2 =
        kaabaLat * pi / 180;

    final double deltaLat =
        (kaabaLat - coordinates.latitude) * pi / 180;

    final double deltaLon =
        (kaabaLon - coordinates.longitude) * pi / 180;

    final double a =
        pow(sin(deltaLat / 2), 2).toDouble() +
        cos(lat1) *
            cos(lat2) *
            pow(sin(deltaLon / 2), 2).toDouble();

    final double safeA = a.clamp(0.0, 1.0);

    final double c =
        2 * atan2(sqrt(safeA), sqrt(1 - safeA));

    return earthRadius * c;
  }

  // =========================================================
  // APP BAR
  // =========================================================

  PreferredSizeWidget _buildAppBar(PrayerThemePalette palette) {
    return AppBar(
      backgroundColor: palette.lightBackground,
      foregroundColor: palette.primary,
      elevation: 0,
      centerTitle: true,
      title: Column(
        children: [
          Text(
            'اتجاه القبلة',
            style: TextStyle(
              color: palette.primary,
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 3),
          Text(
            'PRAYER AZAN',
            style: TextStyle(
              color: _mutedText,
              fontSize: 9,
              fontWeight: FontWeight.bold,
              letterSpacing: 2,
            ),
          ),
        ],
      ),
      iconTheme: IconThemeData(
        color: palette.primary,
      ),
    );
  }

  // =========================================================
  // MAIN BUILD
  // =========================================================

  @override
  Widget build(BuildContext context) {
    final palette = PrayerThemeService.instance.palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pageBackground = isDark ? palette.darkBackground : palette.lightBackground;
    if (!hasValidCoordinates) {
      return Scaffold(
        backgroundColor: pageBackground,
        appBar: _buildAppBar(palette),
        body: _buildMessage(
          icon: Icons.location_off_rounded,
          title: 'الموقع غير صحيح',
          message: 'تحقق من إحداثيات الموقع وحاول مرة أخرى.',
        ),
      );
    }

    final compassStream = FlutterCompass.events;

    if (compassStream == null) {
      return Scaffold(
        backgroundColor: pageBackground,
        appBar: _buildAppBar(palette),
        body: _buildMessage(
          icon: Icons.explore_off_rounded,
          title: 'البوصلة غير متاحة',
          message: 'لا يمكن الوصول إلى حساس البوصلة على هذا الجهاز.',
        ),
      );
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: pageBackground,
        appBar: _buildAppBar(palette),
        body: StreamBuilder<CompassEvent>(
          stream: compassStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _buildMessage(
                icon: Icons.explore_off_rounded,
                title: 'حدث خطأ في البوصلة',
                message:
                    'تعذر قراءة اتجاه الهاتف. أعد فتح الشاشة وحاول مرة أخرى.',
              );
            }

            final rawHeading = snapshot.data?.heading;

            if (rawHeading == null || !rawHeading.isFinite) {
              if (snapshot.connectionState ==
                  ConnectionState.waiting) {
                return _buildMessage(
                  icon: Icons.explore_rounded,
                  title: 'جاري تشغيل البوصلة',
                  message: 'انتظر لحظات حتى يتم استقبال قراءة الاتجاه.',
                  showProgress: true,
                );
              }

              return _buildMessage(
                icon: Icons.explore_off_rounded,
                title: 'البوصلة غير متاحة',
                message:
                    'تأكد من أن جهازك يحتوي على حساس اتجاه وأن إعدادات النظام تسمح باستخدامه.',
              );
            }

            final double heading = normalize(rawHeading);

            final double relativeDirection =
                normalize(qiblaDirection - heading);

            return SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                20,
                12,
                20,
                28,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // -------------------------------------------------
                  // INTRODUCTION
                  // -------------------------------------------------

                  const SizedBox(height: 5),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.mosque_rounded,
                        color: _purple,
                        size: 24,
                      ),
                      SizedBox(width: 9),
                      Text(
                        'وجهتك إلى بيت الله الحرام',
                        style: TextStyle(
                          color: _darkText,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  Text(
                    'حرّك هاتفك لمعرفة الاتجاه الصحيح للقبلة',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _mutedText,
                      fontSize: 12,
                    ),
                  ),

                  const SizedBox(height: 22),

                  // -------------------------------------------------
                  // MAIN COMPASS CARD
                  // -------------------------------------------------

                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 22,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(28),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          _purpleLight,
                          Color(0xFF2C1C34),
                        ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: _purple.withValues(alpha: 0.16),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.explore_rounded,
                              color: _gold,
                              size: 19,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'اتجاه الكعبة المشرفة',
                              style: TextStyle(
                                color: _gold,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 23),

                        // COMPASS
                        _buildCompass(
                          heading: heading,
                        ),

                        const SizedBox(height: 23),

                        // QIBLA ANGLE
                        Text(
                          '${qiblaDirection.toStringAsFixed(1)}°',
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                            color: _gold,
                            fontSize: 39,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1,
                          ),
                        ),

                        const SizedBox(height: 5),

                        Text(
                          'زاوية القبلة من الشمال الجغرافي',
                          style: TextStyle(
                            color: Color(0xFFD8CBD8),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // -------------------------------------------------
                  // INFORMATION CARDS
                  // -------------------------------------------------

                  Row(
                    children: [
                      Expanded(
                        child: _buildInfoCard(
                          icon: Icons.phone_android_rounded,
                          title: 'اتجاه الهاتف',
                          value:
                              '${heading.toStringAsFixed(1)}°',
                        ),
                      ),

                      const SizedBox(width: 12),

                      Expanded(
                        child: _buildInfoCard(
                          icon: Icons.location_on_rounded,
                          title: 'المسافة للكعبة',
                          value: _formatDistance(),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 13),

                  // -------------------------------------------------
                  // RELATIVE DIRECTION CARD
                  // -------------------------------------------------

                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0E9F0),
                      borderRadius: BorderRadius.circular(21),
                      border: Border.all(
                        color: const Color(0xFFE4D9E5),
                      ),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.navigation_rounded,
                              color: _purple,
                              size: 21,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'اتجاه السهم بالنسبة للهاتف',
                              style: TextStyle(
                                color: _purple,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 9),

                        Text(
                          '${relativeDirection.toStringAsFixed(1)}°',
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                            color: _purple,
                            fontSize: 29,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 7),

                        Text(
                          'حرّك الهاتف حتى يتجه السهم نحو القبلة.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _mutedText,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // -------------------------------------------------
                  // GUIDANCE
                  // -------------------------------------------------

                  Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: _cardWhite,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: const Color(0xFFEAE3E7),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          color: _purple,
                          size: 22,
                        ),

                        SizedBox(width: 11),

                        Expanded(
                          child: Text(
                            'لتحسين دقة البوصلة، أبعد الهاتف عن المعادن والمغناطيس والأجهزة الإلكترونية. قد تحتاج إلى معايرة البوصلة إذا كانت القراءة غير مستقرة.',
                            style: TextStyle(
                              color: _mutedText,
                              fontSize: 12,
                              height: 1.7,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 11),

                  Text(
                    'ملاحظة: تعتمد قراءة الاتجاه على حساس الهاتف المغناطيسي، وقد تختلف قليلًا عن الشمال الجغرافي. المسافة المعروضة تقريبية.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _mutedText,
                      fontSize: 11,
                      height: 1.7,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  // =========================================================
  // COMPASS DESIGN
  // =========================================================

  Widget _buildCompass({
    required double heading,
  }) {
    return Center(
      child: Container(
        width: 275,
        height: 275,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFFFFFDFA),
          border: Border.all(
            color: _gold,
            width: 3,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.15),
              blurRadius: 18,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Compass dial rotates with the phone heading.
            Transform.rotate(
              angle: -heading * pi / 180,
              child: SizedBox.expand(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Outer decorative ring.
                    Container(
                      width: 245,
                      height: 245,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _purple.withValues(alpha: 0.12),
                          width: 1,
                        ),
                      ),
                    ),

                    // Cardinal directions.
                    const Positioned(
                      top: 15,
                      child: Text(
                        'شمال',
                        style: TextStyle(
                          color: _purple,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),

                    Positioned(
                      bottom: 15,
                      child: Text(
                        'جنوب',
                        style: TextStyle(
                          color: _mutedText,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),

                    Positioned(
                      right: 15,
                      child: Text(
                        'شرق',
                        style: TextStyle(
                          color: _mutedText,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),

                    Positioned(
                      left: 15,
                      child: Text(
                        'غرب',
                        style: TextStyle(
                          color: _mutedText,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),

                    // Qibla arrow.
                    Transform.rotate(
                      angle: qiblaDirection * pi / 180,
                      child: Icon(
                        Icons.navigation_rounded,
                        size: 112,
                        color: _purple,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Fixed compass center.
            Container(
              width: 19,
              height: 19,
              decoration: BoxDecoration(
                color: _gold,
                shape: BoxShape.circle,
                border: Border.all(
                  color: _purple,
                  width: 2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // DISTANCE FORMAT
  // =========================================================

  String _formatDistance() {
    final distance = distanceToKaaba;

    if (distance >= 1) {
      return '${distance.toStringAsFixed(1)} كم';
    }

    return '${(distance * 1000).toStringAsFixed(0)} متر';
  }

  // =========================================================
  // INFO CARD
  // =========================================================

  Widget _buildInfoCard({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Container(
      constraints: const BoxConstraints(
        minHeight: 112,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 16,
      ),
      decoration: BoxDecoration(
        color: _cardWhite,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(
          color: const Color(0xFFEAE3E7),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            color: _purple,
            size: 24,
          ),

          const SizedBox(height: 8),

          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _mutedText,
              fontSize: 11,
            ),
          ),

          const SizedBox(height: 7),

          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              textDirection: TextDirection.ltr,
              style: TextStyle(
                color: _darkText,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // MESSAGE SCREEN
  // =========================================================

  Widget _buildMessage({
    required IconData icon,
    required String title,
    required String message,
    bool showProgress = false,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 95,
              height: 95,
              decoration: BoxDecoration(
                color: const Color(0xFFF0E9F0),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Icon(
                icon,
                color: _purple,
                size: 48,
              ),
            ),

            const SizedBox(height: 22),

            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _darkText,
                fontSize: 21,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _mutedText,
                fontSize: 14,
                height: 1.7,
              ),
            ),

            if (showProgress) ...[
              const SizedBox(height: 25),

              CircularProgressIndicator(
                color: _purple,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
