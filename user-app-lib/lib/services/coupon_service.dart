import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/cache/cache_keys.dart';
import '../core/cache/cache_service.dart';
import '../core/errors/error_mapper.dart';
import '../core/errors/error_type.dart';
import '../models/coupon_model.dart';

/// Secure coupon service for the user app.
///
/// Rules:
/// - Listing / offline cache is fine for UI.
/// - Coupon validation for apply is performed by the Cloud Function
///   `validateCoupon`; local data is never used to approve a coupon.
/// - **Final enforcement** always happens inside `createUserOrder`
///   (see OrderService.placeOrder). The discount amount returned by
///   validateCoupon is for UX only and is never sent as a total.
class CouponService {
  final FirebaseFirestore _db;
  final CacheService _cache;
  final FirebaseFunctions _functions;

  CouponService({
    FirebaseFirestore? firestore,
    CacheService? cache,
    FirebaseFunctions? functions,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _cache = cache ?? CacheService.instance,
        _functions =
            functions ?? FirebaseFunctions.instanceFor(region: 'us-central1');

  CollectionReference get _col => _db.collection('coupons');

  // ---------------------------------------------------------------------------
  // Listing (cached) — same as before
  // ---------------------------------------------------------------------------

  Future<List<CouponModel>> fetchCoupons({bool forceRefresh = false}) async {
    if (forceRefresh) await _cache.remove(CacheKeys.coupons);

    return _cache.getOrFetch<List<CouponModel>>(
      key: CacheKeys.coupons,
      ttl: CacheTtl.promotions,
      fetch: () async {
        try {
          final snap = await _col.orderBy('start_date', descending: true).get();
          return snap.docs
              .map((doc) => CouponModel.fromFirestore(doc))
              .toList();
        } on FirebaseException {
          final snap = await _col.get();
          return snap.docs
              .map((doc) => CouponModel.fromFirestore(doc))
              .toList();
        }
      },
      encode: (list) => list.map((c) {
        final map = c.toMap();
        map['id'] = c.id;
        map['start_date'] = c.startDate.toIso8601String();
        map['end_date'] = c.endDate.toIso8601String();
        return map;
      }).toList(),
      decode: (payload) {
        final raw = payload as List<dynamic>? ?? const [];
        return raw.whereType<Map>().map((m) {
          final map = Map<String, dynamic>.from(m);
          return CouponModel(
            id: map['id']?.toString() ?? '',
            code: (map['code'] ?? '').toString(),
            title: (map['title'] ?? map['name'] ?? '').toString(),
            description: map['description']?.toString(),
            discountType: ((map['discount_type'] ?? '')
                    .toString()
                    .toLowerCase()
                    .contains('percent'))
                ? DiscountType.percentage
                : DiscountType.flat,
            discountValue: (map['discount_value'] as num?)?.toDouble() ?? 0,
            minOrderValue: (map['min_order_value'] as num?)?.toDouble(),
            maxDiscount: (map['max_discount'] as num?)?.toDouble(),
            startDate: DateTime.tryParse(map['start_date']?.toString() ?? '') ??
                DateTime.now(),
            endDate: DateTime.tryParse(map['end_date']?.toString() ?? '') ??
                DateTime.now(),
            status: CouponStatus.active,
            usageCount: (map['usage_count'] as num?)?.toInt() ?? 0,
            usageLimit: (map['usage_limit'] as num?)?.toInt(),
            imageUrl: map['image_url']?.toString(),
            applicableCategories:
                (map['applicable_categories'] as List<dynamic>? ?? const [])
                    .whereType<String>()
                    .toList(),
            applicableSubCategoryId:
                map['applicable_sub_category_id']?.toString(),
            applicableItemId: map['applicable_item_id']?.toString(),
            isFeatured: map['is_featured'] == true,
            isClaimed: map['is_claimed'] == true,
          );
        }).toList();
      },
    );
  }

  Future<List<CouponModel>> fetchActiveCoupons() async {
    final all = await fetchCoupons();
    return filterActiveCoupons(all);
  }

  Stream<ActiveCouponsSnapshot> watchActiveCoupons() async* {
    final cachedPayload = _cache.getPayload(CacheKeys.coupons);
    if (cachedPayload is List) {
      try {
        final cached = await fetchCoupons();
        yield ActiveCouponsSnapshot(
          coupons: filterActiveCoupons(cached),
          isFromCache: true,
        );
      } catch (_) {}
    }

    yield* _col
        .snapshots(includeMetadataChanges: true)
        .where(
          (snapshot) =>
              cachedPayload is! List || !snapshot.metadata.isFromCache,
        )
        .asyncMap((snapshot) async {
      final all = snapshot.docs.map(CouponModel.fromFirestore).toList()
        ..sort((a, b) => b.startDate.compareTo(a.startDate));
      final active = filterActiveCoupons(all);
      try {
        await _cache.put(
          CacheKeys.coupons,
          all.map((c) {
            final map = c.toMap();
            map['id'] = c.id;
            map['start_date'] = c.startDate.toIso8601String();
            map['end_date'] = c.endDate.toIso8601String();
            return map;
          }).toList(),
        );
      } catch (_) {}
      return ActiveCouponsSnapshot(
        coupons: active,
        isFromCache: snapshot.metadata.isFromCache,
      );
    });
  }

  static List<CouponModel> filterActiveCoupons(
    Iterable<CouponModel> coupons, {
    DateTime? now,
  }) {
    final currentTime = now ?? DateTime.now();
    return coupons.where((coupon) {
      return coupon.status == CouponStatus.active &&
          !currentTime.isBefore(coupon.startDate) &&
          !currentTime.isAfter(coupon.endDate);
    }).toList();
  }

  Future<List<CouponModel>> fetchExpiredCoupons() async {
    final all = await fetchCoupons();
    return all.where((coupon) {
      return coupon.status == CouponStatus.expired ||
          coupon.endDate.isBefore(DateTime.now());
    }).toList();
  }

  // ---------------------------------------------------------------------------
  // SECURE validation (preferred path for Apply button)
  // ---------------------------------------------------------------------------

  /// Calls the Cloud Function `validateCoupon`.
  ///
  /// Returns a [SecureCouponValidation] with server-checked validity and
  /// a **preview** discount amount. The final discount is always
  /// recalculated inside `createUserOrder` — never trust this number as
  /// the order total.
  Future<SecureCouponValidation> validateCouponSecure({
    required String code,
    required double orderTotal,
    List<Map<String, dynamic>>? items,
  }) async {
    final normalized = code.trim().toUpperCase();
    if (normalized.isEmpty) {
      return const SecureCouponValidation(
        valid: false,
        message: 'Enter a coupon code.',
      );
    }

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await user.getIdToken(true);
      }

      final result = await _functions.httpsCallable('validateCoupon').call({
        'code': normalized,
        'order_total': orderTotal,
        if (items != null) 'items': items,
      });

      final data = result.data;
      if (data is! Map) {
        return const SecureCouponValidation(
          valid: false,
          message: 'Could not verify code. Try again.',
        );
      }

      final map = Map<String, dynamic>.from(data);
      final valid = map['valid'] == true;

      return SecureCouponValidation(
        valid: valid,
        message: map['message']?.toString(),
        code: map['code']?.toString(),
        title: map['title']?.toString(),
        discountType: _parseDiscountType(map['discount_type']),
        discountValue: (map['discount_value'] as num?)?.toDouble(),
        maxDiscount: (map['max_discount'] as num?)?.toDouble(),
        minOrderValue: (map['min_order_value'] as num?)?.toDouble(),
        discountAmount: (map['discount_amount'] as num?)?.toDouble() ?? 0,
        usageRemaining: (map['usage_remaining'] as num?)?.toInt(),
        applicableCategories:
            (map['applicable_categories'] as List<dynamic>? ?? const [])
                .whereType<String>()
                .toList(),
        applicableSubCategoryId: map['applicable_sub_category_id']?.toString(),
        applicableItemId: map['applicable_item_id']?.toString(),
      );
    } on FirebaseFunctionsException catch (error, stackTrace) {
      final mapped = ErrorMapper.map(error, stackTrace);
      if (mapped.type == ErrorType.validation) {
        return SecureCouponValidation(
          valid: false,
          message: mapped.message,
        );
      }
      Error.throwWithStackTrace(mapped, stackTrace);
    } on FirebaseAuthException catch (error, stackTrace) {
      Error.throwWithStackTrace(
        ErrorMapper.map(error, stackTrace),
        stackTrace,
      );
    } catch (error, stackTrace) {
      Error.throwWithStackTrace(
        ErrorMapper.map(error, stackTrace),
        stackTrace,
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Local helpers (kept for offline + list UI)
  // ---------------------------------------------------------------------------

  Future<CouponModel?> findValidCoupon(String code) async {
    final normalizedCode = code.trim().toUpperCase();
    if (normalizedCode.isEmpty) return null;

    final all = await fetchCoupons();
    final now = DateTime.now();

    for (final coupon in all) {
      if (coupon.code.trim().toUpperCase() != normalizedCode) continue;
      if (coupon.status != CouponStatus.active) continue;
      if (now.isBefore(coupon.startDate)) continue;
      if (now.isAfter(coupon.endDate)) continue;
      if (coupon.usageLimit != null &&
          coupon.usageCount >= coupon.usageLimit!) {
        continue;
      }
      return coupon;
    }
    return null;
  }

  Future<bool> isValidCode(String code) async {
    final coupon = await findValidCoupon(code);
    return coupon != null;
  }

  /// Local preview calculator. Final amount is always recomputed on the server.
  double calculateDiscount({
    required CouponModel coupon,
    required double orderTotal,
  }) {
    if (orderTotal <= 0) return 0;
    if (coupon.minOrderValue != null && orderTotal < coupon.minOrderValue!) {
      return 0;
    }

    double discount;
    switch (coupon.discountType) {
      case DiscountType.percentage:
        discount = orderTotal * coupon.discountValue / 100;
        if (coupon.maxDiscount != null && discount > coupon.maxDiscount!) {
          discount = coupon.maxDiscount!;
        }
        break;
      case DiscountType.flat:
        discount = coupon.discountValue;
        break;
    }

    if (discount > orderTotal) discount = orderTotal;
    if (discount < 0) discount = 0;
    return discount;
  }

  static DiscountType _parseDiscountType(dynamic raw) {
    final s = (raw ?? '').toString().toLowerCase();
    if (s.contains('percent')) return DiscountType.percentage;
    return DiscountType.flat;
  }
}

/// Result of a secure (or fallback) coupon validation.
class SecureCouponValidation {
  final bool valid;
  final String? message;
  final String? code;
  final String? title;
  final DiscountType? discountType;
  final double? discountValue;
  final double? maxDiscount;
  final double? minOrderValue;
  final double discountAmount;
  final int? usageRemaining;
  final List<String> applicableCategories;
  final String? applicableSubCategoryId;
  final String? applicableItemId;
  final CouponModel? coupon;

  const SecureCouponValidation({
    required this.valid,
    this.message,
    this.code,
    this.title,
    this.discountType,
    this.discountValue,
    this.maxDiscount,
    this.minOrderValue,
    this.discountAmount = 0,
    this.usageRemaining,
    this.applicableCategories = const [],
    this.applicableSubCategoryId,
    this.applicableItemId,
    this.coupon,
  });
}
