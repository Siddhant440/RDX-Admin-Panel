import '../models/cart_item_model.dart';
import '../models/coupon_model.dart';
import '../models/offer_model.dart';

class PosPromotionRules {
  const PosPromotionRules._();

  static bool isCurrentlyUsable({
    required bool isActive,
    required CouponStatus status,
    required int? usageLimit,
    required int usageCount,
    required DateTime? startDate,
    required DateTime? endDate,
    DateTime? now,
  }) {
    final currentTime = now ?? DateTime.now();
    return isActive &&
        status == CouponStatus.active &&
        (usageLimit == null || usageLimit <= 0 || usageCount < usageLimit) &&
        (startDate == null || !currentTime.isBefore(startDate)) &&
        (endDate == null || !currentTime.isAfter(endDate));
  }

  static double couponEligibleSubtotal(
    CouponModel coupon,
    List<CartLineItem> cart,
  ) {
    return cart.where((line) {
      final item = line.menuItem;
      final categories = coupon.applicableCategories;
      final subCategories = coupon.applicableSubCategories;
      final matchesCategory = categories.isEmpty ||
          categories.any((scope) =>
              item.primaryCategoryId == scope ||
              item.category.toLowerCase() == scope.toLowerCase());
      final subCategoryScope = coupon.applicableSubCategoryId?.trim();
      final allSubCategoryScopes = {
        ...subCategories,
        if (subCategoryScope != null && subCategoryScope.isNotEmpty)
          subCategoryScope,
      };
      final matchesSubCategory = allSubCategoryScopes.isEmpty ||
          allSubCategoryScopes.any((scope) =>
              item.subCategoryId == scope ||
              item.subCategory.toLowerCase() == scope.toLowerCase());
      final itemScope = coupon.applicableItemId?.trim();
      final allItemScopes = {
        ...coupon.applicableItemIds,
        if (itemScope != null && itemScope.isNotEmpty) itemScope,
      };
      final matchesItem =
          allItemScopes.isEmpty || allItemScopes.contains(item.id);
      return matchesCategory && matchesSubCategory && matchesItem;
    }).fold<double>(0, (total, line) => total + line.subtotal);
  }

  static double offerEligibleSubtotal(
    OfferModel offer,
    List<CartLineItem> cart,
  ) {
    final subCategoryScope = offer.applicableSubCategoryId?.trim();
    final subCategoryScopes = {
      ...offer.applicableSubCategories,
      if (subCategoryScope != null && subCategoryScope.isNotEmpty)
        subCategoryScope,
    };
    final itemScope = offer.applicableItemId?.trim();
    final itemScopes = {
      ...offer.applicableItemIds,
      if (itemScope != null && itemScope.isNotEmpty) itemScope,
    };
    return cart.where((line) {
      final item = line.menuItem;
      final matchesCategory = offer.applicableCategories.isEmpty ||
          offer.applicableCategories.any((scope) =>
              item.primaryCategoryId == scope ||
              item.category.toLowerCase() == scope.toLowerCase());
      final matchesSubCategory = subCategoryScopes.isEmpty ||
          subCategoryScopes.any((scope) =>
              item.subCategoryId == scope ||
              item.subCategory.toLowerCase() == scope.toLowerCase());
      final matchesItem = itemScopes.isEmpty || itemScopes.contains(item.id);
      return matchesCategory && matchesSubCategory && matchesItem;
    }).fold<double>(0, (total, line) => total + line.subtotal);
  }

  static String? couponBlockReason(
    CouponModel coupon,
    List<CartLineItem> cart, {
    DateTime? now,
  }) {
    if (!isCurrentlyUsable(
      isActive: coupon.isActive,
      status: coupon.status,
      usageLimit: coupon.usageLimit,
      usageCount: coupon.usageCount,
      startDate: coupon.startDate,
      endDate: coupon.endDate,
      now: now,
    )) {
      return 'Coupon is not currently available.';
    }

    final eligibleSubtotal = couponEligibleSubtotal(coupon, cart);
    final hasItemScope = coupon.applicableCategories.isNotEmpty ||
        coupon.applicableSubCategories.isNotEmpty ||
        (coupon.applicableSubCategoryId?.trim().isNotEmpty ?? false) ||
        coupon.applicableItemIds.isNotEmpty ||
        (coupon.applicableItemId?.trim().isNotEmpty ?? false);
    if (hasItemScope && eligibleSubtotal <= 0) {
      return 'Add matching items to use this coupon.';
    }
    if (coupon.minOrderValue != null &&
        eligibleSubtotal < coupon.minOrderValue!) {
      return 'Add ₹${(coupon.minOrderValue! - eligibleSubtotal).toStringAsFixed(0)} more in eligible items';
    }
    return null;
  }

  static String? offerBlockReason(
    OfferModel offer,
    List<CartLineItem> cart, {
    DateTime? now,
  }) {
    if (offer.isFreebie ||
        !isCurrentlyUsable(
          isActive: offer.isActive,
          status: offer.status,
          usageLimit: offer.usageLimit,
          usageCount: offer.usageCount,
          startDate: offer.startDate,
          endDate: offer.endDate,
          now: now,
        )) {
      return 'Offer is not currently available.';
    }

    final eligibleSubtotal = offerEligibleSubtotal(offer, cart);
    final hasItemScope = offer.applicableCategories.isNotEmpty ||
        offer.applicableSubCategories.isNotEmpty ||
        offer.applicableItemIds.isNotEmpty ||
        (offer.applicableItemId?.trim().isNotEmpty ?? false) ||
        (offer.applicableSubCategoryId?.trim().isNotEmpty ?? false);
    if (hasItemScope && eligibleSubtotal <= 0) {
      return 'Add matching items to unlock this offer.';
    }
    if (offer.minOrderValue != null &&
        eligibleSubtotal < offer.minOrderValue!) {
      return 'Add ₹${(offer.minOrderValue! - eligibleSubtotal).toStringAsFixed(0)} more in eligible items';
    }
    return null;
  }

  static double calculateCouponDiscount(
    CouponModel coupon,
    List<CartLineItem> cart,
  ) {
    final subtotal = couponEligibleSubtotal(coupon, cart);
    if (subtotal <= 0) return 0;
    var discount = coupon.discountType == DiscountType.percentage
        ? subtotal * coupon.discountValue / 100
        : coupon.discountValue;
    if (coupon.maxDiscount != null && discount > coupon.maxDiscount!) {
      discount = coupon.maxDiscount!;
    }
    return discount.clamp(0, subtotal).toDouble();
  }

  static double calculateOfferDiscount(
    OfferModel offer,
    List<CartLineItem> cart,
  ) {
    return offer.calculateDiscount(offerEligibleSubtotal(offer, cart));
  }
}
