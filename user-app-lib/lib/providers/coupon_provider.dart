import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rdx_app/services/coupon_service.dart';

import '../core/errors/app_exception.dart';
import '../core/errors/error_handler.dart';
import '../core/errors/error_type.dart';
import '../models/coupon_model.dart';

final couponServiceProvider = Provider<CouponService>((ref) {
  return CouponService();
});

final couponsProvider = StreamProvider<ActiveCouponsSnapshot>((ref) {
  return ref.watch(couponServiceProvider).watchActiveCoupons();
});

final expiredCouponsProvider = FutureProvider<List<CouponModel>>((ref) {
  return ref.watch(couponServiceProvider).fetchExpiredCoupons();
});

final promoCodeInputProvider = StateProvider<String>((ref) => '');

/// The coupon currently applied to the checkout (UI state only).
/// The real discount is always recalculated inside createUserOrder.
final appliedCouponProvider = StateProvider<CouponModel?>((ref) {
  return null;
});

/// Code to pre-fill in checkout promo field (set when leaving coupons screen).
final pendingPromoCodeProvider = StateProvider<String?>((ref) => null);

class PromoApplyState {
  final bool isLoading;
  final String? message;
  final bool success;
  final CouponModel? coupon;
  final double discount;
  final AppException? exception;

  const PromoApplyState({
    this.isLoading = false,
    this.message,
    this.success = false,
    this.coupon,
    this.discount = 0,
    this.exception,
  });
}

class PromoApplyController extends StateNotifier<PromoApplyState> {
  final CouponService _service;

  PromoApplyController(this._service) : super(const PromoApplyState());

  /// Apply a coupon code.
  ///
  /// Validates through the secure Cloud Function `validateCoupon`. The
  /// discount shown here is a **preview** — createUserOrder recomputes and
  /// enforces the real amount.
  Future<void> apply({
    required String code,
    required double orderTotal,
    List<Map<String, dynamic>>? items,
  }) async {
    final normalizedCode = code.trim();

    state = const PromoApplyState(isLoading: true);

    if (normalizedCode.isEmpty) {
      state = const PromoApplyState(
        isLoading: false,
        success: false,
        message: 'Enter a coupon code.',
      );
      return;
    }

    if (orderTotal <= 0) {
      state = const PromoApplyState(
        isLoading: false,
        success: false,
        message: 'Your cart is empty.',
      );
      return;
    }

    try {
      final result = await _service.validateCouponSecure(
        code: normalizedCode,
        orderTotal: orderTotal,
        items: items,
      );

      if (!result.valid) {
        state = PromoApplyState(
          isLoading: false,
          success: false,
          message: result.message ?? 'Invalid or expired code.',
        );
        return;
      }

      // Build a lightweight model from the secure response so the UI can
      // display the applied coupon without trusting cached coupon data.
      CouponModel? coupon = result.coupon;
      if (coupon == null && result.code != null) {
        coupon = CouponModel(
          id: result.code!,
          code: result.code!,
          title: result.title ?? result.code!,
          discountType: result.discountType ?? DiscountType.flat,
          discountValue: result.discountValue ?? 0,
          minOrderValue: result.minOrderValue,
          maxDiscount: result.maxDiscount,
          applicableCategories: result.applicableCategories,
          applicableSubCategoryId: result.applicableSubCategoryId,
          applicableItemId: result.applicableItemId,
          startDate: DateTime.now().subtract(const Duration(days: 1)),
          endDate: DateTime.now().add(const Duration(days: 365)),
          status: CouponStatus.active,
        );
      }

      state = PromoApplyState(
        isLoading: false,
        success: true,
        coupon: coupon,
        discount: result.discountAmount,
        message: result.message ?? 'Coupon applied successfully!',
      );
    } catch (error, stackTrace) {
      final exception = ErrorHandler.handle(
        error,
        stackTrace: stackTrace,
        context: 'Coupons',
        operation: 'validate coupon',
      );
      state = PromoApplyState(
        isLoading: false,
        success: false,
        message: exception.message,
        exception: exception.type == ErrorType.validation ? null : exception,
      );
    }
  }

  void remove() {
    state = const PromoApplyState();
  }

  void reset() {
    state = const PromoApplyState();
  }

  void setError(String message) {
    state = PromoApplyState(
      isLoading: false,
      success: false,
      coupon: null,
      discount: 0,
      message: message,
    );
  }
}

final promoApplyControllerProvider =
    StateNotifierProvider<PromoApplyController, PromoApplyState>((ref) {
  return PromoApplyController(ref.watch(couponServiceProvider));
});
