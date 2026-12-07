import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';
import '../utils/responsive.dart';

/// Limited, intentional text styles for the whole app.
///
/// Rules:
/// - Do NOT change fontSize or fontWeight with copyWith.
/// - Color (and letterSpacing / height when needed) may be overridden with copyWith.
class AppTextStyles {
  AppTextStyles._();

  static TextStyle _base({
    required double fontSize,
    required FontWeight weight,
    Color color = AppColors.textPrimary,
    double? height,
    double? letterSpacing,
  }) {
    return GoogleFonts.poppins(
      fontSize: fontSize,
      fontWeight: weight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  // ── Headings ────────────────────────────────────────────────────────────
  /// Large screen titles (e.g. “Order Placed”, “Verify Your Number”)
  static TextStyle h1(BuildContext context) => _base(
        fontSize: context.h(24),
        weight: FontWeight.w700,
        height: 1.2,
      );

  /// Secondary titles / strong emphasis
  static TextStyle h2(BuildContext context) => _base(
        fontSize: context.h(20),
        weight: FontWeight.w700,
        height: 1.2,
      );

  /// Section headers (default weight)
  static TextStyle h3(BuildContext context) => _base(
        fontSize: context.h(18),
        weight: FontWeight.w600,
        height: 1.2,
      );

  /// Section headers that need extra emphasis (replaces h3 + w700)
  static TextStyle h3Bold(BuildContext context) => _base(
        fontSize: context.h(18),
        weight: FontWeight.w700,
        height: 1.2,
      );

  // ── Body ────────────────────────────────────────────────────────────────
  /// Primary readable body / product names
  static TextStyle bodyLarge(BuildContext context) => _base(
        fontSize: context.h(16),
        weight: FontWeight.w400,
        height: 1.5,
      );

  /// Emphasized body (buttons, prices, selected labels)
  static TextStyle bodyLargeSemi(BuildContext context) => _base(
        fontSize: context.h(16),
        weight: FontWeight.w600,
        height: 1.5,
      );

  /// Default secondary body text
  static TextStyle body(BuildContext context) => _base(
        fontSize: context.h(14),
        weight: FontWeight.w400,
        color: AppColors.textSecondary,
        height: 1.5,
      );

  /// Emphasized 14px (links, “Apply”, key labels)
  static TextStyle bodySemi(BuildContext context) => _base(
        fontSize: context.h(14),
        weight: FontWeight.w600,
        height: 1.5,
      );

  /// Captions, meta, secondary lines
  static TextStyle bodySmall(BuildContext context) => _base(
        fontSize: context.h(12),
        weight: FontWeight.w400,
        color: AppColors.textSecondary,
        height: 1.4,
      );

  /// Emphasized small text (status chips, “RESEND OTP”, section labels)
  static TextStyle bodySmallSemi(BuildContext context) => _base(
        fontSize: context.h(12),
        weight: FontWeight.w600,
        height: 1.4,
      );

  /// Smallest labels / overlines (“ORDER ID”, “DELIVERY TO”, chip text)
  static TextStyle caption(BuildContext context) => _base(
        fontSize: context.h(11),
        weight: FontWeight.w600,
        color: AppColors.textMuted,
        height: 1.3,
        letterSpacing: 0.4,
      );

  /// Tiny chip / badge text (tags on cards)
  static TextStyle overline(BuildContext context) => _base(
        fontSize: context.h(10),
        weight: FontWeight.w600,
        color: AppColors.textMuted,
        height: 1.2,
        letterSpacing: 0.3,
      );
}
