import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/errors/error_handler.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/responsive.dart';
import '../../../models/product_model.dart';
import '../../../providers/cart_provider.dart';
import '../../../providers/product_provider.dart';
import '../../menu/widgets/menu_item_card.dart';
import '../../../widgets/empty_state_message.dart';
import '../../../widgets/screen_loading_shimmers.dart';
import '../../../widgets/priority_bottom_sheet.dart';

void showCartAddOnSheet(BuildContext context, WidgetRef ref) {
  showPriorityBottomSheet<void>(
    context: context,
    ref: ref,
    isScrollControlled: true,
    useSafeArea: true,
    enableDrag: true,
    isDismissible: true,
    backgroundColor: AppColors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(context.w(25)),
      ),
    ),
    builder: (_) => const CartAddOnSheet(),
  );
}

class CartAddOnSheet extends ConsumerStatefulWidget {
  final bool embedded;
  final VoidCallback? onClose;
  final ScrollController? scrollController;

  const CartAddOnSheet({
    super.key,
    this.embedded = false,
    this.onClose,
    this.scrollController,
  });

  @override
  ConsumerState<CartAddOnSheet> createState() => _CartAddOnSheetState();
}

class _CartAddOnSheetState extends ConsumerState<CartAddOnSheet> {
  Future<void> _addProduct(BuildContext context, ProductModel product) async {
    try {
      await ref.read(cartControllerProvider.notifier).addProduct(product);
    } catch (error, stackTrace) {
      if (!context.mounted) return;
      final exception = ErrorHandler.handle(
        error,
        stackTrace: stackTrace,
        context: 'Cart',
        operation: 'add recommended item',
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(exception.message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartControllerProvider);
    final productsAsync = ref.watch(productsProvider);

    Widget content(ScrollController? scrollController) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // No close/cross button here.
          // The modal bottom sheet is dismissed by:
          // 1. tapping outside
          // 2. pulling down
          // 3. system back gesture/button

          Expanded(
            child: productsAsync.when(
              loading: () => const MenuCatalogLoadingShimmer(),
              error: (error, stackTrace) => screenErrorView(
                error,
                stackTrace: stackTrace,
                onRetry: () => ref.invalidate(productsProvider),
              ),
              data: (products) {
                final cartItemsById = {
                  for (final item in cart) item.product.id: item,
                };
                final cartPositionById = {
                  for (var i = 0; i < cart.length; i++) cart[i].product.id: i,
                };
                final availableProducts = products.where((product) {
                  return product.isAvailable && !product.isConfiguredExtra;
                }).toList()
                  ..sort((a, b) {
                    final aCartItem = cartItemsById[a.id];
                    final bCartItem = cartItemsById[b.id];
                    if (aCartItem != null || bCartItem != null) {
                      if (aCartItem == null) return 1;
                      if (bCartItem == null) return -1;

                      final aSelectedAt = aCartItem.selectedAt;
                      final bSelectedAt = bCartItem.selectedAt;
                      if (aSelectedAt != null && bSelectedAt != null) {
                        final selectionOrder =
                            bSelectedAt.compareTo(aSelectedAt);
                        if (selectionOrder != 0) return selectionOrder;
                      } else if (aSelectedAt != null) {
                        return -1;
                      } else if (bSelectedAt != null) {
                        return 1;
                      }

                      final cartOrder = cartPositionById[b.id]!
                          .compareTo(cartPositionById[a.id]!);
                      if (cartOrder != 0) return cartOrder;
                    }

                    final order = a.sortOrder.compareTo(b.sortOrder);

                    return order != 0
                        ? order
                        : a.name.toLowerCase().compareTo(
                              b.name.toLowerCase(),
                            );
                  });

                if (availableProducts.isEmpty) {
                  return const EmptyStateMessage(
                    message: 'No available items right now',
                  );
                }

                return SingleChildScrollView(
                  controller: scrollController,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final spacing = context.w(10);
                      final cardWidth = (constraints.maxWidth - spacing) / 2;

                      return Wrap(
                        alignment: WrapAlignment.start,
                        crossAxisAlignment: WrapCrossAlignment.start,
                        spacing: spacing,
                        runSpacing: context.h(8),
                        children: availableProducts.map((product) {
                          return SizedBox(
                            width: cardWidth,
                            child: MenuItemCard(
                              product: product,
                              onAdd: () => unawaited(
                                _addProduct(context, product),
                              ),
                            ),
                          );
                        }).toList(),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      );
    }

    // Existing standalone behavior remains available.
    if (widget.embedded) {
      return content(widget.scrollController);
    }

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.55,
      maxChildSize: 0.95,
      shouldCloseOnMinExtent: true,
      builder: (context, scrollController) {
        return content(scrollController);
      },
    );
  }
}
