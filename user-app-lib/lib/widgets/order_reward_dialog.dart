import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/text_styles.dart';
import '../core/utils/responsive.dart';
import 'custom_button.dart';

Future<void> showOrderRewardDialog(
  BuildContext context, {
  required int points,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (dialogContext) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: context.w(24)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(context.w(24)),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.surfaceElevated, AppColors.backgroundDark],
            ),
            borderRadius: BorderRadius.circular(context.w(24)),
            border: Border.all(
              color: AppColors.primaryRedDark.withValues(alpha: 0.45),
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                right: -context.w(28),
                top: -context.h(36),
                child: Container(
                  height: context.w(130),
                  width: context.w(130),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.primaryRedDark.withValues(alpha: 0.12),
                  ),
                ),
              ),
              Positioned(
                top: context.h(6),
                right: context.w(6),
                child: IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  icon: const Icon(
                    Icons.close_rounded,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  context.w(24),
                  context.h(38),
                  context.w(24),
                  context.h(24),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      height: context.w(76),
                      width: context.w(76),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.warning.withValues(alpha: 0.14),
                        border: Border.all(
                          color: AppColors.warning.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Icon(
                        Icons.stars_rounded,
                        color: AppColors.primaryRedDark,
                        size: context.w(42),
                      ),
                    ),
                    SizedBox(height: context.h(20)),
                    Text(
                      'A little reward for you',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.h3(dialogContext),
                    ),
                    SizedBox(height: context.h(8)),
                    Text(
                      'You earned',
                      style: AppTextStyles.body(dialogContext),
                    ),
                    SizedBox(height: context.h(4)),
                    Text(
                      '$points points',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.h1(dialogContext).copyWith(
                        color: AppColors.warning,
                      ),
                    ),
                    SizedBox(height: context.h(4)),
                    Text(
                      'on your order. Enjoy your next reward!',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.body(dialogContext),
                    ),
                    SizedBox(height: context.h(24)),
                    CustomButton(
                      label: 'OK, got it',
                      onPressed: () => Navigator.of(dialogContext).pop(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
