import 'package:flutter/material.dart';
import '../theme/app_palette.dart';

class AppColors {
  // dynamic palette
  static AppPalette palette = Palettes.purplePink;

  static Color get purple => palette.primary;
  static Color get pink => palette.secondary;
  static LinearGradient get gradient => palette.gradient;

  static const textDark = Color(0xFF0F172A);
  static const textMuted = Color(0xFF6B7280);
  static const border = Color(0xFFD1D5DB);

  static const bg = Color(0xFFF8FAFC);
  static const card = Colors.white;

  static void setPalette(AppPalette p) {
    palette = p;
  }
}
