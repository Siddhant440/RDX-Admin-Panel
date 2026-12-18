import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:rdx_admin/core/theme/app_colors.dart';
import 'package:rdx_admin/core/theme/text_styles.dart';
import 'package:rdx_admin/core/utils/responsive_size.dart';
import 'package:rdx_admin/models/inventory_item_model.dart';

TextInputFormatter inventoryQuantityInputFormatter() {
  final numberPattern = RegExp(r'^\d*\.?\d*$');
  return TextInputFormatter.withFunction((oldValue, newValue) {
    return numberPattern.hasMatch(newValue.text) ? newValue : oldValue;
  });
}

String formatInventoryQuantity(InventoryItemModel item, double quantity) {
  String format(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toStringAsFixed(1);

  if (item.portionSize <= 0 ||
      item.portionUnit == null ||
      item.portionUnit!.isEmpty) {
    return '${format(quantity)} ${item.unit}';
  }

  var whole = quantity.floorToDouble();
  var portions = ((quantity - whole) * item.portionSize);
  final roundedPortions = double.parse(portions.toStringAsFixed(4));
  if (roundedPortions >= item.portionSize) {
    whole += 1;
    portions = 0;
  } else {
    portions = roundedPortions;
  }
  return '${format(whole)} ${item.unit} + '
      '${format(portions)} ${item.portionUnit}';
}

class InventoryStockStatusBadge extends StatelessWidget {
  final StockStatus status;

  const InventoryStockStatusBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      StockStatus.critical => ('Critical', AppColors.danger),
      StockStatus.outOfStock => ('Out of stock', AppColors.danger),
      StockStatus.lowStock => ('Low stock', AppColors.warning),
      StockStatus.inStock => ('In stock', AppColors.success),
    };

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: context.w(8),
          vertical: context.h(4),
        ),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: AppTextStyles.bodySmallSemi(context).copyWith(
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class InventoryStockVariancePreview extends StatelessWidget {
  final InventoryItemModel item;
  final double addedQuantity;
  final double usedQuantity;

  const InventoryStockVariancePreview({
    super.key,
    required this.item,
    required this.addedQuantity,
    required this.usedQuantity,
  });

  @override
  Widget build(BuildContext context) {
    if (addedQuantity <= 0 && usedQuantity <= 0) {
      return Text('—', style: AppTextStyles.body(context));
    }

    if (usedQuantity > item.quantity) {
      return Text(
        'Invalid',
        style: AppTextStyles.bodySemi(context).copyWith(
          color: AppColors.danger,
        ),
      );
    }

    final difference = addedQuantity - usedQuantity;
    final resultingStock =
        formatInventoryQuantity(item, item.quantity + difference);
    final resultDescription = usedQuantity > 0
        ? '($resultingStock remains)'
        : '($resultingStock total)';
    final colors = AppColors.of(context);
    final varianceColor = difference > 0
        ? AppColors.success
        : difference < 0
            ? AppColors.danger
            : colors.textSecondary;
    final varianceLabel = difference > 0
        ? '+${formatInventoryQuantity(item, difference)}'
        : difference < 0
            ? '-${formatInventoryQuantity(item, -difference)}'
            : formatInventoryQuantity(item, 0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          varianceLabel,
          style: AppTextStyles.bodySemi(context).copyWith(
            color: varianceColor,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        SizedBox(height: context.h(2)),
        Text(
          resultDescription,
          style: AppTextStyles.body(context).copyWith(
            color: colors.textSecondary,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
