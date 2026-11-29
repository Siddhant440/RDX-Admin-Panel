import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/core/auth/role_permissions.dart';
import 'package:rdx_admin/models/coupon_model.dart';
import 'package:rdx_admin/models/offer_model.dart';
import 'package:rdx_admin/models/user_role.dart';
import 'package:rdx_admin/providers/auth_provider.dart';
import 'package:rdx_admin/providers/coupon_provider.dart';
import 'package:rdx_admin/providers/offer_provider.dart';
import 'package:rdx_admin/screens/coupons/coupons_screen.dart';
import 'package:rdx_admin/services/coupon_service.dart';
import 'package:rdx_admin/services/offer_service.dart';

void main() {
  testWidgets('shows coupon and offer cards beyond the first row', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final coupons = List.generate(
      6,
      (index) => CouponModel(
        id: 'coupon-$index',
        code: 'CPN${index + 1}',
        description: '',
        discountType: DiscountType.flat,
        discountValue: 10,
        status: CouponStatus.active,
      ),
    );
    final offers = List.generate(
      6,
      (index) => OfferModel(
        id: 'offer-$index',
        title: 'Offer ${index + 1}',
        discountType: DiscountType.flat,
        discountValue: 10,
        status: CouponStatus.active,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith((ref) => _AdminAuthProvider()),
          couponProvider.overrideWith(
            (ref) => CouponProvider(_FakeCouponService(coupons)),
          ),
          offerProvider.overrideWith(
            (ref) => OfferProvider(_FakeOfferService(offers)),
          ),
        ],
        child: const MaterialApp(home: CouponsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('COUPONS (6)'), findsOneWidget);
    expect(find.text('OFFERS (6)'), findsOneWidget);

    final lastCoupon = tester.getTopLeft(find.text('CPN6'));
    final lastOffer = tester.getTopLeft(find.text('Offer 6'));
    expect(lastCoupon.dx, lessThan(tester.view.physicalSize.width / 2));
    expect(lastOffer.dx, lessThan(tester.view.physicalSize.width / 2));
  });
}

class _AdminAuthProvider extends AuthProvider {
  @override
  RolePermissions get permissions => const RolePermissions(UserRole.admin);
}

class _FakeCouponService implements CouponService {
  _FakeCouponService(this.coupons);

  final List<CouponModel> coupons;

  @override
  Future<List<CouponModel>> fetchCoupons() async => coupons;

  @override
  Stream<List<CouponModel>> streamCoupons() => Stream.value(coupons);

  @override
  Future<void> createCoupon(CouponModel coupon) async {}

  @override
  Future<void> updateCoupon(CouponModel coupon) async {}

  @override
  Future<void> setActive(CouponModel coupon, bool isActive) async {}

  @override
  Future<void> deleteCoupon(String id) async {}
}

class _FakeOfferService implements OfferService {
  _FakeOfferService(this.offers);

  final List<OfferModel> offers;

  @override
  Future<List<OfferModel>> fetchOffers() async => offers;

  @override
  Future<void> createOffer(OfferModel offer) async {}

  @override
  Future<void> updateOffer(OfferModel offer) async {}

  @override
  Future<void> setActive(OfferModel offer, bool isActive) async {}

  @override
  Future<void> deleteOffer(String id) async {}
}
