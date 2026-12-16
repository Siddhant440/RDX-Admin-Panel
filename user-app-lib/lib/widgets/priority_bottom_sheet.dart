import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_colors.dart';
import '../core/utils/responsive.dart';
import '../providers/bottom_sheet_provider.dart';

/// Shows a modal bottom sheet on the root navigator and keeps
/// [activeBottomSheetCountProvider] in sync while it is open.
Future<T?> showPriorityBottomSheet<T>({
  required BuildContext context,
  required WidgetRef ref,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool useSafeArea = false,
  bool isDismissible = true,
  bool enableDrag = true,
  Color? backgroundColor,
  Color? barrierColor,
  ShapeBorder? shape,
}) async {
  final activeSheets = ref.read(activeBottomSheetCountProvider.notifier);
  activeSheets.state++;
  try {
    return await showModalBottomSheet<T>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: isScrollControlled,
      useSafeArea: useSafeArea,
      showDragHandle: false,
      isDismissible: isDismissible,
      enableDrag: enableDrag,
      backgroundColor: Colors.transparent,
      barrierColor: barrierColor,
      shape: null,
      sheetAnimationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 200),
        reverseDuration: Duration(milliseconds: 150),
      ),
      builder: (sheetContext) => AppBottomSheetFrame(
        backgroundColor: backgroundColor,
        shape: shape,
        child: builder(sheetContext),
      ),
    );
  } finally {
    if (activeSheets.state > 0) activeSheets.state--;
  }
}

class AppBottomSheetFrame extends StatelessWidget {
  const AppBottomSheetFrame({
    super.key,
    required this.child,
    this.backgroundColor,
    this.shape,
  });

  final Widget child;
  final Color? backgroundColor;
  final ShapeBorder? shape;

  @override
  Widget build(BuildContext context) {
    final requestedBackgroundColor = backgroundColor;
    final sheetColor = requestedBackgroundColor == null ||
            requestedBackgroundColor == Colors.transparent
        ? AppColors.surface
        : requestedBackgroundColor;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final sheetShape = shape ??
        RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(context.w(24)),
          ),
        );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Padding(
          padding: EdgeInsets.only(top: context.h(54)),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: (screenHeight * 0.9 - context.h(54))
                  .clamp(0.0, screenHeight)
                  .toDouble(),
            ),
            child: Material(
              color: sheetColor,
              shape: sheetShape,
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  context.w(16),
                  context.h(16),
                  context.w(16),
                  context.h(16),
                ),
                child: child,
              ),
            ),
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: Center(
            child: Material(
              color: AppColors.surface,
              elevation: 4,
              shape: const CircleBorder(),
              child: SizedBox(
                height: context.h(44),
                width: context.h(44),
                child: IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(
                    Icons.close_rounded,
                    size: context.w(20),
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Standard gap between a bottom sheet heading and its content.
class BottomSheetHeadingSpacing extends StatelessWidget {
  const BottomSheetHeadingSpacing({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(height: context.h(16));
  }
}
