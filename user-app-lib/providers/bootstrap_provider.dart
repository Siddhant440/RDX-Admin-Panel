import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'cart_provider.dart';

import '../core/cache/cache_keys.dart';
import '../core/cache/cache_service.dart';
import 'auth_provider.dart';
import 'category_provider.dart';
import 'coupon_provider.dart';
import 'filter_provider.dart';
import 'product_provider.dart';
import 'profile_provider.dart';
import 'address_provider.dart';
import 'order_history_provider.dart';

/// Critical app data that Home (and the rest of the main shell) needs
/// before the user should see the first frame of content.
///
/// Preloading these providers warms Riverpod's in-memory state and the Hive
/// offline store. Their Firestore streams keep visible app data synchronized
/// with server changes after the cached snapshot is shown.
///
/// Call sites:
///   • SplashScreen  — when the user is already logged in
///   • Login / OTP   — right after a successful sign-in
///
/// Screen switches do **not** force a network reload. Firestore streams stay
/// active and deliver remote changes; Hive provides the immediate/offline
/// snapshot and TTLs govern explicit soft refreshes.
final appBootstrapProvider = FutureProvider<void>((ref) async {
  await Future.wait([
    ref.watch(productsProvider.future),
    ref.watch(categoriesProvider.future),
    ref.watch(couponsProvider.future),
    ref.watch(tagsProvider.future),
    ref.watch(preparationsProvider.future),
    ref.watch(regionalitiesProvider.future),
  ]);

  final user = ref.watch(authStateProvider).valueOrNull;
  if (user != null) {
    await Future.wait([
      ref.read(profileControllerProvider.notifier).load(),
      ref.read(addressControllerProvider.notifier).load(),
      ref.watch(userOrdersProvider.future),
    ]);
  }
});

/// Soft refresh controller.
///
/// Screen navigation leaves persistent streams and the in-memory cart intact.
/// Explicit hard refreshes can restart streams when required.
class AppRefreshController {
  AppRefreshController(this._ref);

  final Ref _ref;
  final CacheService _cache = CacheService.instance;
  Future<void> _refreshQueue = Future<void>.value();

  Future<void> refreshTab(int tabIndex) {
    return _enqueue(() => _refreshTab(tabIndex));
  }

  Future<void> refreshScreen(String routePath, int activeTabIndex) {
    return _enqueue(() => _refreshScreen(routePath, activeTabIndex));
  }

  /// Hard refresh (e.g. pull-to-refresh). Bypasses TTL.
  Future<void> forceRefreshTab(int tabIndex) {
    return _enqueue(() => _refreshTab(tabIndex, force: true));
  }

  Future<void> _enqueue(Future<void> Function() refreshWork) {
    final refresh = _refreshQueue.catchError((Object _) {}).then((_) {
      return refreshWork();
    });
    _refreshQueue = refresh.catchError((Object _) {});
    return refresh;
  }

  Future<void> _refreshScreen(String routePath, int activeTabIndex) async {
    final path = Uri.tryParse(routePath)?.path ?? routePath;

    if (path == '/home') {
      await _refreshTab(0);
      return;
    }
    if (path == '/menu' || path.startsWith('/home/')) {
      await _refreshTab(1);
      return;
    }
    if (path == '/coupons' || path == '/coupon-details') {
      if (!_cache.isFresh(CacheKeys.coupons, CacheTtl.promotions)) {
        await _reloadStream(couponsProvider);
      }
      return;
    }
    if (path == '/orders' ||
        path == '/order-success' ||
        path == '/track-order' ||
        path == '/cancel-order' ||
        path == '/order-cancelled') {
      await _refreshTab(2);
      return;
    }
    if (path == '/cart') {
      await _refreshTab(3);
      return;
    }
    if (path == '/profile' ||
        path == '/personal-info' ||
        path == '/saved-addresses' ||
        path == '/address-editor') {
      await _refreshTab(4);
      return;
    }
    if (path == '/checkout') {
      final products = await _reloadIfStale(
        productsProvider,
        CacheKeys.products,
        CacheTtl.products,
      );
      if (!_cache.isFresh(CacheKeys.coupons, CacheTtl.promotions)) {
        await _reloadStream(couponsProvider);
      }
      if (_ref.read(authStateProvider).valueOrNull != null) {
        await Future.wait([
          _ref.read(profileControllerProvider.notifier).load(),
          _ref.read(addressControllerProvider.notifier).load(),
        ]);
      }
      if (products != null) {
        _ref.read(cartControllerProvider.notifier).refreshProducts(products);
      }
      return;
    }

    await _refreshTab(activeTabIndex);
  }

