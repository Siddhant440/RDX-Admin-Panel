enum DiscountType { percentage, flat }

enum CouponStatus { active, expired, inactive }

class CouponModel {
  final String id;
  final String code;
  final String title;
  final String? description;
  final DiscountType discountType;
  final double discountValue;
  final double? minOrderValue;
  final double? maxDiscount;
  final DateTime startDate;
  final DateTime endDate;
  final CouponStatus status;
  final int usageCount;
  final int? usageLimit;
  final String? imageUrl;
  final List<String> applicableCategories;
  final String? applicableSubCategoryId;
  final String? applicableItemId;
  final bool isFeatured;
  final bool isClaimed;

  const CouponModel({
    required this.id,
    required this.code,
    required this.title,
    this.description,
    required this.discountType,
    required this.discountValue,
    this.minOrderValue,
    this.maxDiscount,
    required this.startDate,
    required this.endDate,
    this.status = CouponStatus.active,
    this.usageCount = 0,
    this.usageLimit,
    this.imageUrl,
    this.applicableCategories = const [],
    this.applicableSubCategoryId,
    this.applicableItemId,
    this.isFeatured = false,
    this.isClaimed = false,
  });

  bool get isExpired {
    final now = DateTime.now();
    return status == CouponStatus.expired || now.isAfter(endDate);
  }

  bool appliesToCategory({
    required String categoryId,
    required String categoryName,
  }) {
    if (applicableCategories.isEmpty) return true;
    return applicableCategories.any((scope) {
      return scope == categoryId.trim() ||
          scope.toLowerCase() == categoryName.trim().toLowerCase();
    });
  }

  /// Human-readable expiry line for UI.
  String? get expiry {
    if (isExpired) return 'Expired';
    final d = endDate;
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

  factory CouponModel.fromFirestore(dynamic doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final id = doc.id as String? ?? '';

    DiscountType type = DiscountType.flat;
    final rawType = (data['discount_type'] ?? data['discountType'] ?? '')
        .toString()
        .toLowerCase();
    if (rawType.contains('percent') || rawType == 'percentage') {
      type = DiscountType.percentage;
    }

    CouponStatus status = CouponStatus.active;
    final rawStatus = (data['status'] ?? 'active').toString().toLowerCase();
    if (rawStatus == 'expired') {
      status = CouponStatus.expired;
    } else if (rawStatus == 'inactive') {
      status = CouponStatus.inactive;
    }

    DateTime parseDate(dynamic v) {
      if (v == null) return DateTime.now();
      if (v is DateTime) return v;
      try {
        // Firestore Timestamp
        return (v as dynamic).toDate() as DateTime;
      } catch (_) {
        try {
          return DateTime.parse(v.toString());
        } catch (_) {
          return DateTime.now();
        }
      }
    }

    List<String> parseCategoryScopes(Map<String, dynamic> data) {
      final scopes = [
        data['applicable_categories'],
        data['applicableCategories'],
        data['applicable_category_ids'],
        data['applicableCategoryIds'],
        data['applicable_category_id'],
        data['applicableCategoryId'],
        data['applicable_category'],
        data['applicableCategory'],
        data['category_id'],
        data['categoryId'],
      ].expand((value) => value is List ? value : [value]);
      return scopes
          .expand((scope) {
            if (scope is String) return [scope.trim()];
            if (scope is Map) {
              final map = Map<String, dynamic>.from(scope);
              final id = (map['id'] ??
                      map['category_id'] ??
                      map['categoryId'] ??
                      map['value'] ??
                      '')
                  .toString()
                  .trim();
              final name =
                  (map['name'] ?? map['category_name'] ?? '').toString().trim();
              return [if (id.isNotEmpty) id, if (name.isNotEmpty) name];
            }
            return const <String>[];
          })
          .where((scope) => scope.isNotEmpty)
          .toSet()
          .toList();
    }

    return CouponModel(
      id: id,
      code: (data['code'] ?? '').toString(),
      title: (data['title'] ?? data['name'] ?? '').toString(),
      description: data['description']?.toString(),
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
      usageCount: (data['usage_count'] ?? data['usageCount'] ?? 0) as int,
      usageLimit: data['usage_limit'] != null
          ? data['usage_limit'] as int
          : data['usageLimit'] as int?,
      imageUrl: data['image_url']?.toString() ?? data['imageUrl']?.toString(),
      applicableCategories: parseCategoryScopes(data),
      applicableSubCategoryId: data['applicable_sub_category_id']?.toString() ??
          data['applicableSubCategoryId']?.toString(),
      applicableItemId: data['applicable_item_id']?.toString() ??
          data['applicableItemId']?.toString(),
      isFeatured: data['is_featured'] == true || data['isFeatured'] == true,
      isClaimed: data['is_claimed'] == true || data['isClaimed'] == true,
    );
  }

  Map<String, dynamic> toMap() => {
        'code': code,
        'title': title,
        'description': description,
        'discount_type':
            discountType == DiscountType.percentage ? 'percentage' : 'flat',
        'discount_value': discountValue,
        'min_order_value': minOrderValue,
        'max_discount': maxDiscount,
        'start_date': startDate,
        'end_date': endDate,
        'status': status.name,
        'usage_count': usageCount,
        'usage_limit': usageLimit,
        'image_url': imageUrl,
        'applicable_categories': applicableCategories,
        'applicable_sub_category_id': applicableSubCategoryId,
        'applicable_item_id': applicableItemId,
        'is_featured': isFeatured,
        'is_claimed': isClaimed,
      };
}

class ActiveCouponsSnapshot {
  final List<CouponModel> coupons;
  final bool isFromCache;

  const ActiveCouponsSnapshot({
    required this.coupons,
    required this.isFromCache,
  });
}
