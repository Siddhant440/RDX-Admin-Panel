import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/cart_service.dart';
import '../models/cart_item_model.dart';
import '../models/product_model.dart';

class CartLoadFailure {
  const CartLoadFailure(this.error, this.stackTrace);

  final Object error;
  final StackTrace stackTrace;
}

/// Holds the current shopping cart as a StateNotifier so any screen can
/// react to changes (badge counts, checkout totals, etc.)
class CartController extends StateNotifier<List<CartItemModel>> {
  CartController(this._service) : super([]) {
    _activeUserId = _service.currentUserId;
    _authSubscription = _service.authStateChanges.listen((user) {
      final userId = user?.uid;
      if (userId == _activeUserId && (_isHydrated || _loadingUid == userId)) {
        return;
      }
      _activeUserId = userId;
      _loadGeneration++;
      _isHydrated = false;
      _loadFailure = null;
      state = [];
      unawaited(_load().catchError((Object error, StackTrace stackTrace) {
        debugPrint('Failed to load cart: $error');
      }));
    });
    unawaited(_load().catchError((Object error, StackTrace stackTrace) {
      debugPrint('Failed to load cart: $error');
    }));
  }

  final CartService _service;
  StreamSubscription? _authSubscription;
  String? _activeUserId;
  bool _isHydrated = false;
  Future<void> _persistenceQueue = Future<void>.value();
  Future<void>? _loadFuture;
  String? _loadingUid;
  int _loadGeneration = 0;

  bool get isHydrated => _isHydrated;
  CartLoadFailure? get loadFailure => _loadFailure;

  CartLoadFailure? _loadFailure;
  void _setHydrated(bool value) {
    if (_isHydrated == value) return;
    _isHydrated = value;
    state = List<CartItemModel>.of(state);
  }

  Future<void> refreshFromBackend({
    required List<ProductModel> latestProducts,
  }) async {
    await reloadFromBackend();
    refreshProducts(latestProducts);
  }

  Future<void> reloadFromBackend() async {
    final userId = _service.currentUserId;
    if (userId == null) return;

    await _persistenceQueue;
    await _load();
  }

  /// Refreshes product data + prices from the latest menu items.
  /// Returns a list of items whose price has changed.
  List<CartItemModel> refreshProducts(List<ProductModel> latestProducts) {
    final productsById = {
      for (final product in latestProducts) product.id: product
    };

    final List<CartItemModel> changedItems = [];

    state = [
      for (final item in state)
        () {
          final latest = productsById[item.product.id];
          if (latest == null) return item;

          final newUnitPrice = latest.priceForSize(item.selectedSize);

          // Detect price change (tolerance for floating point)
          if ((newUnitPrice - item.unitPrice).abs() > 0.01) {
            changedItems.add(item);
          }

          return item.copyWith(
            product: latest,
            unitPrice: newUnitPrice,
          );
        }()
    ];

    // Persist the updated prices
    _persist();

    return changedItems;
  }

  Future<void> _load() {
    final userId = _service.currentUserId;
    if (userId == null) {
      _loadFailure = null;
      state = [];
      _setHydrated(true);
      return Future<void>.value();
    }

    if (_loadFuture != null && _loadingUid == userId) {
      return _loadFuture!;
    }

    final generation = ++_loadGeneration;
    _loadingUid = userId;
    final load = _performLoad(userId, generation);
    _loadFuture = load;
    return load.whenComplete(() {
      if (identical(_loadFuture, load)) {
        _loadFuture = null;
        _loadingUid = null;
      }
    });
  }

  Future<void> _performLoad(String userId, int generation) async {
    _isHydrated = false;
    _loadFailure = null;
    state = List<CartItemModel>.of(state);
    try {
      final savedCart = await _service.fetchCart(userId: userId);
      if (_service.currentUserId != userId || generation != _loadGeneration) {
        return;
      }
      state = savedCart;
      _setHydrated(true);
    } catch (error, stackTrace) {
      if (generation == _loadGeneration) {
        _loadFailure = CartLoadFailure(error, stackTrace);
        state = List<CartItemModel>.of(state);
        debugPrint('Failed to fetch cart for user $userId: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
      rethrow;
    }
  }

  Future<void> _ensureHydrated() async {
    if (_service.currentUserId == null) {
      throw StateError('Sign in to save changes to your cart.');
    }
    if (_isHydrated) return;
    await _load();
    if (!_isHydrated) {
      throw StateError(
        'The cart could not be loaded. Please try again before changing it.',
      );
    }
  }

  void _persist() {
    final userId = _service.currentUserId;
    if (!_isHydrated || userId == null) return;
    unawaited(
      _enqueuePersistence(List<CartItemModel>.of(state), userId).catchError(
        (Object error, StackTrace stackTrace) {
          debugPrint('Failed to persist cart: $error');
        },
      ),
    );
  }

  Future<void> persistCurrentCart() {
    final userId = _service.currentUserId;
    if (userId == null) {
      return Future<void>.error(
        StateError('Sign in to save changes to your cart.'),
      );
    }
    if (!_isHydrated) {
      return Future<void>.error(
        StateError('The cart must finish loading before it can be saved.'),
      );
    }
    return _enqueuePersistence(List<CartItemModel>.of(state), userId);
  }

  Future<void> _enqueuePersistence(
    List<CartItemModel> snapshot,
    String userId,
  ) {
    final save = _persistenceQueue.then(
      (_) => _service.saveCart(snapshot, userId: userId),
    );
    _persistenceQueue = save.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('Failed to persist cart: $error');
      },
    );
    return save;
  }

