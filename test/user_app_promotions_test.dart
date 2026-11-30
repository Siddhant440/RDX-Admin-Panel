import 'package:flutter_test/flutter_test.dart';

import '../userapplib/models/offer_model.dart' as user_app;
import '../userapplib/services/offer_service.dart' as user_app_service;

void main() {
  group('user app offer promotions', () {
    test('parses freebie rules and handles offers without date limits', () {
      final offer = user_app.OfferModel.fromJson({
        'id': 'freebie-1',
        'title': 'Pizza gift',
        'discount_type': 'flat',
        'discount_value': 0,
        'status': 'active',
        'offer_type': 'freebie',
        'qualifying_item_id': 'pizza',
        'qualifying_item_quantity': 2,
        'free_item_ids': ['sauce', 'dessert'],
      });

      expect(offer.isFreebie, isTrue);
      expect(offer.qualifyingItemId, 'pizza');
      expect(offer.qualifyingItemQuantity, 2);
      expect(offer.freeItemIds, ['sauce', 'dessert']);
      expect(offer.discountLabel, 'Free items');
      expect(offer.isActive, isTrue);
      expect(offer.expiry, isNull);
    });

    test('recognizes the legacy freebie flag', () {
      final offer = user_app.OfferModel.fromJson({
        'id': 'freebie-2',
        'title': 'Dessert gift',
        'discount_type': 'flat',
        'discount_value': 0,
        'status': 'active',
        'is_freebie': true,
        'qualifyingItemQuantity': 3,
        'freeItemIds': ['dessert'],
      });

      expect(offer.isFreebie, isTrue);
      expect(offer.qualifyingItemQuantity, 3);
      expect(offer.freeItemIds, ['dessert']);
    });

    test('keeps active freebies in the user app promotions feed', () {
      final freebie = user_app.OfferModel.fromJson({
        'id': 'freebie-3',
        'title': 'Dessert gift',
        'discount_type': 'flat',
        'discount_value': 0,
        'status': 'active',
        'offer_type': 'freebie',
      });

      expect(user_app_service.OfferService.filterActiveOffers([freebie]),
          [freebie]);
    });
  });
}
