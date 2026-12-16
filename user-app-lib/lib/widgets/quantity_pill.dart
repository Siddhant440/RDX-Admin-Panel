import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/text_styles.dart';
import '../core/utils/responsive.dart';

class QuantityPill extends StatelessWidget {
  const QuantityPill({
    super.key,
    required this.quantity,
    required this.onDecrease,
    required this.onIncrease,
    this.backgroundColor = AppColors.surfaceLight,
    this.foregroundColor = AppColors.textPrimary,
    this.iconColor,
    this.width = 120,
  });

  final int quantity;
  final VoidCallback? onDecrease;
  final VoidCallback onIncrease;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color? iconColor;
  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: context.w(width),
      height: context.h(40),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: context.w(4)),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(context.w(50)),
        ),
        child: Row(
          children: [
            _quantityIcon(context, Icons.remove, onDecrease),
            Expanded(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '$quantity',
                    style: AppTextStyles.bodyLargeSemi(context)
                        .copyWith(color: foregroundColor),
                  ),
                ),
              ),
            ),
            _quantityIcon(context, Icons.add, onIncrease),
          ],
        ),
      ),
    );
  }

  Widget _quantityIcon(
    BuildContext context,
    IconData icon,
    VoidCallback? onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(context.w(24)),
      child: SizedBox(
        width: context.w(36),
        height: context.h(40),
        child: Icon(
          icon,
          size: context.w(18),
          color: onTap == null
              ? AppColors.textMuted
              : iconColor ?? foregroundColor,
        ),
      ),
    );
  }
}
