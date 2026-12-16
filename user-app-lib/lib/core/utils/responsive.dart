import 'package:flutter/material.dart';

/// Responsive sizing utilities for the RDX app.
///
/// Breakpoints:
/// - mobile:  < 600
/// - tablet:  600 – 1099
/// - desktop: ≥ 1100
///
/// Use [isNarrow] for "stack into a column" decisions (anything under 900).
///
/// [w] / [h] take **design pixels** (reference 1440 × 900) and scale them
/// to the current screen. Prefer these for component-level sizes.
///
/// Prefer [pagePadding] / [pageHorizontal] for screen-edge insets so every
/// screen shares the same responsive gutter.
class Responsive {
  Responsive._();

  static const double mobileBreakpoint = 600;
  static const double tabletBreakpoint = 1100;
  static const double narrowBreakpoint = 900;

  static const double mobileVertical = 12;
  static const double tabletVertical = 16;
  static const double desktopVertical = 20;

  static bool isMobile(BuildContext context) =>
      MediaQuery.sizeOf(context).width < mobileBreakpoint;

  static bool isTablet(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return width >= mobileBreakpoint && width < tabletBreakpoint;
  }

  static bool isDesktop(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= tabletBreakpoint;

  /// True when the layout should collapse into a single column (phone + small tablet).
  static bool isNarrow(BuildContext context) =>
      MediaQuery.sizeOf(context).width < narrowBreakpoint;

  /// Grid column count for card grids (menu, coupons, etc.).
  static int gridColumns(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width < 600) return 1;
    if (width < 900) return 2;
    if (width < 1200) return 3;
    return 4;
  }

  /// Shared horizontal page inset, scaled from a 10px design value.
  static double pageHorizontal(BuildContext context) => context.w(10);

  /// Vertical page inset (top/bottom default).
  static double pageVertical(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width < mobileBreakpoint) return mobileVertical;
    if (width < tabletBreakpoint) return tabletVertical;
    return desktopVertical;
  }

  /// Standard page padding used by almost every screen.
  /// Sides use the shared responsive [pageHorizontal] inset.
  static EdgeInsets pagePadding(
    BuildContext context, {
    double? top,
    double? bottom,
    double? horizontal,
  }) {
    final h = horizontal ?? pageHorizontal(context);
    final v = pageVertical(context);
    return EdgeInsets.fromLTRB(
      h,
      top ?? v,
      h,
      bottom ?? v,
    );
  }

  /// Padding used by search toolbars / compact bars.
  static EdgeInsets toolbarPadding(BuildContext context) {
    final horizontal = pageHorizontal(context);
    return EdgeInsets.symmetric(horizontal: horizontal, vertical: 8);
  }

  /// Builds a responsive row that becomes a column on narrow screens.
  /// Each child is expanded equally when in a row.
  static Widget adaptiveRow({
    required BuildContext context,
    required List<Widget> children,
    double spacing = 12,
    double runSpacing = 12,
    CrossAxisAlignment crossAxisAlignment = CrossAxisAlignment.start,
    MainAxisAlignment mainAxisAlignment = MainAxisAlignment.start,
    bool forceColumn = false,
  }) {
    final narrow = forceColumn || isNarrow(context);
    if (narrow) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: mainAxisAlignment,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) SizedBox(height: runSpacing),
            children[i],
          ],
        ],
      );
    }
    return Row(
      crossAxisAlignment: crossAxisAlignment,
      mainAxisAlignment: mainAxisAlignment,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) SizedBox(width: spacing),
          Expanded(child: children[i]),
        ],
      ],
    );
  }

  /// Same as [adaptiveRow] but children keep their intrinsic width (not Expanded).
  static Widget adaptiveRowIntrinsic({
    required BuildContext context,
    required List<Widget> children,
    double spacing = 12,
    double runSpacing = 12,
    CrossAxisAlignment crossAxisAlignment = CrossAxisAlignment.start,
    MainAxisAlignment mainAxisAlignment = MainAxisAlignment.start,
    bool forceColumn = false,
  }) {
    final narrow = forceColumn || isNarrow(context);
    if (narrow) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: mainAxisAlignment,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) SizedBox(height: runSpacing),
            children[i],
          ],
        ],
      );
    }
    return Row(
      crossAxisAlignment: crossAxisAlignment,
      mainAxisAlignment: mainAxisAlignment,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) SizedBox(width: spacing),
          children[i],
        ],
      ],
    );
  }
}

extension ResponsiveContext on BuildContext {
  /// Scale a design-width value to the current screen width.
  /// Design reference width = 1440.
  double w(double size) {
    final screenWidth = MediaQuery.sizeOf(this).width;
    final scale = (screenWidth / 1440).clamp(0.65, 1.25);
    return size * scale;
  }

  /// Scale a design-height value to the current screen height.
  /// Design reference height = 900.
  double h(double size) {
    final screenHeight = MediaQuery.sizeOf(this).height;
    final scale = (screenHeight / 900).clamp(0.65, 1.25);
    return size * scale;
  }

  /// Convenience alias for [Responsive.pagePadding].
  EdgeInsets defaultScreenPadding({double? top, double? bottom}) =>
      Responsive.pagePadding(this, top: top, bottom: bottom);

  /// Shared responsive horizontal page gutter.
  double get screenGutter => Responsive.pageHorizontal(this);

  bool get isNarrow => Responsive.isNarrow(this);
  bool get isMobile => Responsive.isMobile(this);
  bool get isDesktop => Responsive.isDesktop(this);
}
