import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/cache/paginated_result.dart';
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
  final pageState = ref.watch(productsPaginationProvider);
  final query = ref.watch(searchQueryProvider).toLowerCase();
  final filterResult = ref.watch(menuFilterResultProvider);
  final quickPickSub = ref.watch(menuProvider);

  List<ProductModel> presentResults(List<ProductModel> products) {
    return products.where((product) {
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

  if (pageState.error != null && pageState.items.isEmpty) {
    return AsyncError<List<ProductModel>>(
      pageState.error!,
      StackTrace.current,
    );
  }
  if (pageState.isLoading && pageState.items.isEmpty) {
    return const AsyncLoading<List<ProductModel>>();
  }

  return filterResult?.when(
        data: (_) => AsyncData(presentResults(pageState.items)),
        loading: () => const AsyncLoading<List<ProductModel>>(),
        error: (error, stackTrace) =>
            AsyncError<List<ProductModel>>(error, stackTrace),
      ) ??
      AsyncData(presentResults(pageState.items));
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
  List<String>? _filterIds;
  String? _filterType;
  String? _filterValue;
  String? _sortOrder;
  int _loadGeneration = 0;

  Future<void> loadInitial({
    bool forceRefresh = false,
    List<String>? filterIds,
    String? filterType,
    String? filterValue,
    String? sortOrder,
  }) async {
    final generation = ++_loadGeneration;
    final filterChanged = (_filterIds == null) != (filterIds == null) ||
        (filterIds != null &&
            (_filterType != filterType ||
                _filterValue != filterValue ||
                _sortOrder != sortOrder));
    _filterIds = filterIds;
    _filterType = filterIds == null ? null : filterType;
    _filterValue = filterIds == null ? null : filterValue;
    _sortOrder = filterIds == null ? null : sortOrder;
    state = state.copyWith(
      items: filterChanged ? const [] : state.items,
      page: filterChanged ? -1 : state.page,
      hasMore: filterChanged ? true : state.hasMore,
      isLoading: true,
      clearError: true,
      isFromCache: filterChanged ? false : state.isFromCache,
    );
    try {
      final result = await _fetchPage(0, forceRefresh: forceRefresh);
      if (generation != _loadGeneration) return;
      state = ProductsPageState(
        items: result.items,
        page: 0,
        hasMore: result.hasMore,
        isLoading: false,
        isFromCache: result.isFromCache,
      );
    } catch (e) {
      if (generation != _loadGeneration) return;
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.isLoadingMore || state.isLoading) return;
    final generation = _loadGeneration;
    state = state.copyWith(isLoadingMore: true, clearError: true);
    final nextPage = state.page + 1;
    try {
      final result = await _fetchPage(nextPage);
      if (generation != _loadGeneration) return;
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
      if (generation != _loadGeneration) return;
      state = state.copyWith(isLoadingMore: false, error: e.toString());
    }
  }

  Future<void> refresh({bool forceRefresh = true}) => loadInitial(
        forceRefresh: forceRefresh,
        filterIds: _filterIds,
        filterType: _filterType,
        filterValue: _filterValue,
        sortOrder: _sortOrder,
      );

  Future<PaginatedResult<ProductModel>> _fetchPage(
    int page, {
    bool forceRefresh = false,
  }) {
    final filterIds = _filterIds;
    if (filterIds == null) {
      return _service.fetchProductsPage(
        page: page,
        pageSize: pageSize,
        forceRefresh: forceRefresh,
      );
    }

    return _service.fetchFilteredProductsPage(
      itemIds: filterIds,
      filterType: _filterType!,
      filterValue: _filterValue,
      sortOrder: _sortOrder!,
      page: page,
      pageSize: pageSize,
      forceRefresh: forceRefresh,
    );
  }
}

final productsPaginationProvider =
    StateNotifierProvider<ProductsPaginationController, ProductsPageState>(
  (ref) => ProductsPaginationController(ref.watch(productServiceProvider)),
);
