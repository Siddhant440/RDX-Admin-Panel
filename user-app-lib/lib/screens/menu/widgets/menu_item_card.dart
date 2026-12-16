// import 'package:flutter/material.dart';
// import 'package:flutter_riverpod/flutter_riverpod.dart';
// import 'package:cached_network_image/cached_network_image.dart';
// import 'package:go_router/go_router.dart';
// import '../../../core/theme/app_colors.dart';
// import '../../../core/theme/text_styles.dart';
// import '../../../core/utils/responsive.dart';
// import '../../../models/menu_item_model.dart';
// import '../../../providers/cart_provider.dart';
// import '../../../widgets/cart_quantity_control.dart';
// import '../../../widgets/dietary_badge.dart';

// class MenuItemCard extends ConsumerWidget {
//   final MenuItemModel product;
//   final VoidCallback onAdd;

//   const MenuItemCard({
//     super.key,
//     required this.product,
//     required this.onAdd,
//   });

//   @override
//   Widget build(BuildContext context, WidgetRef ref) {
//     final chipTags =
//         product.tags.where((tag) => tag.toLowerCase() != 'featured').toList();
//     final quantity = ref.watch(cartControllerProvider).fold<int>(
//           0,
//           (currentQuantity, item) =>
//               item.product.id == product.id ? item.quantity : currentQuantity,
//         );

//     return InkWell(
//       onTap: () => context.pushNamed(
//         'productDetail',
//         extra: product,
//       ),
//       borderRadius: BorderRadius.circular(context.w(12)),
//       child: Container(
//         decoration: BoxDecoration(
//           color: AppColors.surface,
//           borderRadius: BorderRadius.circular(context.w(12)),
//           border: Border.all(color: AppColors.border),
//         ),
//         child: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           mainAxisSize: MainAxisSize.min,
//           children: [
//             ClipRRect(
//               borderRadius: BorderRadius.vertical(
//                 top: Radius.circular(context.w(12)),
//               ),
//               child: SizedBox(
//                 height: context.h(108),
//                 width: double.infinity,
//                 child: Stack(
//                   fit: StackFit.expand,
//                   children: [
//                     product.imageUrl.isNotEmpty
//                         ? CachedNetworkImage(
//                             imageUrl: product.imageUrl,
//                             fit: BoxFit.cover,
//                             placeholder: (_, __) => Container(
//                               color: AppColors.surfaceLight,
//                               child: const Center(
//                                 child: CircularProgressIndicator(
//                                   strokeWidth: 2,
//                                   color: AppColors.primaryRedDark,
//                                 ),
//                               ),
//                             ),
//                             errorWidget: (_, __, ___) =>
//                                 _imagePlaceholder(context),
//                           )
//                         : _imagePlaceholder(context),
//                     if (product.dietaryTypeString.isNotEmpty)
//                       Positioned(
//                         top: context.h(7),
//                         left: context.w(7),
//                         child: DietaryBadge(type: product.dietaryType),
//                       ),
//                   ],
//                 ),
//               ),
//             ),
//             Padding(
//               padding: EdgeInsets.fromLTRB(
//                 context.w(9),
//                 context.h(7),
//                 context.w(9),
//                 context.h(8),
//               ),
//               child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 mainAxisSize: MainAxisSize.min,
//                 children: [
//                   if (product.category.isNotEmpty) ...[
//                     Text(
//                       product.category,
//                       style: AppTextStyles.bodySmallSemi(context).copyWith(// color: AppColors.primaryRedDark, // //),
//                     ),
//                     SizedBox(height: context.h(2)),
//                   ],
//                   Text(
//                     product.name.isEmpty ? 'Untitled' : product.name,
//                     maxLines: 2,
//                     overflow: TextOverflow.ellipsis,
//                     style: AppTextStyles.bodyLargeSemi(context).copyWith(// color: AppColors.textPrimary, // // height: 1.3, //),
//                   ),
//                   SizedBox(height: context.h(3)),
//                   if (product.ingredients.isNotEmpty) ...[
//                     Text(
//                       product.ingredients.join(', '),
//                       maxLines: 1,
//                       overflow: TextOverflow.ellipsis,
//                       style: AppTextStyles.bodySmall(context)
//                           .copyWith(color: AppColors.textMuted),
//                     ),
//                   ] else if (product.description.isNotEmpty) ...[
//                     Text(
//                       product.description,
//                       maxLines: 2,
//                       overflow: TextOverflow.ellipsis,
//                       style: AppTextStyles.bodySmall(context)
//                           .copyWith(color: AppColors.textMuted),
//                     ),
//                   ],
//                   if (chipTags.isNotEmpty) ...[
//                     SizedBox(height: context.h(5)),
//                     Wrap(
//                       spacing: context.w(4),
//                       runSpacing: context.h(3),
//                       children: chipTags
//                           .take(3)
//                           .map((tag) => Container(
//                                 padding: EdgeInsets.symmetric(
//                                   horizontal: context.w(6),
//                                   vertical: context.h(3),
//                                 ),
//                                 decoration: BoxDecoration(
//                                   color: AppColors.surfaceLight,
//                                   borderRadius: BorderRadius.circular(
//                                     context.h(10),
//                                   ),
//                                 ),
//                                 child: Text(
//                                   tag,
//                                   style:
//                                       AppTextStyles.bodySmall(context).copyWith(// color: AppColors.textMuted, // //),
//                                 ),
//                               ))
//                           .toList(),
//                     ),
//                   ],
//                   SizedBox(height: context.h(3)),
//                   Row(
//                     mainAxisAlignment: MainAxisAlignment.spaceBetween,
//                     children: [
//                       Text(
//                         '₹${product.price.toStringAsFixed(0)}',
//                         style: AppTextStyles.bodyLargeSemi(context).copyWith(// color: AppColors.primaryRedDark, // // height: 1.3, //),
//                       ),
//                       CartQuantityControl(
//                         quantity: quantity,
//                         onAdd: onAdd,
//                         onDecrease: () => ref
//                             .read(cartControllerProvider.notifier)
//                             .updateQuantity(product.id, quantity - 1),
//                       ),
//                     ],
//                   ),
//                 ],
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }

