import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/text_styles.dart';

Future<bool> showConfirmationDialog(
  BuildContext context, {
  String title = 'Clear cart?',
  String message = 'Are you sure you want to remove all items from your cart?',
  String confirmLabel = 'Clear all',
}) async {
  return await showDialog<bool>(
        context: context,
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
            message,
            style: AppTextStyles.body(dialogContext),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(
                'Cancel',
                style: AppTextStyles.body(dialogContext),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(
                confirmLabel,
                style: AppTextStyles.body(dialogContext)
                    .copyWith(color: AppColors.primaryRedDark),
              ),
            ),
          ],
        ),
      ) ??
      false;
}
