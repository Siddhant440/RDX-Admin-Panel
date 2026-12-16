import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rdx_app/screens/cart/widgets/food_item_card.dart';
import '../../core/router/app_router.dart';
import '../../core/errors/error_handler.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/error_utils.dart';
import '../../core/utils/responsive.dart';
import '../../models/cart_item_model.dart';
import '../../models/product_model.dart';
import '../../providers/category_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/offer_provider.dart';
import '../../providers/product_provider.dart';
import '../main/main_bottom_nav.dart';
import 'widgets/cart_add_on_sheet.dart';
import 'widgets/cart_offer_progress_banner.dart';
import 'served_with_products.dart';
import '../../widgets/custom_button.dart';
import 'widgets/cart_quantity_control.dart';
import '../../widgets/confirmation_dialog.dart';
import '../../widgets/sized_product_add_sheet.dart';
import '../../widgets/screen_loading_shimmers.dart';

const double _cartProductCardImageHeight = 120;
const double _cartProductCardReservedTagHeight = 32;
const int _cartItemsPageSize = 8;
const int _cartAddOnPageSize = 8;

class CartScreen extends ConsumerStatefulWidget {
  const CartScreen({super.key});

  @override
  ConsumerState<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends ConsumerState<CartScreen> {
  int _visibleCartItemCount = _cartItemsPageSize;

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartControllerProvider);
    final isCartHydrated = ref.watch(cartHydratedProvider);
    final total = ref.watch(cartTotalProvider);
    final itemCount = ref.watch(cartCountProvider);
    final productsAsync = ref.watch(productsProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final serverProgressAsync = ref.watch(serverCartOfferProgressProvider);
    debugPrint(
      '[CartScreen] build: hydrated=$isCartHydrated, '
      'lines=${cart.length}, items=$itemCount, total=$total',
    );

    if (cart.isNotEmpty) {
      final screenError = screenErrorForValues(
        values: <AsyncValue<dynamic>>[
          productsAsync,
          categoriesAsync,
          serverProgressAsync,
        ],
        onRetry: () {
          ref.invalidate(productsProvider);
          ref.invalidate(categoriesProvider);
          ref.invalidate(serverCartOfferProgressProvider);
        },
      );
      if (screenError != null) {
        return Scaffold(
          backgroundColor: AppColors.background,
          body: screenError,
        );
      }
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: !isCartHydrated
            ? const CartLoadingShimmer()
            : cart.isEmpty
                ? const _EmptyCart()
                : Column(
                    children: [
                      Expanded(
                        child: ListView(
                          padding: EdgeInsets.fromLTRB(
                            context.screenGutter,
                            context.h(24),
                            context.screenGutter,
                            context.h(16),
                          ),
                          children: [
                            Text('Your cart', style: AppTextStyles.h1(context)),
                            SizedBox(height: context.h(6)),
                            Text(
                              'Review your selection and make it yours.',
                              style: AppTextStyles.body(context).copyWith(
                                color: AppColors.textMuted,
                              ),
                            ),
                            SizedBox(height: context.h(24)),
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final spacing = context.w(10);
                                final cardWidth =
                                    (constraints.maxWidth - spacing) / 2;

                                return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Wrap(
                                      spacing: spacing,
                                      runSpacing: context.h(8),
                                      children: cart
                                          .take(_visibleCartItemCount)
                                          .map(
                                            (item) => SizedBox(
                                              width: cardWidth,
                                              height: context.h(284),
                                              child: _CartProductCard(
                                                item: item,
                                                onTap: () {
                                                  debugPrint(
                                                    '[CartScreen] Open '
                                                    'product '
                                                    '${item.product.id} '
                                                    'from cart.',
                                                  );
                                                  context.pushNamed(
                                                    'productDetail',
                                                    extra: item.product,
                                                  );
                                                },
                                                onRemove: () => unawaited(
                                                  _runCartMutation(
                                                    context,
                                                    'remove ${item.lineKey}',
                                                    () => ref
                                                        .read(
                                                          cartControllerProvider
                                                              .notifier,
                                                        )
                                                        .removeProduct(
                                                          item.lineKey,
                                                        ),
                                                  ),
                                                ),
                                                onDecrease: () => unawaited(
                                                  _runCartMutation(
                                                    context,
                                                    'decrease ${item.lineKey}',
                                                    () => ref
                                                        .read(
                                                          cartControllerProvider
                                                              .notifier,
                                                        )
                                                        .decrementQuantity(
                                                          item.lineKey,
                                                        ),
                                                  ),
                                                ),
                                                onIncrease: () => unawaited(
                                                  _runCartMutation(
                                                    context,
                                                    'increase ${item.lineKey}',
                                                    () => ref
                                                        .read(
                                                          cartControllerProvider
                                                              .notifier,
                                                        )
                                                        .incrementQuantity(
                                                          item.lineKey,
                                                        ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          )
                                          .toList(),
                                    ),
                                    if (cart.length > _visibleCartItemCount)
                                      Center(
                                        child: TextButton(
                                          onPressed: () => setState(() {
                                            _visibleCartItemCount +=
                                                _cartItemsPageSize;
                                          }),
                                          child: const Text(
                                            'Load more cart items',
                                          ),
                                        ),
                                      ),
                                  ],
                                );
                              },
                            ),
                            _CartAddOnSection(cart: cart),
                          ],
                        ),
                      ),
                      // Bottom summary
                      Container(
                        padding: EdgeInsets.fromLTRB(
                          context.screenGutter,
                          context.h(12),
                          context.screenGutter,
                          context.h(4) +
                              MainBottomNav.contentClearance(context),
                        ),
                        decoration: const BoxDecoration(
                          color: AppColors.background,
                          border: Border(
                            top: BorderSide(color: AppColors.border),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Items:',
                                  style: AppTextStyles.body(context),
                                ),
                                Text(
                                  '$itemCount ${itemCount == 1 ? 'item' : 'items'}',
                                  style: AppTextStyles.body(context),
                                ),
                              ],
                            ),
                            SizedBox(height: context.h(8)),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Total:',
                                  style: AppTextStyles.body(context),
                                ),
                                Text(
                                  '₹${total.toStringAsFixed(0)}',
                                  style: AppTextStyles.h3Bold(context).copyWith(
                                      color: AppColors.primaryRedDark),
                                ),
                              ],
                            ),
                            SizedBox(height: context.h(14)),
                            Row(
                              children: [
                                SizedBox(
                                  width: context.w(140),
                                  height: context.h(56),
                                  child: Material(
                                    color: AppColors.surfaceLight,
                                    borderRadius:
                                        BorderRadius.circular(context.w(50)),
                                    child: InkWell(
                                      borderRadius:
                                          BorderRadius.circular(context.w(50)),
                                      onTap: () async {
                                        debugPrint(
                                          '[CartScreen] Clear all tapped.',
                                        );
                                        final confirmed =
                                            await showConfirmationDialog(
                                          context,
                                        );
                                        debugPrint(
                                          '[CartScreen] Clear all '
                                          'confirmation: $confirmed.',
                                        );
                                        if (confirmed) {
                                          try {
                                            await ref
                                                .read(
                                                  cartControllerProvider
                                                      .notifier,
                                                )
                                                .clear();
                                            debugPrint(
                                              '[CartScreen] Cart cleared.',
                                            );
                                          } catch (error, stackTrace) {
                                            debugPrint(
                                              '[CartScreen] Failed to clear '
                                              'cart: $error',
                                            );
                                            if (context.mounted) {
                                              final exception =
                                                  ErrorHandler.handle(
                                                error,
                                                stackTrace: stackTrace,
                                                context: 'Cart',
                                                operation: 'clear cart',
                                              );
                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(
                                                SnackBar(
                                                  content:
                                                      Text(exception.message),
                                                ),
                                              );
                                            }
                                          }
                                        }
                                      },
                                      child: Center(
                                        child: Text(
                                          'Clear all',
                                          style: AppTextStyles.bodySemi(context)
                                              .copyWith(
                                                  color:
                                                      AppColors.textSecondary),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(width: context.w(10)),
                                Expanded(
                                  child: CustomButton(
                                    label: 'Continue to checkout',
                                    onPressed: () {
                                      debugPrint(
                                        '[CartScreen] Continue to checkout: '
                                        'items=$itemCount, total=$total.',
                                      );
                                      context.push(AppRoutes.checkout);
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }
}

class _CartAddOnSection extends ConsumerStatefulWidget {
  final List<CartItemModel> cart;

  const _CartAddOnSection({required this.cart});

  @override
  ConsumerState<_CartAddOnSection> createState() => _CartAddOnSectionState();
}

class _CartAddOnSectionState extends ConsumerState<_CartAddOnSection> {
  int _visibleRecommendedCount = _cartAddOnPageSize;
  int _visibleDipCount = _cartAddOnPageSize;

  @override
  Widget build(BuildContext context) {
    final cart = widget.cart;
    final products = ref.watch(productsProvider).asData?.value ?? const [];
    final categories = ref.watch(categoriesProvider).asData?.value ?? const [];
    final serverProgressAsync = ref.watch(serverCartOfferProgressProvider);
    final cachedProgress =
        ref.read(cartOfferProgressServiceProvider).readFreshProgress(cart);
    final serverProgress =
        serverProgressAsync.valueOrNull ?? cachedProgress.progress;
    final extraMatches = resolveApplicableExtras(
      cart: cart,
      availableProducts: products,
      categories: categories,
    )
        .where(
          (match) => !cart.any((item) => item.product.id == match.product.id),
        )
        .toList();
    final configuredExtraIds = resolveConfiguredExtraProductIds(
      menuProducts: products,
      categories: categories,
    );
    final isCheckingProgress =
        serverProgressAsync.isLoading && !cachedProgress.isFresh;
    final hasProgressError =
        serverProgressAsync.hasError && !cachedProgress.isFresh;
    final offer = ref.watch(cartProgressOfferProvider);
    final cartProductIds = cart.map((item) => item.product.id).toSet();
    final dipProducts = products
        .where(
          (product) =>
              product.isDip &&
              !product.isConfiguredExtra &&
              product.isAvailable &&
              !configuredExtraIds.contains(product.id) &&
              !cartProductIds.contains(product.id),
        )
        .toList()
      ..sort((a, b) {
        final sortOrder = a.sortOrder.compareTo(b.sortOrder);
        return sortOrder != 0
            ? sortOrder
            : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    final recommendedProducts = products.where((product) {
      if (!product.isAvailable ||
          product.isDip ||
          product.isConfiguredExtra ||
          configuredExtraIds.contains(product.id) ||
          product.displayPrice <= 0 ||
          cartProductIds.contains(product.id)) {
        return false;
      }
      return true;
    }).toList()
      ..sort((a, b) {
        final aIsPopular = a.tags.any((tag) {
          final normalizedTag = tag.trim().toLowerCase();
          return normalizedTag == 'bestseller' || normalizedTag == 'popular';
        });
        final bIsPopular = b.tags.any((tag) {
          final normalizedTag = tag.trim().toLowerCase();
          return normalizedTag == 'bestseller' || normalizedTag == 'popular';
        });
        if (aIsPopular != bIsPopular) return aIsPopular ? -1 : 1;

        final sortOrder = a.sortOrder.compareTo(b.sortOrder);
        return sortOrder != 0
            ? sortOrder
            : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

    final visibleRecommendedProducts =
        recommendedProducts.take(_visibleRecommendedCount).toList();
    final visibleDipProducts = dipProducts.take(_visibleDipCount).toList();

    debugPrint(
      '[CartScreen] add-ons: products=${products.length}, '
      'dips=${dipProducts.length}, '
      'recommended=${recommendedProducts.length}, '
      'offer=${offer?.id ?? 'none'}, '
      'checking=$isCheckingProgress, error=$hasProgressError',
    );

    if (extraMatches.isEmpty &&
        dipProducts.isEmpty &&
        recommendedProducts.isEmpty &&
        offer == null &&
        !isCheckingProgress &&
        !hasProgressError &&
        serverProgress == null) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: EdgeInsets.only(top: context.h(64)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isCheckingProgress)
            _offerProgressStatus(context, isLoading: true)
          else if (hasProgressError)
            _offerProgressStatus(
              context,
              isLoading: false,
              onRetry: () async {
                await ref
                    .read(cartOfferProgressServiceProvider)
                    .invalidateProgress(cart);
                if (context.mounted) {
                  ref.invalidate(serverCartOfferProgressProvider);
                }
              },
            )
          else if (serverProgress case final progress?)
            CartOfferProgressBanner(
              serverProgress: progress,
              isCompact: true,
              disableTapWhenUnlocked: true,
              onTap: () {
                debugPrint('[CartScreen] Open offer add-on sheet.');
                showCartAddOnSheet(context, ref);
              },
            ),
          if (serverProgress != null || isCheckingProgress || hasProgressError)
            SizedBox(height: context.h(18)),
          const Divider(height: 1, color: AppColors.border),
          SizedBox(height: context.h(20)),
          if (recommendedProducts.isNotEmpty) ...[
            Text(
              'Recommended for you',
              style: AppTextStyles.bodyLargeSemi(context),
            ),
            SizedBox(height: context.h(12)),
            SizedBox(
              height: context.h(278),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: visibleRecommendedProducts.length,
                separatorBuilder: (_, __) => SizedBox(width: context.w(10)),
                itemBuilder: (context, index) => _AddOnCard(
                  product: visibleRecommendedProducts[index],
                  onAdd: () => unawaited(
                    _runCartMutation(
                      context,
                      'add recommended '
                      '${visibleRecommendedProducts[index].id}',
                      () => ref
                          .read(cartControllerProvider.notifier)
                          .addProduct(visibleRecommendedProducts[index]),
                    ),
                  ),
                  onAddSized: (size, quantity) => unawaited(
                    _runCartMutation(
                      context,
                      'add recommended '
                      '${visibleRecommendedProducts[index].id} '
                      'size=${size.name} quantity=$quantity',
                      () =>
                          ref.read(cartControllerProvider.notifier).addProduct(
                                visibleRecommendedProducts[index],
                                quantity: quantity,
                                selectedSize: size.name,
                              ),
                    ),
                  ),
                ),
              ),
            ),
            if (recommendedProducts.length > _visibleRecommendedCount)
              Center(
                child: TextButton(
                  onPressed: () => setState(() {
                    _visibleRecommendedCount += _cartAddOnPageSize;
                  }),
                  child: const Text('Load more recommendations'),
                ),
              ),
            if (dipProducts.isNotEmpty || extraMatches.isNotEmpty)
              SizedBox(height: context.h(20)),
          ],
          if (dipProducts.isNotEmpty) ...[
            Text(
              'Dips',
              style: AppTextStyles.bodyLargeSemi(context),
            ),
            SizedBox(height: context.h(12)),
            SizedBox(
              height: context.h(278),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: visibleDipProducts.length,
                separatorBuilder: (_, __) => SizedBox(width: context.w(10)),
                itemBuilder: (context, index) {
                  final product = visibleDipProducts[index];
                  return _AddOnCard(
                    product: product,
                    onAdd: () => unawaited(
                      _runCartMutation(
                        context,
                        'add dip ${product.id}',
                        () => ref
                            .read(cartControllerProvider.notifier)
                            .addProduct(product),
                      ),
                    ),
                    onAddSized: (size, quantity) => unawaited(
                      _runCartMutation(
                        context,
                        'add dip ${product.id} size=${size.name} '
                        'quantity=$quantity',
                        () => ref
                            .read(cartControllerProvider.notifier)
                            .addProduct(
                              product,
                              quantity: quantity,
                              selectedSize: size.name,
                            ),
                      ),
                    ),
                  );
                },
              ),
            ),
            if (dipProducts.length > _visibleDipCount)
              Center(
                child: TextButton(
                  onPressed: () => setState(() {
                    _visibleDipCount += _cartAddOnPageSize;
                  }),
                  child: const Text('Load more dips'),
                ),
              ),
            if (extraMatches.isNotEmpty) SizedBox(height: context.h(20)),
          ],
          if (extraMatches.isNotEmpty) ...[
            Text(
              'Extras',
              style: AppTextStyles.bodyLargeSemi(context),
            ),
            SizedBox(height: context.h(12)),
            SizedBox(
              height: context.h(278),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: extraMatches.length,
                separatorBuilder: (_, __) => SizedBox(width: context.w(10)),
                itemBuilder: (context, index) {
                  final match = extraMatches[index];
                  final product = match.product;
                  return _AddOnCard(
                    product: product,
                    onAdd: () => unawaited(
                      _runCartMutation(
                        context,
                        'add served-with ${product.id}',
                        () => ref
                            .read(cartControllerProvider.notifier)
                            .addProduct(
                              product,
                              extraForProductId: match.forProduct.id,
                            ),
                      ),
                    ),
                    onAddSized: (size, quantity) => unawaited(
                      _runCartMutation(
                        context,
                        'add served-with ${product.id} size=${size.name} '
                        'quantity=$quantity',
                        () => ref
                            .read(cartControllerProvider.notifier)
                            .addProduct(
                              product,
                              quantity: quantity,
                              selectedSize: size.name,
                              extraForProductId: match.forProduct.id,
                            ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _offerProgressStatus(
    BuildContext context, {
    required bool isLoading,
    VoidCallback? onRetry,
  }) {
    const statusColor = AppColors.info;
    return SizedBox(
      height: context.h(48),
      child: Material(
        color: statusColor,
        borderRadius: BorderRadius.circular(context.w(40)),
        child: InkWell(
          onTap: isLoading ? null : onRetry,
          borderRadius: BorderRadius.circular(context.w(40)),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: context.w(14)),
            child: Row(
              children: [
                SizedBox(
                  width: context.w(20),
                  height: context.w(20),
                  child: isLoading
                      ? const CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.textPrimary,
                        )
                      : const Icon(
                          Icons.refresh_rounded,
                          color: AppColors.textPrimary,
                        ),
                ),
                SizedBox(width: context.w(12)),
                Expanded(
                  child: Text(
                    isLoading
                        ? 'Checking offers...'
                        : "Couldn't check offers. Tap to retry.",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodySmallSemi(context)
                        .copyWith(color: AppColors.textPrimary),
                  ),
                ),
                SizedBox(width: context.w(20)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _runCartMutation(
  BuildContext context,
  String label,
  Future<void> Function() mutation,
) async {
  debugPrint('[CartScreen] Cart mutation started: $label.');
  try {
    await mutation();
    debugPrint('[CartScreen] Cart mutation completed: $label.');
  } catch (error, stackTrace) {
    debugPrint('[CartScreen] Cart mutation failed ($label): $error');
    debugPrintStack(stackTrace: stackTrace);
    if (!context.mounted) return;
    final exception = ErrorHandler.handle(
      error,
      stackTrace: stackTrace,
      context: 'Cart',
      operation: label,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(exception.message)),
    );
  }
}

class _AddOnCard extends ConsumerWidget {
  final ProductModel product;
  final VoidCallback onAdd;
  final void Function(MenuItemSize size, int quantity) onAddSized;

  const _AddOnCard({
    required this.product,
    required this.onAdd,
    required this.onAddSized,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Uses the cart-list card sizing: half the content width, natural height.
    // Description space is reserved so every add-on card has the same height.
    final cardWidth = (MediaQuery.of(context).size.width -
            2 * context.screenGutter -
            context.w(10)) /
        2;
    return Align(
      alignment: Alignment.topCenter,
      child: SizedBox(
        width: cardWidth,
        child: FoodItemCard(
          product: product,
          imageHeight: _cartProductCardImageHeight,
          reserveDescriptionSpace: true,
          reserveTagSpace: true,
          reservedTagHeight: _cartProductCardReservedTagHeight,
          categoryLabel: product.category,
          priceLabel: '₹${product.displayPrice.toStringAsFixed(0)}',
          onTap: () => context.pushNamed('productDetail', extra: product),
          footerAction: IconButton(
            onPressed: product.hasSizes
                ? () => showSizedProductAddSheet(
                      context,
                      ref: ref,
                      product: product,
                      onAdd: onAddSized,
                    )
                : onAdd,
            tooltip: 'Add ${product.name}',
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints.tightFor(width: 34, height: 34),
            padding: EdgeInsets.zero,
            icon: const Icon(Icons.add_circle, color: AppColors.primaryRedDark),
          ),
        ),
      ),
    );
  }
}

/// Compact product tile matching the Popular Right Now card style.
class _CartProductCard extends StatelessWidget {
  final CartItemModel item;
  final VoidCallback onTap;
  final VoidCallback onRemove;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;

  const _CartProductCard({
    required this.item,
    required this.onTap,
    required this.onRemove,
    required this.onDecrease,
    required this.onIncrease,
  });

  @override
  Widget build(BuildContext context) {
    final product = item.product;
    return FoodItemCard(
      product: product,
      imageHeight: _cartProductCardImageHeight,
      reserveDescriptionSpace: true,
      reserveTagSpace: true,
      reservedTagHeight: _cartProductCardReservedTagHeight,
      categoryLabel: item.selectedSize ??
          (product.category.trim().isNotEmpty
              ? product.category
              : 'In your cart'),
      priceLabel: '₹${item.unitPrice.toStringAsFixed(0)}',
      onTap: onTap,
      imageAction: Material(
        color: AppColors.surface.withValues(alpha: 0.9),
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onRemove,
          customBorder: const CircleBorder(),
          child: Padding(
            padding: EdgeInsets.all(context.w(10)),
            child: Icon(
              Icons.close,
              size: context.w(24),
              color: AppColors.textMuted,
            ),
          ),
        ),
      ),
      footerAction: CartQuantityControl(
        quantity: item.quantity,
        onAdd: onIncrease,
        onDecrease: item.quantity <= 1 ? onRemove : onDecrease,
      ),
    );
  }
}

class _EmptyCart extends StatelessWidget {
  const _EmptyCart();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: context.defaultScreenPadding(top: context.h(24)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Your cart', style: AppTextStyles.h1(context)),
          SizedBox(height: context.h(6)),
          Text(
            'Review your selection and make it yours.',
            style: AppTextStyles.body(context).copyWith(
              color: AppColors.textMuted,
            ),
          ),
          Expanded(
            child: Center(
              child: Container(
                width: double.infinity,
                padding: EdgeInsets.symmetric(
                  horizontal: context.w(20),
                  vertical: context.h(24),
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(context.h(16)),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      height: context.h(58),
                      width: context.h(58),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceLight,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color:
                              AppColors.primaryRedDark.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Icon(
                        Icons.shopping_cart_outlined,
                        size: context.h(28),
                        color: AppColors.primaryRedDark,
                      ),
                    ),
                    SizedBox(height: context.h(14)),
                    Text(
                      'Your cart is empty',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodyLarge(context).copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: context.h(4)),
                    Text(
                      'Explore the menu and add something delicious.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodySmall(context).copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                    SizedBox(height: context.h(16)),
                    CustomButton(
                      label: 'Explore more',
                      onPressed: () => context.go(AppRoutes.menu),
                      trailingIcon: Icons.arrow_forward_rounded,
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(height: MainBottomNav.contentClearance(context)),
        ],
      ),
    );
  }
}
