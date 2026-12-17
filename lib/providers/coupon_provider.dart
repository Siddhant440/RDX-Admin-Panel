import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/errors/error_handler.dart';
import '../core/store/promotion_screen_cache.dart';
import '../models/coupon_model.dart';
import '../models/promotion_page.dart';
import '../services/coupon_service.dart';

class CouponProvider extends ChangeNotifier {
  CouponProvider(
    this._service, {
    PromotionScreenCache? screenCache,
    this.screenCacheMaxAge = const Duration(minutes: 10),
  }) : _screenCache = screenCache ?? PromotionScreenCache();

  final CouponService _service;
  final PromotionScreenCache _screenCache;
  final Duration screenCacheMaxAge;
  List<CouponModel> _coupons = [];
  List<CouponModel> _screenCoupons = [];
  bool isLoading = false;
  String? errorMessage;
  CouponStatus? statusFilter; // null = All
  StreamSubscription<List<CouponModel>>? _subscription;
  bool _hasReceivedSnapshot = false;
  bool screenIsLoading = false;
  bool screenIsLoadingMore = false;
  bool screenIsRefreshing = false;
  bool screenHasMore = false;
  String? screenError;
  String? screenStatsError;
  int screenActiveCount = 0;
  String? _screenCursor;
  DateTime? screenLastSyncedAt;
  bool _screenCacheRestored = false;
  bool _hasScreenSnapshot = false;
  bool _disposed = false;
  int _screenRequestId = 0;
  int _statsRequestId = 0;
  Future<void>? _screenLoadFuture;

  List<CouponModel> get coupons => List.unmodifiable(_coupons);
  List<CouponModel> get screenCoupons => List.unmodifiable(_screenCoupons);

  List<CouponModel> get filteredCoupons {
    return _filterCoupons(_coupons);
  }

  List<CouponModel> get filteredScreenCoupons => _filterCoupons(_screenCoupons);

  List<CouponModel> _filterCoupons(List<CouponModel> coupons) {
    if (statusFilter == null) return coupons;
    return coupons.where((coupon) {
      return coupon.status == statusFilter ||
          (statusFilter == CouponStatus.inactive &&
              coupon.status == CouponStatus.expired);
    }).toList();
  }

  int get activeCount =>
      _coupons.where((c) => c.status == CouponStatus.active).length;

  Future<void> loadScreenStats(PromotionAudience? audience) async {
    final requestId = ++_statsRequestId;
    try {
      final count = await _service.fetchActiveCouponCount(audience: audience);
      if (_disposed || requestId != _statsRequestId) return;
      screenActiveCount = count;
      screenStatsError = null;
    } catch (error) {
      if (_disposed || requestId != _statsRequestId) return;
      screenStatsError = 'Unable to load coupon metrics: $error';
    }
    notifyListeners();
  }

  Future<void> loadScreen({bool forceRefresh = false}) {
    final existingLoad = _screenLoadFuture;
    if (existingLoad != null) return existingLoad;
    final load = _loadScreen(forceRefresh: forceRefresh);
    _screenLoadFuture = load;
    return load.whenComplete(() {
      if (identical(_screenLoadFuture, load)) _screenLoadFuture = null;
    });
  }

  Future<void> _loadScreen({required bool forceRefresh}) async {
    if (forceRefresh) errorMessage = null;
    await _restoreScreenCache();
    if (_disposed) return;
    final age = screenLastSyncedAt == null
        ? null
        : DateTime.now().difference(screenLastSyncedAt!);
    if (forceRefresh ||
        !_hasScreenSnapshot ||
        age == null ||
        age > screenCacheMaxAge) {
      await refreshScreen(keepDepth: _screenCoupons.isNotEmpty);
    }
  }

  Future<void> _restoreScreenCache() async {
    if (_screenCacheRestored) return;
    _screenCacheRestored = true;
    final cached = await _screenCache.read('coupons');
    if (_disposed || cached == null || cached['items'] is! List) return;

    _screenCoupons = [
      for (final entry in cached['items'] as List)
        if (entry is Map)
          CouponModel.fromJson(Map<String, dynamic>.from(entry)),
    ]..sort(_compareStartDates);
    _screenCursor = cached['cursor']?.toString();
    screenHasMore = cached['has_more'] == true && _screenCursor != null;
    screenLastSyncedAt =
        DateTime.tryParse(cached['saved_at']?.toString() ?? '');
    _hasScreenSnapshot = true;
    screenError = null;
    notifyListeners();
  }

