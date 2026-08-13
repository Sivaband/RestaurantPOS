import 'package:flutter/material.dart';

class AppColors {
  // Brand Colors
  static const Color primary = Color(0xFF6366F1); // Indigo/Electric Violet
  static const Color secondary = Color(0xFFA855F7); // Purple/Pink Accent
  static const Color primaryPurple = Color(0xFF8B5CF6);
  static const Color secondaryPurple = Color(0xFF7A42FF);
  static const Color accentPurple = Color(0xFF9D65FF);

  // Background & Surfaces (Cool Slate theme)
  static const Color background = Color(0xFFF8FAFC); // Very light cool grey
  static const Color surface = Colors.white;
  static const Color cardNavy = Color(0xFF0F172A); // Dark mode card background
  static const Color inputFieldNavy = Color(0xFF1E293B);

  // Text Colors
  static const Color textPrimary = Color(0xFF0F172A); // Deep slate
  static const Color textSecondary = Color(0xFF475569); // Muted slate
  static const Color textGrey = Color(0xFF94A3B8); // Cool grey text
  static const Color textLight = Colors.white;

  // Status & Utility Colors
  static const Color success = Color(0xFF10B981); // Emerald
  static const Color warning = Color(0xFFF59E0B); // Amber
  static const Color error = Color(0xFFEF4444); // Rose
  static const Color info = Color(0xFF3B82F6); // Blue

  // Borders & Dividers
  static const Color border = Color(0xFFE2E8F0); // Subtle slate border
  static const Color borderLight = Color(0xFFF1F5F9);

  // Dark backgrounds (welcome/login flow)
  static const Color bgDarkNavy = Color(0xFF0F172B);
  static const Color bgMiddleBlue = Color(0xFF1E1A4D);
  static Color glassWhite = Colors.white.withOpacity(0.08);

  // Feature Gradients
  static const List<Color> multiStoreGradient = [
    Color(0xFF6366F1),
    Color(0xFFA855F7)
  ];

  static const List<Color> billingGradient = [
    Color(0xFFF59E0B),
    Color(0xFFD97706)
  ];

  static const List<Color> analyticsGradient = [
    Color(0xFF10B981),
    Color(0xFF059669)
  ];

  static const List<Color> teamGradient = [
    Color(0xFF3B82F6),
    Color(0xFF2563EB)
  ];

  static const LinearGradient mainBackgroundGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      bgDarkNavy,
      bgMiddleBlue,
      bgDarkNavy,
    ],
    stops: [0.0, 0.5, 1.0],
  );
}
