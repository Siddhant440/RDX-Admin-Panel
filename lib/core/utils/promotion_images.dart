import 'dart:math' as math;

const promotionDefaultImageAssets = [
  'assets/images/coupons/coupon1.PNG',
  'assets/images/coupons/coupon2.PNG',
  'assets/images/coupons/coupon3.PNG',
  'assets/images/coupons/coupon4.PNG',
];

int _stableSeed(String value) {
  var hash = 0x811c9dc5;
  for (final codeUnit in value.codeUnits) {
    hash = ((hash ^ codeUnit) * 0x01000193) & 0x7fffffff;
  }
  return hash;
}

String defaultPromotionImageAssetFor(String seed) {
  final index = math.Random(_stableSeed(seed))
      .nextInt(promotionDefaultImageAssets.length);
  return promotionDefaultImageAssets[index];
}
