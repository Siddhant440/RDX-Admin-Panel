import 'package:flutter/material.dart';

/// Theme-aware colour tokens. Prefer [BuildContext.colors] over static
/// [AppColors] so light and dark modes both work.
///
/// Registered on [ThemeData.extensions] via [AppTheme.light] / [AppTheme.dark].
@immutable
class AppColorScheme extends ThemeExtension<AppColorScheme> {
  const AppColorScheme({
    required this.background,
    required this.backgroundDark,
    required this.surface,
    required this.surfaceLight,
    required this.surfaceElevated,
    required this.primaryRed,
    required this.primaryRedDark,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.textOnDark,
    required this.textOnDarkMuted,
    required this.success,
    required this.successDark,
    required this.successSoft,
    required this.warning,
    required this.info,
    required this.infoSoft,
    required this.border,
    required this.borderStrong,
    required this.overlayDark,
    required this.overlayDarkStrong,
  });

  final Color background;
  final Color backgroundDark;
  final Color surface;
  final Color surfaceLight;
  final Color surfaceElevated;
  final Color primaryRed;
  final Color primaryRedDark;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color textOnDark;
  final Color textOnDarkMuted;
  final Color success;
  final Color successDark;
  final Color successSoft;
  final Color warning;
  final Color info;
  final Color infoSoft;
  final Color border;
  final Color borderStrong;
  final Color overlayDark;
  final Color overlayDarkStrong;

  /// Current dark palette (matches legacy [AppColors]).
  static const dark = AppColorScheme(
    background: Color(0xFF000000),
    backgroundDark: Color(0xFF0D0605),
    surface: Color(0xFF1A1A1A),
    surfaceLight: Color(0xFF232323),
    surfaceElevated: Color(0xFF2A2A2A),
    primaryRed: Color(0xFFE8302B),
    primaryRedDark: Color(0xFFC0221E),
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xFFA0A0A0),
    textMuted: Color(0xFF6E6E6E),
    textOnDark: Color(0xB3FFFFFF),
    textOnDarkMuted: Color(0x99FFFFFF),
    success: Color(0xFF4CAF50),
    successDark: Color(0xFF16834A),
    successSoft: Color(0xFF3FA879),
    warning: Color(0xFFE8A72B),
    info: Color(0xFF579DFF),
    infoSoft: Color(0xFF79B5FF),
    border: Color(0xFF2C2C2C),
    borderStrong: Color(0xFF3A3A3A),
    overlayDark: Color(0x59000000),
    overlayDarkStrong: Color(0xA6000000),
  );

  /// Light palette — same brand red, light surfaces and dark text.
  static const light = AppColorScheme(
    background: Color(0xFFF7F7F7),
    backgroundDark: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    surfaceLight: Color(0xFFF0F0F0),
    surfaceElevated: Color(0xFFE8E8E8),
    primaryRed: Color(0xFFE8302B),
    primaryRedDark: Color(0xFFC0221E),
    textPrimary: Color(0xFF111111),
    textSecondary: Color(0xFF5C5C5C),
    textMuted: Color(0xFF8A8A8A),
    textOnDark: Color(0xB3000000),
    textOnDarkMuted: Color(0x99000000),
    success: Color(0xFF2E7D32),
    successDark: Color(0xFF1B5E20),
    successSoft: Color(0xFF43A047),
    warning: Color(0xFFE8A72B),
    info: Color(0xFF1E88E5),
    infoSoft: Color(0xFF42A5F5),
    border: Color(0xFFE0E0E0),
    borderStrong: Color(0xFFBDBDBD),
    overlayDark: Color(0x59000000),
    overlayDarkStrong: Color(0xA6000000),
  );

  @override
  AppColorScheme copyWith({
    Color? background,
    Color? backgroundDark,
    Color? surface,
    Color? surfaceLight,
    Color? surfaceElevated,
    Color? primaryRed,
    Color? primaryRedDark,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? textOnDark,
    Color? textOnDarkMuted,
    Color? success,
    Color? successDark,
    Color? successSoft,
    Color? warning,
    Color? info,
    Color? infoSoft,
    Color? border,
    Color? borderStrong,
    Color? overlayDark,
    Color? overlayDarkStrong,
  }) {
    return AppColorScheme(
      background: background ?? this.background,
      backgroundDark: backgroundDark ?? this.backgroundDark,
      surface: surface ?? this.surface,
      surfaceLight: surfaceLight ?? this.surfaceLight,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      primaryRed: primaryRed ?? this.primaryRed,
      primaryRedDark: primaryRedDark ?? this.primaryRedDark,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      textOnDark: textOnDark ?? this.textOnDark,
      textOnDarkMuted: textOnDarkMuted ?? this.textOnDarkMuted,
      success: success ?? this.success,
      successDark: successDark ?? this.successDark,
      successSoft: successSoft ?? this.successSoft,
      warning: warning ?? this.warning,
      info: info ?? this.info,
      infoSoft: infoSoft ?? this.infoSoft,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      overlayDark: overlayDark ?? this.overlayDark,
      overlayDarkStrong: overlayDarkStrong ?? this.overlayDarkStrong,
    );
  }

  @override
  AppColorScheme lerp(ThemeExtension<AppColorScheme>? other, double t) {
    if (other is! AppColorScheme) return this;
    return AppColorScheme(
      background: Color.lerp(background, other.background, t)!,
      backgroundDark: Color.lerp(backgroundDark, other.backgroundDark, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceLight: Color.lerp(surfaceLight, other.surfaceLight, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      primaryRed: Color.lerp(primaryRed, other.primaryRed, t)!,
      primaryRedDark: Color.lerp(primaryRedDark, other.primaryRedDark, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      textOnDark: Color.lerp(textOnDark, other.textOnDark, t)!,
      textOnDarkMuted: Color.lerp(textOnDarkMuted, other.textOnDarkMuted, t)!,
      success: Color.lerp(success, other.success, t)!,
      successDark: Color.lerp(successDark, other.successDark, t)!,
      successSoft: Color.lerp(successSoft, other.successSoft, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      info: Color.lerp(info, other.info, t)!,
      infoSoft: Color.lerp(infoSoft, other.infoSoft, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      overlayDark: Color.lerp(overlayDark, other.overlayDark, t)!,
      overlayDarkStrong:
          Color.lerp(overlayDarkStrong, other.overlayDarkStrong, t)!,
    );
  }
}

extension AppColorSchemeX on BuildContext {
  /// Theme-aware colours. Falls back to dark scheme if extension is missing.
  AppColorScheme get colors =>
      Theme.of(this).extension<AppColorScheme>() ?? AppColorScheme.dark;
}
