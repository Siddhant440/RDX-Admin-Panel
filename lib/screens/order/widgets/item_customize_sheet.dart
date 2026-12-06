import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/text_styles.dart';
import '../../../core/utils/responsive_size.dart';
import '../../../models/menu_item_model.dart';
import '../../../providers/cart_provider.dart';
import '../../../widgets/buttons/rdx_action_button.dart';

/// Bottom sheet shown when "+ Add" is tapped on an item that has sizes.
/// Lists only that item's sizes with their prices.
class ItemCustomizeSheet extends ConsumerStatefulWidget {
  final MenuItemModel item;

  /// true on wide screens: rendered inside a centered dialog instead of a
  /// bottom sheet (rounded on all corners, no drag handle).
  final bool asDialog;

  const ItemCustomizeSheet({
    super.key,
    required this.item,
    this.asDialog = false,
  });

  @override
  ConsumerState<ItemCustomizeSheet> createState() => _ItemCustomizeSheetState();
}

class _ItemCustomizeSheetState extends ConsumerState<ItemCustomizeSheet> {
  MenuItemSize? _selected;
  int _quantity = 1;
  bool _isCloseHovered = false;

  @override
  void initState() {
    super.initState();
    final sizes = widget.item.sizes;
    _selected = sizes.isNotEmpty ? sizes.first : null;
  }