//   Widget _imagePlaceholder(BuildContext context) {
//     return Container(
//       width: double.infinity,
//       height: context.h(108),
//       color: AppColors.surfaceLight,
//       child: Icon(
//         Icons.restaurant_menu,
//         size: context.w(36),
//         color: AppColors.textMuted,
//       ),
//     );
//   }
// }
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/errors/error_handler.dart';
import '../../../models/menu_item_model.dart';
import '../../../providers/cart_provider.dart';
import '../../cart/widgets/cart_quantity_control.dart';
import '../../cart/widgets/food_item_card.dart';
import '../../../widgets/sized_product_add_sheet.dart';

class MenuItemCard extends ConsumerWidget {
  final MenuItemModel product;
  final VoidCallback onAdd;
  final bool showCartControl;

  const MenuItemCard({
    super.key,
    required this.product,
    required this.onAdd,
    this.showCartControl = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartControllerProvider);
    final productLines =
        cart.where((item) => item.product.id == product.id).toList();
    final quantity = productLines.fold<int>(
      0,
      (currentQuantity, item) => currentQuantity + item.quantity,
    );
    final lastAddedLine = productLines.isEmpty
        ? null
        : productLines.reduce((a, b) {
            if (a.selectedAt == null) return b;
            if (b.selectedAt == null) return a;
            return a.selectedAt!.isAfter(b.selectedAt!) ? a : b;
          });

    void add() {
      if (!product.hasSizes) {
        onAdd();
        return;
      }
      showSizedProductAddSheet(
        context,
        ref: ref,
        product: product,
        onAdd: (size, count) => unawaited(
          _addSizedProduct(context, ref, size, count),
        ),
      );
    }

    return FoodItemCard(
      product: product,
      imageHeight: 155,
      reserveTagSpace: true,
      reserveDescriptionSpace: true,
      contentBottomPadding: 12,
      onTap: () => context.pushNamed(
        'productDetail',
        extra: product,
      ),
      footerAction: showCartControl
          ? CartQuantityControl(
              quantity: quantity,
              addButtonWidth: 96,
              addButtonHeight: 38,
              onAdd: add,
              onDecrease: lastAddedLine == null
                  ? () {}
                  : () async {
                      try {
                        await ref
                            .read(cartControllerProvider.notifier)
                            .decrementQuantity(lastAddedLine.lineKey);
                      } catch (error, stackTrace) {
                        if (context.mounted) {
                          final exception = ErrorHandler.handle(
                            error,
                            stackTrace: stackTrace,
                            context: 'Menu',
                            operation: 'update cart quantity',
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(exception.message),
                            ),
                          );
                        }
                      }
                    },
            )
          : null,
    );
  }

  Future<void> _addSizedProduct(
    BuildContext context,
    WidgetRef ref,
    MenuItemSize size,
    int quantity,
  ) async {
    try {
      await ref.read(cartControllerProvider.notifier).addProduct(
            product,
            quantity: quantity,
            selectedSize: size.name,
          );
    } catch (error, stackTrace) {
      if (!context.mounted) return;
      final exception = ErrorHandler.handle(
        error,
        stackTrace: stackTrace,
        context: 'Menu',
        operation: 'add sized item to cart',
      );
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(exception.message)));
    }
  }
}
