import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/error_utils.dart';
import '../../core/utils/promotion_tagline.dart';
import '../../core/utils/responsive.dart';
import '../../models/cart_item_model.dart';
import '../../models/offer_model.dart';
import '../../models/product_model.dart';
import '../../providers/cart_provider.dart';
import '../../providers/coupon_provider.dart';
import '../../providers/offer_provider.dart';
import '../../providers/product_provider.dart';
import '../../services/offer_service.dart';
import '../../widgets/app_back_button.dart';
import '../../widgets/filter_chip.dart';
import '../../widgets/screen_loading_shimmers.dart';

class CouponsTab extends ConsumerStatefulWidget {
  const CouponsTab({super.key});

  @override
  ConsumerState<CouponsTab> createState() => _CouponsTabState();
}

class _CouponsTabState extends ConsumerState<CouponsTab> {
  String _filter = 'coupons';

  void _openDetails(BuildContext context, CouponModel coupon) {
    context.push(AppRoutes.couponDetails, extra: coupon);
  }

  void _applyCode(BuildContext context, WidgetRef ref, CouponModel coupon) {
    ref.read(pendingPromoCodeProvider.notifier).state = coupon.code;
    ref.read(selectedOfferProvider.notifier).state = null;

    if (context.canPop()) {
      context.pop(coupon.code);
    } else {
      context.go(AppRoutes.checkout);
    }
  }

