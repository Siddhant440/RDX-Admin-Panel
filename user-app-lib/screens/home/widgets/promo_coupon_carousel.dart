import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:rdx_app/core/router/app_router.dart';
import 'package:rdx_app/core/theme/app_colors.dart';
import 'package:rdx_app/core/utils/responsive.dart';
import 'package:rdx_app/core/utils/promotion_tagline.dart';
import 'package:rdx_app/models/offer_model.dart';
import 'package:rdx_app/models/product_model.dart';
import 'package:rdx_app/providers/coupon_provider.dart';
import 'package:rdx_app/providers/offer_provider.dart';
import 'package:rdx_app/providers/product_provider.dart';
import 'package:rdx_app/widgets/promo_style_card.dart';
import 'package:rdx_app/widgets/screen_loading_shimmers.dart';

/// Carousel for new menu items and a selection of active coupons and offers.
class PromoCouponCarousel extends ConsumerStatefulWidget {
  const PromoCouponCarousel({super.key});

  @override
  ConsumerState<PromoCouponCarousel> createState() =>
      _PromoCouponCarouselState();
}

class _PromotionTile {
  final String id;
  final String title;
  final String subtitle;
  final String badge;
  final Object promotion;
  final bool isOffer;
  final String? code;
  final String? imageUrl;
  final String? description;
  final DiscountType? discountType;
  final double? discountValue;
  final String? expiry;
  final double? remainingAmount;
  final ProductModel? product;

  const _PromotionTile({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.promotion,
    required this.isOffer,
    this.code,
    this.imageUrl,
    this.description,
    this.discountType,
    this.discountValue,
    this.expiry,
    this.remainingAmount,
    this.product,
  });
}

class _PromoCouponCarouselState extends ConsumerState<PromoCouponCarousel> {
  static const int _virtualStart = 10000;
  static const double _viewportFraction = 0.97;

  late final _controller = PageController(
    initialPage: _virtualStart,
    viewportFraction: _viewportFraction,
  );
  final ValueNotifier<int> _currentPage = ValueNotifier<int>(0);
  Timer? _timer;
  int _itemCount = 0;

