import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/errors/error_handler.dart';
import '../core/store/promotion_screen_cache.dart';
import '../models/coupon_model.dart';
import '../models/offer_model.dart';
import '../models/promotion_page.dart';
import '../services/offer_service.dart';

class OfferProvider extends ChangeNotifier {
  OfferProvider(
    this._service, {
    PromotionScreenCache? screenCache,
    this.screenCacheMaxAge = const Duration(minutes: 10),
  }) : _screenCache = screenCache ?? PromotionScreenCache();

  final OfferService _service;
  final PromotionScreenCache _screenCache;
  final Duration screenCacheMaxAge;
  List<OfferModel> _offers = [];
  List<OfferModel> _screenOffers = [];
  bool isLoading = false;
  String? errorMessage;
  CouponStatus? statusFilter;
  bool screenIsLoading = false;
  bool screenIsLoadingMore = false;
  bool screenIsRefreshing = false;
  bool screenHasMore = false;
  String? screenError;
  String? screenStatsError;
  int screenActiveOfferCount = 0;
  int screenActiveFreebieCount = 0;
  String? _screenCursor;
  DateTime? screenLastSyncedAt;
  bool _screenCacheRestored = false;
  bool _hasScreenSnapshot = false;
  bool _hasLoadedOnce = false;
  bool _disposed = false;
  int _screenRequestId = 0;
  int _statsRequestId = 0;
  Future<void>? _screenLoadFuture;

  List<OfferModel> get offers => List.unmodifiable(_offers);
  List<OfferModel> get screenOffers => List.unmodifiable(_screenOffers);

  List<OfferModel> get filteredOffers {
    return _filterOffers(_offers);
  }

  List<OfferModel> get filteredScreenOffers => _filterOffers(_screenOffers);

  List<OfferModel> _filterOffers(List<OfferModel> offers) {
    if (statusFilter == null) return offers;
    return offers.where((offer) {
      return offer.status == statusFilter ||
          (statusFilter == CouponStatus.inactive &&
              offer.status == CouponStatus.expired);
    }).toList();
  }

  int get activeCount =>
      _offers.where((offer) => offer.status == CouponStatus.active).length;

  Future<void> loadScreenStats(PromotionAudience? audience) async {
    final requestId = ++_statsRequestId;
    try {
      final counts = await _service.fetchActiveOfferCounts(audience: audience);
      if (_disposed || requestId != _statsRequestId) return;
      screenActiveOfferCount = counts.offers;
      screenActiveFreebieCount = counts.freebies;
      screenStatsError = null;
    } catch (error) {
      if (_disposed || requestId != _statsRequestId) return;
      screenStatsError = 'Unable to load offer metrics: $error';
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
      await refreshScreen(keepDepth: _screenOffers.isNotEmpty);
    }
  }

