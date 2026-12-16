import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';

import 'coupon_model.dart';
export 'coupon_model.dart';

int _parseQualifyingItemQuantity(dynamic value) {
  if (value == null) return 1;

  final quantity = num.tryParse(value.toString().trim());
  if (quantity == null ||
      !quantity.isFinite ||
      quantity < 1 ||
      quantity != quantity.roundToDouble()) {
    return 0;
  }
  return quantity.toInt();
}

enum OfferStatus { active, expired, inactive }

class OfferModel {
  final String id;
  final String title;
  final String description;
  final DiscountType discountType;
  final double discountValue;
  final double? minOrderValue;
  final double? maxDiscount;
  final DateTime? startDate;
  final DateTime? endDate;
  final OfferStatus status;
  final String? imageUrl;
  final int usageLimit;
  final int usageCount;
  final bool autoApply;
  final bool showOnHome;
  final int homePriority;
  final String? applicableSubCategoryId;
  final String? applicableItemId;
  final bool isFreebie;
  final String? qualifyingItemId;
  final int qualifyingItemQuantity;
  final List<String> freeItemIds;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const OfferModel({
    required this.id,
    required this.title,
    this.description = '',
    required this.discountType,
    required this.discountValue,
    this.minOrderValue,
    this.maxDiscount,
    this.startDate,
    this.endDate,
    this.status = OfferStatus.active,
    this.imageUrl,
    this.usageLimit = 0,
    this.usageCount = 0,
    this.autoApply = false,
    this.showOnHome = false,
    this.homePriority = 0,
    this.applicableSubCategoryId,
    this.applicableItemId,
    this.isFreebie = false,
    this.qualifyingItemId,
    this.qualifyingItemQuantity = 1,
    this.freeItemIds = const [],
    this.createdAt,
    this.updatedAt,
  });

  bool get isExpired {
    final now = DateTime.now();
    return status == OfferStatus.expired ||
        (endDate != null && now.isAfter(endDate!));
  }

  bool get isActive {
    final now = DateTime.now();
    return status == OfferStatus.active &&
        (startDate == null || !now.isBefore(startDate!)) &&
        (endDate == null || !now.isAfter(endDate!));
  }

  String? get expiry {
    if (isExpired) return 'Expired';
    final d = endDate;
    if (d == null) return null;
    final months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return 'Valid till ${d.day} ${months[d.month - 1]} ${d.year}';
  }

  double? get discountPercent =>
      discountType == DiscountType.percentage ? discountValue : null;

  double? get discountAmount =>
      discountType == DiscountType.flat ? discountValue : null;

  String get discountLabel {
    if (isFreebie) return 'Free items';
    if (discountType == DiscountType.percentage) {
      final value = discountValue == discountValue.roundToDouble()
          ? discountValue.toInt().toString()
          : discountValue.toStringAsFixed(0);
      return '$value% OFF';
    }

    final value = discountValue == discountValue.roundToDouble()
        ? discountValue.toInt().toString()
        : discountValue.toStringAsFixed(0);
    return '₹$value OFF';
  }

  double remainingForCart(double cartSubtotal) {
    if (minOrderValue == null || minOrderValue! <= 0) {
      return 0;
    }
    return math.max(minOrderValue! - cartSubtotal, 0.0);
  }

  bool isUnlockedForCart(double cartSubtotal) {
    if (minOrderValue == null || minOrderValue! <= 0) {
      return true;
    }
    return cartSubtotal >= minOrderValue!;
  }

  String progressText(double cartSubtotal) {
    final remaining = remainingForCart(cartSubtotal);
    if (remaining <= 0) {
      return 'Offer unlocked';
    }
    return 'Add items worth ₹${remaining.toStringAsFixed(0)} or more to unlock';
  }

  String unlockedHeading() {
    if (isFreebie) return 'Free items';
    if (discountType == DiscountType.percentage) {
      final value = discountValue == discountValue.roundToDouble()
          ? discountValue.toInt().toString()
          : discountValue.toStringAsFixed(0);
      return '$value% OFF';
    }
    final value = discountValue == discountValue.roundToDouble()
        ? discountValue.toInt().toString()
        : discountValue.toStringAsFixed(0);
    return '₹$value OFF';
  }

