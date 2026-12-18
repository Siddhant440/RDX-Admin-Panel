import 'package:cloud_firestore/cloud_firestore.dart';

enum DiscountType { percentage, flat }

/// Where a promotion is visible / redeemable.
///
/// - [pos]  → Live POS / staff walk-in orders only
/// - [app]  → Customer user app only
enum PromotionAudience {
  pos,
  app,
}

extension PromotionAudienceX on PromotionAudience {
  String get label {
    switch (this) {
      case PromotionAudience.pos:
        return 'Live POS';
      case PromotionAudience.app:
        return 'User App';
    }
  }

  static PromotionAudience fromString(String? value) {
    final normalized =
        value?.trim().toLowerCase().replaceAll(RegExp(r'[\s-]+'), '_') ?? '';
    if (_isLivePosLabel(normalized)) {
      return PromotionAudience.pos;
    }
    return PromotionAudience.app;
  }

  static PromotionAudience fromJson(Map<String, dynamic> json) {
    const audienceKeys = [
      'audience',
      'scope',
      'target',
      'promotion_channel',
      'channel',
    ];
    for (final key in audienceKeys) {
      final value = json[key];
      if (value is String) {
        final normalized =
            value.trim().toLowerCase().replaceAll(RegExp(r'[\s-]+'), '_');
        if (_isLivePosLabel(normalized)) return PromotionAudience.pos;
      }
    }
    return PromotionAudience.app;
  }

  static bool _isLivePosLabel(String normalized) => const {
        'pos',
        'live_pos',
        'staff',
        'admin',
        'walk_in',
        'offline',
      }.contains(normalized);
}

enum CouponStatus { active, inactive, scheduled, expired }

/// Shared status derivation used when dates still exist on legacy docs.
CouponStatus deriveStatus(DateTime? startDate, DateTime? endDate) {
  final now = DateTime.now();
  if (endDate != null &&
      (endDate.isBefore(now) || endDate.isAtSameMomentAs(now))) {
    return CouponStatus.expired;
  }
  if (startDate != null && startDate.isAfter(now)) {
    return CouponStatus.scheduled;
  }
  return CouponStatus.active;
}

class CouponModel {
  final String id;
  final String code;
  final String description;
  final DiscountType discountType;
  final double discountValue;
  final double? minOrderValue;
  final double? maxDiscount;
  final int? usageLimit;
  final int usageCount;
  final DateTime? startDate;

  /// Optional dates are enforced only when provided.
  final DateTime? endDate;

  final CouponStatus status;

  /// Manual on/off switch (same idea as menu item availability).
  final bool isActive;

  /// Whether this coupon is for Live POS or the customer User App.
  final PromotionAudience audience;

  final List<String> applicableCategories;
  final List<String> applicableSubCategories;
  final String? imageUrl;
  final String? applicableSubCategoryId;
  final String? applicableItemId;
  final List<String> applicableItemIds;
  final bool allCategoriesSelected;
  final bool allSubCategoriesSelected;
  final bool allItemsSelected;

  CouponModel({
    required this.id,
    required this.code,
    required this.description,
    required this.discountType,
    required this.discountValue,
    this.minOrderValue,
    this.maxDiscount,
    this.usageLimit,
    this.usageCount = 0,
    this.startDate,
    this.endDate,
    required this.status,
    this.isActive = true,
    this.audience = PromotionAudience.app,
    this.applicableCategories = const [],
    this.applicableSubCategories = const [],
    this.imageUrl,
    this.applicableSubCategoryId,
    this.applicableItemId,
    this.applicableItemIds = const [],
    this.allCategoriesSelected = false,
    this.allSubCategoriesSelected = false,
    this.allItemsSelected = false,
  });

  factory CouponModel.fromFirestore(DocumentSnapshot doc) {
    final json = doc.data() as Map<String, dynamic>? ?? {};
    return CouponModel.fromJson({...json, 'id': doc.id});
  }

