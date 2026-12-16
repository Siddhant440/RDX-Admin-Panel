import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/text_styles.dart';
import '../core/utils/responsive.dart';
import '../models/menu_item_model.dart';
import 'custom_button.dart';
import 'product_size_chip.dart';
import 'priority_bottom_sheet.dart';

Future<void> showSizedProductAddSheet(
  BuildContext context, {
  required WidgetRef ref,
  required MenuItemModel product,
  required void Function(MenuItemSize size, int quantity) onAdd,
}) async {
  await showPriorityBottomSheet<void>(
    context: context,
    ref: ref,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(context.w(24)),
      ),
    ),
    builder: (context) => _SizedProductAddSheet(
      product: product,
      onAdd: onAdd,
    ),
  );
}

class _SizedProductAddSheet extends StatefulWidget {
  final MenuItemModel product;
  final void Function(MenuItemSize size, int quantity) onAdd;

  const _SizedProductAddSheet({
    required this.product,
    required this.onAdd,
  });

  @override
  State<_SizedProductAddSheet> createState() => _SizedProductAddSheetState();
}

class _SizedProductAddSheetState extends State<_SizedProductAddSheet> {
  late MenuItemSize _selectedSize;
  int _quantity = 1;

  @override
  void initState() {
    super.initState();
    _selectedSize = widget.product.sizes.reduce(
      (a, b) => a.price <= b.price ? a : b,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.product.name, style: AppTextStyles.h3(context)),
        SizedBox(height: context.h(20)),
        Text('Choose a size', style: AppTextStyles.bodyLarge(context)),
        SizedBox(height: context.h(10)),
        Wrap(
          spacing: context.w(8),
          runSpacing: context.h(8),
          children: widget.product.sizes.map((size) {
            final selected = size.name == _selectedSize.name;
            return ProductSizeChip(
              size: size,
              selected: selected,
              onSelected: () => setState(() => _selectedSize = size),
            );
          }).toList(),
        ),
        SizedBox(height: context.h(20)),
        Row(
          children: [
            Text('Quantity', style: AppTextStyles.bodyLarge(context)),
            const Spacer(),
            IconButton(
              onPressed:
                  _quantity > 1 ? () => setState(() => _quantity--) : null,
              icon: const Icon(Icons.remove_circle_outline),
            ),
            Text('$_quantity', style: AppTextStyles.bodyLarge(context)),
            IconButton(
              onPressed:
                  _quantity < 99 ? () => setState(() => _quantity++) : null,
              icon: const Icon(Icons.add_circle_outline),
            ),
          ],
        ),
        SizedBox(height: context.h(12)),
        CustomButton(
          label: 'Add',
          onPressed: () {
            widget.onAdd(_selectedSize, _quantity);
            Navigator.of(context).pop();
          },
        ),
      ],
    );
  }
}
