import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/text_styles.dart';
import '../core/errors/error_mapper.dart';

/// Single-action error dialog (OK only).
///
/// Use for unexpected application failures. Do not use for form validation
/// or normal empty states.
Future<void> showErrorDialog(
  BuildContext context, {
  Object? error,
  String? message,
  String title = 'Something went wrong',
  String okLabel = 'OK',
}) async {
  final text = (message != null && message.trim().isNotEmpty)
      ? message.trim()
      : ErrorMapper.userMessage(error);

  if (!context.mounted) return;

  await showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.border),
      ),
      title: Text(
        title,
        style: AppTextStyles.h3(dialogContext),
      ),
      content: Text(
        text.isNotEmpty ? text : 'Something went wrong',
        style: AppTextStyles.body(dialogContext),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(
            okLabel,
            style: AppTextStyles.body(dialogContext).copyWith(
              color: AppColors.primaryRedDark,
            ),
          ),
        ),
      ],
    ),
  );
}
