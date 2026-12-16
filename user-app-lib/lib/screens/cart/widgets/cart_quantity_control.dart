import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/text_styles.dart';
import '../../../core/utils/responsive.dart';

class CartQuantityControl extends StatelessWidget {
  final int quantity;
  final VoidCallback onAdd;
  final VoidCallback onDecrease;
  final double addButtonWidth;
  final double addButtonHeight;

  const CartQuantityControl({
    super.key,
    required this.quantity,
    required this.onAdd,
    required this.onDecrease,
    this.addButtonWidth = 96,
    this.addButtonHeight = 38,
  });

  @override
  Widget build(BuildContext context) {
    final hasQuantity = quantity > 0;

    return SizedBox(
      width: addButtonWidth,
      height: addButtonHeight,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.primaryRedDark,
          borderRadius: BorderRadius.circular(context.w(30)),
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: child,
          ),
          child: hasQuantity
              ? Padding(
                  key: const ValueKey('quantity'),
                  padding: EdgeInsets.symmetric(horizontal: context.w(3)),
                  child: Row(
                    mainAxisSize: MainAxisSize.max,
                    children: [
                      _quantityButton(
                        context,
                        Icons.remove,
                        'Decrease quantity',
                        onDecrease,
                      ),
                      Expanded(
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '$quantity',
                              style: AppTextStyles.bodySmallSemi(context)
                                  .copyWith(color: AppColors.textPrimary),
                            ),
                          ),
                        ),
                      ),
                      _quantityButton(
                        context,
                        Icons.add,
                        'Increase quantity',
                        onAdd,
                      ),
                    ],
                  ),
                )
              : InkWell(
                  key: const ValueKey('add'),
                  onTap: onAdd,
                  borderRadius: BorderRadius.circular(context.w(30)),
                  child: SizedBox(
                    width: addButtonWidth,
                    height: addButtonHeight,
                    child: Center(
                      child: Text(
                        'Add',
                        style: AppTextStyles.bodySmall(context)
                            .copyWith(color: AppColors.textPrimary),
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _quantityButton(
    BuildContext context,
    IconData icon,
    String tooltip,
    VoidCallback onTap,
  ) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(context.w(24)),
        child: SizedBox(
          width: 36,
          height: addButtonHeight,
          child: Center(
            child: Icon(
              icon,
              color: AppColors.textPrimary,
              size: context.w(20),
            ),
          ),
        ),
      ),
    );
  }
}
