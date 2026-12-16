import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/text_styles.dart';
import '../core/utils/responsive.dart';
import '../models/menu_item_model.dart';

class DietaryBadge extends StatelessWidget {
  final DietaryType type;
  final double iconSize;
  final double fontSize;
  final double spacing;

  const DietaryBadge({
    super.key,
    required this.type,
    this.iconSize = 20,
    this.fontSize = 14,
    this.spacing = 5,
  });

  @override
  Widget build(BuildContext context) {
    final color = type == DietaryType.veg
        ? AppColors.success
        : type == DietaryType.egg
            ? AppColors.warning
            : AppColors.primaryRedDark;
    final label = switch (type) {
      DietaryType.veg => 'veg',
      DietaryType.egg => 'egg',
      DietaryType.nonVeg => 'non veg',
    };
    final icon = switch (type) {
      DietaryType.veg => Icons.eco_outlined,
      DietaryType.egg => Icons.egg_alt_outlined,
      DietaryType.nonVeg => Icons.set_meal_outlined,
    };

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: context.w(iconSize), color: color),
        SizedBox(width: context.w(spacing)),
        Text(
          label,
          style: AppTextStyles.bodySmallSemi(context).copyWith(color: color),
        ),
      ],
    );
  }
}
