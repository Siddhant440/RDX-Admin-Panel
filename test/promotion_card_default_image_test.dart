import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/models/coupon_model.dart';
import 'package:rdx_admin/screens/coupons/widgets/promotion_card.dart';

void main() {
  testWidgets('uses one stable bundled default image when none is provided',
      (tester) async {
    const seed = 'coupon-default-image-test';
    const defaultImages = [
      'assets/images/coupons/coupon1.PNG',
      'assets/images/coupons/coupon2.PNG',
      'assets/images/coupons/coupon3.PNG',
      'assets/images/coupons/coupon4.PNG',
    ];

    PromotionCard buildCard() => const PromotionCard(
          title: 'TEST10',
          discountType: DiscountType.percentage,
          discountValue: 10,
          status: CouponStatus.active,
          defaultImageSeed: seed,
        );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(width: 360, child: buildCard()),
          ),
        ),
      ),
    );

    final image = tester.widgetList<Image>(find.byType(Image)).single;
    expect(image.image, isA<AssetImage>());
    final selectedAsset = (image.image as AssetImage).assetName;
    expect(defaultImages, contains(selectedAsset));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(width: 360, child: buildCard()),
          ),
        ),
      ),
    );

    final rebuiltImage = tester.widgetList<Image>(find.byType(Image)).single;
    expect((rebuiltImage.image as AssetImage).assetName, selectedAsset);
  });

  testWidgets('keeps a provided uploaded image instead of the default',
      (tester) async {
    const imageUrl = 'https://example.test/coupon.png';
    const card = PromotionCard(
      title: 'TEST10',
      discountType: DiscountType.percentage,
      discountValue: 10,
      status: CouponStatus.active,
      imageUrl: imageUrl,
      defaultImageSeed: 'coupon-with-image',
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(width: 360, child: card),
          ),
        ),
      ),
    );

    final image = tester.widgetList<Image>(find.byType(Image)).single;
    expect(image.image, isA<NetworkImage>());
    expect((image.image as NetworkImage).url, imageUrl);
  });
}