  Future<void> refreshScreen({bool keepDepth = true}) async {
    if (_disposed || screenIsRefreshing) return;
    final requestId = ++_screenRequestId;
    final targetCount = keepDepth && _screenCoupons.isNotEmpty
        ? _screenCoupons.length
        : promotionScreenPageSize;
    screenError = null;
    screenIsLoading = _screenCoupons.isEmpty;
    screenIsRefreshing = true;
    screenIsLoadingMore = false;
    notifyListeners();

    final refreshed = <CouponModel>[];
    String? cursor;
    var hasMore = false;
    try {
      do {
        final page = await _service.fetchCouponPage(cursor: cursor);
        if (_disposed || requestId != _screenRequestId) return;
        refreshed.addAll(page.items);
        cursor = page.cursor;
        hasMore = page.hasMore;
        if (page.items.isEmpty) break;
      } while (refreshed.length < targetCount && hasMore);

      _screenCoupons = refreshed..sort(_compareStartDates);
      _screenCursor = cursor;
      screenHasMore = hasMore;
      screenLastSyncedAt = DateTime.now();
      _hasScreenSnapshot = true;
      await _persistScreenCache();
    } catch (error) {
      screenError = 'Failed to load coupons: $error';
    } finally {
      if (!_disposed && requestId == _screenRequestId) {
        screenIsLoading = false;
        screenIsRefreshing = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMoreScreen() async {
    final cursor = _screenCursor;
    if (_disposed ||
        cursor == null ||
        !screenHasMore ||
        screenIsLoading ||
        screenIsRefreshing ||
        screenIsLoadingMore) {
      return;
    }

    final requestId = _screenRequestId;
    screenIsLoadingMore = true;
    screenError = null;
    notifyListeners();
    try {
      final page = await _service.fetchCouponPage(cursor: cursor);
      if (_disposed || requestId != _screenRequestId) return;
      final byId = {for (final coupon in _screenCoupons) coupon.id: coupon};
      for (final coupon in page.items) {
        byId[coupon.id] = coupon;
      }
      _screenCoupons = byId.values.toList()..sort(_compareStartDates);
      _screenCursor = page.cursor;
      screenHasMore = page.hasMore;
      screenLastSyncedAt = DateTime.now();
      await _persistScreenCache();
    } catch (error) {
      screenError = 'Could not load more coupons: $error';
    } finally {
      if (!_disposed && requestId == _screenRequestId) {
        screenIsLoadingMore = false;
        notifyListeners();
      }
    }
  }

  Future<void> _persistScreenCache() {
    return _screenCache.write('coupons', {
      'items': _screenCoupons.map(_toCacheJson).toList(growable: false),
      'cursor': _screenCursor,
      'has_more': screenHasMore,
      'saved_at': screenLastSyncedAt?.toIso8601String(),
    });
  }

  Map<String, dynamic> _toCacheJson(CouponModel coupon) {
    final json = coupon.toJson()..['id'] = coupon.id;
    if (coupon.startDate == null) {
      json.remove('start_date');
    } else {
      json['start_date'] = coupon.startDate!.toIso8601String();
    }
    if (coupon.endDate == null) {
      json.remove('end_date');
    } else {
      json['end_date'] = coupon.endDate!.toIso8601String();
    }
    json.remove('updated_at');
    return json;
  }

  int _compareStartDates(CouponModel a, CouponModel b) {
    if (a.startDate == null) {
      return b.startDate == null ? a.id.compareTo(b.id) : 1;
    }
    if (b.startDate == null) return -1;
    final dateOrder = b.startDate!.compareTo(a.startDate!);
    return dateOrder == 0 ? a.id.compareTo(b.id) : dateOrder;
  }

  Future<void> load() async {
    if (_subscription != null) return;

    isLoading = !_hasReceivedSnapshot;
    errorMessage = null;
    notifyListeners();
    try {
      _subscription = _service.streamCoupons().listen(
        _onCouponsChanged,
        onError: (Object error) {
          _subscription = null;
          isLoading = false;
          errorMessage = 'Failed to load coupons: $error';
          notifyListeners();
        },
        onDone: () {
          _subscription = null;
          isLoading = false;
          errorMessage = 'Coupon updates stopped unexpectedly.';
          notifyListeners();
        },
        cancelOnError: true,
      );
    } catch (e) {
      errorMessage = 'Failed to load coupons: $e';
      isLoading = false;
      notifyListeners();
    }
  }

  void _onCouponsChanged(List<CouponModel> coupons) {
    final wasLoading = isLoading;
    final hadError = errorMessage != null;
    final hadSnapshot = _hasReceivedSnapshot;
    final oldById = {for (final coupon in _coupons) coupon.id: coupon};
    final List<CouponModel> updatedCoupons = coupons.map<CouponModel>((coupon) {
      final previous = oldById[coupon.id];
      return previous != null && _sameCoupon(previous, coupon)
          ? previous
          : coupon;
    }).toList(growable: false);

    final changed = updatedCoupons.length != _coupons.length ||
        List.generate(updatedCoupons.length, (index) {
          return !identical(updatedCoupons[index], _coupons[index]);
        }).any((value) => value);

    _hasReceivedSnapshot = true;
    isLoading = false;
    errorMessage = null;
    if (changed) {
      _coupons = updatedCoupons;
    }
    if (changed || wasLoading || hadError || !hadSnapshot) {
      notifyListeners();
    }
  }

  bool _sameCoupon(CouponModel a, CouponModel b) {
    return a.id == b.id &&
        a.code == b.code &&
        a.description == b.description &&
        a.discountType == b.discountType &&
        a.discountValue == b.discountValue &&
        a.minOrderValue == b.minOrderValue &&
        a.maxDiscount == b.maxDiscount &&
        a.usageLimit == b.usageLimit &&
        a.usageCount == b.usageCount &&
        a.startDate == b.startDate &&
        a.endDate == b.endDate &&
        a.status == b.status &&
        a.isActive == b.isActive &&
        a.audience == b.audience &&
        a.imageUrl == b.imageUrl &&
        a.applicableSubCategoryId == b.applicableSubCategoryId &&
        a.applicableItemId == b.applicableItemId &&
        a.allCategoriesSelected == b.allCategoriesSelected &&
        a.allSubCategoriesSelected == b.allSubCategoriesSelected &&
        a.allItemsSelected == b.allItemsSelected &&
        _sameStrings(a.applicableCategories, b.applicableCategories) &&
        _sameStrings(a.applicableSubCategories, b.applicableSubCategories) &&
        _sameStrings(a.applicableItemIds, b.applicableItemIds);
  }

  bool _sameStrings(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var index = 0; index < a.length; index++) {
      if (a[index] != b[index]) return false;
    }
    return true;
  }

  void setStatusFilter(CouponStatus? status) {
    statusFilter = status;
    notifyListeners();
  }

  Future<void> _resumeUpdatesIfNeeded() async {
    if (_subscription == null) {
      if (_hasReceivedSnapshot) await load();
    } else if (errorMessage != null) {
      errorMessage = null;
      notifyListeners();
    }
  }

  Future<void> deleteCoupon(String id) async {
    await _service.deleteCoupon(id);
    await _resumeUpdatesIfNeeded();
  }

  Future<bool> createCoupon(CouponModel coupon) async {
    try {
      await _service.createCoupon(coupon);
      await _resumeUpdatesIfNeeded();
      return true;
    } catch (error, stackTrace) {
      errorMessage = ErrorHandler.handle(
        error,
        stackTrace: stackTrace,
        context: 'CouponProvider',
        operation: 'createCoupon',
      ).message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateCoupon(CouponModel coupon) async {
    try {
      await _service.updateCoupon(coupon);
      await _resumeUpdatesIfNeeded();
      return true;
    } catch (error, stackTrace) {
      errorMessage = ErrorHandler.handle(
        error,
        stackTrace: stackTrace,
        context: 'CouponProvider',
        operation: 'updateCoupon',
      ).message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> setCouponActive(CouponModel coupon, bool isActive) async {
    try {
      await _service.setActive(coupon, isActive);
      await _resumeUpdatesIfNeeded();
      return true;
    } catch (e) {
      errorMessage = 'Failed to update coupon status: $e';
      notifyListeners();
      return false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _screenRequestId++;
    _statsRequestId++;
    _subscription?.cancel();
    super.dispose();
  }
}

/// Riverpod provider wrapping [CouponProvider].
final couponProvider = ChangeNotifierProvider<CouponProvider>(
  (ref) => CouponProvider(CouponService()),
);