  void _startAutoSlide() {
    _timer?.cancel();
    if (_itemCount <= 1) return;
    _timer = Timer.periodic(const Duration(milliseconds: 2500), (_) {
      if (!_controller.hasClients) return;
      _controller.nextPage(
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    _currentPage.dispose();
    super.dispose();
  }

  List<_PromotionTile> _featuredPromotions(
    ActiveCouponsSnapshot couponSnapshot,
    ActiveOffersSnapshot offerSnapshot,
    List<ProductModel> products,
  ) {
    final list = <_PromotionTile>[];

    for (final product in products.where(
      (product) =>
          !product.isConfiguredExtra &&
          product.tags.any(
            (tag) => tag.trim().toLowerCase() == 'new',
          ),
    )) {
      list.add(
        _PromotionTile(
          id: 'new-${product.id}',
          title: product.name,
          subtitle: product.description,
          badge: 'NEW',
          promotion: product,
          isOffer: false,
          imageUrl: product.imageUrl,
          product: product,
        ),
      );
    }

    for (final coupon in couponSnapshot.coupons.take(4)) {
      list.add(
        _PromotionTile(
          id: 'coupon-${coupon.id}',
          title: PromotionTagline.couponHeadline(coupon),
          subtitle: PromotionTagline.forCoupon(coupon),
          badge: coupon.code.isEmpty ? 'COUPON' : coupon.code,
          promotion: coupon,
          isOffer: false,
          code: coupon.code,
          imageUrl: coupon.imageUrl,
          description: coupon.title,
          discountType: coupon.discountType,
          discountValue: coupon.discountValue,
          expiry: coupon.expiry,
        ),
      );
    }

    for (final offer
        in offerSnapshot.offers.where((offer) => !offer.isFreebie).take(4)) {
      final remaining = offer.remainingForCart(0);
      list.add(
        _PromotionTile(
          id: 'offer-${offer.id}',
          title: PromotionTagline.offerHeadline(offer),
          subtitle: PromotionTagline.forOffer(offer),
          badge: '',
          promotion: offer,
          isOffer: true,
          imageUrl: offer.imageUrl,
          description: offer.description,
          discountType: offer.discountType,
          discountValue: offer.discountValue,
          expiry: offer.expiry,
          remainingAmount: remaining,
        ),
      );
    }

    for (final freebie
        in offerSnapshot.offers.where((offer) => offer.isFreebie).take(4)) {
      list.add(
        _PromotionTile(
          id: 'freebie-${freebie.id}',
          title: PromotionTagline.offerHeadline(freebie),
          subtitle: PromotionTagline.forOffer(freebie),
          badge: 'FREEBIE',
          promotion: freebie,
          isOffer: true,
          imageUrl: freebie.imageUrl,
          description: freebie.description,
          expiry: freebie.expiry,
        ),
      );
    }

    list.sort((a, b) {
      final aPriority = a.isOffer ? 1 : 0;
      final bPriority = b.isOffer ? 1 : 0;
      if (aPriority != bPriority) return bPriority.compareTo(aPriority);
      return a.id.compareTo(b.id);
    });

    final newItems = list.where((tile) => tile.product != null);
    final promotions = list.where((tile) => tile.product == null);
    return [...newItems, ...promotions];
  }

  Widget _loadingOrNewItems(
    BuildContext context,
    List<ProductModel> products,
  ) {
    final newItems = _featuredPromotions(
      const ActiveCouponsSnapshot(coupons: [], isFromCache: false),
      const ActiveOffersSnapshot(offers: [], isFromCache: false),
      products,
    );
    if (newItems.isNotEmpty) {
      return _buildCarousel(context, newItems);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth =
            constraints.maxWidth * _viewportFraction - context.w(8);
        final cardHeight = cardWidth * 9 / 16;
        return SizedBox(
          height: cardHeight,
          child: Center(
            child: SizedBox(
              width: cardWidth,
              height: cardHeight,
              child: PromoCarouselLoadingShimmer(height: cardHeight),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final couponsAsync = ref.watch(couponsProvider);
    final offersAsync = ref.watch(offersProvider);
    final products = ref.watch(productsProvider).asData?.value ?? const [];
    return couponsAsync.when(
      loading: () => _loadingOrNewItems(context, products),
      error: (_, __) => offersAsync.when(
        loading: () => _loadingOrNewItems(context, products),
        error: (_, __) => const SizedBox.shrink(),
        data: (snapshot) {
          final promos = _featuredPromotions(
            const ActiveCouponsSnapshot(coupons: [], isFromCache: false),
            snapshot,
            products,
          );
          if (promos.isEmpty) return const SizedBox.shrink();
          return _buildCarousel(context, promos);
        },
      ),
      data: (couponSnapshot) {
        final offersSnapshot = offersAsync.asData?.value ??
            const ActiveOffersSnapshot(offers: [], isFromCache: true);
        final promos = _featuredPromotions(
          couponSnapshot,
          offersSnapshot,
          products,
        );
        if (promos.isEmpty) return const SizedBox.shrink();
        return _buildCarousel(context, promos);
      },
    );
  }

  Widget _buildCarousel(
    BuildContext context,
    List<_PromotionTile> promos,
  ) {
    if (_itemCount != promos.length) {
      _itemCount = promos.length;
      WidgetsBinding.instance.addPostFrameCallback((_) => _startAutoSlide());
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth =
            constraints.maxWidth * _viewportFraction - context.w(8);
        final cardHeight = cardWidth * 9 / 16;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: cardHeight + 24,
              width: double.infinity,
              child: NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  if (notification is ScrollStartNotification &&
                      notification.dragDetails != null) {
                    _timer?.cancel();
                  } else if (notification is ScrollEndNotification) {
                    _startAutoSlide();
                  }
                  return false;
                },
                child: PageView.builder(
                  controller: _controller,
                  onPageChanged: (index) {
                    _currentPage.value = index % promos.length;
                  },
                  itemBuilder: (context, index) {
                    final promo = promos[index % promos.length];
                    return Center(
                      child: AnimatedBuilder(
                        animation: _controller,
                        child: SizedBox(
                          width: cardWidth,
                          height: cardHeight,
                          child: PromoStyleCard(
                            title: promo.title,
                            subtitle:
                                promo.product == null ? promo.subtitle : null,
                            badge: promo.badge,
                            imageUrl: promo.imageUrl,
                            tertiaryLine: promo.expiry,
                            showCopyButton:
                                promo.product == null && !promo.isOffer,
                            copyValue: promo.code,
                            dietaryType: promo.product?.dietaryType,
                            priceLabel: promo.product == null
                                ? null
                                : '₹${promo.product!.displayPrice.toStringAsFixed(0)}',
                            tags: promo.product?.tags ?? const [],
                            onTap: () {
                              if (promo.product != null) {
                                context.push(
                                  AppRoutes.productDetail,
                                  extra: promo.product,
                                );
                              } else {
                                context.push(
                                  AppRoutes.couponDetails,
                                  extra: promo.promotion,
                                );
                              }
                            },
                          ),
                        ),
                        builder: (context, child) {
                          final page = _controller.hasClients
                              ? _controller.page ?? _virtualStart.toDouble()
                              : _virtualStart.toDouble();
                          final distance = (page - index).abs().clamp(0.0, 1.0);
                          final centerProgress = 1 - distance;
                          final scale = 0.88 + 0.12 * centerProgress;
                          final verticalOffset = 10 - 16 * centerProgress;

                          return Transform.translate(
                            offset: Offset(0, verticalOffset),
                            child: Transform.scale(
                              scale: scale,
                              child: child,
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: ValueListenableBuilder<int>(
                valueListenable: _currentPage,
                builder: (context, page, _) {
                  final indicatorCount = promos.length.clamp(0, 3);
                  final activeIndicator = page % indicatorCount;

                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(indicatorCount, (i) {
                      final active = i == activeIndicator;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: active ? 22 : 8,
                        height: 6,
                        decoration: BoxDecoration(
                          color: active
                              ? AppColors.primaryRed
                              : AppColors.surfaceLight,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      );
                    }),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
