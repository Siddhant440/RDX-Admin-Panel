import 'package:flutter/material.dart';

/// Single source of truth for every colour used in the app.
class AppColors {
  AppColors._();

  // ── Surfaces ────────────────────────────────────────────────────────────
  static const Color background = Color(0xFF000000);
  static const Color backgroundDark = Color(0xFF0D0605);
  static const Color surface = Color(0xFF1A1A1A);
  static const Color surfaceLight = Color(0xFF232323);
  static const Color surfaceElevated = Color(0xFF2A2A2A);

  // ── Brand ───────────────────────────────────────────────────────────────
  static const Color primaryRed = Color(0xFFE8302B);
  static const Color primaryRedDark = Color(0xFFC0221E);

  // ── Text ────────────────────────────────────────────────────────────────
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFFA0A0A0);
  static const Color textMuted = Color(0xFF6E6E6E);
  /// Soft white for secondary text on dark imagery / videos (~70%)
  static const Color textOnDark = Color(0xB3FFFFFF);
  /// Muted white on dark surfaces (~60%)
  static const Color textOnDarkMuted = Color(0x99FFFFFF);

  // ── Semantic / status ───────────────────────────────────────────────────
  static const Color success = Color(0xFF4CAF50);
  static const Color successDark = Color(0xFF16834A);
  static const Color successSoft = Color(0xFF3FA879);
  static const Color warning = Color(0xFFE8A72B);
  static const Color info = Color(0xFF579DFF);
  static const Color infoSoft = Color(0xFF79B5FF);

  // ── Borders & dividers ──────────────────────────────────────────────────
  static const Color border = Color(0xFF2C2C2C);
  static const Color borderStrong = Color(0xFF3A3A3A);

  // ── Overlays ────────────────────────────────────────────────────────────
  static const Color overlayDark = Color(0x59000000);
  static const Color overlayDarkStrong = Color(0xA6000000);

  // ── Gradients ───────────────────────────────────────────────────────────
  static const LinearGradient splashGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF1A0605), Color(0xFF000000)],
  );
}