  Future<void> _restoreScreenCache() async {
    if (_screenCacheRestored) return;
    _screenCacheRestored = true;
    final cached = await _screenCache.read('offers');
    if (_disposed || cached == null || cached['items'] is! List) return;

    _screenOffers = [
      for (final entry in cached['items'] as List)
        if (entry is Map) OfferModel.fromJson(Map<String, dynamic>.from(entry)),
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
    final targetCount = keepDepth && _screenOffers.isNotEmpty
        ? _screenOffers.length
        : promotionScreenPageSize;
    screenError = null;
    screenIsLoading = _screenOffers.isEmpty;
    screenIsRefreshing = true;
    screenIsLoadingMore = false;
    notifyListeners();

    final refreshed = <OfferModel>[];
    String? cursor;
    var hasMore = false;
    try {
      do {
        final page = await _service.fetchOfferPage(cursor: cursor);
        if (_disposed || requestId != _screenRequestId) return;
        refreshed.addAll(page.items);
        cursor = page.cursor;
        hasMore = page.hasMore;
        if (page.items.isEmpty) break;
      } while (refreshed.length < targetCount && hasMore);

      _screenOffers = refreshed..sort(_compareStartDates);
      _screenCursor = cursor;
      screenHasMore = hasMore;
      screenLastSyncedAt = DateTime.now();
      _hasScreenSnapshot = true;
      await _persistScreenCache();
    } catch (error) {
      screenError = 'Failed to load offers: $error';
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
      final page = await _service.fetchOfferPage(cursor: cursor);
      if (_disposed || requestId != _screenRequestId) return;
      final byId = {for (final offer in _screenOffers) offer.id: offer};
      for (final offer in page.items) {
        byId[offer.id] = offer;
      }
      _screenOffers = byId.values.toList()..sort(_compareStartDates);
      _screenCursor = page.cursor;
      screenHasMore = page.hasMore;
      screenLastSyncedAt = DateTime.now();
      await _persistScreenCache();
    } catch (error) {
      screenError = 'Could not load more offers: $error';
    } finally {
      if (!_disposed && requestId == _screenRequestId) {
        screenIsLoadingMore = false;
        notifyListeners();
      }
    }
  }

  Future<void> _persistScreenCache() {
    return _screenCache.write('offers', {
      'items': _screenOffers.map(_toCacheJson).toList(growable: false),
      'cursor': _screenCursor,
      'has_more': screenHasMore,
      'saved_at': screenLastSyncedAt?.toIso8601String(),
    });
  }

  Map<String, dynamic> _toCacheJson(OfferModel offer) {
    final json = offer.toJson()..['id'] = offer.id;
    if (offer.startDate == null) {
      json.remove('start_date');
    } else {
      json['start_date'] = offer.startDate!.toIso8601String();
    }
    if (offer.endDate == null) {
      json.remove('end_date');
    } else {
      json['end_date'] = offer.endDate!.toIso8601String();
    }
    json.remove('updated_at');
    return json;
  }

  int _compareStartDates(OfferModel a, OfferModel b) {
    if (a.startDate == null) {
      return b.startDate == null ? a.id.compareTo(b.id) : 1;
    }
    if (b.startDate == null) return -1;
    final dateOrder = b.startDate!.compareTo(a.startDate!);
    return dateOrder == 0 ? a.id.compareTo(b.id) : dateOrder;
  }

  Future<void> load() async {
    _hasLoadedOnce = true;
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      _offers = await _service.fetchOffers();
    } catch (e) {
      errorMessage = 'Failed to load offers: $e';
    }
    isLoading = false;
    notifyListeners();
  }

  void setStatusFilter(CouponStatus? status) {
    statusFilter = status;
    notifyListeners();
  }

  Future<void> deleteOffer(String id) async {
    await _service.deleteOffer(id);
    if (_hasLoadedOnce) await load();
  }

  Future<bool> createOffer(OfferModel offer) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      await _service.createOffer(offer);
      if (_hasLoadedOnce) {
        await load();
      } else {
        isLoading = false;
        notifyListeners();
      }
      return true;
    } catch (error, stackTrace) {
      errorMessage = ErrorHandler.handle(
        error,
        stackTrace: stackTrace,
        context: 'OfferProvider',
        operation: 'createOffer',
      ).message;
      isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateOffer(OfferModel offer) async {
    try {
      await _service.updateOffer(offer);
      if (_hasLoadedOnce) await load();
      return true;
    } catch (error, stackTrace) {
      errorMessage = ErrorHandler.handle(
        error,
        stackTrace: stackTrace,
        context: 'OfferProvider',
        operation: 'updateOffer',
      ).message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> setOfferActive(OfferModel offer, bool isActive) async {
    try {
      await _service.setActive(offer, isActive);
      if (_hasLoadedOnce) await load();
      return true;
    } catch (e) {
      errorMessage = 'Failed to update offer status: $e';
      notifyListeners();
      return false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _screenRequestId++;
    _statsRequestId++;
    super.dispose();
  }
}

final offerProvider = ChangeNotifierProvider<OfferProvider>(
  (ref) => OfferProvider(OfferService()),
);
