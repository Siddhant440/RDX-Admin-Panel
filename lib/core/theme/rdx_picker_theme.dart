import 'package:flutter/material.dart';

import 'app_colors.dart';
import '../utils/responsive_size.dart';

class RdxPickerTheme {
  RdxPickerTheme._();

  static ThemeData apply(BuildContext context, ThemeData theme) {
    final colors = AppColors.of(context);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(context.h(16)),
    );

    return theme.copyWith(
      colorScheme: theme.colorScheme.copyWith(
        primary: colors.primary,
        onPrimary: AppColors.white,
        surface: colors.surface,
        onSurface: colors.textPrimary,
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: colors.primary,
        headerForegroundColor: AppColors.white,
        shape: shape,
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: colors.surface,
        hourMinuteTextColor: colors.textPrimary,
        hourMinuteColor: colors.surfaceVariant,
        dayPeriodTextColor: colors.textPrimary,
        dayPeriodColor: colors.surfaceVariant,
        dialHandColor: colors.primary,
        dialBackgroundColor: colors.surfaceVariant,
        dialTextColor: colors.textPrimary,
        entryModeIconColor: colors.primary,
        shape: shape,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 10,
        shape: shape,
      ),
    );
  }
}
