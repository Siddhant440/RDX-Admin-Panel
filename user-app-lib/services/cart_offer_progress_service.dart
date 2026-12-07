import 'dart:convert';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/cache/cache_keys.dart';
import '../core/cache/cache_service.dart';
import '../models/cart_item_model.dart';
import '../models/cart_offer_progress.dart';

class CartOfferProgressService {
  CartOfferProgressService({
    FirebaseFunctions? functions,
    FirebaseAuth? auth,
    CacheService? cache,
  })  : _functions =
            functions ?? FirebaseFunctions.instanceFor(region: 'us-central1'),
        _auth = auth ?? FirebaseAuth.instance,
        _cache = cache ?? CacheService.instance;

  final FirebaseFunctions _functions;
  final FirebaseAuth _auth;
  final CacheService _cache;

  ({bool isFresh, CartOfferProgress? progress}) readFreshProgress(
    List<CartItemModel> cart,
  ) {
    if (cart.isEmpty) return (isFresh: false, progress: null);

    final requestItems = _requestItems(cart);
    final cacheKey = _cacheKeyForItems(requestItems);
    if (!_cache.isFresh(cacheKey, CacheTtl.cartOfferProgress)) {
      return (isFresh: false, progress: null);
    }

    final payload = _cache.getPayload(cacheKey);
    if (payload is! Map) return (isFresh: false, progress: null);

    try {
      return (
        isFresh: true,
        progress: _decodeProgress(payload),
      );
    } on FormatException {
      return (isFresh: false, progress: null);
    }
  }

  Future<CartOfferProgress?> fetchProgress(List<CartItemModel> cart) async {
    if (cart.isEmpty) return null;

    final requestItems = _requestItems(cart);
    final cacheKey = _cacheKeyForItems(requestItems);

    return _cache.getOrFetch<CartOfferProgress?>(
      key: cacheKey,
      ttl: CacheTtl.cartOfferProgress,
      fetch: () async {
        final result = await _functions
            .httpsCallable('getCartOfferProgress')
            .call<Map<dynamic, dynamic>>({'items': requestItems});
        return _decodeProgress(result.data);
      },
      decode: (payload) {
        if (payload is! Map) {
          throw const FormatException(
            'The cached cart offer progress is invalid.',
          );
        }
        return _decodeProgress(payload);
      },
      encode: (progress) =>
          progress?.toMap() ?? const <String, Object>{'available': false},
    );
  }

  Future<void> invalidateProgress(List<CartItemModel> cart) async {
    if (cart.isEmpty) return;
    await _cache.remove(_cacheKeyForItems(_requestItems(cart)));
  }

  List<Map<String, Object?>> _requestItems(List<CartItemModel> cart) {
    return cart
        .map(
          (item) => <String, Object?>{
            'product_id': item.product.id,
            'quantity': item.quantity,
            'size': item.selectedSize,
          },
        )
        .toList()
      ..sort((a, b) => jsonEncode(a).compareTo(jsonEncode(b)));
  }

  String _cacheKeyForItems(List<Map<String, Object?>> items) {
    final signature =
        base64Url.encode(utf8.encode(jsonEncode(items))).replaceAll('=', '');
    return CacheKeys.cartOfferProgress(
      _auth.currentUser?.uid ?? 'signed_out',
      signature,
    );
  }

  CartOfferProgress? _decodeProgress(Map<dynamic, dynamic> data) {
    if (data['available'] != true) return null;
    return CartOfferProgress.fromMap(data);
  }
}
