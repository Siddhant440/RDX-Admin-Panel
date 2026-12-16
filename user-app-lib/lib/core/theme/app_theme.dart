import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_color_scheme.dart';

/// Light and dark [ThemeData] for [MaterialApp].
///
/// Uses [AppColorScheme] as a [ThemeExtension] so widgets can read
/// `context.colors.background` etc. and react to theme changes.
class AppTheme {
  AppTheme._();

  static ThemeData light() => _build(AppColorScheme.light, Brightness.light);

  static ThemeData dark() => _build(AppColorScheme.dark, Brightness.dark);

  static ThemeData _build(AppColorScheme colors, Brightness brightness) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: colors.background,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: colors.primaryRedDark,
        onPrimary: brightness == Brightness.dark
            ? colors.textPrimary
            : const Color(0xFFFFFFFF),
        secondary: colors.primaryRedDark,
        onSecondary: const Color(0xFFFFFFFF),
        error: colors.primaryRedDark,
        onError: const Color(0xFFFFFFFF),
        surface: colors.surface,
        onSurface: colors.textPrimary,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colors.background,
        foregroundColor: colors.textPrimary,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: colors.textPrimary),
      ),
      dividerColor: colors.border,
      cardColor: colors.surface,
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: colors.border),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface,
        modalBackgroundColor: colors.surface,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: colors.surfaceElevated,
        contentTextStyle: TextStyle(color: colors.textPrimary),
        behavior: SnackBarBehavior.floating,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colors.primaryRedDark;
          }
          return colors.textMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colors.primaryRedDark.withValues(alpha: 0.45);
          }
          return colors.border;
        }),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colors.primaryRedDark,
      ),
      textTheme: GoogleFonts.poppinsTextTheme(
        brightness == Brightness.dark
            ? ThemeData.dark().textTheme
            : ThemeData.light().textTheme,
      ).apply(
        bodyColor: colors.textPrimary,
        displayColor: colors.textPrimary,
      ),
      extensions: <ThemeExtension<dynamic>>[colors],
    );

    return base;
  }
}
