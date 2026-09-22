import 'package:flutter/material.dart';

class AppColors {
  static const Color lovyOrange = Color(0xFFFF6A2A);
  static const Color lovyOrangeLight = Color(0xFFFF8A28);
  static const Color lovyOrangeDark = Color(0xFFFF432A);
  static const Color lovyCream = Color(0xFFFFF8F3);
  static const Color lovySurface = Color(0xFFFFFFFF);
  static const Color lovyText = Color(0xFF241713);
  static const Color lovyMuted = Color(0xFF746761);
  static const Color lovyBackground = Color(0xFFFFF9F5);
  static const Color lovyBorder = Color(0xFFEDE4DE);
  static const Color lovyBorderLight = Color(0xFFEEE5DF);
  static const Color lovyShadow = Color(0x14FF6A2A);

  static const LinearGradient lovyGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF8A28), Color(0xFFFF5D29), Color(0xFFFF3D2E)],
  );

  static const LinearGradient lovySoftGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFFF3EB), Color(0xFFFFF9F5)],
  );
}
