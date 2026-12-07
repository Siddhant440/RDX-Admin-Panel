import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/product_model.dart';
import '../services/product_service.dart';
import 'filter_provider.dart';

final productServiceProvider =
    Provider<ProductService>((ref) => ProductService());

final productsProvider = StreamProvider<List<ProductModel>>((ref) {
  return ref.watch(productServiceProvider).watchProducts();
});

final popularProductsProvider = Provider<AsyncValue<List<ProductModel>>>((ref) {
  return ref.watch(productsProvider).whenData(
        (products) => products
            .where((product) {
              if (product.isConfiguredExtra) return false;
              return product.tags.any((tag) {
                final normalizedTag = tag.trim().toLowerCase();
                return normalizedTag == 'bestseller' ||
                    normalizedTag == 'popular';
              });
            })
            .take(8)
            .toList(),
      );
});

final topSellingProductsProvider =
    FutureProvider<List<ProductModel>>((ref) async {
  final products =
      await ref.watch(productServiceProvider).fetchTopSellingProducts();
  return products.where((product) => !product.isConfiguredExtra).toList();
});

final productsStreamProvider = productsProvider;

final searchQueryProvider = StateProvider<String>((ref) => '');

/// Restored for compatibility with other screens that still reference
/// these — the type/value filter in filter_provider.dart
/// (`selectedFilterTypeProvider` / `selectedFilterValueProvider`) is
/// independent of these and only drives `menuProductsProvider`.
final selectedCategoryProvider = StateProvider<String>((ref) => 'All');

/// Home Quick Picks selection (subcategory label), e.g. "Shake", "Momo".
/// When set, Menu screen filters to this subcategory and highlights the
/// parent category chip.
final menuProvider = StateProvider<String?>((ref) => null);

/// Categories are derived from the categories already stored on
/// Firestore `menu_items` documents. No category names are hardcoded
/// here.
final menuCategoriesProvider = Provider<AsyncValue<List<String>>>((ref) {
  final productsAsync = ref.watch(productsProvider);

  return productsAsync.whenData((products) {
    final categories = products
        .where((product) => !product.isDip && !product.isConfiguredExtra)
        .map((product) => product.category.trim())
        .where((category) => category.isNotEmpty)
        .toSet()
        .toList();

    categories.sort(
      (a, b) => a.toLowerCase().compareTo(b.toLowerCase()),
    );

    return categories;
  });
});

final filteredProductsProvider =
    Provider<AsyncValue<List<ProductModel>>>((ref) {
  final productsAsync = ref.watch(productsProvider);
  final query = ref.watch(searchQueryProvider).toLowerCase();
  final category = ref.watch(selectedCategoryProvider);

  return productsAsync.whenData((products) {
    return products.where((p) {
      if (p.isConfiguredExtra) return false;
      final matchesQuery =
          query.isEmpty || p.name.toLowerCase().contains(query);

      final matchesCategory = category == 'All' || p.category == category;

      return matchesQuery && matchesCategory;
    }).toList();
  });
});

