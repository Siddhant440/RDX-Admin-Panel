import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/text_styles.dart';
import '../core/utils/responsive.dart';

class AppFilterChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final double horizontalPadding;

  const AppFilterChip({
    super.key,
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.horizontalPadding = 40,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(context.w(50)),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: context.w(horizontalPadding),
          vertical: context.h(8),
        ),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryRedDark : AppColors.surfaceLight,
          borderRadius: BorderRadius.circular(context.w(50)),
        ),
        child: Text(
          label,
          style: isSelected
              ? AppTextStyles.bodySmallSemi(context)
                  .copyWith(color: AppColors.textPrimary)
              : AppTextStyles.bodySmall(context)
                  .copyWith(color: AppColors.textPrimary),
        ),
      ),
    );
  }
}