  Future<void> _refreshTab(int tabIndex, {bool force = false}) async {
    switch (tabIndex) {
      case 0:
        await Future.wait([
          force
              ? _reloadStream(productsProvider)
              : _reloadIfStale(
                  productsProvider, CacheKeys.products, CacheTtl.products),
          force
              ? _reloadStream(categoriesProvider)
              : _reloadIfStale(categoriesProvider, CacheKeys.categories,
                  CacheTtl.categories),
          if (force || !_cache.isFresh(CacheKeys.coupons, CacheTtl.promotions))
            _reloadStream(couponsProvider),
        ]);
        break;
      case 1:
        await Future.wait([
          force
              ? _reloadStream(productsProvider)
              : _reloadIfStale(
                  productsProvider, CacheKeys.products, CacheTtl.products),
          force
              ? _reloadStream(categoriesProvider)
              : _reloadIfStale(categoriesProvider, CacheKeys.categories,
                  CacheTtl.categories),
          force
              ? _reloadStream(tagsProvider)
              : _reloadIfStale(tagsProvider, CacheKeys.tags, CacheTtl.filters),
          force
              ? _reloadStream(preparationsProvider)
              : _reloadIfStale(preparationsProvider, CacheKeys.preparations,
                  CacheTtl.filters),
          force
              ? _reloadStream(regionalitiesProvider)
              : _reloadIfStale(regionalitiesProvider, CacheKeys.regionalities,
                  CacheTtl.filters),
        ]);
        break;
      case 2:
        if (force && _ref.read(authStateProvider).valueOrNull != null) {
          await _reloadStream(userOrdersProvider);
        }
        break;
      case 3:
        if (force) {
          final products = await _reloadStream(productsProvider);
          await _ref
              .read(cartControllerProvider.notifier)
              .refreshFromBackend(latestProducts: products);
        }
        break;
      case 4:
        if (_ref.read(authStateProvider).valueOrNull != null) {
          await Future.wait([
            _ref.read(profileControllerProvider.notifier).load(),
            _ref.read(addressControllerProvider.notifier).load(),
          ]);
        }
        break;
    }
  }

  Future<T?> _reloadIfStale<T>(
    StreamProvider<T> provider,
    String cacheKey,
    Duration ttl,
  ) async {
    if (_cache.isFresh(cacheKey, ttl)) {
      try {
        return await _ref.read(provider.future);
      } catch (_) {
        return null;
      }
    }
    return _reloadStream(provider);
  }

  Future<T> _reloadStream<T>(StreamProvider<T> provider) async {
    _ref.invalidate(provider);
    return _ref.read(provider.future);
  }
}

final appRefreshControllerProvider = Provider<AppRefreshController>((ref) {
  return AppRefreshController(ref);
});

/// Hard-invalidate every bootstrap-owned key (logout / explicit refresh-all).
void invalidateAppData(WidgetRef ref) {
  ref.invalidate(productsProvider);
  ref.invalidate(categoriesProvider);
  ref.invalidate(couponsProvider);
  ref.invalidate(tagsProvider);
  ref.invalidate(preparationsProvider);
  ref.invalidate(regionalitiesProvider);
  ref.invalidate(userOrdersProvider);
  ref.invalidate(appBootstrapProvider);
  ref.read(profileControllerProvider.notifier).load();
  ref.read(addressControllerProvider.notifier).load();
}
