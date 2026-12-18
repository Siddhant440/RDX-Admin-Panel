import 'package:cloud_firestore/cloud_firestore.dart';

import 'coupon_model.dart';

/// Offers share the same status / audience model as coupons.
typedef OfferStatus = CouponStatus;

class OfferModel {
  final String id;
  final String title;
  final String description;
  final DiscountType discountType;
  final double discountValue;
  final double? minOrderValue;
  final double? maxOrderValue;
  final double? maxDiscount;
  final int? usageLimit;
  final int usageCount;
  final DateTime? startDate;
  final DateTime? endDate;
  final CouponStatus status;
  final bool isActive;
  final PromotionAudience audience;
  final String? imageUrl;
  final bool autoApply;
  final bool showOnHome;
  final int homePriority;
  final List<String> applicableCategories;
  final List<String> applicableSubCategories;
  final List<String> applicableItemIds;
  final bool allCategoriesSelected;
  final bool allSubCategoriesSelected;
  final bool allItemsSelected;
  final String? applicableSubCategoryId;
  final String? applicableItemId;
  final bool isFreebie;
  final String? qualifyingItemId;
  final List<String> qualifyingItemIds;
  final List<String?> qualifyingItemSizes;
  final int qualifyingItemQuantity;
  final List<String> freeItemIds;
  final List<String?> freeItemSizes;

  const OfferModel({
    required this.id,
    required this.title,
    this.description = '',
    required this.discountType,
    required this.discountValue,
    this.minOrderValue,
    this.maxOrderValue,
    this.maxDiscount,
    this.usageLimit,
    this.usageCount = 0,
    this.startDate,
    this.endDate,
    required this.status,
    this.isActive = true,
    this.audience = PromotionAudience.app,
    this.imageUrl,
    this.autoApply = false,
    this.showOnHome = false,
    this.homePriority = 0,
    this.applicableCategories = const [],
    this.applicableSubCategories = const [],
    this.applicableItemIds = const [],
    this.allCategoriesSelected = false,
    this.allSubCategoriesSelected = false,
    this.allItemsSelected = false,
    this.applicableSubCategoryId,
    this.applicableItemId,
    this.isFreebie = false,
    this.qualifyingItemId,
    this.qualifyingItemIds = const [],
    this.qualifyingItemSizes = const [],
    this.qualifyingItemQuantity = 1,
    this.freeItemIds = const [],
    this.freeItemSizes = const [],
  });

  List<String> get effectiveQualifyingItemIds {
    if (qualifyingItemIds.isNotEmpty) return qualifyingItemIds;
    final id = qualifyingItemId?.trim();
    return id == null || id.isEmpty ? const [] : [id];
  }

  factory OfferModel.fromFirestore(DocumentSnapshot doc) {
    final json = doc.data() as Map<String, dynamic>? ?? {};
    return OfferModel.fromJson({...json, 'id': doc.id});
  }

