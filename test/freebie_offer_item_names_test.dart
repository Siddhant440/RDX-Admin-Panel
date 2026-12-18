import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/models/coupon_model.dart';
import 'package:rdx_admin/models/offer_model.dart';
import 'package:rdx_admin/screens/coupons/widgets/offer_card.dart';

void main() {
  testWidgets('freebie card names qualifying and free menu items',
      (tester) async {
    final offer = OfferModel(
      id: 'offer-1',
      title: 'Buy 2 Get 1',
      discountType: DiscountType.flat,
      discountValue: 0,
      status: CouponStatus.active,
      isFreebie: true,
      qualifyingItemId: 'pizza-id',
      qualifyingItemQuantity: 2,
      freeItemIds: const ['burger-id'],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 360,
              child: OfferCard(
                offer: offer,
                menuItemNames: const {
                  'pizza-id': 'Pizza',
                  'burger-id': 'Burger',
                },
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Buy 2 Pizza · Get 1 Burger free'), findsOneWidget);
  });
}
