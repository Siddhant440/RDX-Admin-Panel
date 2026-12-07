import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/error_utils.dart';
import '../../core/utils/promotion_tagline.dart';
import '../../core/utils/responsive.dart';
import '../../models/offer_model.dart';
import '../../providers/cart_provider.dart';
import '../../providers/coupon_provider.dart';
import '../../providers/offer_provider.dart';
import '../../widgets/app_back_button.dart';
import '../../widgets/filter_chip.dart';
import '../../widgets/empty_state_message.dart';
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
    final cartSubtotal = ref.watch(cartTotalProvider);

    final coupons = couponsAsync.asData?.value.coupons ?? const <CouponModel>[];
    final offers = offersAsync.asData?.value.offers ?? const <OfferModel>[];
    final discountOffers =
        offers.where((offer) => !offer.isFreebie).toList(growable: false);
    final freebies =
        offers.where((offer) => offer.isFreebie).toList(growable: false);

    final items = switch (_filter) {
      'offers' => discountOffers,
      'freebies' => freebies,
      'coupons' => coupons,
      _ => coupons,
    };
    final needsCoupons = _filter == 'coupons';
    final needsOffers = _filter == 'offers' || _filter == 'freebies';
    final isLoading =
        (needsCoupons && couponsAsync.isLoading && !couponsAsync.hasValue) ||
            (needsOffers && offersAsync.isLoading && !offersAsync.hasValue);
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
            : ListView(
                padding: context.defaultScreenPadding(),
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
                      AppFilterChip(
                        label: 'Freebies',
                        isSelected: _filter == 'freebies',
                        horizontalPadding: 16,
                        onTap: () => setState(() => _filter = 'freebies'),
                      ),
                    ],
                  ),
                  SizedBox(height: context.h(16)),
                  if (items.isEmpty)
                    EmptyStateMessage(
                      message: switch (_filter) {
                        'offers' => 'No active offers available',
                        'freebies' => 'No active freebies available',
                        _ => 'No active coupons available',
                      },
                    )
                  else
                    ...items.map((item) {
                      if (item is OfferModel) {
                        return Padding(
                          padding: EdgeInsets.only(bottom: context.h(12)),
                          child: _OfferListCard(
                            offer: item,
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
                    }),
                  SizedBox(height: context.h(24)),
                ],
              ),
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
                  color: AppColors.primaryRed.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(context.w(12)),
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.local_offer_rounded,
                  color: AppColors.primaryRed,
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
                        color: AppColors.primaryRed,
                        width: 1.5,
                      ),
                    ),
                    child: Text(
                      'Apply',
                      style: AppTextStyles.bodySmallSemi(context)
                          .copyWith(color: AppColors.primaryRed),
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
  final double cartSubtotal;
  final VoidCallback onTap;

  const _OfferListCard({
    required this.offer,
    required this.cartSubtotal,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final remaining = offer.remainingForCart(cartSubtotal);
    final title = PromotionTagline.offerHeadline(offer);
    final subtitle = offer.isFreebie
        ? PromotionTagline.forOffer(offer)
        : remaining > 0
            ? 'Add ₹${remaining.toStringAsFixed(0)} more to unlock'
            : 'Offer unlocked';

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
                  color: AppColors.primaryRed.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(context.w(12)),
                ),
                alignment: Alignment.center,
                child: Icon(
                  offer.isFreebie
                      ? Icons.card_giftcard_rounded
                      : Icons.discount_rounded,
                  color: AppColors.primaryRed,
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
                    if (offer.isFreebie) ...[
                      SizedBox(height: context.h(2)),
                      Text(
                        'Requires ${offer.qualifyingItemQuantity} qualifying '
                        '${offer.qualifyingItemQuantity == 1 ? 'item' : 'items'}',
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
