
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

  double get qiblaDirection {
    const kaabaLat = 21.4225;
    const kaabaLon = 39.8262;

    final lat1 = coordinates.latitude * pi / 180;
    final lat2 = kaabaLat * pi / 180;
    final deltaLon =
        (kaabaLon - coordinates.longitude) * pi / 180;

    final y = sin(deltaLon);
    final x =
        cos(lat1) * tan(lat2) - sin(lat1) * cos(deltaLon);

    return (atan2(y, x) * 180 / pi + 360) % 360;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('اتجاه القبلة'),
      ),
      body: Center(
        child: StreamBuilder<CompassEvent>(
          stream: FlutterCompass.events,
          builder: (context, snapshot) {
            final heading = snapshot.data?.heading;

            if (heading == null) {
              return const Text(
                'البوصلة غير متاحة على هذا الجهاز',
              );
            }

            final direction =
                (qiblaDirection - heading) * pi / 180;

            return Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  'اتجاه القبلة',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 30),
                Transform.rotate(
                  angle: -heading * pi / 180,
                  child: const Icon(
                    Icons.navigation,
                    size: 150,
                    color: mainGreen,
                  ),
                ),
                const SizedBox(height: 30),
                Text(
                  '${qiblaDirection.toStringAsFixed(1)}°',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                Transform.rotate(
                  angle: direction,
                  child: const Icon(
                    Icons.explore,
                    size: 70,
                    color: accentGreen,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'حرّك الهاتف حتى يشير السهم إلى القبلة',
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