  factory CouponModel.fromJson(Map<String, dynamic> json) {
    final startDate = _parseTimestamp(json['start_date'] ?? json['startDate']);
    final endDate = _parseTimestamp(json['end_date'] ?? json['endDate']);

    final activeFlag = json['is_active'] ?? json['isActive'];
    final rawStatus = json['status']?.toString().trim().toLowerCase();
    final isActive = activeFlag is bool ? activeFlag : rawStatus != 'inactive';

    final storedStatus = _statusFromString(json['status']);
    final CouponStatus status;
    if (!isActive) {
      status = CouponStatus.inactive;
    } else if (endDate != null && !endDate.isAfter(DateTime.now())) {
      status = CouponStatus.expired;
    } else if (startDate != null && startDate.isAfter(DateTime.now())) {
      status = CouponStatus.scheduled;
    } else if (storedStatus == CouponStatus.expired && endDate != null) {
      status = storedStatus!;
    } else {
      status = CouponStatus.active;
    }

    return CouponModel(
      id: _stringValue(json['id']),
      code: _stringValue(json['code']).toUpperCase(),
      description: _stringValue(json['description']),
      discountType: _stringValue(
                json['discount_type'] ?? json['discountType'],
              ).toLowerCase() ==
              'flat'
          ? DiscountType.flat
          : DiscountType.percentage,
      discountValue:
          _doubleOrNull(json['discount_value'] ?? json['discountValue']) ?? 0,
      minOrderValue:
          _doubleOrNull(json['min_order_value'] ?? json['minOrderValue']),
      maxDiscount: _doubleOrNull(json['max_discount'] ?? json['maxDiscount']),
      usageLimit: _intOrNull(json['usage_limit'] ?? json['usageLimit']),
      usageCount: _intOrNull(json['usage_count'] ?? json['usageCount']) ?? 0,
      startDate: startDate,
      endDate: endDate,
      status: status,
      isActive: isActive,
      audience: PromotionAudienceX.fromJson(json),
      applicableCategories: _strings(
        json['applicable_categories'] ??
            json['applicableCategories'] ??
            json['applicable_category_ids'] ??
            json['applicableCategoryIds'] ??
            json['applicable_category_id'] ??
            json['applicableCategoryId'] ??
            json['applicable_category'] ??
            json['applicableCategory'] ??
            json['category_id'] ??
            json['categoryId'],
      ),
      applicableSubCategories: _strings(
        json['applicable_sub_categories'] ?? json['applicableSubCategories'],
      ),
      imageUrl: _nullableString(json['image_url']),
      applicableSubCategoryId: _nullableString(
        json['applicable_sub_category_id'] ?? json['applicableSubCategoryId'],
      ),
      applicableItemId: _nullableString(
        json['applicable_item_id'] ?? json['applicableItemId'],
      ),
      applicableItemIds: _strings(
        json['applicable_item_ids'] ?? json['applicableItemIds'],
      ),
      allCategoriesSelected: json['all_categories_selected'] == true ||
          json['allCategoriesSelected'] == true,
      allSubCategoriesSelected: json['all_sub_categories_selected'] == true ||
          json['allSubCategoriesSelected'] == true,
      allItemsSelected: json['all_items_selected'] == true ||
          json['allItemsSelected'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'code': code,
        'description': description,
        'discount_type': discountType.name,
        'discount_value': discountValue,
        'min_order_value': minOrderValue,
        'max_discount': maxDiscount,
        'usage_limit': usageLimit,
        'usage_count': usageCount,
        if (startDate != null) 'start_date': Timestamp.fromDate(startDate!),
        if (endDate != null) 'end_date': Timestamp.fromDate(endDate!),
        'status': status.name,
        'is_active': isActive,
        'audience': audience.name,
        'applicable_categories': applicableCategories,
        'applicable_sub_categories': applicableSubCategories,
        'image_url': imageUrl,
        'applicable_sub_category_id': applicableSubCategoryId,
        'applicable_item_id': applicableItemId,
        'applicable_item_ids': applicableItemIds,
        'all_categories_selected': allCategoriesSelected,
        'all_sub_categories_selected': allSubCategoriesSelected,
        'all_items_selected': allItemsSelected,
        'updated_at': FieldValue.serverTimestamp(),
      };

  /// Days remaining (negative if already expired). Useful for legacy UI only.
  int? get daysRemaining {
    if (endDate == null) return null;
    final now = DateTime.now();
    return endDate!.difference(now).inDays;
  }

  bool get isExpiringSoon {
    final remaining = daysRemaining;
    return isActive && remaining != null && remaining >= 0 && remaining <= 3;
  }

  bool get isLimited => usageLimit != null && usageLimit! > 0;

  double get usageProgress {
    if (usageLimit == null || usageLimit == 0) return 0;
    return (usageCount / usageLimit!).clamp(0.0, 1.0);
  }

  static CouponStatus? _statusFromString(dynamic value) {
    if (value is! String) return null;
    final sanitized = value.trim();
    if (sanitized.isEmpty) return null;
    // Map legacy "expired" / "scheduled" and new "inactive".
    if (sanitized == 'inactive') return CouponStatus.inactive;
    for (final status in CouponStatus.values) {
      if (status.name == sanitized) return status;
    }
    return null;
  }

  static List<String> _strings(dynamic value) {
    if (value is! List) return const [];
    return value
        .expand<String>((entry) {
          if (entry is String) return [entry];
          if (entry is! Map) return const [];
          return [
            entry['id'],
            entry['category_id'],
            entry['categoryId'],
            entry['subcategory_id'],
            entry['subCategoryId'],
            entry['value'],
            entry['name'],
            entry['category_name'],
            entry['subcategory_name'],
          ].whereType<String>();
        })
        .where((value) => value.trim().isNotEmpty)
        .toList();
  }

  static String? _nullableString(dynamic value) {
    if (value is String) {
      final cleaned = value.trim();
      return cleaned.isEmpty ? null : cleaned;
    }
    return null;
  }

  static String _stringValue(dynamic value) => value is String ? value : '';

  static double? _doubleOrNull(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  static int? _intOrNull(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  static DateTime? _parseTimestamp(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}
