import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/models/coupon_model.dart';
import 'package:rdx_admin/models/offer_model.dart';
import 'package:rdx_admin/providers/offer_provider.dart';
import 'package:rdx_admin/services/offer_service.dart';

void main() {
  test('refreshes offers after creating a Live POS offer', () async {
    final service = _FakeOfferService();
    final provider = OfferProvider(service);
    addTearDown(provider.dispose);

    await provider.load();
    expect(provider.offers, isEmpty);

    final offer = OfferModel(
      id: 'pos-offer',
      title: 'Walk-in offer',
      discountType: DiscountType.flat,
      discountValue: 20,
      status: CouponStatus.active,
      audience: PromotionAudience.pos,
    );

    expect(await provider.createOffer(offer), isTrue);
    expect(service.fetchCount, 2);
    expect(provider.offers.single.audience, PromotionAudience.pos);
    expect(provider.isLoading, isFalse);
  });
}

class _FakeOfferService implements OfferService {
  final List<OfferModel> storedOffers = [];
  int fetchCount = 0;

  @override
  Future<List<OfferModel>> fetchOffers() async {
    fetchCount++;
    return List<OfferModel>.of(storedOffers);
  }

  @override
  Future<void> createOffer(OfferModel offer) async {
    storedOffers.add(offer);
  }

  @override
  Future<void> updateOffer(OfferModel offer) async {}

  @override
  Future<void> setActive(OfferModel offer, bool isActive) async {}

  @override
  Future<void> deleteOffer(String id) async {}
}