  void _submit() {
    final size = _selected;
    if (size == null) return;
    ref.read(cartProvider.notifier).addItem(
          menuItem: widget.item,
          quantity: _quantity,
          size: size.name,
          sizePrice: size.price,
        );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final selected = _selected;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.84,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: widget.asDialog
            ? BorderRadius.circular(context.h(20))
            : BorderRadius.vertical(top: Radius.circular(context.h(24))),
        border: Border.all(color: colors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!widget.asDialog) ...[
              SizedBox(height: context.h(10)),
              Container(
                width: context.w(42),
                height: context.h(4),
                decoration: BoxDecoration(
                  color: colors.border,
                  borderRadius: BorderRadius.circular(context.h(2)),
                ),
              ),
            ],
            _buildItemHeader(context, colors),
            Divider(height: 1, color: colors.divider),
            Padding(
              padding: EdgeInsets.fromLTRB(
                context.w(20),
                context.h(16),
                context.w(20),
                context.h(8),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Choose your size',
                          style: AppTextStyles.bodyLargeSemi(context)
                              .copyWith(color: colors.textPrimary),
                        ),
                        SizedBox(height: context.h(3)),
                        Text(
                          'Select one option to add this item',
                          style: AppTextStyles.body(context)
                              .copyWith(color: colors.textMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                context.w(20),
                context.h(6),
                context.w(20),
                context.h(18),
              ),
              child: Row(
                children: [
                  for (var index = 0;
                      index < widget.item.sizes.length;
                      index++) ...[
                    if (index > 0) SizedBox(width: context.w(10)),
                    Expanded(
                      child: _sizeTile(
                        colors,
                        widget.item.sizes[index],
                        widget.item.sizes[index] == selected,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Container(
              padding: EdgeInsets.fromLTRB(
                context.w(20),
                context.h(14),
                context.w(20),
                context.h(18),
              ),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: colors.divider)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      _quantityButton(
                        icon: Icons.remove_rounded,
                        tooltip: 'Decrease quantity',
                        onPressed: _quantity > 1
                            ? () => setState(() => _quantity--)
                            : null,
                      ),
                      Padding(
                        padding:
                            EdgeInsets.symmetric(horizontal: context.w(12)),
                        child: Text(
                          '$_quantity',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.bodyLargeSemi(context)
                              .copyWith(color: colors.textPrimary),
                        ),
                      ),
                      _quantityButton(
                        icon: Icons.add_rounded,
                        tooltip: 'Increase quantity',
                        onPressed: () => setState(() => _quantity++),
                      ),
                      const Spacer(),
                      Text(
                        selected == null
                            ? '—'
                            : '₹${(selected.price * _quantity).toStringAsFixed(0)}',
                        style: AppTextStyles.bodyLargeSemi(context)
                            .copyWith(color: AppColors.primary),
                      ),
                    ],
                  ),
                  SizedBox(height: context.h(12)),
                  SizedBox(
                    height: context.h(46),
                    child: RdxActionButton(
                      label: 'Add to Cart',
                      isPrimary: true,
                      onPressed: selected == null ? null : _submit,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildItemHeader(BuildContext context, AppColorScheme colors) {
    final imageUrl = widget.item.imageUrl.trim();
    final dietaryColor = switch (widget.item.dietaryType) {
      DietaryType.veg => colors.success,
      DietaryType.nonVeg => colors.danger,
      DietaryType.egg => colors.warning,
    };
    final dietaryLabel = switch (widget.item.dietaryType) {
      DietaryType.veg => 'Veg',
      DietaryType.nonVeg => 'Non-Veg',
      DietaryType.egg => 'Contains Egg',
    };

    return Padding(
      padding: EdgeInsets.fromLTRB(
        context.w(20),
        context.h(18),
        context.w(12),
        context.h(16),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(context.h(13)),
            child: Container(
              width: context.h(64),
              height: context.h(64),
              color: colors.surfaceVariant,
              child: imageUrl.isEmpty
                  ? Icon(
                      Icons.restaurant_rounded,
                      size: context.h(26),
                      color: colors.textMuted,
                    )
                  : Image.network(
                      imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Icon(
                        Icons.restaurant_rounded,
                        size: context.h(26),
                        color: colors.textMuted,
                      ),
                    ),
            ),
          ),
          SizedBox(width: context.w(14)),
          Expanded(
            child: SizedBox(
              height: context.h(64),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.item.category,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodySmall(context)
                        .copyWith(color: colors.textMuted),
                  ),
                  Text(
                    widget.item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodyLargeSemi(context)
                        .copyWith(color: colors.textPrimary),
                  ),
                  Text(
                    dietaryLabel,
                    style: AppTextStyles.bodySmallSemi(context)
                        .copyWith(color: dietaryColor),
                  ),
                ],
              ),
            ),
          ),
          _closeButton(context, colors),
        ],
      ),
    );
  }

  Widget _closeButton(BuildContext context, AppColorScheme colors) {
    return Tooltip(
      message: 'Close',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _isCloseHovered = true),
        onExit: (_) => setState(() => _isCloseHovered = false),
        child: GestureDetector(
          onTap: () => Navigator.of(context).pop(),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: context.h(32),
            height: context.h(32),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _isCloseHovered ? AppColors.primary : colors.surface,
            ),
            child: Icon(
              Icons.close_rounded,
              size: context.h(18),
              color: _isCloseHovered ? AppColors.white : AppColors.primary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _quantityButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback? onPressed,
  }) {
    final size = context.h(30);
    final enabled = onPressed != null;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(context.h(6)),
          child: Ink(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: enabled ? 1 : 0.45),
              borderRadius: BorderRadius.circular(context.h(6)),
            ),
            child: Icon(
              icon,
              size: context.h(16),
              color: AppColors.white,
            ),
          ),
        ),
      ),
    );
  }

  Widget _sizeTile(AppColorScheme colors, MenuItemSize size, bool isSelected) {
    return Semantics(
      button: true,
      selected: isSelected,
      label: size.name,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => setState(() => _selected = size),
          borderRadius: BorderRadius.circular(context.h(12)),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            height: context.h(48),
            padding: EdgeInsets.symmetric(horizontal: context.w(8)),
            decoration: BoxDecoration(
              color: isSelected
                  ? AppColors.primary.withValues(alpha: 0.07)
                  : colors.surface,
              borderRadius: BorderRadius.circular(context.h(12)),
              border: Border.all(
                color: isSelected ? AppColors.primary : colors.border,
                width: isSelected ? 1.5 : 1,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              size.name,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.bodySemi(context).copyWith(
                color: isSelected ? AppColors.primary : colors.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens [ItemCustomizeSheet] for sized items. Items without sizes have
/// nothing to choose, so they are added to the cart directly.
Future<void> showItemCustomizeSheet(BuildContext context, MenuItemModel item) {
  if (!item.hasSizes) {
    ProviderScope.containerOf(context, listen: false)
        .read(cartProvider.notifier)
        .addItem(menuItem: item);
    return Future<void>.value();
  }
  // Wide screens: a centered dialog looks better than a full-width sheet.
  if (MediaQuery.sizeOf(context).width >= 900) {
    return showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: ItemCustomizeSheet(item: item, asDialog: true),
        ),
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => ItemCustomizeSheet(item: item),
  );
}
