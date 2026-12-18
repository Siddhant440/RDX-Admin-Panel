import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/core/store/promotion_screen_cache.dart';
import 'package:rdx_admin/models/coupon_model.dart';
import 'package:rdx_admin/models/offer_model.dart';
import 'package:rdx_admin/models/promotion_page.dart';
import 'package:rdx_admin/providers/coupon_provider.dart';
import 'package:rdx_admin/providers/offer_provider.dart';
import 'package:rdx_admin/services/coupon_service.dart';
import 'package:rdx_admin/services/offer_service.dart';

void main() {
  test('coupons and offers load the next four and restore cached pages',
      () async {
    final cache = _MemoryPromotionScreenCache();
    final couponService = _RecordingCouponService();
    final offerService = _RecordingOfferService();
    final coupons = CouponProvider(couponService, screenCache: cache);
    final offers = OfferProvider(offerService, screenCache: cache);

    couponService.pages
      ..add(
        PromotionPage(
          items: List.generate(
            promotionScreenPageSize,
            (index) => _coupon('coupon-${index + 1}'),
          ),
          cursor: 'coupon-4',
          hasMore: true,
        ),
      )
      ..add(
        PromotionPage(
          items: [_coupon('coupon-5')],
          cursor: 'coupon-5',
          hasMore: false,
        ),
      );
    offerService.pages
      ..add(
        PromotionPage(
          items: List.generate(
            promotionScreenPageSize,
            (index) => _offer('offer-${index + 1}'),
          ),
          cursor: 'offer-4',
          hasMore: true,
        ),
      )
      ..add(
        PromotionPage(
          items: [_offer('offer-5')],
          cursor: 'offer-5',
          hasMore: false,
        ),
      );

    await coupons.loadScreen();
    await offers.loadScreen();
    expect(coupons.screenCoupons, hasLength(promotionScreenPageSize));
    expect(offers.screenOffers, hasLength(promotionScreenPageSize));
    expect(couponService.cursors, [null]);
    expect(offerService.cursors, [null]);

    await coupons.loadMoreScreen();
    await offers.loadMoreScreen();
    expect(coupons.screenCoupons, hasLength(promotionScreenPageSize + 1));
    expect(offers.screenOffers, hasLength(promotionScreenPageSize + 1));
    expect(couponService.cursors, [null, 'coupon-4']);
    expect(offerService.cursors, [null, 'offer-4']);

    final restoredCouponService = _RecordingCouponService();
    final restoredOfferService = _RecordingOfferService();
    final restoredCoupons =
        CouponProvider(restoredCouponService, screenCache: cache);
    final restoredOffers =
        OfferProvider(restoredOfferService, screenCache: cache);
    await restoredCoupons.loadScreen();
    await restoredOffers.loadScreen();

    expect(restoredCoupons.screenCoupons.map((coupon) => coupon.id),
        coupons.screenCoupons.map((coupon) => coupon.id));
    expect(restoredOffers.screenOffers.map((offer) => offer.id),
        offers.screenOffers.map((offer) => offer.id));
    expect(restoredCouponService.cursors, isEmpty);
    expect(restoredOfferService.cursors, isEmpty);

    coupons.dispose();
    offers.dispose();
    restoredCoupons.dispose();
    restoredOffers.dispose();
  });
}

CouponModel _coupon(String id) => CouponModel(
      id: id,
      code: id.toUpperCase(),
      description: '',
      discountType: DiscountType.percentage,
      discountValue: 10,
      status: CouponStatus.active,
    );

OfferModel _offer(String id) => OfferModel(
      id: id,
      title: id,
      discountType: DiscountType.percentage,
      discountValue: 10,
      status: CouponStatus.active,
    );

class _MemoryPromotionScreenCache extends PromotionScreenCache {
  final Map<String, Map<String, dynamic>> snapshots = {};

  @override
  Future<Map<String, dynamic>?> read(String key) async => snapshots[key];

  @override
  Future<void> write(String key, Map<String, dynamic> snapshot) async {
    snapshots[key] = snapshot;
  }
}

class _RecordingCouponService implements CouponService {
  final List<PromotionPage<CouponModel>> pages = [];
  final List<String?> cursors = [];

  @override
  Future<PromotionPage<CouponModel>> fetchCouponPage({String? cursor}) async {
    cursors.add(cursor);
    return pages.removeAt(0);
  }

  @override
  Future<int> fetchActiveCouponCount({PromotionAudience? audience}) async => 0;

  @override
  Future<List<CouponModel>> fetchCoupons() async => [];

  @override
  Stream<List<CouponModel>> streamCoupons() => Stream.value([]);

  @override
  Future<void> createCoupon(CouponModel coupon) async {}

  @override
  Future<void> updateCoupon(CouponModel coupon) async {}

  @override
  Future<void> setActive(CouponModel coupon, bool isActive) async {}

  @override
  Future<void> deleteCoupon(String id) async {}
}

class _RecordingOfferService implements OfferService {
  final List<PromotionPage<OfferModel>> pages = [];
  final List<String?> cursors = [];

  @override
  Future<PromotionPage<OfferModel>> fetchOfferPage({String? cursor}) async {
    cursors.add(cursor);
    return pages.removeAt(0);
  }

  @override
  Future<({int offers, int freebies})> fetchActiveOfferCounts({
    PromotionAudience? audience,
  }) async {
    return (offers: 0, freebies: 0);
  }

  @override
  Future<List<OfferModel>> fetchOffers() async => [];

  @override
  Future<void> createOffer(OfferModel offer) async {}

  @override
  Future<void> updateOffer(OfferModel offer) async {}

  @override
  Future<void> setActive(OfferModel offer, bool isActive) async {}

  @override
  Future<void> deleteOffer(String id) async {}
}
