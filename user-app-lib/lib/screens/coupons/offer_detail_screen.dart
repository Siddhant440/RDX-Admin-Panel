import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/promotion_tagline.dart';
import '../../core/utils/responsive.dart';
import '../../models/offer_model.dart';
import '../../models/product_model.dart';
import '../../providers/product_provider.dart';

class OfferDetailScreen extends ConsumerWidget {
  final OfferModel offer;

  const OfferDetailScreen({super.key, required this.offer});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final products =
        ref.watch(productsProvider).asData?.value ?? const <ProductModel>[];
    final qualifyingItemName = _productName(
      offer.qualifyingItemId,
      products,
    );
    final freeItemNames = offer.freeItemIds
        .map((id) => _productName(id, products))
        .where((name) => name.isNotEmpty)
        .toList(growable: false);
    final qualifyingRequirement = qualifyingItemName.isNotEmpty
        ? '${offer.qualifyingItemQuantity} $qualifyingItemName'
        : '${offer.qualifyingItemQuantity} qualifying choice';
    final freeReward =
        freeItemNames.isNotEmpty ? freeItemNames.join(', ') : 'free reward';
    final topInset = MediaQuery.paddingOf(context).top;
    final heroHeight = MediaQuery.sizeOf(context).height * 0.38;
    final imageUrl = offer.imageUrl?.trim() ?? '';
    final hasImage =
        imageUrl.startsWith('http://') || imageUrl.startsWith('https://');

