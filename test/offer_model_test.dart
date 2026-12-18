import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/models/coupon_model.dart';
import 'package:rdx_admin/models/offer_model.dart';

void main() {
  group('OfferModel', () {
    test('uses scheduled status when start date is in the future', () {
      final now = DateTime.now();
      final offer = OfferModel.fromJson({
        'id': 'offer-1',
        'title': 'Flat ₹150 OFF',
        'description': 'Additional offer for lunch orders',
        'discount_type': 'flat',
        'discount_value': 150,
        'min_order_value': 500,
        'usage_limit': 20,
        'usage_count': 2,
        'start_date': Timestamp.fromDate(now.add(const Duration(days: 1))),
        'end_date': Timestamp.fromDate(now.add(const Duration(days: 7))),
        'status': '',
        'auto_apply': true,
        'show_on_home': true,
        'home_priority': 2,
      });

      expect(offer.status, CouponStatus.scheduled);
      expect(offer.discountType, DiscountType.flat);
    });

    test('falls back to expired when end date has already passed', () {
      final now = DateTime.now();
      final offer = OfferModel.fromJson({
        'id': 'offer-2',
        'title': 'Weekend Deal',
        'description': 'Limited-time discount',
        'discount_type': 'percentage',
        'discount_value': 15,
        'min_order_value': 300,
        'usage_limit': null,
        'usage_count': 9,
        'start_date': Timestamp.fromDate(now.subtract(const Duration(days: 5))),
        'end_date': Timestamp.fromDate(now.subtract(const Duration(days: 1))),
        'status': '',
        'auto_apply': false,
        'show_on_home': false,
        'home_priority': 0,
      });

      expect(offer.status, CouponStatus.expired);
      expect(offer.discountValue, 15);
    });

    test('preserves audience and manual inactive status', () {
      final offer = OfferModel(
        id: 'offer-3',
        title: 'POS Offer',
        discountType: DiscountType.flat,
        discountValue: 20,
        startDate: DateTime(2026, 1, 1),
        endDate: DateTime(2026, 12, 31),
        status: CouponStatus.inactive,
        isActive: false,
        audience: PromotionAudience.pos,
      );

      final json = offer.toJson();

      expect(json['audience'], 'pos');
      expect(json['is_active'], isFalse);
      expect(json['status'], 'inactive');
    });

    test('parses Live POS labels for offers and freebies', () {
      final offer = OfferModel.fromJson({
        'audience': 'Live POS',
        'offer_type': 'freebie',
      });

      expect(offer.audience, PromotionAudience.pos);
      expect(offer.isFreebie, isTrue);
    });

    test('reads legacy channel aliases from offer documents', () {
      final offer = OfferModel.fromJson({'channel': 'offline'});

      expect(offer.audience, PromotionAudience.pos);
    });

    test('keeps missing dates optional and does not retain expired status', () {
      final offer = OfferModel.fromJson({
        'id': 'offer-4',
        'title': 'Always-on deal',
        'status': 'expired',
        'is_active': true,
      });

      expect(offer.startDate, isNull);
      expect(offer.endDate, isNull);
      expect(offer.status, CouponStatus.active);
      expect(offer.toJson().containsKey('start_date'), isFalse);
      expect(offer.toJson().containsKey('end_date'), isFalse);
    });

    test('caps percentage discount by both order value and discount value', () {
      final offer = OfferModel(
        id: 'offer-5',
        title: 'Capped percentage deal',
        discountType: DiscountType.percentage,
        discountValue: 50,
        minOrderValue: 100,
        maxOrderValue: 300,
        maxDiscount: 150,
        status: CouponStatus.active,
      );

      expect(offer.calculateDiscount(200), 100);
      expect(offer.calculateDiscount(400), 150);
      expect(offer.toJson()['max_order_value'], 300);
      expect(offer.toJson()['max_discount'], 150);

      final parsed = OfferModel.fromJson({
        ...offer.toJson(),
        'id': offer.id,
      });
      expect(parsed.maxOrderValue, 300);
      expect(parsed.maxDiscount, 150);
    });

    test('round-trips freebie rules without treating them as discounts', () {
      final freebie = OfferModel(
        id: 'freebie-1',
        title: 'Pizza gift',
        discountType: DiscountType.flat,
        discountValue: 0,
        status: CouponStatus.active,
        isFreebie: true,
        qualifyingItemId: 'pizza',
        qualifyingItemQuantity: 2,
        freeItemIds: const ['pizza', 'sauce'],
      );

      final json = freebie.toJson();
      final parsed = OfferModel.fromJson({
        ...json,
        'id': freebie.id,
      });

      expect(json['offer_type'], 'freebie');
      expect(json['qualifying_item_id'], 'pizza');
      expect(json['qualifying_item_quantity'], 2);
      expect(json['free_item_ids'], ['pizza', 'sauce']);
      expect(parsed.isFreebie, isTrue);
      expect(parsed.qualifyingItemQuantity, 2);
      expect(parsed.freeItemIds, ['pizza', 'sauce']);
      expect(parsed.calculateDiscount(500), 0);
    });
  });
}