  Future<void> addProduct(
    ProductModel product, {
    int quantity = 1,
    String notes = '',
    String? selectedSize,
    String? extraForProductId,
  }) async {
    if (product.isConfiguredExtra &&
        (extraForProductId == null || extraForProductId.trim().isEmpty)) {
      throw StateError(
        'Configured extras can only be added from their matching cart extras.',
      );
    }

    await _ensureHydrated();
    final lineKey = CartItemModel(
      product: product,
      selectedSize: selectedSize,
      extraForProductId: extraForProductId,
    ).lineKey;
    final index = state.indexWhere((item) => item.lineKey == lineKey);
    if (index >= 0) {
      final updated = [...state];
      updated[index] = updated[index].copyWith(
        product: product,
        quantity: updated[index].quantity + quantity,
        notes: notes.trim().isNotEmpty ? notes.trim() : updated[index].notes,
        selectedAt: DateTime.now(),
      );
      state = updated;
    } else {
      state = [
        ...state,
        CartItemModel(
          product: product,
          quantity: quantity,
          notes: notes.trim(),
          selectedSize: selectedSize,
          unitPrice: product.priceForSize(selectedSize),
          selectedAt: DateTime.now(),
          extraForProductId: extraForProductId,
        )
      ];
    }
    await persistCurrentCart();
  }

  Future<void> updateQuantity(
    String lineKey,
    int quantity, {
    DateTime? selectedAt,
  }) async {
    await _ensureHydrated();
    if (quantity <= 0) {
      final removedItem =
          state.where((item) => item.lineKey == lineKey).firstOrNull;
      state = state.where((item) {
        if (item.lineKey == lineKey) return false;
        return removedItem == null ||
            removedItem.extraForProductId != null ||
            item.extraForProductId != removedItem.product.id;
      }).toList();
    } else {
      state = [
        for (final item in state)
          if (item.lineKey == lineKey)
            item.copyWith(quantity: quantity, selectedAt: selectedAt)
          else
            item,
      ];
    }
    await persistCurrentCart();
  }

  Future<void> adjustQuantity(String lineKey, int change) async {
    if (change == 0) return Future<void>.value();
    await _ensureHydrated();
    final itemIndex = state.indexWhere((item) => item.lineKey == lineKey);
    if (itemIndex < 0) return Future<void>.value();
    final item = state[itemIndex];
    await updateQuantity(
      lineKey,
      item.quantity + change,
      selectedAt: change > 0 ? DateTime.now() : null,
    );
  }

  Future<void> incrementQuantity(String lineKey) => adjustQuantity(lineKey, 1);

  Future<void> decrementQuantity(String lineKey) => adjustQuantity(lineKey, -1);

  void updateNotes(
    String lineKey,
    String notes,
  ) {
    state = [
      for (final item in state)
        if (item.lineKey == lineKey)
          item.copyWith(notes: notes.trim())
        else
          item,
    ];
    _persist();
  }

  Future<void> removeProduct(String lineKey) async {
    await _ensureHydrated();
    final removedItem =
        state.where((item) => item.lineKey == lineKey).firstOrNull;
    state = state.where((item) {
      if (item.lineKey == lineKey) return false;
      return removedItem == null ||
          removedItem.extraForProductId != null ||
          item.extraForProductId != removedItem.product.id;
    }).toList();
    await persistCurrentCart();
  }

  Future<void> clear() async {
    await _ensureHydrated();
    state = [];
    await persistCurrentCart();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  double get itemTotal => state.fold(
        0,
        (sum, item) => sum + item.total,
      );
}

final cartControllerProvider =
    StateNotifierProvider<CartController, List<CartItemModel>>(
        (ref) => CartController(ref.watch(cartServiceProvider)));

final cartHydratedProvider = Provider<bool>((ref) {
  ref.watch(cartControllerProvider);
  return ref.read(cartControllerProvider.notifier).isHydrated;
});

final cartServiceProvider = Provider<CartService>((ref) => CartService());

final cartTotalProvider = Provider<double>((ref) {
  final cart = ref.watch(cartControllerProvider);
  return cart.fold(
    0,
    (sum, item) => sum + item.total,
  );
});

final cartCountProvider = Provider<int>((ref) {
  final cart = ref.watch(cartControllerProvider);
  return cart.length;
});
