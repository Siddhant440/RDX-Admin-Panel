import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/cache/cache_keys.dart';
import '../core/cache/cache_service.dart';
import '../models/referral_models.dart';

class ReferralService {
  static const int defaultPageSize = 5;

  ReferralService({
    FirebaseAuth? auth,
    FirebaseFunctions? functions,
    CacheService? cache,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _functions = functions ??
            FirebaseFunctions.instanceFor(
              app: (auth ?? FirebaseAuth.instance).app,
              region: 'us-central1',
            ),
        _cache = cache ?? CacheService.instance;

  final FirebaseAuth _auth;
  final FirebaseFunctions _functions;
  final CacheService _cache;

  bool get hasFreshOverviewCache {
    final uid = _auth.currentUser?.uid;
    return uid != null &&
        _cache.isFresh(
          CacheKeys.referralOverview(uid),
          CacheTtl.referralOverview,
        );
  }

  ReferralOverview? get cachedOverview {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return null;
    final payload = _cache.getPayload(CacheKeys.referralOverview(uid));
    if (payload is! Map) return null;
    try {
      return ReferralOverview.fromJson(Map<String, dynamic>.from(payload));
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  Future<ReferralOverview> getOverview({
    String? cursor,
    int pageSize = defaultPageSize,
    bool forceRefresh = false,
  }) async {
    final uid = _requireSignedIn();

    // Pagination pages are fetched live; the controller caches accumulated pages.
    if (cursor != null && cursor.isNotEmpty) {
      return _fetchOverview(cursor: cursor, pageSize: pageSize);
    }

    final key = CacheKeys.referralOverview(uid);
    if (forceRefresh) {
      ReferralOverview overview;
      try {
        overview = await _fetchOverview(pageSize: pageSize);
      } catch (error, stackTrace) {
        final cached = _cache.getPayload(key);
        if (cached == null) rethrow;
        try {
          return ReferralOverview.fromJson(
            Map<String, dynamic>.from(cached as Map),
          );
        } catch (_) {
          Error.throwWithStackTrace(error, stackTrace);
        }
      }

      await cacheOverview(overview);
      return overview;
    }

    return _cache.getOrFetch<ReferralOverview>(
      key: key,
      ttl: CacheTtl.referralOverview,
      fetch: () => _fetchOverview(pageSize: pageSize),
      encode: (overview) => overview.toJson(),
      decode: (payload) {
        final map = Map<String, dynamic>.from(payload as Map);
        return ReferralOverview.fromJson(map);
      },
    );
  }

  Future<ReferralOverview> _fetchOverview({
    String? cursor,
    int pageSize = defaultPageSize,
  }) async {
    final result = await _functions.httpsCallable('getReferralOverview').call({
      'page_size': pageSize,
      if (cursor != null) 'cursor': cursor,
    });
    final data = result.data;
    if (data is! Map) {
      throw StateError('Referral service returned an invalid response.');
    }
    return ReferralOverview.fromJson(Map<String, dynamic>.from(data));
  }

  Future<ReferralApplyResult> applyCode(String code) async {
    final uid = _requireSignedIn();
    final result = await _functions.httpsCallable('applyReferralCode').call({
      'code': code.trim(),
    });
    final data = result.data;
    if (data is! Map || data['ok'] != true) {
      throw StateError('Referral service returned an invalid response.');
    }
    // Referral state changed — drop the cached overview so the next load is fresh.
    await _cache.remove(CacheKeys.referralOverview(uid));
    return ReferralApplyResult.fromJson(Map<String, dynamic>.from(data));
  }

  Future<void> completeOpportunity() async {
    final uid = _requireSignedIn();
    final result =
        await _functions.httpsCallable('completeReferralOpportunity').call();
    final data = result.data;
    if (data is! Map || data['ok'] != true) {
      throw StateError('Referral service returned an invalid response.');
    }
    await _cache.remove(CacheKeys.referralOverview(uid));
  }

  Future<void> invalidateOverviewCache() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    await _cache.remove(CacheKeys.referralOverview(uid));
  }

  /// Persists the accumulated history so already-loaded pages remain available
  /// offline and after the referral screen is reopened.
  Future<void> cacheOverview(ReferralOverview overview) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    try {
      await _cache.put(CacheKeys.referralOverview(uid), overview.toJson());
    } catch (_) {
      // Cache failures must not discard successfully loaded referral data.
    }
  }

  String _requireSignedIn() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw StateError('Sign in to use referrals.');
    }
    return uid;
  }
}
