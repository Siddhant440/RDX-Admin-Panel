import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/models/coupon_model.dart';
import 'package:rdx_admin/models/offer_model.dart';
import 'package:rdx_admin/models/promotion_page.dart';
import 'package:rdx_admin/providers/coupon_provider.dart';
import 'package:rdx_admin/providers/offer_provider.dart';
import 'package:rdx_admin/services/coupon_service.dart';
import 'package:rdx_admin/services/offer_service.dart';

void main() {
  test('inactive coupon filter includes expired coupons', () async {
    final provider = CouponProvider(
      _FakeCouponService([
        _coupon('active', CouponStatus.active),
        _coupon('inactive', CouponStatus.inactive),
        _coupon('expired', CouponStatus.expired),
      ]),
    );
    addTearDown(provider.dispose);

    await provider.load();
    await Future<void>.delayed(Duration.zero);
    provider.setStatusFilter(CouponStatus.inactive);

    expect(
      provider.filteredCoupons.map((coupon) => coupon.id),
      ['inactive', 'expired'],
    );
  });

  test('inactive offer filter includes expired offers', () async {
    final provider = OfferProvider(
      _FakeOfferService([
        _offer('active', CouponStatus.active),
        _offer('inactive', CouponStatus.inactive),
        _offer('expired', CouponStatus.expired),
      ]),
    );
    addTearDown(provider.dispose);

    await provider.load();
    provider.setStatusFilter(CouponStatus.inactive);

    expect(
      provider.filteredOffers.map((offer) => offer.id),
      ['inactive', 'expired'],
    );
  });
}

CouponModel _coupon(String id, CouponStatus status) => CouponModel(
      id: id,
      code: id.toUpperCase(),
      description: '',
      discountType: DiscountType.percentage,
      discountValue: 10,
      status: status,
    );

OfferModel _offer(String id, CouponStatus status) => OfferModel(
      id: id,
      title: id,
      discountType: DiscountType.percentage,
      discountValue: 10,
      status: status,
    );

class _FakeCouponService implements CouponService {
  _FakeCouponService(this.coupons);

  final List<CouponModel> coupons;

  @override
  Future<List<CouponModel>> fetchCoupons() async => coupons;

  @override
  Future<PromotionPage<CouponModel>> fetchCouponPage({String? cursor}) async {
    return PromotionPage(items: const [], cursor: cursor, hasMore: false);
  }

  @override
  Future<int> fetchActiveCouponCount({PromotionAudience? audience}) async => 0;

  @override
  Future<void> createCoupon(CouponModel coupon) async {}

  @override
  Future<void> updateCoupon(CouponModel coupon) async {}

  @override
  Future<void> setActive(CouponModel coupon, bool isActive) async {}

  @override
  Future<void> deleteCoupon(String id) async {}

  @override
  Stream<List<CouponModel>> streamCoupons() => Stream.value(coupons);
}

class _FakeOfferService implements OfferService {
  _FakeOfferService(this.offers);

  final List<OfferModel> offers;

  @override
  Future<List<OfferModel>> fetchOffers() async => offers;

  @override
  Future<PromotionPage<OfferModel>> fetchOfferPage({String? cursor}) async {
    return PromotionPage(items: const [], cursor: cursor, hasMore: false);
  }

  @override
  Future<({int offers, int freebies})> fetchActiveOfferCounts({
    PromotionAudience? audience,
  }) async {
    return (offers: 0, freebies: 0);
  }

  @override
  Future<void> createOffer(OfferModel offer) async {}

  @override
  Future<void> updateOffer(OfferModel offer) async {}

  @override
  Future<void> setActive(OfferModel offer, bool isActive) async {}

  @override
  Future<void> deleteOffer(String id) async {}
}