    return Scaffold(
      backgroundColor: AppColors.background,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: SizedBox(
              height: heroHeight,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (hasImage)
                    CachedNetworkImage(
                      imageUrl: imageUrl,
                      fit: BoxFit.cover,
                      placeholder: (_, __) =>
                          Container(color: AppColors.surfaceLight),
                      errorWidget: (_, __, ___) => _heroFallback(context),
                    )
                  else
                    _heroFallback(context),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: topInset + 72,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.45),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: context.h(170),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.82),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: context.screenGutter,
                    right: context.screenGutter,
                    bottom: context.h(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          PromotionTagline.offerHeadline(offer),
                          style: AppTextStyles.h1(context).copyWith(
                              color: AppColors.textPrimary, letterSpacing: 0.3),
                        ),
                        if (offer.minOrderValue != null &&
                            offer.minOrderValue! > 0) ...[
                          SizedBox(height: context.h(4)),
                          Text(
                            'on minimum order of ₹${offer.minOrderValue!.toStringAsFixed(0)}',
                            style: AppTextStyles.bodySmallSemi(context)
                                .copyWith(color: AppColors.textPrimary),
                          ),
                        ],
                        SizedBox(height: context.h(6)),
                        Text(
                          PromotionTagline.forOffer(
                            offer,
                            freeItemNames: freeItemNames,
                          ),
                          style: AppTextStyles.bodySmallSemi(context)
                              .copyWith(color: AppColors.textPrimary),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    top: topInset + context.h(8),
                    left: context.screenGutter,
                    child: Material(
                      color: Colors.black.withValues(alpha: 0.35),
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () {
                          if (context.canPop()) context.pop();
                        },
                        child: SizedBox(
                          width: context.w(48),
                          height: context.w(48),
                          child: Icon(
                            Icons.arrow_back,
                            color: AppColors.textPrimary,
                            size: context.w(24),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                context.screenGutter,
                context.h(20),
                context.screenGutter,
                context.h(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (offer.maxDiscount != null &&
                      offer.discountType == DiscountType.percentage) ...[
                    Wrap(
                      spacing: context.w(8),
                      runSpacing: context.h(8),
                      children: [
                        _infoChip(
                          context,
                          'Up to ₹${offer.maxDiscount!.toStringAsFixed(0)} off',
                        ),
                      ],
                    ),
                    SizedBox(height: context.h(20)),
                  ],
                  const Divider(color: AppColors.border, height: 1),
                  SizedBox(height: context.h(16)),
                  Text('Offer details', style: AppTextStyles.h3(context)),
                  SizedBox(height: context.h(10)),
                  Text(
                    offer.description.trim().isNotEmpty
                        ? offer.description
                        : offer.isFreebie
                            ? 'Add $qualifyingRequirement to your order to '
                                'become eligible for $freeReward.'
                            : '${offer.discountLabel} on eligible orders.',
                    style: AppTextStyles.body(context)
                        .copyWith(color: AppColors.textMuted, height: 1.45),
                  ),
                  SizedBox(height: context.h(20)),
                  const Divider(color: AppColors.border, height: 1),
                  SizedBox(height: context.h(16)),
                  Text('How to use', style: AppTextStyles.h3(context)),
                  SizedBox(height: context.h(10)),
                  if (offer.isFreebie)
                    _bullet(
                      context,
                      'Add $qualifyingRequirement to your order to meet the '
                      'freebie requirements.',
                    )
                  else ...[
                    _bullet(
                      context,
                      'The offer is automatically applied to eligible menu selections in your cart.',
                    ),
                  ],
                  if (offer.minOrderValue != null && offer.minOrderValue! > 0)
                    _bullet(
                      context,
                      'Order total must be at least ₹${offer.minOrderValue!.toStringAsFixed(0)}.',
                    ),
                  SizedBox(height: context.h(20)),
                  const Divider(color: AppColors.border, height: 1),
                  SizedBox(height: context.h(16)),
                  Text('Terms', style: AppTextStyles.h3(context)),
                  SizedBox(height: context.h(10)),
                  if (offer.isFreebie) ...[
                    _termRow(context, 'Promotion', 'Freebie'),
                    _termRow(
                      context,
                      'Free reward',
                      freeReward,
                    ),
                    _termRow(
                      context,
                      'Qualifying',
                      qualifyingRequirement,
                    ),
                  ] else
                    _termRow(context, 'Discount', offer.discountLabel),
                  if (offer.minOrderValue != null)
                    _termRow(
                      context,
                      'Minimum order',
                      '₹${offer.minOrderValue!.toStringAsFixed(0)}',
                    ),
                  if (offer.maxDiscount != null &&
                      offer.discountType == DiscountType.percentage)
                    _termRow(
                      context,
                      'Maximum discount',
                      '₹${offer.maxDiscount!.toStringAsFixed(0)}',
                    ),
                  if (offer.expiry != null)
                    _termRow(context, 'Validity', offer.expiry!),
                  if (offer.usageLimit > 0)
                    _termRow(
                      context,
                      'Usage remaining',
                      '${(offer.usageLimit - offer.usageCount).clamp(0, offer.usageLimit)}',
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoChip(BuildContext context, String label) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: context.w(12),
        vertical: context.h(7),
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(context.w(20)),
      ),
      child: Text(label, style: AppTextStyles.bodySmall(context)),
    );
  }

  Widget _bullet(BuildContext context, String text) {
    return Padding(
      padding: EdgeInsets.only(bottom: context.h(8)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(top: context.h(6)),
            child: Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: AppColors.primaryRedDark,
                shape: BoxShape.circle,
              ),
            ),
          ),
          SizedBox(width: context.w(10)),
          Expanded(
            child: Text(
              text,
              style: AppTextStyles.body(context)
                  .copyWith(color: AppColors.textMuted, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _termRow(BuildContext context, String label, String value) {
    return Padding(
      padding: EdgeInsets.only(bottom: context.h(8)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: AppTextStyles.body(context)
                .copyWith(color: AppColors.textMuted),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: AppTextStyles.bodySemi(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroFallback(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.primaryRedDark.withValues(alpha: 0.85),
            AppColors.primaryRedDark.withValues(alpha: 0.45),
            AppColors.surfaceLight,
          ],
        ),
      ),
      alignment: Alignment.center,
      child: Icon(
        offer.isFreebie
            ? Icons.card_giftcard_rounded
            : Icons.local_offer_rounded,
        size: context.w(64),
        color: AppColors.textPrimary.withValues(alpha: 0.9),
      ),
    );
  }

  String _productName(String? id, List<ProductModel> products) {
    final targetId = id?.trim() ?? '';
    if (targetId.isEmpty) return '';
    return products
            .where((product) => product.id == targetId)
            .map((product) => product.name.trim())
            .firstOrNull ??
        '';
  }
}
