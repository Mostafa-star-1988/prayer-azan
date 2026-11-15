
import 'package:flutter/material.dart';

class SectionScreen extends StatelessWidget {
  final String title;
  final String message;

  const SectionScreen({
    super.key,
    required this.title,
    this.message = 'سيتم إضافة هذه الخدمة قريبًا.',
  });

  @override
  Widget build(BuildContext context) {
    const mainGreen = Color(0xFF10533F);

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        backgroundColor: mainGreen,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.construction_rounded,
                size: 64,
                color: mainGreen,
              ),
              const SizedBox(height: 20),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                message,
                style: const TextStyle(
                  fontSize: 16,
                  color: Colors.grey,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
