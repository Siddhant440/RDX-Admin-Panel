import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/cart_offer_progress.dart';
import '../models/offer_model.dart';
import '../services/cart_offer_progress_service.dart';
import '../services/offer_service.dart';
import 'cart_provider.dart';

final cartOfferProgressServiceProvider =
    Provider<CartOfferProgressService>((ref) {
  return CartOfferProgressService();
});

final serverCartOfferProgressProvider =
    FutureProvider<CartOfferProgress?>((ref) {
  final cart = ref.watch(cartControllerProvider);
  return ref.watch(cartOfferProgressServiceProvider).fetchProgress(cart);
});

final offerServiceProvider = Provider<OfferService>((ref) {
  return OfferService();
});

final offersProvider = StreamProvider<ActiveOffersSnapshot>((ref) {
  return ref.watch(offerServiceProvider).watchActiveOffers();
});

final nextCartOfferProvider = Provider<OfferModel?>((ref) {
  final offers =
      ref.watch(offersProvider).asData?.value.offers ?? const <OfferModel>[];
  final cart = ref.watch(cartControllerProvider);
  return OfferService.nextOfferForCart(offers, cart);
});

final cartProgressOfferProvider = Provider<OfferModel?>((ref) {
  final offers =
      ref.watch(offersProvider).asData?.value.offers ?? const <OfferModel>[];
  final cart = ref.watch(cartControllerProvider);
  final nextOffer = OfferService.nextOfferForCart(offers, cart);
  if (nextOffer != null) return nextOffer;

  for (final offer in offers) {
    if (offer.isFreebie) continue;
    final eligibleSubtotal = OfferService.determineEligibleSubtotal(
      offer: offer,
      cart: cart,
    );
    if (offer.isUnlockedForCart(eligibleSubtotal)) return offer;
  }

  return null;
});

final selectedOfferProvider = StateProvider<OfferModel?>((ref) => null);
