import '../../models/offer_model.dart';

class PromotionTagline {
  PromotionTagline._();

  static const _couponLines = [
    'A little extra joy with every bite.',
    'Your cravings called. They want this deal.',
    'Good food tastes even better with a deal.',
    'Make room for something delicious.',
    'Your next favourite meal comes with a little bonus.',
    'More flavour, less spend. Go on, treat yourself.',
  ];

  static const _offerLines = [
    'Big flavour, better value. This one is for you.',
    'Your favourite bites just got more tempting.',
    'More deliciousness, more reasons to order.',
    'A little deal to make your meal extra special.',
    'Bring on the cravings. We have got you covered.',
    'Make your next meal a delicious win.',
    'Good things are on the menu today.',
    'The perfect excuse to order your favourites.',
  ];

  static const _couponHeadlinePhrases = [
    'Get {discount} now',
    'Grab {discount} today',
    'Enjoy {discount} on your next order',
    'Treat yourself to {discount}',
    'Flat {discount} on your next order',
  ];

  static const _offerHeadlinePhrases = [
    'Get {discount} now',
    'Grab {discount} on your favourites',
    'Enjoy {discount} on your next meal',
    'Your order comes with {discount}',
    'Flat {discount} on your favourites',
  ];

  static String couponHeadline(CouponModel coupon) => _formatHeadline(
        coupon.discountLabel,
        coupon.id.isNotEmpty ? coupon.id : coupon.code,
        _couponHeadlinePhrases,
      );

  static String offerHeadline(OfferModel offer) {
    if (offer.isFreebie) {
      return offer.title.trim().isNotEmpty
          ? offer.title.trim()
          : 'Freebie offer';
    }
    return _formatHeadline(
      offer.discountLabel,
      offer.id.isNotEmpty ? offer.id : offer.title,
      _offerHeadlinePhrases,
    );
  }

  static String forCoupon(CouponModel coupon) => _couponLines[_index(
      coupon.id.isNotEmpty ? coupon.id : coupon.code, _couponLines.length)];

  static String forOffer(
    OfferModel offer, {
    List<String> freeItemNames = const [],
  }) {
    if (offer.isFreebie) {
      final names = freeItemNames
          .map((name) => name.trim())
          .where((name) => name.isNotEmpty)
          .toList(growable: false);
      if (names.isNotEmpty) {
        return 'Get ${names.join(', ')} free with a qualifying order.';
      }
      return 'A free reward is available with a qualifying order.';
    }
    return _offerLines[_index(
        offer.id.isNotEmpty ? offer.id : offer.title, _offerLines.length)];
  }

  static String _formatHeadline(
    String discount,
    String seed,
    List<String> phrases,
  ) {
    return phrases[_index(seed, phrases.length)]
        .replaceFirst('{discount}', discount);
  }

  static int _index(String value, int length) {
    final seed = value.codeUnits.fold<int>(0, (sum, unit) => sum + unit);
    return seed % length;
  }
}