  @override
  Widget build(BuildContext context) {
    final couponsAsync = ref.watch(couponsProvider);
    final offersAsync = ref.watch(offersProvider);
    final products =
        ref.watch(productsProvider).asData?.value ?? const <ProductModel>[];
    final cart = ref.watch(cartControllerProvider);
    final cartSubtotal = ref.watch(cartTotalProvider);

    final coupons = couponsAsync.asData?.value.coupons ?? const <CouponModel>[];
    final offers = offersAsync.asData?.value.offers ?? const <OfferModel>[];

    final items = switch (_filter) {
      'offers' => offers,
      'coupons' => coupons,
      _ => coupons,
    };
    final needsCoupons = _filter == 'coupons';
    final needsOffers = _filter == 'offers';
    final isLoading =
        (needsCoupons && couponsAsync.isLoading && !couponsAsync.hasValue) ||
            (needsOffers && offersAsync.isLoading && !offersAsync.hasValue);
    final header = Padding(
      padding: context.defaultScreenPadding(top: context.h(12), bottom: 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Available promotions',
            style: AppTextStyles.h2(context),
          ),
          SizedBox(height: context.h(12)),
          Wrap(
            spacing: context.w(8),
            runSpacing: context.h(8),
            children: [
              AppFilterChip(
                label: 'Coupons',
                isSelected: _filter == 'coupons',
                horizontalPadding: 16,
                onTap: () => setState(() => _filter = 'coupons'),
              ),
              AppFilterChip(
                label: 'Offers',
                isSelected: _filter == 'offers',
                horizontalPadding: 16,
                onTap: () => setState(() => _filter = 'offers'),
              ),
            ],
          ),
          SizedBox(height: context.h(16)),
        ],
      ),
    );
    final screenError = screenErrorForValues(
      values: <AsyncValue<dynamic>>[couponsAsync, offersAsync],
      onRetry: () {
        ref.invalidate(couponsProvider);
        ref.invalidate(offersProvider);
      },
      onBack: context.canPop()
          ? () => context.pop()
          : () => context.go(AppRoutes.home),
    );
    if (screenError != null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: screenError,
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: Padding(
          padding: EdgeInsets.only(left: context.screenGutter),
          child: AppBackButton(
            onTap: () {
              if (_filter != 'coupons') {
                setState(() => _filter = 'coupons');
              } else if (context.canPop()) {
                context.pop();
              }
            },
          ),
        ),
        title: Text('Coupons & Offers', style: AppTextStyles.h3(context)),
        centerTitle: true,
      ),
      body: SafeArea(
        top: false,
        child: isLoading
            ? const CouponsLoadingShimmer()
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header,
                  if (items.isEmpty)
                    Expanded(
                      child: Padding(
                        padding: context.defaultScreenPadding(
                          top: 0,
                          bottom: context.h(24),
                        ),
                        child: Center(
                          child: _emptyPromotionsCard(
                            context,
                            message: _filter == 'offers'
                                ? 'No active offers available'
                                : 'No active coupons available',
                          ),
                        ),
                      ),
                    )
                  else
                    Expanded(
                      child: ListView(
                        padding: context.defaultScreenPadding(
                          top: 0,
                          bottom: context.h(24),
                        ),
                        children: items.map((item) {
                          if (item is OfferModel) {
                            return Padding(
                              padding: EdgeInsets.only(bottom: context.h(12)),
                              child: _OfferListCard(
                                offer: item,
                                products: products,
                                cart: cart,
                                cartSubtotal: cartSubtotal,
                                onTap: () => context.push(
                                  AppRoutes.couponDetails,
                                  extra: item,
                                ),
                              ),
                            );
                          }

                          final coupon = item as CouponModel;
                          return Padding(
                            padding: EdgeInsets.only(bottom: context.h(12)),
                            child: _CouponListCard(
                              coupon: coupon,
                              onTap: () => _openDetails(context, coupon),
                              onApply: () => _applyCode(context, ref, coupon),
                            ),
                          );
                        }).toList(growable: false),
                      ),
                    ),
                ],
              ),
      ),
    );
  }

  Widget _emptyPromotionsCard(
    BuildContext context, {
    required String message,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: context.w(20),
        vertical: context.h(24),
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(context.w(16)),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Container(
            height: context.h(58),
            width: context.h(58),
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.primaryRedDark.withValues(alpha: 0.3),
              ),
            ),
            child: Icon(
              Icons.local_offer_outlined,
              color: AppColors.primaryRedDark,
              size: context.h(28),
            ),
          ),
          SizedBox(height: context.h(14)),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyLarge(context).copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: context.h(4)),
          Text(
            'Check back later for new promotions.',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySmall(context).copyWith(
              color: AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _CouponListCard extends StatelessWidget {
  final CouponModel coupon;
  final VoidCallback onTap;
  final VoidCallback onApply;

  const _CouponListCard({
    required this.coupon,
    required this.onTap,
    required this.onApply,
  });

  @override
  Widget build(BuildContext context) {
    final subtitle = coupon.title.trim().isNotEmpty &&
            coupon.title.trim().toUpperCase() !=
                coupon.code.trim().toUpperCase()
        ? coupon.title
        : (coupon.minOrderValue != null && coupon.minOrderValue! > 0
            ? 'Min. order ₹${coupon.minOrderValue!.toStringAsFixed(0)}'
            : coupon.discountLabel);

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(context.w(16)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(context.w(16)),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: context.w(16),
            vertical: context.h(14),
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(context.w(16)),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: context.w(44),
                height: context.w(44),
                decoration: BoxDecoration(
                  color: AppColors.primaryRedDark.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(context.w(12)),
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.local_offer_rounded,
                  color: AppColors.primaryRedDark,
                  size: context.w(22),
                ),
              ),
              SizedBox(width: context.w(14)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      PromotionTagline.couponHeadline(coupon),
                      style: AppTextStyles.bodyLargeSemi(context),
                    ),
                    if (subtitle.isNotEmpty) ...[
                      SizedBox(height: context.h(2)),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodySmall(context)
                            .copyWith(color: AppColors.textMuted),
                      ),
                    ],
                  ],
                ),
              ),
              SizedBox(width: context.w(10)),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onApply,
                  borderRadius: BorderRadius.circular(context.w(24)),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: context.w(18),
                      vertical: context.h(8),
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(context.w(24)),
                      border: Border.all(
                        color: AppColors.primaryRedDark,
                        width: 1.5,
                      ),
                    ),
                    child: Text(
                      'Apply',
                      style: AppTextStyles.bodySmallSemi(context)
                          .copyWith(color: AppColors.primaryRedDark),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OfferListCard extends StatelessWidget {
  final OfferModel offer;
  final List<ProductModel> products;
  final List<CartItemModel> cart;
  final double cartSubtotal;
  final VoidCallback onTap;

  const _OfferListCard({
    required this.offer,
    required this.products,
    required this.cart,
    required this.cartSubtotal,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final eligibleSubtotal = OfferService.determineEligibleSubtotal(
      offer: offer,
      cart: cart,
    );
    final remaining = offer.remainingForCart(eligibleSubtotal);
    final isEligible = offer.isFreebie
        ? OfferService.isFreebieEligible(
            offer: offer,
            cart: cart,
            cartSubtotal: cartSubtotal,
          )
        : remaining <= 0;
    final title = PromotionTagline.offerHeadline(offer);
    final freeItemNames = offer.freeItemIds
        .map((id) => products
            .where((product) => product.id == id)
            .map((product) => product.name.trim())
            .firstOrNull)
        .whereType<String>()
        .where((name) => name.isNotEmpty)
        .toList(growable: false);
    final unlockedReward = offer.isFreebie
        ? (freeItemNames.isNotEmpty ? freeItemNames.join(', ') : 'free reward')
        : offer.unlockedHeading();
    final subtitle = isEligible
        ? 'You have unlocked $unlockedReward'
        : offer.isFreebie
            ? PromotionTagline.forOffer(
                offer,
                freeItemNames: freeItemNames,
              )
            : 'Add ₹${remaining.toStringAsFixed(0)} more to unlock';

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(context.w(16)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(context.w(16)),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: context.w(16),
            vertical: context.h(14),
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(context.w(16)),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: context.w(44),
                height: context.w(44),
                decoration: BoxDecoration(
                  color: AppColors.primaryRedDark.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(context.w(12)),
                ),
                alignment: Alignment.center,
                child: Icon(
                  offer.isFreebie
                      ? Icons.card_giftcard_rounded
                      : Icons.discount_rounded,
                  color: AppColors.primaryRedDark,
                  size: context.w(22),
                ),
              ),
              SizedBox(width: context.w(14)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.bodyLargeSemi(context),
                    ),
                    SizedBox(height: context.h(2)),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySmall(context)
                          .copyWith(color: AppColors.textMuted),
                    ),
                    if (offer.minOrderValue != null &&
                        offer.minOrderValue! > 0 &&
                        !offer.isFreebie) ...[
                      SizedBox(height: context.h(2)),
                      Text(
                        'Minimum order ₹${offer.minOrderValue!.toStringAsFixed(0)}',
                        style: AppTextStyles.bodySmall(context)
                            .copyWith(color: AppColors.textMuted),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
