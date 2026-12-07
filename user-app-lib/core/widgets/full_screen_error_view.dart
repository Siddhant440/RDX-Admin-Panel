import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/text_styles.dart';
import '../utils/responsive.dart';

/// Mandatory full-screen error presentation.
///
/// Hides all sibling content of the current route/screen and shows a
/// centred, user-friendly message with optional retry and navigation actions.
class FullScreenErrorView extends StatelessWidget {
  const FullScreenErrorView({
    super.key,
    this.message = 'Something went wrong',
    this.supportText = 'Please try again later.',
    this.onRetry,
    this.retryLabel = 'Try again',
    this.onBack,
    this.backLabel = 'Go back',
  });

  final String message;
  final String? supportText;
  final VoidCallback? onRetry;
  final String retryLabel;
  final VoidCallback? onBack;
  final String backLabel;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.background,
      child: SafeArea(
        child: SizedBox.expand(
          child: Center(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: context.w(32)),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.h3(context).copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (supportText != null && supportText!.isNotEmpty) ...[
                    SizedBox(height: context.h(12)),
                    Text(
                      supportText!,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.body(context).copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                  if (onRetry != null) ...[
                    SizedBox(height: context.h(20)),
                    FilledButton(
                      onPressed: onRetry,
                      child: Text(retryLabel),
                    ),
                  ],
                  if (onBack != null) ...[
                    SizedBox(height: context.h(8)),
                    TextButton(
                      onPressed: onBack,
                      child: Text(backLabel),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
