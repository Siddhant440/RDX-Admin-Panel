import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/text_styles.dart';
import '../models/menu_item_model.dart';

class ProductSizeChip extends StatelessWidget {
  final MenuItemSize size;
  final bool selected;
  final VoidCallback onSelected;

  const ProductSizeChip({
    super.key,
    required this.size,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    const selectedColor = AppColors.primaryRedDark;
    return Theme(
      data: Theme.of(context).copyWith(
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        hoverColor: Colors.transparent,
        colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: selectedColor,
              secondary: selectedColor,
            ),
      ),
      child: ChoiceChip(
        showCheckmark: false,
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${size.name} · ₹${size.price.toStringAsFixed(0)}',
              style: AppTextStyles.bodySmall(context).copyWith(
                  color: selected ? selectedColor : AppColors.textPrimary),
            ),
          ],
        ),
        selected: selected,
        onSelected: (_) => onSelected(),
        selectedColor: selectedColor.withValues(alpha: 0.14),
        backgroundColor: AppColors.surfaceLight,
        side: BorderSide(
          color: selected ? selectedColor : AppColors.border,
        ),
      ),
    );
  }
}