  factory OfferModel.fromJson(Map<String, dynamic> json) {
    final startDate = _parseTimestamp(json['start_date']);
    final endDate = _parseTimestamp(json['end_date']);

    final activeFlag = json['is_active'] ?? json['isActive'];
    final isActive = activeFlag is bool
        ? activeFlag
        : json['status']?.toString().trim().toLowerCase() != 'inactive';

    CouponStatus? stored;
    final raw = json['status']?.toString().trim();
    if (raw != null && raw.isNotEmpty) {
      for (final s in CouponStatus.values) {
        if (s.name == raw) {
          stored = s;
          break;
        }
      }
      if (raw == 'inactive') stored = CouponStatus.inactive;
    }

    final CouponStatus status;
    if (!isActive) {
      status = CouponStatus.inactive;
    } else if (endDate != null && !endDate.isAfter(DateTime.now())) {
      status = CouponStatus.expired;
    } else if (startDate != null && startDate.isAfter(DateTime.now())) {
      status = CouponStatus.scheduled;
    } else if (stored == CouponStatus.expired && endDate != null) {
      status = stored!;
    } else {
      status = CouponStatus.active;
    }

    final typeRaw =
        (json['discount_type'] ?? json['discountType'] ?? '').toString();
    final discountType = typeRaw.toLowerCase().contains('flat')
        ? DiscountType.flat
        : DiscountType.percentage;

    return OfferModel(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? json['name'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      discountType: discountType,
      discountValue: (json['discount_value'] as num?)?.toDouble() ?? 0,
      minOrderValue: (json['min_order_value'] as num?)?.toDouble(),
      maxOrderValue: (json['max_order_value'] as num?)?.toDouble(),
      maxDiscount: (json['max_discount'] as num?)?.toDouble(),
      usageLimit: (json['usage_limit'] as num?)?.toInt(),
      usageCount: (json['usage_count'] as num?)?.toInt() ?? 0,
      startDate: startDate,
      endDate: endDate,
      status: status,
      isActive: isActive,
      audience: PromotionAudienceX.fromJson(json),
      imageUrl: json['image_url']?.toString(),
      autoApply: json['auto_apply'] == true,
      showOnHome: json['show_on_home'] == true,
      homePriority: (json['home_priority'] as num?)?.toInt() ?? 0,
      applicableCategories: _stringList(
        json['applicable_categories'] ?? json['applicableCategories'],
      ),
      applicableSubCategories: _stringList(
        json['applicable_sub_categories'] ?? json['applicableSubCategories'],
      ),
      applicableItemIds: _stringList(
        json['applicable_item_ids'] ?? json['applicableItemIds'],
      ),
      allCategoriesSelected: json['all_categories_selected'] == true ||
          json['allCategoriesSelected'] == true,
      allSubCategoriesSelected: json['all_sub_categories_selected'] == true ||
          json['allSubCategoriesSelected'] == true,
      allItemsSelected: json['all_items_selected'] == true ||
          json['allItemsSelected'] == true,
      applicableSubCategoryId: json['applicable_sub_category_id']?.toString(),
      applicableItemId: json['applicable_item_id']?.toString(),
      isFreebie: json['offer_type'] == 'freebie' || json['is_freebie'] == true,
      qualifyingItemId: json['qualifying_item_id']?.toString(),
      qualifyingItemIds: json['qualifying_item_ids'] is List
          ? (json['qualifying_item_ids'] as List)
              .whereType<String>()
              .map((id) => id.trim())
              .where((id) => id.isNotEmpty)
              .toList(growable: false)
          : const [],
      qualifyingItemSizes: json['qualifying_item_sizes'] is List
          ? (json['qualifying_item_sizes'] as List)
              .map((size) => size?.toString().trim())
              .toList(growable: false)
          : const [],
      qualifyingItemQuantity:
          (json['qualifying_item_quantity'] as num?)?.toInt() ?? 1,
      freeItemIds: json['free_item_ids'] is List
          ? (json['free_item_ids'] as List)
              .whereType<String>()
              .toList(growable: false)
          : const [],
      freeItemSizes: json['free_item_sizes'] is List
          ? (json['free_item_sizes'] as List)
              .map((size) => size?.toString().trim())
              .toList(growable: false)
          : const [],
    );
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        'description': description,
        'discount_type': discountType.name,
        'discount_value': discountValue,
        'min_order_value': minOrderValue,
        'max_order_value': maxOrderValue,
        'max_discount': maxDiscount,
        'usage_limit': usageLimit,
        'usage_count': usageCount,
        if (startDate != null) 'start_date': Timestamp.fromDate(startDate!),
        if (endDate != null) 'end_date': Timestamp.fromDate(endDate!),
        'status': status.name,
        'is_active': isActive,
        'audience': audience.name,
        'image_url': imageUrl,
        'auto_apply': autoApply,
        'show_on_home': showOnHome,
        'home_priority': homePriority,
        'applicable_categories': applicableCategories,
        'applicable_sub_categories': applicableSubCategories,
        'applicable_item_ids': applicableItemIds,
        'all_categories_selected': allCategoriesSelected,
        'all_sub_categories_selected': allSubCategoriesSelected,
        'all_items_selected': allItemsSelected,
        'applicable_sub_category_id': applicableSubCategoryId,
        'applicable_item_id': applicableItemId,
        'offer_type': isFreebie ? 'freebie' : 'discount',
        if (isFreebie) ...{
          'qualifying_item_id': qualifyingItemId,
          'qualifying_item_ids': effectiveQualifyingItemIds,
          'qualifying_item_sizes': qualifyingItemSizes,
          'qualifying_item_quantity': qualifyingItemQuantity,
          'free_item_ids': freeItemIds,
          'free_item_sizes': freeItemSizes,
        },
        'updated_at': FieldValue.serverTimestamp(),
      };

  String get discountLabel {
    if (isFreebie) return 'Free items';
    if (discountType == DiscountType.percentage) {
      final v = discountValue == discountValue.roundToDouble()
          ? discountValue.toInt().toString()
          : discountValue.toStringAsFixed(0);
      return '$v% OFF';
    }
    final v = discountValue == discountValue.roundToDouble()
        ? discountValue.toInt().toString()
        : discountValue.toStringAsFixed(0);
    return '₹$v OFF';
  }

  String? get expiry {
    if (!isActive) return 'Inactive';
    if (endDate == null) return null;
    final d = endDate!;
    const months = [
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

  double calculateDiscount(double eligibleSubtotal) {
    if (isFreebie) return 0;
    if (eligibleSubtotal <= 0) return 0;
    if (minOrderValue != null && eligibleSubtotal < minOrderValue!) return 0;

    double discount;
    switch (discountType) {
      case DiscountType.percentage:
        final discountBase =
            maxOrderValue == null || maxOrderValue! >= eligibleSubtotal
                ? eligibleSubtotal
                : maxOrderValue!;
        discount = discountBase * discountValue / 100;
        if (maxDiscount != null && discount > maxDiscount!) {
          discount = maxDiscount!;
        }
        break;
      case DiscountType.flat:
        discount = discountValue;
        break;
    }
    if (discount > eligibleSubtotal) discount = eligibleSubtotal;
    if (discount < 0) discount = 0;
    return discount;
  }

  bool isUnlockedForCart(double eligibleSubtotal) {
    if (!isActive) return false;
    if (minOrderValue == null || minOrderValue! <= 0) return true;
    return eligibleSubtotal >= minOrderValue!;
  }

  double remainingForCart(double cartSubtotal) {
    if (minOrderValue == null || minOrderValue! <= 0) return 0;
    final remaining = minOrderValue! - cartSubtotal;
    return remaining > 0 ? remaining : 0;
  }

  static List<String> _stringList(dynamic value) {
    if (value is! List) return const [];
    return value
        .whereType<String>()
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList(growable: false);
  }

  static DateTime? _parseTimestamp(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}
