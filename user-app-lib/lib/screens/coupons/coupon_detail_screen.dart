import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/responsive.dart';
import '../../models/coupon_model.dart';
import '../../providers/category_provider.dart';
import '../../providers/coupon_provider.dart';
import '../../widgets/app_back_button.dart';

/// Coupon detail — layout aligned with [ProductDetailScreen]:
/// hero (image or gradient fallback), title, discount badge, and terms.
class CouponDetailScreen extends ConsumerWidget {
  final CouponModel coupon;

  const CouponDetailScreen({super.key, required this.coupon});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var coupon = this.coupon;
    final couponSnapshot = ref.watch(couponsProvider).asData?.value;
    var foundInLatestSnapshot = false;
    if (couponSnapshot != null) {
      for (final latestCoupon in couponSnapshot.coupons) {
        if (latestCoupon.id == this.coupon.id ||
            latestCoupon.code.trim().toLowerCase() ==
                this.coupon.code.trim().toLowerCase()) {
          coupon = latestCoupon;
          foundInLatestSnapshot = true;
          break;
        }
      }
    }

    if (couponSnapshot != null &&
        !couponSnapshot.isFromCache &&
        !foundInLatestSnapshot) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          leading: const AppBackButton(),
          title: Text('Coupon unavailable', style: AppTextStyles.h3(context)),
        ),
        body: Center(
          child: Text(
            'This coupon is no longer available.',
            style: AppTextStyles.body(context),
          ),
        ),
      );
    }

    final topInset = MediaQuery.paddingOf(context).top;
    final heroHeight = MediaQuery.sizeOf(context).height * 0.38;
    final categories = ref.watch(categoriesProvider).asData?.value ?? const [];
    final applicableCategoryNames = coupon.applicableCategories.map((scope) {
      for (final category in categories) {
        if (category.id == scope ||
            category.name.trim().toLowerCase() == scope.toLowerCase()) {
          return category.name;
        }
      }
      return scope;
    }).toList();
    final hasImage =
        coupon.imageUrl != null && coupon.imageUrl!.trim().startsWith('http');

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              slivers: [
                // ── Hero ──────────────────────────────────────────────
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: heroHeight,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (hasImage)
                          CachedNetworkImage(
                            imageUrl: coupon.imageUrl!,
                            fit: BoxFit.cover,
                            placeholder: (_, __) => Container(
                              color: AppColors.surfaceLight,
                            ),
                            errorWidget: (_, __, ___) => _heroFallback(context),
                          )
                        else
                          _heroFallback(context),
                        // top gradient for icons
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
                                  Colors.black.withOpacity(0.45),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                        ),
                        // bottom gradient for title readability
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
                        // back
                        Positioned(
                          top: topInset + context.h(8),
                          left: context.screenGutter,
                          child: _roundIconBtn(
                            context: context,
                            icon: Icons.arrow_back,
                            onTap: () {
                              if (context.canPop()) context.pop();
                            },
                          ),
                        ),
                        // copy code
                        Positioned(
                          top: topInset + context.h(8),
                          right: context.screenGutter,
                          child: _roundIconBtn(
                            context: context,
                            icon: Icons.copy_rounded,
                            onTap: () async {
                              await Clipboard.setData(
                                ClipboardData(text: coupon.code),
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('${coupon.code} copied'),
                                    duration: const Duration(seconds: 1),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              }
                            },
                          ),
                        ),
                        // discount badge on hero
                        Positioned(
                          left: context.screenGutter,
                          bottom: context.h(20),
                          right: context.screenGutter,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                coupon.title.isEmpty
                                    ? coupon.code
                                    : coupon.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.h1(context)
                                    .copyWith(color: AppColors.textPrimary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // ── Body ──────────────────────────────────────────────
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
                        const Divider(color: AppColors.border, height: 1),
                        SizedBox(height: context.h(16)),
                        Text('Offer details', style: AppTextStyles.h3(context)),
                        SizedBox(height: context.h(10)),
                        Text(
                          coupon.description?.trim().isNotEmpty == true
                              ? coupon.description!
                              : _defaultDescription(coupon),
                          style: AppTextStyles.body(context).copyWith(
                              color: AppColors.textMuted, height: 1.45),
                        ),
                        SizedBox(height: context.h(20)),
                        const Divider(color: AppColors.border, height: 1),
                        SizedBox(height: context.h(16)),
                        Text('How to use', style: AppTextStyles.h3(context)),
                        SizedBox(height: context.h(10)),
                        _bullet(
                          context,
                          'Tap Apply below — the code is filled on checkout.',
                        ),
                        _bullet(
                          context,
                          'Or copy the code and enter it on the checkout screen.',
                        ),
                        if (coupon.minOrderValue != null &&
                            coupon.minOrderValue! > 0)
                          _bullet(
                            context,
                            'Order total must be at least ₹${coupon.minOrderValue!.toStringAsFixed(0)}.',
                          ),
                        SizedBox(height: context.h(20)),
                        const Divider(color: AppColors.border, height: 1),
                        SizedBox(height: context.h(16)),
                        Text('Terms', style: AppTextStyles.h3(context)),
                        SizedBox(height: context.h(10)),
                        _termRow(context, 'Code', coupon.code),
                        _termRow(
                          context,
                          'Discount',
                          coupon.discountLabel,
                        ),
                        if (applicableCategoryNames.isNotEmpty)
                          _termRow(
                            context,
                            applicableCategoryNames.length == 1
                                ? 'Eligible category'
                                : 'Eligible categories',
                            applicableCategoryNames.join(', '),
                          ),
                        if (coupon.minOrderValue != null)
                          _termRow(
                            context,
                            'Min. order',
                            '₹${coupon.minOrderValue!.toStringAsFixed(0)}',
                          ),
                        if (coupon.maxDiscount != null &&
                            coupon.discountType == DiscountType.percentage)
                          _termRow(
                            context,
                            'Max. discount',
                            '₹${coupon.maxDiscount!.toStringAsFixed(0)}',
                          ),
                        if (coupon.expiry != null)
                          _termRow(context, 'Validity', coupon.expiry!),
                        if (coupon.usageLimit != null)
                          _termRow(
                            context,
                            'Usage limit',
                            '${coupon.usageLimit} total',
                          ),
                        SizedBox(height: context.h(12)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _defaultDescription(CouponModel coupon) {
    if (coupon.discountType == DiscountType.percentage) {
      return 'Get ${coupon.discountLabel} on eligible items when you apply this code at checkout.';
    }
    return 'Save ${coupon.discountLabel} on your order when you apply this code at checkout.';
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
            AppColors.primaryRedDark.withOpacity(0.85),
            AppColors.primaryRedDark.withOpacity(0.45),
            AppColors.surfaceLight,
          ],
        ),
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.local_offer_rounded,
        size: context.w(64),
        color: AppColors.textPrimary.withOpacity(0.9),
      ),
    );
  }

  Widget _roundIconBtn({
    required BuildContext context,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.black.withOpacity(0.35),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: context.w(48),
          height: context.w(48),
          child: Icon(icon, color: AppColors.textPrimary, size: context.w(24)),
        ),
      ),
    );
  }
}
