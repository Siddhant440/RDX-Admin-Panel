import 'dart:math' as math;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/router/app_router.dart';
import '../../../core/errors/error_handler.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/text_styles.dart';
import '../../../core/utils/responsive.dart';
import '../../../providers/cart_provider.dart';
import '../../../providers/offer_provider.dart';
import 'cart_add_on_sheet.dart';
import 'cart_offer_progress_banner.dart';
import '../../../widgets/confirmation_dialog.dart';
import '../../../widgets/custom_button.dart';
import '../../../widgets/quantity_pill.dart';
import '../../../widgets/priority_bottom_sheet.dart';

class FloatingCart extends ConsumerStatefulWidget {
  final Widget? filterButton;
  final bool showOfferBanner;
  final VoidCallback? onCartTap;

  static void showCartSheet(BuildContext context, WidgetRef ref) =>
      _FloatingCartState._showCartSheet(context, ref);

  const FloatingCart({
    super.key,
    this.filterButton,
    this.showOfferBanner = true,
    this.onCartTap,
  });

  @override
  ConsumerState<FloatingCart> createState() => _FloatingCartState();
}

class _FloatingCartState extends ConsumerState<FloatingCart> {
  bool _offerSheetOpen = false;

  Future<void> _retryOfferProgress() async {
    final cart = ref.read(cartControllerProvider);
    debugPrint(
      '[FloatingCart] Retrying offer progress for ${cart.length} cart lines.',
    );
    try {
      final service = ref.read(cartOfferProgressServiceProvider);
      await service.invalidateProgress(cart);
      if (mounted) ref.invalidate(serverCartOfferProgressProvider);
      debugPrint('[FloatingCart] Offer progress retry completed.');
    } catch (error, stackTrace) {
      debugPrint('[FloatingCart] Offer progress retry failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }

  static double _offerWidth(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;

    return math.min(
      screenWidth - context.w(48),
      context.w(560),
    );
    // return MediaQuery.sizeOf(context).width * 0.92;
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartControllerProvider);
    final isCartHydrated = ref.watch(cartHydratedProvider);
    debugPrint(
      '[FloatingCart] build: hydrated=$isCartHydrated, '
      'lines=${cart.length}, showOfferBanner=${widget.showOfferBanner}',
    );

    if (cart.isEmpty) {
      debugPrint('[FloatingCart] Hidden because the cart is empty.');
      return const SizedBox.shrink();
    }

    final count = ref.watch(cartCountProvider);
    final offerProgressAsync = widget.showOfferBanner
        ? ref.watch(serverCartOfferProgressProvider)
        : null;
    final cachedProgress = widget.showOfferBanner
        ? ref.read(cartOfferProgressServiceProvider).readFreshProgress(cart)
        : (isFresh: false, progress: null);
    final serverProgress =
        offerProgressAsync?.valueOrNull ?? cachedProgress.progress;
    final isCheckingProgress =
        offerProgressAsync?.isLoading == true && !cachedProgress.isFresh;
    final hasProgressError =
        offerProgressAsync?.hasError == true && !cachedProgress.isFresh;

    return SafeArea(
      top: false,
      bottom: false,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            context.screenGutter,
            0,
            context.screenGutter,
            context.h(8),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (widget.showOfferBanner) ...[
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: context.w(8)),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: serverProgress != null
                          ? CartOfferProgressBanner(
                              serverProgress: serverProgress,
                              isCompact: true,
                              onTap: _showOfferBottomSheet,
                            )
                          : isCheckingProgress
                              ? _buildOfferProgressStatus(
                                  context,
                                  isLoading: true,
                                )
                              : hasProgressError
                                  ? _buildOfferProgressStatus(
                                      context,
                                      isLoading: false,
                                    )
                                  : const SizedBox.shrink(),
                    ),
                  ),
                ),
              ] else
                const Spacer(),
              _buildFloatingCartControls(
                context: context,
                count: count,
                filterButton: widget.filterButton,
                onCartTap: () {
                  debugPrint(
                      '[FloatingCart] Cart button tapped: items=$count.');
                  if (widget.onCartTap != null) {
                    widget.onCartTap!();
                  } else {
                    _showCartSheet(context, ref);
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOfferProgressStatus(
    BuildContext context, {
    required bool isLoading,
  }) {
    const lockedColor = AppColors.info;
    return SizedBox(
      height: context.h(48),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(context.w(40)),
        child: Ink(
          decoration: BoxDecoration(
            color: lockedColor,
            borderRadius: BorderRadius.circular(context.w(40)),
            border: Border.all(color: lockedColor, width: 1.4),
          ),
          child: InkWell(
            onTap: isLoading ? null : _retryOfferProgress,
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
                            color: lockedColor,
                          )
                        : const Icon(
                            Icons.refresh_rounded,
                            color: lockedColor,
                          ),
                  ),
                  SizedBox(width: context.w(12)),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          isLoading
                              ? 'Checking offers...'
                              : "Couldn't check offers.",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: AppTextStyles.bodySmallSemi(context)
                              .copyWith(color: AppColors.textPrimary),
                        ),
                        if (!isLoading)
                          Text(
                            'Tap to try again',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: AppTextStyles.bodySmall(context)
                                .copyWith(color: AppColors.textOnDark),
                          ),
                      ],
                    ),
                  ),
                  SizedBox(width: context.w(20)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------------------------------
  // ONE SHARED FLOATING CART + FILTER WIDGET
  //
  // This is used by both:
  // 1. Normal menu screen
  // 2. Opened offer sheet
  //
  // Do not duplicate the cart UI again inside the bottom sheet.
  // --------------------------------------------------------------------------

  static Widget _buildFloatingCartControls({
    required BuildContext context,
    required int count,
    Widget? filterButton,
    required VoidCallback onCartTap,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _buildFloatingCart(
          context: context,
          count: count,
          onTap: onCartTap,
        ),
        if (filterButton != null) ...[
          SizedBox(width: context.w(8)),
          filterButton,
        ],
      ],
    );
  }

  // --------------------------------------------------------------------------
  // ACTUAL CART BUTTON
  // --------------------------------------------------------------------------

  static Widget _buildFloatingCart({
    required BuildContext context,
    required int count,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: context.w(190),
        height: context.h(48),
        padding: EdgeInsets.symmetric(horizontal: context.w(16)),
        decoration: BoxDecoration(
          color: AppColors.primaryRed,
          borderRadius: BorderRadius.circular(
            context.w(40),
          ),
          boxShadow: const [
            BoxShadow(
              color: AppColors.overlayDark,
              blurRadius: 10,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Icon(
              Icons.shopping_bag_outlined,
              color: AppColors.textPrimary,
              size: context.w(22),
            ),
            Flexible(
              child: Text(
                '$count ${count == 1 ? 'item' : 'items'}',
                maxLines: 1,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.bodySmallSemi(context)
                    .copyWith(color: AppColors.textPrimary),
              ),
            ),
            const Icon(
              Icons.chevron_right,
              color: AppColors.textPrimary,
            ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------------------------------
  // OFFER BOTTOM SHEET
  // --------------------------------------------------------------------------

  void _showOfferBottomSheet() {
    if (_offerSheetOpen) {
      debugPrint('[FloatingCart] Offer sheet already open; ignoring tap.');
      return;
    }

    final cart = ref.read(cartControllerProvider);
    if (cart.isEmpty) {
      debugPrint('[FloatingCart] Offer sheet not opened: cart is empty.');
      return;
    }

    debugPrint(
      '[FloatingCart] Opening offer sheet: lines=${cart.length}, '
      'items=${ref.read(cartCountProvider)}.',
    );
    setState(() {
      _offerSheetOpen = true;
    });

    showPriorityBottomSheet<void>(
      context: context,
      ref: ref,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: true,
      enableDrag: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.55),
      builder: (sheetContext) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.72,
          minChildSize: 0.35,
          maxChildSize: 0.92,
          snap: true,
          snapSizes: const [
            0.72,
            0.92,
          ],
          shouldCloseOnMinExtent: true,
          builder: (
            sheetContentContext,
            scrollController,
          ) {
            return Material(
              color: AppColors.surface,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(
                  sheetContentContext.w(25),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  // ==========================================================
                  // SHEET CONTENT
                  //
                  // The cart/filter are NOT part of this Column anymore.
                  // Therefore they don't reserve a fixed-height container.
                  // ==========================================================

                  Column(
                    children: [
                      // ------------------------------------------------------
                      // OFFER HEADER
                      // ------------------------------------------------------

                      Consumer(
                        builder: (context, ref, _) {
                          final progressAsync =
                              ref.watch(serverCartOfferProgressProvider);
                          final cart = ref.watch(cartControllerProvider);
                          final cached = ref
                              .read(cartOfferProgressServiceProvider)
                              .readFreshProgress(cart);
                          final serverProgress =
                              progressAsync.valueOrNull ?? cached.progress;
                          if (serverProgress != null) {
                            return Padding(
                              padding: EdgeInsets.zero,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  SizedBox(
                                    width: _offerWidth(context),
                                    child: CartOfferProgressBanner(
                                      serverProgress: serverProgress,
                                      isCompact: true,
                                      onTap: () {
                                        Navigator.of(sheetContext).pop();
                                      },
                                    ),
                                  ),
                                  SizedBox(height: context.h(18)),
                                  Text(
                                    'Explore more',
                                    style: AppTextStyles.bodyLargeSemi(context)
                                        .copyWith(color: AppColors.textPrimary),
                                  ),
                                ],
                              ),
                            );
                          }
                          if (progressAsync.isLoading && !cached.isFresh) {
                            return _buildOfferProgressStatus(
                              context,
                              isLoading: true,
                            );
                          }
                          if (progressAsync.hasError && !cached.isFresh) {
                            return _buildOfferProgressStatus(
                              context,
                              isLoading: false,
                            );
                          }
                          return const SizedBox.shrink();
                        },
                      ),

                      SizedBox(height: sheetContentContext.h(12)),

                      // ------------------------------------------------------
                      // OFFER PRODUCTS
                      //
                      // This now occupies the available sheet space.
                      // Floating cart overlays this content instead of
                      // creating another fixed bottom section.
                      // ------------------------------------------------------

                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.zero,
                          child: CartAddOnSheet(
                            embedded: true,
                            scrollController: scrollController,
                            onClose: () {
                              Navigator.of(sheetContext).pop();
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      debugPrint('[FloatingCart] Offer sheet closed.');
      if (mounted) {
        setState(() {
          _offerSheetOpen = false;
        });
      }
    });
  }

  // --------------------------------------------------------------------------
  // NORMAL CART SHEET
  // --------------------------------------------------------------------------

  static void _showCartSheet(BuildContext context, WidgetRef ref) {
    final cart = ref.read(cartControllerProvider);
    debugPrint(
      '[FloatingCart] Opening cart sheet: lines=${cart.length}, '
      'items=${ref.read(cartCountProvider)}.',
    );
    showPriorityBottomSheet<void>(
      context: context,
      ref: ref,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(
            context.w(25),
          ),
        ),
      ),
      builder: (_) => const CartSheet(),
    ).whenComplete(() {
      debugPrint('[FloatingCart] Cart sheet closed.');
    });
  }
}

// ============================================================================
// CART SHEET
// ============================================================================

class CartSheet extends ConsumerWidget {
  const CartSheet({super.key});

  void _closeIfEmpty(BuildContext context, WidgetRef ref) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted ||
          ref.read(cartControllerProvider).isNotEmpty ||
          !ref.read(cartHydratedProvider) ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      debugPrint(
          '[FloatingCartSheet] Closing because the hydrated cart is empty.');
      Navigator.of(context, rootNavigator: true).pop();
    });
  }

  Widget _cartItemImagePlaceholder(BuildContext context) {
    return Container(
      height: context.h(70),
      width: context.h(70),
      color: AppColors.surfaceLight,
      alignment: Alignment.center,
      child: Icon(
        Icons.restaurant_menu_rounded,
        color: AppColors.textMuted,
        size: context.w(26),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(cartControllerProvider, (previous, next) {
      if (previous != null && previous.isNotEmpty && next.isEmpty) {
        _closeIfEmpty(context, ref);
      }
    });

    final cart = ref.watch(cartControllerProvider);
    final cartIsHydrated = ref.watch(cartHydratedProvider);
    final total = ref.watch(cartTotalProvider);
    debugPrint(
      '[FloatingCartSheet] build: hydrated=$cartIsHydrated, '
      'lines=${cart.length}, total=$total',
    );

    if (cart.isEmpty && cartIsHydrated) {
      _closeIfEmpty(context, ref);
      return const SizedBox.shrink();
    }

    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (cart.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(
                vertical: context.h(30),
              ),
              child: Center(
                child: cartIsHydrated
                    ? Text(
                        'Your cart is empty',
                        style: AppTextStyles.body(context),
                      )
                    : const CircularProgressIndicator(),
              ),
            )
          else ...[
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: context.h(310),
              ),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: cart.length,
                separatorBuilder: (_, __) => SizedBox(height: context.h(10)),
                itemBuilder: (context, index) {
                  final item = cart[index];

                  final imageUrl = item.product.imageUrl.trim();
                  return Material(
                    color: AppColors.surfaceLight,
                    elevation: 2,
                    shadowColor: AppColors.overlayDarkStrong,
                    borderRadius: BorderRadius.circular(context.w(14)),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () {
                        debugPrint(
                          '[FloatingCartSheet] Open product '
                          '${item.product.id} from cart.',
                        );
                        context.pushNamed(
                          'productDetail',
                          extra: item.product,
                        );
                      },
                      borderRadius: BorderRadius.circular(context.w(14)),
                      child: Container(
                        padding: EdgeInsets.all(context.w(10)),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(
                                context.w(12),
                              ),
                              child: imageUrl.isNotEmpty
                                  ? CachedNetworkImage(
                                      imageUrl: imageUrl,
                                      height: context.h(70),
                                      width: context.h(70),
                                      fit: BoxFit.cover,
                                      errorWidget: (_, __, ___) =>
                                          _cartItemImagePlaceholder(context),
                                    )
                                  : _cartItemImagePlaceholder(context),
                            ),
                            SizedBox(width: context.w(14)),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.selectedSize ??
                                          (item.product.category
                                                  .trim()
                                                  .isNotEmpty
                                            ? item.product.category
                                            : 'In your cart'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                      style:
                                          AppTextStyles.bodySmallSemi(context)
                                              .copyWith(
                                                  color: AppColors.primaryRed),
                                  ),
                                  SizedBox(height: context.h(2)),
                                  Text(
                                    item.product.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                      style:
                                          AppTextStyles.bodyLargeSemi(context)
                                              .copyWith(
                                                  color: AppColors.textPrimary),
                                  ),
                                  SizedBox(height: context.h(4)),
                                  Text.rich(
                                    TextSpan(
                                        style: AppTextStyles.bodySmallSemi(
                                                context)
                                              .copyWith(
                                                color: AppColors.textSecondary),
                                      children: [
                                        TextSpan(
                                          text:
                                              '₹${item.unitPrice.toStringAsFixed(0)} each  ·  ',
                                        ),
                                        TextSpan(
                                          text:
                                              '₹${item.total.toStringAsFixed(0)}',
                                          style: AppTextStyles.bodySmallSemi(
                                                  context)
                                              .copyWith(
                                            color: AppColors.primaryRed,
                                          ),
                                        ),
                                      ],
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(width: context.w(8)),
                            QuantityPill(
                              quantity: item.quantity,
                              backgroundColor: AppColors.border,
                              iconColor: AppColors.primaryRed,
                              onDecrease: () async {
                                debugPrint(
                                  '[FloatingCartSheet] Decrease '
                                  '${item.lineKey} from ${item.quantity}.',
                                );
                                try {
                                  await ref
                                      .read(cartControllerProvider.notifier)
                                      .decrementQuantity(item.lineKey);
                                  debugPrint(
                                    '[FloatingCartSheet] Decrease completed '
                                    'for ${item.lineKey}.',
                                  );
                                } catch (error, stackTrace) {
                                  debugPrint(
                                    '[FloatingCartSheet] Decrease failed '
                                    'for ${item.lineKey}: $error',
                                  );
                                  debugPrintStack(stackTrace: stackTrace);
                                  if (context.mounted) {
                                    final exception = ErrorHandler.handle(
                                      error,
                                      stackTrace: stackTrace,
                                      context: 'Cart',
                                      operation: 'decrease item quantity',
                                    );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(exception.message),
                                      ),
                                    );
                                  }
                                  return;
                                }
                              },
                              onIncrease: () async {
                                debugPrint(
                                  '[FloatingCartSheet] Increase '
                                  '${item.lineKey} from ${item.quantity}.',
                                );
                                try {
                                  await ref
                                      .read(cartControllerProvider.notifier)
                                      .incrementQuantity(item.lineKey);
                                  debugPrint(
                                    '[FloatingCartSheet] Increase completed '
                                    'for ${item.lineKey}.',
                                  );
                                } catch (error, stackTrace) {
                                  debugPrint(
                                    '[FloatingCartSheet] Increase failed '
                                    'for ${item.lineKey}: $error',
                                  );
                                  debugPrintStack(stackTrace: stackTrace);
                                  if (context.mounted) {
                                    final exception = ErrorHandler.handle(
                                      error,
                                      stackTrace: stackTrace,
                                      context: 'Cart',
                                      operation: 'increase item quantity',
                                    );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(exception.message),
                                      ),
                                    );
                                  }
                                }
                              },
                            ),
                            IconButton(
                              tooltip: 'Remove item',
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: BoxConstraints(
                                minWidth: context.w(36),
                                minHeight: context.h(40),
                              ),
                              onPressed: () async {
                                debugPrint(
                                  '[FloatingCartSheet] Remove '
                                  '${item.lineKey} tapped.',
                                );
                                final messenger =
                                    ScaffoldMessenger.maybeOf(context);
                                try {
                                  await ref
                                      .read(cartControllerProvider.notifier)
                                      .removeProduct(item.lineKey);
                                  debugPrint(
                                    '[FloatingCartSheet] Remove completed '
                                    'for ${item.lineKey}.',
                                  );
                                } catch (error, stackTrace) {
                                  debugPrint(
                                    '[FloatingCartSheet] Remove failed '
                                    'for ${item.lineKey}: $error',
                                  );
                                  debugPrintStack(stackTrace: stackTrace);
                                  final exception = ErrorHandler.handle(
                                    error,
                                    stackTrace: stackTrace,
                                    context: 'Cart',
                                    operation: 'remove item',
                                  );
                                  messenger?.showSnackBar(
                                    SnackBar(
                                      content: Text(exception.message),
                                    ),
                                  );
                                }
                              },
                              icon: Icon(
                                Icons.delete_outline,
                                color: AppColors.textMuted,
                                size: context.w(28),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            SizedBox(height: context.h(12)),
            Container(
              width: double.infinity,
              padding: EdgeInsets.only(top: context.h(12)),
              decoration: const BoxDecoration(
                border: Border(
                  top: BorderSide(color: AppColors.border),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Items in cart',
                        style: AppTextStyles.body(context),
                      ),
                      Text(
                        '${cart.length}',
                        style: AppTextStyles.bodySemi(context),
                      ),
                    ],
                  ),
                  SizedBox(height: context.h(8)),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total cost',
                        style: AppTextStyles.body(context),
                      ),
                      Text('₹${total.toStringAsFixed(0)}',
                          style: AppTextStyles.h3(context)
                              .copyWith(color: AppColors.primaryRed)),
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
                          borderRadius: BorderRadius.circular(context.w(50)),
                          child: InkWell(
                              borderRadius:
                                  BorderRadius.circular(context.w(50)),
                            onTap: () async {
                              debugPrint(
                                '[FloatingCartSheet] Clear all tapped.',
                              );
                              final confirmed = await showConfirmationDialog(
                                context,
                              );
                              debugPrint(
                                '[FloatingCartSheet] Clear all '
                                'confirmation: $confirmed.',
                              );
                              if (!confirmed) return;
                              try {
                                await ref
                                    .read(cartControllerProvider.notifier)
                                    .clear();
                                debugPrint(
                                  '[FloatingCartSheet] Cart cleared.',
                                );
                              } catch (error, stackTrace) {
                                debugPrint(
                                  '[FloatingCartSheet] Failed to clear '
                                  'cart: $error',
                                );
                                debugPrintStack(stackTrace: stackTrace);
                                if (context.mounted) {
                                  final exception = ErrorHandler.handle(
                                    error,
                                    stackTrace: stackTrace,
                                    context: 'Cart',
                                    operation: 'clear cart',
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(exception.message),
                                    ),
                                  );
                                }
                                return;
                              }
                              if (!context.mounted) return;
                              Navigator.of(context).pop();
                            },
                            child: Center(
                              child: Text(
                                'Clear all',
                                style: AppTextStyles.bodySemi(context)
                                    .copyWith(color: AppColors.textSecondary),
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
                              '[FloatingCartSheet] Continue to checkout: '
                              'lines=${cart.length}, total=$total.',
                            );
                            Navigator.of(context).pop();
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
        ],
      ),
    );
  }
}
