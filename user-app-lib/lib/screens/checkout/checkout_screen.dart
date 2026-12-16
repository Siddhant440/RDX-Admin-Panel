import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:rdx_app/models/product_model.dart';
import 'package:rdx_app/providers/coupon_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/errors/error_handler.dart';
import '../../core/utils/error_utils.dart';
import '../../core/utils/responsive.dart';
import '../../core/router/app_router.dart';
import '../../models/address_model.dart';
import '../../models/offer_model.dart';
import '../../models/order_model.dart' show formatBillAmount;
import '../../models/cart_item_model.dart';
import '../../providers/cart_provider.dart';
import '../../providers/address_provider.dart';
import '../../providers/order_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/offer_provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/reward_provider.dart';
import '../../providers/fee_provider.dart';
import '../../services/offer_service.dart';
import '../../services/razorpay_payment_service.dart';
import '../../widgets/app_back_button.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/quantity_pill.dart';
import '../../widgets/rdx_compact_switch.dart';
import '../../widgets/screen_loading_shimmers.dart';

enum PaymentMethod {
  onlinePayment,
  cashOnDelivery,
}

final selectedPaymentProvider = StateProvider<PaymentMethod?>((ref) => null);

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  final TextEditingController _couponController = TextEditingController();

  bool _isPlacingOrder = false;
  bool _useRewards = false;
  bool _couponExpanded = false;
  bool? _lastCouponAutoExpansion;
  String? _submissionError;
  Object? _screenException;
  StackTrace? _screenExceptionStackTrace;
  Future<void> Function()? _screenErrorRetry;

  @override
  void dispose() {
    _couponController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;

      // 1. Coupon / offer reset logic
      final pending = ref.read(pendingPromoCodeProvider);
      if (pending != null && pending.trim().isNotEmpty) {
        _couponController.text = pending.trim().toUpperCase();
        ref.read(pendingPromoCodeProvider.notifier).state = null;
        ref.read(selectedOfferProvider.notifier).state = null;
      } else {
        ref.read(appliedCouponProvider.notifier).state = null;
        ref.read(selectedOfferProvider.notifier).state = null;
        ref.read(promoApplyControllerProvider.notifier).remove();
        _couponController.clear();
      }

      // 2. Force price refresh from latest menu
      await _refreshCartPrices();
    });
  }

  /// Refreshes cart prices from the latest menu items.
  /// Shows a warning if any price has changed.
  Future<void> _refreshCartPrices() async {
    try {
      final productsAsync = ref.read(productsProvider);
      List<ProductModel>? products = productsAsync.asData?.value;

      if (products == null || products.isEmpty) {
        // Force a network refresh if we don't have products yet
        ref.invalidate(productsProvider);
        products = await ref.read(productsProvider.future);
      }

      final changedItems =
          ref.read(cartControllerProvider.notifier).refreshProducts(products!);

      if (changedItems.isNotEmpty && mounted) {
        _showPriceChangeWarning(changedItems);
      }
    } catch (error, stackTrace) {
      _showScreenException(
        error,
        stackTrace,
        operation: 'refresh cart prices',
        retry: _refreshCartPrices,
      );
    }
  }

  void _showScreenException(
    Object error,
    StackTrace stackTrace, {
    required String operation,
    required Future<void> Function() retry,
  }) {
    final exception = ErrorHandler.handle(
      error,
      stackTrace: stackTrace,
      context: 'Checkout',
      operation: operation,
    );
    if (!mounted) return;
    setState(() {
      _isPlacingOrder = false;
      _screenException = exception;
      _screenExceptionStackTrace = stackTrace;
      _screenErrorRetry = retry;
    });
  }

  void _retryScreenException() {
    final retry = _screenErrorRetry;
    setState(() {
      _screenException = null;
      _screenExceptionStackTrace = null;
      _screenErrorRetry = null;
    });
    if (retry != null) unawaited(retry());
  }

  Future<void> _runCartAction({
    required String operation,
    required Future<void> Function() action,
    required Future<void> Function() retry,
  }) async {
    try {
      await action();
    } catch (error, stackTrace) {
      _showScreenException(
        error,
        stackTrace,
        operation: operation,
        retry: retry,
      );
    }
  }

  Future<void> _retryCartLoad() async {
    try {
      await ref.read(cartControllerProvider.notifier).reloadFromBackend();
    } catch (error, stackTrace) {
      ErrorHandler.handle(
        error,
        stackTrace: stackTrace,
        context: 'Checkout',
        operation: 'load cart',
      );
    }
  }

  Future<void> _removeCartItem(String lineKey) => _runCartAction(
        operation: 'remove item from cart',
        action: () =>
            ref.read(cartControllerProvider.notifier).removeProduct(lineKey),
        retry: () => _removeCartItem(lineKey),
      );

  Future<void> _adjustCartItemQuantity(String lineKey, int change) =>
      _runCartAction(
        operation: 'update cart quantity',
        action: () => ref
            .read(cartControllerProvider.notifier)
            .adjustQuantity(lineKey, change),
        retry: () => _adjustCartItemQuantity(lineKey, change),
      );

  Future<void> _placeOrder({
    required AddressModel address,
    required PaymentMethod paymentMethod,
    required List<CartItemModel> cart,
    required String? couponCode,
    required String? offerId,
    required int rewardPointsToUse,
  }) async {
    setState(() {
      _isPlacingOrder = true;
      _submissionError = null;
    });
    if (kDebugMode) {
      debugPrint(
        '[Checkout] Starting order submission '
        '(payment method: ${paymentMethod.name}).',
      );
    }

    try {
      final profile = ref.read(profileControllerProvider).valueOrNull;
      final itemsWithImage = cart
          .map(
            (item) => {
              'product_id': item.product.id,
              'quantity': item.quantity,
              'size': item.selectedSize,
              'notes': item.notes,
              if (item.extraForProductId != null)
                'extra_for_product_id': item.extraForProductId,
            },
          )
          .toList();

      if (kDebugMode) {
        debugPrint('[Checkout] Calling createUserOrder.');
      }
      final order = await ref.read(orderControllerProvider.notifier).placeOrder(
            items: itemsWithImage,
            couponCode: couponCode,
            offerId: offerId,
            deliveryAddress: address.addressLine,
            deliverySubAddress: address.tag,
            paymentMethod: paymentMethod == PaymentMethod.onlinePayment
                ? 'online'
                : 'cash',
            customerName: profile?.fullName,
            customerPhone: profile?.phone,
            rewardPointsToUse: rewardPointsToUse,
          );
      if (kDebugMode) {
        debugPrint('[Checkout] Order creation succeeded.');
      }

      if (paymentMethod == PaymentMethod.onlinePayment) {
        if (kDebugMode) {
          debugPrint('[Checkout] Starting Razorpay payment.');
        }
        final paidOrder =
            await ref.read(razorpayPaymentServiceProvider).payForOrder(
                  orderId: order.id,
                  customerName: profile?.fullName,
                  customerPhone: profile?.phone,
                );
        ref.read(orderControllerProvider.notifier).setCurrentOrder(paidOrder);
      }

      if (!mounted) return;

      ref.read(appliedCouponProvider.notifier).state = null;
      ref.read(selectedOfferProvider.notifier).state = null;
      ref.read(promoApplyControllerProvider.notifier).remove();
      _couponController.clear();

      try {
        await ref.read(cartControllerProvider.notifier).reloadFromBackend();
      } catch (error, stackTrace) {
        ErrorHandler.handle(
          error,
          stackTrace: stackTrace,
          context: 'Checkout',
          operation: 'refresh cart after order',
        );
      }

      if (kDebugMode) {
        debugPrint('[Checkout] Order/payment flow completed.');
      }
      if (!mounted) return;

      setState(() => _isPlacingOrder = false);
      context.go(AppRoutes.orderSuccess);
    } catch (error, stackTrace) {
      if (kDebugMode) {
        debugPrint('[Checkout] Order/payment flow failed: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
      _showScreenException(
        error,
        stackTrace,
        operation: 'place order',
        retry: () => _placeOrder(
          address: address,
          paymentMethod: paymentMethod,
          cart: cart,
          couponCode: couponCode,
          offerId: offerId,
          rewardPointsToUse: rewardPointsToUse,
        ),
      );
    }
  }

  void _showPriceChangeWarning(List<CartItemModel> changedItems) {
    final names =
        changedItems.map((item) => item.product.name).take(3).join(', ');

    final extra =
        changedItems.length > 3 ? ' and ${changedItems.length - 3} more' : '';

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Prices updated for: $names$extra',
          style: const TextStyle(color: AppColors.textPrimary),
        ),
        backgroundColor: AppColors.warning,
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String?>(pendingPromoCodeProvider, (_, pending) {
      final code = pending?.trim();
      if (code == null || code.isEmpty) return;

      final normalizedCode = code.toUpperCase();
      _couponController.value = TextEditingValue(
        text: normalizedCode,
        selection: TextSelection.collapsed(offset: normalizedCode.length),
      );
      ref.read(pendingPromoCodeProvider.notifier).state = null;
    });

    ref.listen<AsyncValue<ActiveCouponsSnapshot>>(couponsProvider, (_, next) {
      final snapshot = next.asData?.value;
      if (snapshot == null || snapshot.isFromCache) return;

      final appliedCoupon = ref.read(appliedCouponProvider);
      if (appliedCoupon == null) return;

      final isStillActive = snapshot.coupons.any(
        (coupon) =>
            coupon.id == appliedCoupon.id ||
            coupon.code.trim().toLowerCase() ==
                appliedCoupon.code.trim().toLowerCase(),
      );
      if (isStillActive) return;

      ref.read(appliedCouponProvider.notifier).state = null;
      ref
          .read(promoApplyControllerProvider.notifier)
          .setError('This coupon has expired or is no longer available.');
    });

    ref.listen<AsyncValue<ActiveOffersSnapshot>>(offersProvider, (_, next) {
      final snapshot = next.asData?.value;
      if (snapshot == null || snapshot.isFromCache) return;

      final selectedOffer = ref.read(selectedOfferProvider);
      if (selectedOffer == null) return;

      final isStillActive =
          snapshot.offers.any((offer) => offer.id == selectedOffer.id);
      if (isStillActive) return;

      ref.read(selectedOfferProvider.notifier).state = null;
    });

    ref.listen(cartControllerProvider, (previous, next) {
      if (_isPlacingOrder || previous?.isNotEmpty != true || next.isNotEmpty) {
        return;
      }

      if (context.canPop()) {
        context.pop();
      } else {
        context.go(AppRoutes.home);
      }
    });

    final cart = ref.watch(cartControllerProvider);
    final cartController = ref.read(cartControllerProvider.notifier);
    final cartIsHydrated = cartController.isHydrated;
    final cartLoadFailure = cartController.loadFailure;
    final supportsRazorpay = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    final itemTotal = ref.watch(cartTotalProvider);
    final selectedPayment = ref.watch(selectedPaymentProvider);
    final promoState = ref.watch(promoApplyControllerProvider);
    final checkoutFeesAsync = ref.watch(checkoutFeesProvider);
    final addressesAsync = ref.watch(addressControllerProvider);
    final addresses = addressesAsync.valueOrNull ?? [];
    final couponsAsync = ref.watch(couponsProvider);
    final offersAsync = ref.watch(offersProvider);
    final productsAsync = ref.watch(productsProvider);
    final profileAsync = ref.watch(profileControllerProvider);
    final rewardWalletAsync = ref.watch(rewardWalletProvider(0));
    final isLoadingInitialData = !cartIsHydrated ||
        (addressesAsync.isLoading && !addressesAsync.hasValue) ||
        (couponsAsync.isLoading && !couponsAsync.hasValue) ||
        (offersAsync.isLoading && !offersAsync.hasValue) ||
        (productsAsync.isLoading && !productsAsync.hasValue) ||
        (profileAsync.isLoading && !profileAsync.hasValue) ||
        (rewardWalletAsync.isLoading && !rewardWalletAsync.hasValue) ||
        (checkoutFeesAsync.isLoading && !checkoutFeesAsync.hasValue);
    final screenError = screenErrorForValues(
      values: <AsyncValue<dynamic>>[
        checkoutFeesAsync,
        addressesAsync,
        couponsAsync,
        offersAsync,
        productsAsync,
        profileAsync,
        rewardWalletAsync,
      ],
      onRetry: () {
        setState(() {
          _screenException = null;
          _screenExceptionStackTrace = null;
          _screenErrorRetry = null;
        });
        ref.invalidate(checkoutFeesProvider);
        ref.invalidate(addressControllerProvider);
        ref.invalidate(couponsProvider);
        ref.invalidate(offersProvider);
        ref.invalidate(productsProvider);
        ref.invalidate(profileControllerProvider);
        ref.invalidate(rewardWalletProvider(0));
        unawaited(_retryCartLoad());
        unawaited(_refreshCartPrices());
      },
      onBack: context.canPop() ? () => context.pop() : null,
    );
    if (screenError != null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: screenError,
      );
    }
    if (cartLoadFailure case final failure?) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: screenErrorView(
          failure.error,
          stackTrace: failure.stackTrace,
          onRetry: () => unawaited(_retryCartLoad()),
          onBack: context.canPop() ? () => context.pop() : null,
        ),
      );
    }
    if (_screenException case final exception?) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: screenErrorView(
          exception,
          stackTrace: _screenExceptionStackTrace,
          onRetry: _retryScreenException,
          onBack: context.canPop() ? () => context.pop() : null,
        ),
      );
    }
    if (promoState.exception case final exception?) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: screenErrorView(
          exception,
          onRetry: () async => _applyCoupon(),
          onBack: context.canPop() ? () => context.pop() : null,
        ),
      );
    }

    final defaultAddresses =
        addresses.where((address) => address.isDefault).toList();
    final selectedAddress = ref.watch(selectedAddressProvider) ??
        (defaultAddresses.isNotEmpty
            ? defaultAddresses.first
            : addresses.isNotEmpty
                ? addresses.first
                : null);
    final checkoutReady = selectedAddress != null &&
        selectedPayment != null &&
        checkoutFeesAsync.hasValue;

    final appliedCoupon = ref.watch(appliedCouponProvider);
    final selectedOffer = ref.watch(selectedOfferProvider);
    final offers = offersAsync.asData?.value.offers ?? const <OfferModel>[];
    final hasEligibleOffer = selectedOffer != null ||
        offers.any((offer) {
          if (offer.isFreebie) {
            return OfferService.isFreebieEligible(
              offer: offer,
              cart: cart,
              cartSubtotal: itemTotal,
            );
          }
          final eligibleSubtotal = OfferService.determineEligibleSubtotal(
            offer: offer,
            cart: cart,
          );
          return offer.remainingForCart(eligibleSubtotal) <= 0;
        });
    final shouldExpandCoupons = appliedCoupon != null || hasEligibleOffer;
    if (_lastCouponAutoExpansion != shouldExpandCoupons) {
      _lastCouponAutoExpansion = shouldExpandCoupons;
      _couponExpanded = shouldExpandCoupons;
    }

    // ---------- ESTIMATED TOTAL ONLY (server calculates the real one) ----------
    final offerDiscount = selectedOffer != null
        ? selectedOffer.calculateDiscount(itemTotal)
        : 0.0;

    final couponDiscount = selectedOffer == null && appliedCoupon != null
        ? promoState.discount
        : 0.0;

    final activeDiscount =
        selectedOffer != null ? offerDiscount : couponDiscount;

    final estimatedSubtotal =
        (itemTotal - activeDiscount).clamp(0.0, double.infinity).toDouble();

    final rewardWallet = rewardWalletAsync.asData?.value;
    final orderRewardWallet = rewardWallet?.withLiveBalance(
      balance: rewardWallet.balance,
      totalEarned: rewardWallet.totalEarned,
      totalRedeemed: rewardWallet.totalRedeemed,
      orderTotal: estimatedSubtotal,
    );
    final rewardPointsToUse = _useRewards && rewardWallet?.enabled == true
        ? orderRewardWallet?.maxRedeemableForOrder ?? 0
        : 0;
    final rewardDiscount =
        (rewardPointsToUse * (orderRewardWallet?.pointsToRupee ?? 1))
            .toDouble();

    final fees = checkoutFeesAsync.asData?.value;
    final taxableBase =
        (estimatedSubtotal - rewardDiscount).clamp(0.0, double.infinity);
    final deliveryFeeEstimate =
        fees?.deliveryFeeForSubtotal(estimatedSubtotal) ?? 0.0;
    final estimatedGst = fees?.gstOn(taxableBase) ?? 0.0;
    // Always name the exact tax (e.g. "GST (5%)"), never a generic "Taxes".
    final gstLabel = fees?.gstLabel() ?? 'GST';
    // Late-night + long-distance fees are admin/POS only — never on user app.
    final feesLoaded = checkoutFeesAsync.hasValue;
    if (kDebugMode && feesLoaded && estimatedGst == 0 && taxableBase > 0) {
      debugPrint('[Checkout] GST is 0 for taxable base $taxableBase '
          '(label: $gstLabel). Check settings/fees in Firestore (doc exists, '
          'readable by the app, GST enabled, field names match '
          'CheckoutFees.fromJson).');
    }
    final totalSavings = activeDiscount + rewardDiscount;
    final estimatedTotal = (taxableBase + estimatedGst + deliveryFeeEstimate)
        .clamp(0.0, double.infinity);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        centerTitle: true,
        leading: Padding(
          padding: EdgeInsets.only(left: context.screenGutter),
          child: const AppBackButton(),
        ),
        title: Text(
          'Checkout',
          style: AppTextStyles.h3(context),
        ),
      ),
      body: isLoadingInitialData
          ? const CheckoutLoadingShimmer()
          : cart.isEmpty
              ? Center(
                  child: Text(
                    'Your cart is empty',
                    style: AppTextStyles.body(context),
                  ),
                )
              : ListView(
                  padding: context.defaultScreenPadding(),
                  children: [
                    // -------------------- ORDER RECAP --------------------
                    _sectionCard(
                      context,
                      topPadding: 8,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Order Recap',
                            style: AppTextStyles.h3(context),
                          ),
                          SizedBox(height: context.h(20)),
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxHeight: context.h(580),
                            ),
                            child: ListView.separated(
                              shrinkWrap: true,
                              physics: cart.length > 5
                                  ? const ClampingScrollPhysics()
                                  : const NeverScrollableScrollPhysics(),
                              itemCount: cart.length,
                              separatorBuilder: (_, __) =>
                                  SizedBox(height: context.h(10)),
                              itemBuilder: (context, index) {
                                final item = cart[index];
                                final selectedSize = item.selectedSize?.trim();
                                final imagePlaceholder = Container(
                                  color: AppColors.surfaceLight,
                                  child: Icon(
                                    Icons.restaurant,
                                    color: AppColors.textMuted,
                                    size: context.h(24),
                                  ),
                                );
                                return Material(
                                  color: AppColors.surfaceLight,
                                  elevation: 2,
                                  shadowColor: AppColors.overlayDarkStrong,
                                  borderRadius:
                                      BorderRadius.circular(context.w(14)),
                                  clipBehavior: Clip.antiAlias,
                                  child: Padding(
                                    padding: EdgeInsets.all(context.w(10)),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                              context.w(10)),
                                          child: SizedBox(
                                            height: context.h(72),
                                            width: context.h(72),
                                            child: item.product.imageUrl
                                                    .trim()
                                                    .isEmpty
                                                ? imagePlaceholder
                                                : CachedNetworkImage(
                                                    imageUrl:
                                                        item.product.imageUrl,
                                                    fit: BoxFit.cover,
                                                    placeholder: (_, __) =>
                                                        imagePlaceholder,
                                                    errorWidget: (_, __, ___) =>
                                                        imagePlaceholder,
                                                  ),
                                          ),
                                        ),
                                        SizedBox(width: context.w(12)),
                                        Expanded(
                                          child: SizedBox(
                                            height: context.h(88),
                                            child: Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.spaceEvenly,
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                if (selectedSize != null &&
                                                    selectedSize.isNotEmpty)
                                                  Text(
                                                    selectedSize,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: AppTextStyles.body(
                                                      context,
                                                    ).copyWith(
                                                      color: AppColors
                                                          .primaryRedDark,
                                                    ),
                                                  ),
                                                Text(
                                                  item.product.name,
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style:
                                                      AppTextStyles.bodyLarge(
                                                    context,
                                                  ),
                                                ),
                                                Text(
                                                  '₹${item.unitPrice.toStringAsFixed(2)}',
                                                  style:
                                                      AppTextStyles.bodyLarge(
                                                    context,
                                                  ).copyWith(
                                                          color: AppColors
                                                              .primaryRedDark),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        SizedBox(width: context.w(8)),
                                        SizedBox(
                                          width: context.w(120),
                                          height: context.h(88),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.end,
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Material(
                                                color: AppColors.surface,
                                                shape: const CircleBorder(),
                                                child: InkWell(
                                                  customBorder:
                                                      const CircleBorder(),
                                                  onTap: () => _removeCartItem(
                                                    item.lineKey,
                                                  ),
                                                  child: Padding(
                                                    padding: EdgeInsets.all(
                                                      context.w(8),
                                                    ),
                                                    child: Icon(
                                                      Icons.close_rounded,
                                                      color:
                                                          AppColors.textMuted,
                                                      size: context.w(20),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              SizedBox(height: context.h(12)),
                                              _qtyStepper(
                                                context,
                                                item.lineKey,
                                                item.quantity,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: context.h(20)),

                    // -------------------- DELIVERY ADDRESS --------------------
                    _deliveryAddressCard(
                      context,
                      selectedAddress: selectedAddress,
                    ),
                    SizedBox(height: context.h(20)),

                    // -------------------- COUPONS & OFFERS --------------------
                    _sectionCard(
                      context,
                      topPadding: 0,
                      bottomPadding: 0,
                      child: Theme(
                        data: Theme.of(context).copyWith(
                          dividerColor: Colors.transparent,
                        ),
                        child: ExpansionTile(
                          key: ValueKey<bool>(shouldExpandCoupons),
                          tilePadding: EdgeInsets.symmetric(
                            horizontal: context.w(4),
                            vertical: context.h(2),
                          ),
                          childrenPadding: EdgeInsets.only(
                            bottom: context.h(8),
                          ),
                          initiallyExpanded: _couponExpanded,
                          onExpansionChanged: (expanded) {
                            setState(() => _couponExpanded = expanded);
                          },
                          trailing: Icon(
                            _couponExpanded
                                ? Icons.expand_less_rounded
                                : Icons.expand_more_rounded,
                            color: _couponExpanded
                                ? AppColors.primaryRedDark
                                : AppColors.textMuted,
                          ),
                          title: _couponHeading(context),
                          children: [
                            _couponSection(
                              context,
                              appliedCoupon: appliedCoupon,
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: context.h(20)),

                    // -------------------- REWARDS --------------------
                    _sectionCard(
                      context,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Use reward points',
                              style: AppTextStyles.h3(context)),
                          SizedBox(height: context.h(12)),
                          rewardWalletAsync.when(
                            loading: () => const SizedBox.shrink(),
                            error: (_, __) => const SizedBox.shrink(),
                            data: (_) {
                              final wallet = orderRewardWallet;
                              if (wallet == null) {
                                return const SizedBox.shrink();
                              }

                              if (!wallet.enabled) {
                                return Text(
                                  'Rewards are temporarily unavailable.',
                                  style: AppTextStyles.bodySmall(context),
                                );
                              }

                              final availableForOrder =
                                  wallet.maxRedeemableForOrder;
                              final isAvailable = availableForOrder > 0;
                              final detailsStyle =
                                  AppTextStyles.bodySmall(context).copyWith(
                                color: AppColors.textSecondary,
                              );
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Total points: ${wallet.balance}',
                                          style: detailsStyle,
                                        ),
                                        SizedBox(height: context.h(3)),
                                        Text(
                                          'Available for this order: '
                                          '$availableForOrder points '
                                          '(₹${(availableForOrder * wallet.pointsToRupee).toStringAsFixed(2)})',
                                          style: detailsStyle,
                                        ),
                                        if (rewardPointsToUse > 0) ...[
                                          SizedBox(height: context.h(3)),
                                          Text(
                                            'Using $rewardPointsToUse points',
                                            style: detailsStyle.copyWith(
                                              color: AppColors.success,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  RdxCompactSwitch(
                                    value: _useRewards && isAvailable,
                                    onChanged: isAvailable
                                        ? (value) =>
                                            setState(() => _useRewards = value)
                                        : null,
                                  ),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: context.h(20)),

                    // -------------------- PAYMENT METHOD --------------------
                    _sectionCard(
                      context,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Payment Method',
                            style: AppTextStyles.h3(context),
                          ),
                          SizedBox(height: context.h(20)),
                          if (supportsRazorpay) ...[
                            _paymentTile(
                              context,
                              PaymentMethod.onlinePayment,
                              Icons.currency_rupee,
                              'UPI / Card',
                              'secured by RazorPay',
                              selectedPayment,
                            ),
                            SizedBox(height: context.h(20)),
                          ],
                          _paymentTile(
                            context,
                            PaymentMethod.cashOnDelivery,
                            Icons.payments_outlined,
                            'Cash on Delivery',
                            null,
                            selectedPayment,
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: context.h(20)),

                    // -------------------- BILL DETAILS (ESTIMATED) --------------------
                    _sectionCard(
                      context,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Bill Details',
                            style: AppTextStyles.h3(context),
                          ),
                          SizedBox(height: context.h(20)),
                          _billRow(
                            context,
                            'Item total',
                            itemTotal,
                          ),
                          if (activeDiscount > 0)
                            _billRow(
                              context,
                              selectedOffer != null
                                  ? 'Offer discount'
                                  : appliedCoupon != null
                                      ? 'Coupon discount (${appliedCoupon.code})'
                                      : 'Coupon discount',
                              -activeDiscount,
                            ),
                          if (rewardDiscount > 0)
                            _billRow(
                              context,
                              rewardPointsToUse > 0
                                  ? 'Reward points ($rewardPointsToUse pts)'
                                  : 'Reward points',
                              -rewardDiscount,
                            ),
                          if (deliveryFeeEstimate > 0)
                            _billRow(
                              context,
                              'Delivery fee',
                              deliveryFeeEstimate,
                              isAddition: true,
                            )
                          else if (feesLoaded)
                            _billRow(
                              context,
                              'Delivery fee',
                              0,
                              trailingText: 'FREE',
                            ),
                          // Late-night + long-distance fees are not shown on the
                          // customer app (admin / settings controlled only).
                          // Tax is charged on the amount AFTER coupon + reward
                          // deductions, so show that base when deductions exist.
                          if (totalSavings > 0 && taxableBase > 0)
                            _billRow(
                              context,
                              'Taxable amount',
                              taxableBase,
                              muted: true,
                            ),
                          if (estimatedGst > 0)
                            _billRow(
                              context,
                              gstLabel,
                              estimatedGst,
                              isAddition: true,
                            ),
                          Padding(
                            padding: EdgeInsets.symmetric(
                              vertical: context.h(20),
                            ),
                            child: const Divider(
                              color: AppColors.border,
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Estimated total',
                                style: AppTextStyles.h3(context),
                              ),
                              Text(
                                checkoutFeesAsync.hasValue
                                    ? '₹${estimatedTotal.toStringAsFixed(2)}'
                                    : 'Calculating…',
                                style: AppTextStyles.h2(context)
                                    .copyWith(color: AppColors.primaryRedDark),
                              ),
                            ],
                          ),
                          if (totalSavings > 0) ...[
                            SizedBox(height: context.h(8)),
                            Text(
                              'You are saving ${formatBillAmount(totalSavings)} on this order',
                              style: AppTextStyles.bodySmall(context)
                                  .copyWith(color: AppColors.success),
                            ),
                          ],
                        ],
                      ),
                    ),
                    SizedBox(height: context.h(30)),

                    // -------------------- PLACE ORDER BUTTON --------------------
                    if (_submissionError != null) ...[
                      Container(
                        width: double.infinity,
                        margin: EdgeInsets.only(bottom: context.h(16)),
                        padding: EdgeInsets.all(context.w(14)),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(context.w(12)),
                          border: Border.all(color: AppColors.primaryRedDark),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.error_outline_rounded,
                              color: AppColors.primaryRedDark,
                              size: context.w(20),
                            ),
                            SizedBox(width: context.w(10)),
                            Expanded(
                              child: Text(
                                _submissionError!,
                                style: AppTextStyles.body(context).copyWith(
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    CustomButton(
                      label: 'Place Order',
                      isLoading: _isPlacingOrder,
                      disabledBackgroundColor: AppColors.surfaceElevated,
                      disabledTextColor: AppColors.textSecondary,
                      onPressed: _isPlacingOrder || !checkoutReady
                          ? null
                          : () {
                              if (!_validateCheckoutRequirements(
                                address: selectedAddress,
                                paymentMethod: selectedPayment,
                              )) {
                                return;
                              }
                              unawaited(_placeOrder(
                                address: selectedAddress,
                                paymentMethod: selectedPayment,
                                cart: cart,
                                couponCode: selectedOffer == null &&
                                        appliedCoupon != null &&
                                        activeDiscount > 0
                                    ? appliedCoupon.code
                                    : null,
                                offerId: selectedOffer?.id,
                                rewardPointsToUse: rewardPointsToUse,
                              ));
                            },
                    ),
                    SizedBox(height: context.h(20)),
                    Center(
                      child: Text(
                        'By placing your order, you agree to our Terms of Data Service.',
                        style: AppTextStyles.bodySmall(context),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    SizedBox(height: context.h(20)),
                  ],
                ),
    );
  }

  // ---------------------------------------------------------------------------
  // HELPERS
  // ---------------------------------------------------------------------------

  Future<void> _selectSavedAddress(BuildContext context) async {
    final address = await context.push<AddressModel>(
      AppRoutes.savedAddresses,
      extra: true,
    );
    if (!mounted || address == null) return;
    if (_submissionError != null) {
      setState(() {
        _submissionError = null;
      });
    }
    ref.read(selectedAddressProvider.notifier).state = address;
  }

  Widget _addressMapPlaceholder(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      alignment: Alignment.center,
      children: [
        Image.asset(
          'assets/images/map/address-map.png',
          fit: BoxFit.cover,
        ),
        Icon(
          Icons.location_on_rounded,
          color: AppColors.primaryRedDark,
          size: context.h(24),
        ),
      ],
    );
  }

  Widget _sectionCard(
    BuildContext context, {
    required Widget child,
    double topPadding = 16,
    double bottomPadding = 16,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        context.w(16),
        context.h(topPadding),
        context.w(16),
        context.h(bottomPadding),
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(context.w(15)),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }

  Widget _deliveryAddressCard(
    BuildContext context, {
    required AddressModel? selectedAddress,
  }) {
    final label = selectedAddress?.label.trim() ?? '';
    final tag = selectedAddress?.tag.trim() ?? '';
    final addressLine = selectedAddress?.addressLine.trim() ?? '';
    final title = selectedAddress == null
        ? 'Add a delivery address'
        : label.isNotEmpty
            ? label
            : tag.isNotEmpty
                ? tag
                : addressLine;

    return InkWell(
      onTap: selectedAddress == null
          ? () => context.push(AppRoutes.addressEditor)
          : () => _selectSavedAddress(context),
      borderRadius: BorderRadius.circular(context.w(14)),
      child: Container(
        padding: EdgeInsets.all(context.w(14)),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(context.w(14)),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(context.w(10)),
              child: SizedBox(
                height: context.h(64),
                width: context.h(64),
                child: selectedAddress == null ||
                        selectedAddress.imageUrl.trim().isEmpty
                    ? _addressMapPlaceholder(context)
                    : CachedNetworkImage(
                        imageUrl: selectedAddress.imageUrl,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) =>
                            _addressMapPlaceholder(context),
                      ),
              ),
            ),
            SizedBox(width: context.w(28)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: (label.isEmpty && tag.isEmpty
                            ? AppTextStyles.bodySmall(context)
                            : label.isEmpty
                                ? AppTextStyles.body(context)
                                : AppTextStyles.bodyLarge(context))
                        .copyWith(
                      color: label.isNotEmpty
                          ? AppColors.textPrimary
                          : tag.isNotEmpty
                              ? AppColors.primaryRedDark
                              : AppColors.textSecondary,
                    ),
                  ),
                  if (label.isNotEmpty && tag.isNotEmpty) ...[
                    SizedBox(height: context.h(2)),
                    Text(
                      tag,
                      style: AppTextStyles.bodySmall(context)
                          .copyWith(color: AppColors.primaryRedDark),
                    ),
                  ],
                  if (selectedAddress != null &&
                      addressLine.isNotEmpty &&
                      (label.isNotEmpty || tag.isNotEmpty)) ...[
                    SizedBox(height: context.h(6)),
                    Text(
                      addressLine,
                      style: AppTextStyles.bodySmall(context)
                          .copyWith(color: AppColors.textSecondary),
                    ),
                  ],
                  if (selectedAddress == null) ...[
                    SizedBox(height: context.h(2)),
                    Text(
                      'Required before placing order',
                      style: AppTextStyles.bodySmall(context),
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(width: context.w(8)),
            Text(
              selectedAddress == null ? 'Add' : 'Select',
              style: AppTextStyles.bodySmallSemi(context)
                  .copyWith(color: AppColors.primaryRedDark),
            ),
          ],
        ),
      ),
    );
  }

  Widget _couponSection(
    BuildContext context, {
    required CouponModel? appliedCoupon,
  }) {
    final promoState = ref.watch(promoApplyControllerProvider);
    final selectedOffer = ref.watch(selectedOfferProvider);
    final itemTotal = ref.watch(cartTotalProvider);

    if (selectedOffer != null) {
      final offerDiscount = selectedOffer.calculateDiscount(itemTotal);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.all(context.w(14)),
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(context.w(15)),
              border: Border.all(
                color: AppColors.success.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.check_circle_outline,
                  color: AppColors.success,
                  size: context.w(25),
                ),
                SizedBox(width: context.w(20)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${selectedOffer.title} unlocked',
                        style: AppTextStyles.bodyLargeSemi(context)
                            .copyWith(color: AppColors.success),
                      ),
                      SizedBox(height: context.h(5)),
                      Text(
                        'You saved ₹${offerDiscount.toStringAsFixed(2)}',
                        style: AppTextStyles.bodySmall(context)
                            .copyWith(color: AppColors.success),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () {
                    ref.read(selectedOfferProvider.notifier).state = null;
                    ref.read(appliedCouponProvider.notifier).state = null;
                    ref.read(promoApplyControllerProvider.notifier).remove();
                    _couponController.clear();
                  },
                  child: Text(
                    'REMOVE',
                    style: AppTextStyles.bodySmallSemi(context)
                        .copyWith(color: AppColors.primaryRedDark),
                  ),
                ),
              ],
            ),
          ),
          ..._freebieOffers(context),
        ],
      );
    }

    if (appliedCoupon != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.all(context.w(14)),
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(context.w(15)),
              border: Border.all(
                color: AppColors.success.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.check_circle_outline,
                  color: AppColors.success,
                  size: context.w(25),
                ),
                SizedBox(width: context.w(20)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${appliedCoupon.code} Applied',
                        style: AppTextStyles.bodyLargeSemi(context)
                            .copyWith(color: AppColors.success),
                      ),
                      SizedBox(height: context.h(5)),
                      Text(
                        'You saved ₹${promoState.discount.toStringAsFixed(2)}',
                        style: AppTextStyles.bodySmall(context)
                            .copyWith(color: AppColors.success),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () {
                    ref.read(appliedCouponProvider.notifier).state = null;
                    ref.read(selectedOfferProvider.notifier).state = null;
                    ref
                        .read(
                          promoApplyControllerProvider.notifier,
                        )
                        .remove();

                    _couponController.clear();
                  },
                  child: Text(
                    'REMOVE',
                    style: AppTextStyles.bodySmallSemi(context)
                        .copyWith(color: AppColors.primaryRedDark),
                  ),
                ),
              ],
            ),
          ),
          ..._freebieOffers(context),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _couponController,
                    onTapOutside: (_) =>
                        FocusManager.instance.primaryFocus?.unfocus(),
                    textCapitalization: TextCapitalization.characters,
                    inputFormatters: [_UpperCaseTextFormatter()],
                    style: AppTextStyles.body(context),
                    decoration: InputDecoration(
                      hintText: 'Enter Coupon Code',
                      hintStyle: AppTextStyles.bodySmall(context),
                      filled: true,
                      fillColor: AppColors.surfaceLight,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(context.w(15)),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: context.w(24),
                        vertical: context.h(15),
                      ),
                    ),
                  ),
                  if (!promoState.success && promoState.message != null) ...[
                    SizedBox(height: context.h(8)),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Padding(
                          padding: EdgeInsets.only(right: context.w(6)),
                          child: Icon(
                            Icons.error_outline,
                            color: AppColors.primaryRedDark,
                            size: context.w(16),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            promoState.message!,
                            style: AppTextStyles.bodySmall(context)
                                .copyWith(color: AppColors.primaryRedDark),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(width: context.w(10)),
            SizedBox(
              width: context.w(104),
              height: context.h(46),
              child: CustomButton(
                label: 'Apply',
                fontSize: 12,
                padding: EdgeInsets.symmetric(horizontal: context.w(4)),
                isLoading: promoState.isLoading,
                onPressed: promoState.isLoading ? null : _applyCoupon,
              ),
            ),
          ],
        ),
        ..._freebieOffers(context),
      ],
    );
  }

  List<Widget> _freebieOffers(BuildContext context) {
    final offers =
        ref.watch(offersProvider).asData?.value.offers ?? const <OfferModel>[];
    final freebies = offers.where((offer) => offer.isFreebie).toList();
    if (freebies.isEmpty) return const [];

    final products =
        ref.watch(productsProvider).asData?.value ?? const <ProductModel>[];
    final cart = ref.watch(cartControllerProvider);
    final cartSubtotal = ref.watch(cartTotalProvider);
    final eligibleFreebies = OfferService.newestEligibleFreebiesForCart(
      offers: freebies,
      cart: cart,
      cartSubtotal: cartSubtotal,
    );
    final eligibleFreebieIds =
        eligibleFreebies.map((offer) => offer.id).toSet();
    final eligibleMessages = <String, String>{};
    final ineligibleMessages = <String>[];

    for (final offer in freebies) {
      final freeItemNames = offer.freeItemIds
          .map((id) {
            for (final product in products) {
              if (product.id == id) return product.name;
            }
            return null;
          })
          .whereType<String>()
          .toList();
      final requiredQuantity = offer.qualifyingItemQuantity;
      final hasValidRequirements =
          (offer.qualifyingItemId?.trim().isNotEmpty ?? false) &&
              requiredQuantity > 0;
      final cartItemQuantity = OfferService.cartItemQuantity(cart);
      final missingQuantity =
          !hasValidRequirements || cartItemQuantity >= requiredQuantity
              ? 0
              : requiredQuantity - cartItemQuantity;
      final minimumOrderValue =
          (offer.minOrderValue ?? 0) > 0 ? offer.minOrderValue! : 0.0;
      final missingOrderValue = cartSubtotal >= minimumOrderValue
          ? 0.0
          : minimumOrderValue - cartSubtotal;
      final isEligible = OfferService.isFreebieEligible(
        offer: offer,
        cart: cart,
        cartSubtotal: cartSubtotal,
      );
      final freeItemCount =
          offer.freeItemIds.isEmpty ? 1 : offer.freeItemIds.length;
      final freeRewardDescription =
          '$freeItemCount free ${freeItemCount == 1 ? 'item' : 'items'}'
          '${freeItemNames.isEmpty ? '' : ': ${freeItemNames.join(', ')}'}';
      final missingRequirements = [
        if (missingQuantity > 0)
          '$missingQuantity more '
              '${missingQuantity == 1 ? 'item' : 'items'}',
        if (missingOrderValue > 0)
          '₹${missingOrderValue.toStringAsFixed(0)} more to your order',
      ];
      final eligibilityMessage = !hasValidRequirements
          ? 'This freebie is currently unavailable.'
          : isEligible
              ? 'You have unlocked $freeRewardDescription.'
              : 'Add ${missingRequirements.join(' and ')} to get '
                  '$freeRewardDescription.';

      if (eligibleFreebieIds.contains(offer.id)) {
        eligibleMessages[offer.id] = eligibilityMessage;
      } else {
        ineligibleMessages.add(eligibilityMessage);
      }
    }

    Widget eligibilityText(
      String message,
      Color color, {
      String? trailing,
    }) {
      return Padding(
        padding: EdgeInsets.only(bottom: context.h(10)),
        child: trailing == null
            ? Text(
                message,
                style:
                    AppTextStyles.bodySmallSemi(context).copyWith(color: color),
              )
            : Row(
                children: [
                  Expanded(
                    child: Text(
                      message,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySmallSemi(context)
                          .copyWith(color: color),
                    ),
                  ),
                  SizedBox(width: context.w(6)),
                  Text(
                    trailing,
                    maxLines: 1,
                    style: AppTextStyles.bodySmallSemi(context)
                        .copyWith(color: color),
                  ),
                ],
              ),
      );
    }

    final newestEligibleMessage = eligibleFreebies
        .map((offer) => eligibleMessages[offer.id])
        .whereType<String>()
        .firstOrNull;
    final additionalEligibleCount =
        eligibleFreebies.length - (newestEligibleMessage == null ? 0 : 1);
    final additionalEligibilityLabel =
        OfferService.additionalEligibilityLabel(additionalEligibleCount);

    return [
      SizedBox(height: context.h(18)),
      if (newestEligibleMessage != null)
        eligibilityText(
          newestEligibleMessage,
          AppColors.success,
          trailing: additionalEligibilityLabel,
        ),
      if (newestEligibleMessage == null)
        ...ineligibleMessages.map(
          (message) => eligibilityText(message, AppColors.textSecondary),
        ),
    ];
  }

  Widget _couponHeading(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text('Coupons & Offers', style: AppTextStyles.h3(context)),
        _viewAllCouponsLink(context),
      ],
    );
  }

  Widget _viewAllCouponsLink(BuildContext context) {
    return GestureDetector(
      onTap: () async {
        final result = await context.push<Object?>(AppRoutes.coupons);
        if (!mounted) return;
        final code = result is String
            ? result
            : result is CouponModel
                ? result.code
                : ref.read(pendingPromoCodeProvider);
        if (code == null || code.toString().trim().isEmpty) return;
        _couponController.text = code.toString().trim().toUpperCase();
        ref.read(pendingPromoCodeProvider.notifier).state = null;
      },
      child: Text(
        'View all',
        style: AppTextStyles.bodySmallSemi(context)
            .copyWith(color: AppColors.primaryRedDark),
      ),
    );
  }

  Future<void> _applyCoupon() async {
    final code = _couponController.text.trim();
    final cart = ref.read(cartControllerProvider);
    final itemTotal = ref.read(cartTotalProvider);

    if (code.isEmpty) {
      ref
          .read(promoApplyControllerProvider.notifier)
          .setError('Enter a coupon code.');
      return;
    }

    final normalizedCode = code.toUpperCase();
    final listedCoupons =
        ref.read(couponsProvider).asData?.value.coupons ?? const [];
    CouponModel? listedCoupon;
    for (final coupon in listedCoupons) {
      if (coupon.code.trim().toUpperCase() == normalizedCode) {
        listedCoupon = coupon;
        break;
      }
    }
    final couponToCheck = listedCoupon;
    if (couponToCheck != null &&
        couponToCheck.applicableCategories.isNotEmpty &&
        !cart.any((item) {
          return couponToCheck.appliesToCategory(
            categoryId: item.product.primaryCategoryId,
            categoryName: item.product.category,
          );
        })) {
      ref
          .read(promoApplyControllerProvider.notifier)
          .setError('This coupon does not apply to any items in your cart.');
      return;
    }

    ref.read(selectedOfferProvider.notifier).state = null;

    await ref.read(promoApplyControllerProvider.notifier).apply(
          code: code,
          orderTotal: itemTotal,
          items: cart
              .map((item) => {
                    'product_id': item.product.id,
                    'quantity': item.quantity,
                    if (item.selectedSize != null) 'size': item.selectedSize,
                  })
              .toList(),
        );

    if (!mounted) return;

    final result = ref.read(promoApplyControllerProvider);

    if (!result.success || result.coupon == null) {
      return;
    }

    ref.read(appliedCouponProvider.notifier).state = result.coupon;
  }

  bool _validateCheckoutRequirements({
    required AddressModel? address,
    required PaymentMethod? paymentMethod,
  }) {
    if (address == null) {
      setState(() {
        _submissionError = 'Add a delivery address to continue.';
      });
      return false;
    }
    if (paymentMethod == null) {
      setState(() {
        _submissionError = 'Select a payment method to continue.';
      });
      return false;
    }
    return true;
  }

  Widget _qtyStepper(
    BuildContext context,
    String lineKey,
    int quantity,
  ) {
    return QuantityPill(
      quantity: quantity,
      backgroundColor: AppColors.border,
      onDecrease:
          quantity > 1 ? () => _adjustCartItemQuantity(lineKey, -1) : null,
      onIncrease: () => _adjustCartItemQuantity(lineKey, 1),
    );
  }

  Widget _paymentTile(
    BuildContext context,
    PaymentMethod method,
    IconData icon,
    String label,
    String? subtitle,
    PaymentMethod? selected,
  ) {
    final isSelected = method == selected;

    return GestureDetector(
      onTap: () {
        if (_submissionError != null) {
          setState(() {
            _submissionError = null;
          });
        }
        ref.read(selectedPaymentProvider.notifier).state = method;
      },
      child: Container(
        padding: EdgeInsets.all(context.w(14)),
        decoration: BoxDecoration(
          color: AppColors.surfaceLight,
          borderRadius: BorderRadius.circular(context.w(20)),
          border: Border.all(
            color: isSelected ? AppColors.primaryRedDark : Colors.transparent,
          ),
        ),
        child: Row(
          children: [
            Container(
              height: context.h(40),
              width: context.h(40),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(context.w(10)),
              ),
              child: Icon(
                icon,
                color: isSelected
                    ? AppColors.primaryRedDark
                    : AppColors.textPrimary,
                size: context.w(20),
              ),
            ),
            SizedBox(width: context.w(30)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: AppTextStyles.bodyLarge(context).copyWith(
                      color: isSelected
                          ? AppColors.primaryRedDark
                          : AppColors.textPrimary,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle,
                      style: AppTextStyles.bodySmall(context),
                    ),
                ],
              ),
            ),
            Container(
              height: context.h(24),
              width: context.h(24),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color:
                    isSelected ? AppColors.primaryRedDark : Colors.transparent,
                border: Border.all(
                  color:
                      isSelected ? AppColors.primaryRedDark : AppColors.border,
                ),
              ),
              child: isSelected
                  ? Icon(
                      Icons.check,
                      color: AppColors.textPrimary,
                      size: context.w(16),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  /// [amount] < 0 renders as a deduction (`-₹12.00`, green); [isAddition]
  /// renders `+₹12.00`. The sign always sits BEFORE the rupee symbol.
  Widget _billRow(
    BuildContext context,
    String label,
    double amount, {
    bool isAddition = false,
    bool muted = false,
    String? trailingText,
  }) {
    final isDeduction = amount < 0;
    final valueStyle = AppTextStyles.bodyLarge(context).copyWith(
      color: trailingText == 'FREE' || isDeduction
          ? AppColors.success
          : muted
              ? AppColors.textMuted
              : null,
    );
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: context.h(10),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: muted
                  ? AppTextStyles.body(context)
                      .copyWith(color: AppColors.textMuted)
                  : AppTextStyles.body(context),
            ),
          ),
          SizedBox(width: context.w(12)),
          Text(
            trailingText ?? formatBillAmount(amount, showPlus: isAddition),
            style: valueStyle,
          ),
        ],
      ),
    );
  }
}

class _UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final upperCaseText = newValue.text.toUpperCase();
    final selection = newValue.selection;
    return newValue.copyWith(
      text: upperCaseText,
      selection: selection.copyWith(
        baseOffset: selection.baseOffset.clamp(0, upperCaseText.length),
        extentOffset: selection.extentOffset.clamp(0, upperCaseText.length),
      ),
    );
  }
}