/// Menu products follow server-provided filter/sort IDs. Search and Home
/// Quick Pick constraints are applied locally while preserving server order.
///
/// When [menuProvider] holds a Quick Pick subcategory (e.g. "Shake"),
/// results are further narrowed to that subcategory.
final menuProductsProvider = Provider<AsyncValue<List<ProductModel>>>((ref) {
  final productsAsync = ref.watch(productsProvider);
  final query = ref.watch(searchQueryProvider).toLowerCase();
  final filterResult = ref.watch(menuFilterResultProvider);
  final quickPickSub = ref.watch(menuProvider);

  List<ProductModel> presentResults(
    List<ProductModel> products,
    List<String>? serverIds,
  ) {
    final productsById = {for (final product in products) product.id: product};
    final serverOrderedProducts = serverIds == null
        ? products
        : serverIds
            .map((id) => productsById[id])
            .whereType<ProductModel>()
            .toList();

    return serverOrderedProducts.where((product) {
      if (product.isDip || product.isConfiguredExtra) return false;

      final matchesQuery =
          query.isEmpty || product.name.toLowerCase().contains(query);

      if (!matchesQuery) return false;

      // Quick Pick subcategory (from Home) — match sub_category field.
      // Accept exact or loose plural/partial matches (Pizza/Pizzas, etc.).
      if (quickPickSub != null && quickPickSub.trim().isNotEmpty) {
        final sub = product.subCategory.trim().toLowerCase();
        final pick = quickPickSub.trim().toLowerCase();
        final exact = sub == pick;
        final plural = sub == '${pick}s' || pick == '${sub}s';
        final partial = sub.contains(pick) || pick.contains(sub);
        if (!exact && !plural && !partial) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  if (filterResult == null) {
    return productsAsync.whenData((products) => presentResults(products, null));
  }

  return filterResult.when(
    data: (ids) => productsAsync.whenData(
      (products) => presentResults(products, ids),
    ),
    loading: () => const AsyncLoading<List<ProductModel>>(),
    error: (error, stackTrace) =>
        AsyncError<List<ProductModel>>(error, stackTrace),
  );
});

// =============================================================================
// PAGINATED PRODUCTS (menu infinite-scroll / load-more)
// =============================================================================

class ProductsPageState {
  final List<ProductModel> items;
  final int page;
  final bool hasMore;
  final bool isLoading;
  final bool isLoadingMore;
  final String? error;
  final bool isFromCache;

  const ProductsPageState({
    this.items = const [],
    this.page = -1,
    this.hasMore = true,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.error,
    this.isFromCache = false,
  });

  ProductsPageState copyWith({
    List<ProductModel>? items,
    int? page,
    bool? hasMore,
    bool? isLoading,
    bool? isLoadingMore,
    String? error,
    bool clearError = false,
    bool? isFromCache,
  }) {
    return ProductsPageState(
      items: items ?? this.items,
      page: page ?? this.page,
      hasMore: hasMore ?? this.hasMore,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      error: clearError ? null : (error ?? this.error),
      isFromCache: isFromCache ?? this.isFromCache,
    );
  }
}

class ProductsPaginationController extends StateNotifier<ProductsPageState> {
  ProductsPaginationController(this._service)
      : super(const ProductsPageState()) {
    loadInitial();
  }

  final ProductService _service;
  static const pageSize = ProductService.defaultPageSize;

  Future<void> loadInitial({bool forceRefresh = false}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final result = await _service.fetchProductsPage(
        page: 0,
        pageSize: pageSize,
        forceRefresh: forceRefresh,
      );
      state = ProductsPageState(
        items: result.items,
        page: 0,
        hasMore: result.hasMore,
        isLoading: false,
        isFromCache: result.isFromCache,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.isLoadingMore || state.isLoading) return;
    state = state.copyWith(isLoadingMore: true, clearError: true);
    final nextPage = state.page + 1;
    try {
      final result = await _service.fetchProductsPage(
        page: nextPage,
        pageSize: pageSize,
      );
      // Deduplicate by id when merging pages.
      final existingIds = state.items.map((p) => p.id).toSet();
      final merged = [
        ...state.items,
        ...result.items.where((p) => !existingIds.contains(p.id)),
      ];
      state = state.copyWith(
        items: merged,
        page: nextPage,
        hasMore: result.hasMore,
        isLoadingMore: false,
        isFromCache: result.isFromCache,
      );
    } catch (e) {
      state = state.copyWith(isLoadingMore: false, error: e.toString());
    }
  }

  Future<void> refresh() => loadInitial(forceRefresh: true);
}

final productsPaginationProvider =
    StateNotifierProvider<ProductsPaginationController, ProductsPageState>(
  (ref) => ProductsPaginationController(ref.watch(productServiceProvider)),
);
