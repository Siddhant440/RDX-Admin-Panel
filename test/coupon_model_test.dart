import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/models/coupon_model.dart';

void main() {
  test('normalizes Live POS audience labels from stored promotions', () {
    expect(PromotionAudienceX.fromString('Live POS'), PromotionAudience.pos);
    expect(PromotionAudienceX.fromString('live_pos'), PromotionAudience.pos);
    expect(PromotionAudienceX.fromString('User App'), PromotionAudience.app);
  });

  test('reads legacy audience aliases from coupon documents', () {
    final coupon = CouponModel.fromJson({
      'audience': 'app',
      'promotion_channel': 'Live POS',
    });

    expect(coupon.audience, PromotionAudience.pos);
  });

  test('keeps Live Coupons out of the User App audience', () {
    final posCoupon = CouponModel.fromJson({
      'id': 'pos-coupon',
      'code': 'LOCAL10',
      'audience': 'Live POS',
      'status': 'active',
    });
    final appCoupon = CouponModel.fromJson({
      'id': 'app-coupon',
      'code': 'APP10',
      'audience': 'User App',
      'status': 'active',
    });

    expect(posCoupon.audience, PromotionAudience.pos);
    expect(appCoupon.audience, PromotionAudience.app);
  });

  group('CouponModel', () {
    test('parses coupon fields after backend numeric type changes', () {
      final startDate = DateTime.utc(2025, 1, 1);
      final endDate = DateTime.utc(2035, 1, 1);

      final coupon = CouponModel.fromJson({
        'id': 'coupon-1',
        'code': 'summer',
        'description': 'Summer discount',
        'discount_type': 'flat',
        'discount_value': '25.5',
        'min_order_value': '100',
        'max_discount': '40',
        'usage_limit': '20',
        'usage_count': 3.0,
        'start_date': startDate.toIso8601String(),
        'end_date': endDate.toIso8601String(),
        'status': 'active',
        'applicable_categories': ['category-1', 42],
      });

      expect(coupon.id, 'coupon-1');
      expect(coupon.code, 'SUMMER');
      expect(coupon.discountType, DiscountType.flat);
      expect(coupon.discountValue, 25.5);
      expect(coupon.minOrderValue, 100);
      expect(coupon.maxDiscount, 40);
      expect(coupon.usageLimit, 20);
      expect(coupon.usageCount, 3);
      expect(coupon.startDate, startDate);
      expect(coupon.endDate, endDate);
      expect(coupon.applicableCategories, ['category-1']);
    });

    test('does not throw when optional backend fields have unexpected types',
        () {
      final coupon = CouponModel.fromJson({
        'id': 42,
        'code': 12,
        'description': false,
        'discount_value': 'invalid',
        'usage_count': 'invalid',
        'applicable_categories': 'not-a-list',
      });

      expect(coupon.id, isEmpty);
      expect(coupon.code, isEmpty);
      expect(coupon.description, isEmpty);
      expect(coupon.discountValue, 0);
      expect(coupon.usageCount, 0);
      expect(coupon.applicableCategories, isEmpty);
    });

    test('serializes an expiry-free coupon with audience and manual status',
        () {
      final coupon = CouponModel(
        id: 'coupon-2',
        code: 'POS10',
        description: '',
        discountType: DiscountType.percentage,
        discountValue: 10,
        startDate: DateTime(2026, 1, 1),
        status: CouponStatus.inactive,
        isActive: false,
        audience: PromotionAudience.pos,
      );

      final json = coupon.toJson();

      expect(json.containsKey('end_date'), isFalse);
      expect(json['audience'], 'pos');
      expect(json['is_active'], isFalse);
      expect(json['status'], 'inactive');
    });

    test('keeps missing dates optional and does not retain expired status', () {
      final coupon = CouponModel.fromJson({
        'id': 'coupon-3',
        'code': 'ALWAYS',
        'status': 'expired',
        'is_active': true,
      });

      expect(coupon.startDate, isNull);
      expect(coupon.endDate, isNull);
      expect(coupon.status, CouponStatus.active);
      expect(coupon.toJson().containsKey('start_date'), isFalse);
      expect(coupon.toJson().containsKey('end_date'), isFalse);
    });
  });
}
