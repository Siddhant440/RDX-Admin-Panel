import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/text_styles.dart';
import '../core/utils/responsive.dart';

class EmptyStateMessage extends StatelessWidget {
  final String message;

  const EmptyStateMessage({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(context.screenGutter),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: AppTextStyles.body(context).copyWith(color: AppColors.textMuted),
        ),
      ),
    );
  }
}