  double calculateDiscount(double eligibleSubtotal) {
    if (isFreebie || eligibleSubtotal <= 0) return 0;
    if (minOrderValue != null && eligibleSubtotal < minOrderValue!) {
      return 0;
    }

    double discount = 0;
    switch (discountType) {
      case DiscountType.percentage:
        discount = eligibleSubtotal * (discountValue / 100);
        if (maxDiscount != null && discount > maxDiscount!) {
          discount = maxDiscount!;
        }
        break;
      case DiscountType.flat:
        discount = discountValue;
        break;
    }

    if (discount > eligibleSubtotal) {
      discount = eligibleSubtotal;
    }
    if (discount < 0) {
      discount = 0;
    }
    return discount;
  }

  factory OfferModel.fromFirestore(dynamic doc) {
    final data = (doc is DocumentSnapshot ? doc.data() : doc.data())
            as Map<String, dynamic>? ??
        <String, dynamic>{};
    final id = ((doc is DocumentSnapshot ? doc.id : doc.id) ?? '').toString();
    return OfferModel.fromJson({...data, 'id': id});
  }

  factory OfferModel.fromJson(Map<String, dynamic> data) {
    DiscountType type = DiscountType.flat;
    final rawType = (data['discount_type'] ?? data['discountType'] ?? '')
        .toString()
        .toLowerCase();
    if (rawType.contains('percent') || rawType == 'percentage') {
      type = DiscountType.percentage;
    }

    OfferStatus status = OfferStatus.active;
    final rawStatus = (data['status'] ?? 'active').toString().toLowerCase();
    if (rawStatus == 'expired') {
      status = OfferStatus.expired;
    } else if (rawStatus == 'inactive') {
      status = OfferStatus.inactive;
    }

    DateTime? parseDate(dynamic value) {
      if (value == null) return null;
      if (value is DateTime) return value;
      try {
        return (value as dynamic).toDate() as DateTime;
      } catch (_) {
        try {
          return DateTime.parse(value.toString());
        } catch (_) {
          return null;
        }
      }
    }

    return OfferModel(
      id: (data['id'] ?? '').toString(),
      title: (data['title'] ?? data['name'] ?? '').toString(),
      description: data['description']?.toString() ?? '',
      discountType: type,
      discountValue:
          (data['discount_value'] ?? data['discountValue'] ?? 0).toDouble(),
      minOrderValue: data['min_order_value'] != null
          ? (data['min_order_value'] as num).toDouble()
          : data['minOrderValue'] != null
              ? (data['minOrderValue'] as num).toDouble()
              : null,
      maxDiscount: data['max_discount'] != null
          ? (data['max_discount'] as num).toDouble()
          : data['maxDiscount'] != null
              ? (data['maxDiscount'] as num).toDouble()
              : null,
      startDate: parseDate(data['start_date'] ?? data['startDate']),
      endDate: parseDate(data['end_date'] ?? data['endDate']),
      status: status,
      imageUrl: data['image_url']?.toString() ?? data['imageUrl']?.toString(),
      usageLimit: (data['usage_limit'] ?? data['usageLimit'] ?? 0) as int,
      usageCount: (data['usage_count'] ?? data['usageCount'] ?? 0) as int,
      autoApply: data['auto_apply'] == true || data['autoApply'] == true,
      showOnHome: data['show_on_home'] == true || data['showOnHome'] == true,
      homePriority: (data['home_priority'] ?? data['homePriority'] ?? 0) as int,
      applicableSubCategoryId: data['applicable_sub_category_id']?.toString() ??
          data['applicableSubCategoryId']?.toString(),
      applicableItemId: data['applicable_item_id']?.toString() ??
          data['applicableItemId']?.toString(),
      isFreebie: data['offer_type']?.toString().toLowerCase() == 'freebie' ||
          data['is_freebie'] == true ||
          data['isFreebie'] == true,
      qualifyingItemId: data['qualifying_item_id']?.toString() ??
          data['qualifyingItemId']?.toString(),
      qualifyingItemQuantity: _parseQualifyingItemQuantity(
        data['qualifying_item_quantity'] ?? data['qualifyingItemQuantity'],
      ),
      freeItemIds: data['free_item_ids'] is List
          ? (data['free_item_ids'] as List)
              .whereType<String>()
              .toList(growable: false)
          : data['freeItemIds'] is List
              ? (data['freeItemIds'] as List)
                  .whereType<String>()
                  .toList(growable: false)
              : const [],
      createdAt: parseDate(data['created_at'] ?? data['createdAt']),
      updatedAt: parseDate(data['updated_at'] ?? data['updatedAt']),
    );
  }
}

class ActiveOffersSnapshot {
  final List<OfferModel> offers;
  final bool isFromCache;

  const ActiveOffersSnapshot({
    required this.offers,
    required this.isFromCache,
  });
}
