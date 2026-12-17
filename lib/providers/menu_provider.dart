import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/errors/error_handler.dart';
import '../core/store/menu_screen_cache.dart';
import '../models/category_model.dart';
import '../models/menu_item_model.dart';
import '../services/category_service.dart';
import '../services/menu_service.dart';

class MenuProvider extends ChangeNotifier {
  MenuProvider(
    this._service, {
    CategoryService? categoryService,
    MenuScreenCache? menuScreenCache,
    this.menuScreenCacheMaxAge = const Duration(minutes: 10),
  })  : _categoryService = categoryService ?? CategoryService(),
        _menuScreenCache = menuScreenCache ?? MenuScreenCache();

  final MenuService _service;
  final CategoryService _categoryService;
  final MenuScreenCache _menuScreenCache;
  final Duration menuScreenCacheMaxAge;

  List<MenuItemModel> _items = [];
  List<MenuItemModel> _menuScreenItems = [];
  final Map<MenuItemType, List<MenuItemModel>> _menuScreenItemsByType = {
    MenuItemType.main: [],
    MenuItemType.side: [],
  };
  final Map<MenuItemType, MenuItemPageCursor?> _menuScreenCursors = {
    MenuItemType.main: null,
    MenuItemType.side: null,
  };
  final Map<MenuItemType, bool> _menuScreenHasMoreByType = {
    MenuItemType.main: false,
    MenuItemType.side: false,
  };
  List<CategoryModel> _categoryList = [];
  StreamSubscription<List<MenuItemModel>>? _itemsSubscription;
  StreamSubscription<List<CategoryModel>>? _categoriesSubscription;
  bool _hasItemsSnapshot = false;
  bool _hasCategoriesSnapshot = false;
  bool _hasMenuScreenSnapshot = false;
  bool _menuScreenCacheRestored = false;
  bool _disposed = false;
  int _menuScreenRequestId = 0;
  MenuItemPageCursor? _menuScreenCursor;
  DateTime? menuScreenLastSyncedAt;
  Future<void>? _menuScreenLoadFuture;
  String? _itemsError;
  String? _categoriesError;

  bool isLoading = false;
  String? errorMessage;
  bool menuScreenIsLoading = false;
  bool menuScreenIsLoadingMore = false;
  bool menuScreenIsRefreshing = false;
  bool menuScreenHasMore = false;
  int menuScreenTotalItems = 0;
  int menuScreenAvailableItems = 0;
  String? menuScreenError;

  String selectedCategory = 'All';
  String searchQuery = '';
  MenuItemType selectedMenuItemType = MenuItemType.main;

  List<MenuItemModel> get items => List.unmodifiable(_items);
  List<MenuItemModel> get menuScreenItems =>
      List.unmodifiable(_menuScreenItems);

  void setMenuItemType(MenuItemType itemType) {
    if (selectedMenuItemType == itemType) return;
    selectedMenuItemType = itemType;
    _menuScreenItems =
        List<MenuItemModel>.from(_menuScreenItemsByType[itemType]!);
    _menuScreenCursor = _menuScreenCursors[itemType];
    menuScreenHasMore = _menuScreenHasMoreByType[itemType] ?? false;
    notifyListeners();
    unawaited(refreshMenuScreen(keepDepth: _menuScreenItems.isNotEmpty));
  }

  /// Categories as fetched from the `menu_categories` collection, each
  /// carrying its own (optional) subcategories. No hardcoded category.
  List<CategoryModel> get categoryList => List.unmodifiable(_categoryList);

  List<String> get categories =>
      ['All', ..._categoryList.map((category) => category.name)];

  List<MenuItemModel> get filteredItems {
    return _filterItems(_items);
  }

  List<MenuItemModel> get filteredMenuScreenItems {
    return _filterItems(_menuScreenItems);
  }

  List<MenuItemModel> _filterItems(List<MenuItemModel> source) {
    final query = searchQuery.trim().toLowerCase();

    return source.where((item) {
      final matchesMenuItemType = item.itemType == selectedMenuItemType;
      final matchesCategory = selectedCategory == 'All' ||
          item.primaryCategoryId == _categoryId(selectedCategory);

      final matchesSearch = query.isEmpty ||
          <String>[
            item.name,
            item.category,
            _categoryNameFor(item),
            item.subCategory,
            _subcategoryNameFor(item),
            item.dietaryType.name,
            _dietaryLabel(item.dietaryType),
          ].any((value) => value.toLowerCase().contains(query));

      return matchesMenuItemType && matchesCategory && matchesSearch;
    }).toList();
  }

  String _categoryNameFor(MenuItemModel item) {
    for (final category in _categoryList) {
      if (category.id == item.primaryCategoryId) return category.name;
    }
    return '';
  }

  String _subcategoryNameFor(MenuItemModel item) {
    for (final category in _categoryList) {
      if (category.id != item.primaryCategoryId) continue;
      for (final subcategory in category.subcategories) {
        if (subcategory.id == item.subCategoryId) return subcategory.name;
      }
      break;
    }
    return '';
  }

  String _dietaryLabel(DietaryType type) {
    return switch (type) {
      DietaryType.veg => 'Veg',
      DietaryType.nonVeg => 'Non-Veg',
      DietaryType.egg => 'Contains Egg',
    };
  }

  /// Starts the full menu and category listeners for screens that need all
  /// menu items. Calling this again after navigation is harmless.
  Future<void> load() {
    if (_itemsSubscription != null && _categoriesSubscription != null) {
      return Future<void>.value();
    }

    if (_itemsSubscription == null) _itemsError = null;
    if (_categoriesSubscription == null) _categoriesError = null;
    errorMessage = _itemsError ?? _categoriesError;
    isLoading =
        errorMessage == null && (!_hasItemsSnapshot || !_hasCategoriesSnapshot);
    notifyListeners();

    if (_itemsSubscription == null) {
      _startItemsListener();
    }

    if (_categoriesSubscription == null) {
      _startCategoriesListener();
    }

    return Future<void>.value();
  }

  /// Loads cached and paginated menu data for the menu screen only.
  Future<void> loadMenuScreen({bool forceRefresh = false}) {
    if (_categoriesSubscription == null) {
      _categoriesError = null;
      _startCategoriesListener();
    }
    if (forceRefresh && _itemsError == null) {
      errorMessage = _categoriesError;
    }
    final existingLoad = _menuScreenLoadFuture;
    if (existingLoad != null) return existingLoad;
    final load = _loadMenuScreen(forceRefresh: forceRefresh);
    _menuScreenLoadFuture = load;
    return load.whenComplete(() {
      if (identical(_menuScreenLoadFuture, load)) {
        _menuScreenLoadFuture = null;
      }
    });
  }

  Future<void> _loadMenuScreen({required bool forceRefresh}) async {
    await _restoreMenuScreenCache();
    if (_disposed) return;

    final age = menuScreenLastSyncedAt == null
        ? null
        : DateTime.now().difference(menuScreenLastSyncedAt!);
    final isStale = age == null || age > menuScreenCacheMaxAge;
    if (forceRefresh || !_hasMenuScreenSnapshot || isStale) {
      await refreshMenuScreen(keepDepth: _menuScreenItems.isNotEmpty);
    }
  }

  Future<void> _restoreMenuScreenCache() async {
    if (_menuScreenCacheRestored) return;
    _menuScreenCacheRestored = true;
    final cached = await _menuScreenCache.read();
    if (_disposed || cached == null) return;

    final cachedItems = cached['items'];
    final sections = cached['sections'];
    if (sections is Map) {
      for (final type in MenuItemType.values) {
        final section = sections[type.name];
        if (section is! Map) continue;
        final items = <MenuItemModel>[];
        for (final entry
            in section['items'] is List ? section['items'] as List : const []) {
          if (entry is Map) {
            items.add(
              MenuItemModel.fromJson(Map<String, dynamic>.from(entry)),
            );
          }
        }
        final rawCursor = section['cursor'];
        _menuScreenItemsByType[type] = items;
        _menuScreenCursors[type] = rawCursor is Map
            ? MenuItemPageCursor.fromJson(Map<String, dynamic>.from(rawCursor))
            : null;
        _menuScreenHasMoreByType[type] =
            section['has_more'] == true && _menuScreenCursors[type] != null;
      }
    } else if (cachedItems is List) {
      final items = <MenuItemModel>[];
      for (final entry in cachedItems) {
        if (entry is Map) {
          items.add(
            MenuItemModel.fromJson(Map<String, dynamic>.from(entry)),
          );
        }
      }
      final mainItems =
          items.where((item) => item.itemType == MenuItemType.main).toList();
      final sideItems =
          items.where((item) => item.itemType == MenuItemType.side).toList();
      _menuScreenItemsByType[MenuItemType.main] = mainItems;
      _menuScreenItemsByType[MenuItemType.side] = sideItems;
      final rawCursor = cached['cursor'];
      final cursor = rawCursor is Map
          ? MenuItemPageCursor.fromJson(Map<String, dynamic>.from(rawCursor))
          : null;
      _menuScreenCursors[selectedMenuItemType] = cursor;
      _menuScreenHasMoreByType[selectedMenuItemType] =
          cached['has_more'] == true && cursor != null;
    }
    _menuScreenItems =
        List<MenuItemModel>.from(_menuScreenItemsByType[selectedMenuItemType]!);
    _menuScreenCursor = _menuScreenCursors[selectedMenuItemType];
    menuScreenHasMore = _menuScreenHasMoreByType[selectedMenuItemType] ?? false;
    menuScreenTotalItems = int.tryParse('${cached['total_items']}') ?? 0;
    menuScreenAvailableItems =
        int.tryParse('${cached['available_items']}') ?? 0;
    menuScreenLastSyncedAt =
        DateTime.tryParse(cached['saved_at']?.toString() ?? '');
    _hasMenuScreenSnapshot = true;
    menuScreenError = null;
    notifyListeners();
  }

  Future<void> refreshMenuScreen({bool keepDepth = true}) async {
    if (_disposed || menuScreenIsRefreshing) return;
    final requestId = ++_menuScreenRequestId;
    final targetCount = keepDepth && _menuScreenItems.isNotEmpty
        ? _menuScreenItems.length
        : MenuService.menuItemsPageSize;
    menuScreenError = null;
    menuScreenIsLoading = _menuScreenItems.isEmpty;
    menuScreenIsLoadingMore = false;
    menuScreenIsRefreshing = true;
    notifyListeners();

    final refreshedItems = <MenuItemModel>[];
    MenuItemPageCursor? cursor;
    var hasMore = false;
    try {
      do {
        final page = await _service.fetchMenuItemsPage(
          cursor: cursor,
          itemType: selectedMenuItemType,
        );
        if (_disposed || requestId != _menuScreenRequestId) return;
        refreshedItems.addAll(page.items);
        cursor = page.cursor;
        hasMore = page.hasMore;
        if (page.items.isEmpty) break;
      } while (refreshedItems.length < targetCount && hasMore);

      try {
        final counts = await _service.fetchMenuItemCounts(
          itemType: selectedMenuItemType,
        );
        if (_disposed || requestId != _menuScreenRequestId) return;
        menuScreenTotalItems = counts.total;
        menuScreenAvailableItems =
            counts.available.clamp(0, counts.total).toInt();
      } catch (error, stackTrace) {
        _log('Fetching menu item counts failed', error, stackTrace);
      }

      _menuScreenItems = refreshedItems;
      _menuScreenItemsByType[selectedMenuItemType] =
          List<MenuItemModel>.from(refreshedItems);
      _menuScreenCursor = cursor;
      _menuScreenCursors[selectedMenuItemType] = cursor;
      menuScreenHasMore = hasMore;
      _menuScreenHasMoreByType[selectedMenuItemType] = hasMore;
      menuScreenLastSyncedAt = DateTime.now();
      _hasMenuScreenSnapshot = true;
      await _persistMenuScreenCache();
    } catch (error, stackTrace) {
      _log('Refreshing paginated menu items failed', error, stackTrace);
      if (_menuScreenItems.isEmpty) {
        menuScreenError = 'Unable to load menu items.';
      } else {
        menuScreenError = 'Could not refresh menu items. Showing saved data.';
      }
    } finally {
      if (!_disposed && requestId == _menuScreenRequestId) {
        menuScreenIsLoading = false;
        menuScreenIsRefreshing = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMoreMenuScreenItems() async {
    final cursor = _menuScreenCursor;
    if (_disposed ||
        !menuScreenHasMore ||
        menuScreenIsLoading ||
        menuScreenIsRefreshing ||
        menuScreenIsLoadingMore ||
        cursor == null) {
      return;
    }

    final requestId = _menuScreenRequestId;
    menuScreenIsLoadingMore = true;
    menuScreenError = null;
    notifyListeners();
    try {
      final page = await _service.fetchMenuItemsPage(
        cursor: cursor,
        itemType: selectedMenuItemType,
      );
      if (_disposed || requestId != _menuScreenRequestId) return;

      final knownIds = _menuScreenItems.map((item) => item.id).toSet();
      _menuScreenItems = [
        ..._menuScreenItems,
        ...page.items.where((item) => knownIds.add(item.id)),
      ];
      _menuScreenItemsByType[selectedMenuItemType] =
          List<MenuItemModel>.from(_menuScreenItems);
      _menuScreenCursor = page.cursor;
      _menuScreenCursors[selectedMenuItemType] = page.cursor;
      menuScreenHasMore = page.hasMore;
      _menuScreenHasMoreByType[selectedMenuItemType] = page.hasMore;
      menuScreenLastSyncedAt = DateTime.now();
      await _persistMenuScreenCache();
    } catch (error, stackTrace) {
      _log('Loading another menu page failed', error, stackTrace);
      menuScreenError =
          'Could not load more menu items. Check your connection.';
    } finally {
      if (!_disposed && requestId == _menuScreenRequestId) {
        menuScreenIsLoadingMore = false;
        notifyListeners();
      }
    }
  }

  Future<void> _persistMenuScreenCache() {
    return _menuScreenCache.write({
      'items': _menuScreenItems
          .map((item) => {...item.toJson(), 'id': item.id})
          .toList(growable: false),
      'sections': {
        for (final type in MenuItemType.values)
          type.name: {
            'items': _menuScreenItemsByType[type]!
                .map((item) => {...item.toJson(), 'id': item.id})
                .toList(growable: false),
            'cursor': _menuScreenCursors[type]?.toJson(),
            'has_more': _menuScreenHasMoreByType[type] ?? false,
          },
      },
      'cursor': _menuScreenCursor?.toJson(),
      'has_more': menuScreenHasMore,
      'total_items': menuScreenTotalItems,
      'available_items': menuScreenAvailableItems,
      'saved_at': menuScreenLastSyncedAt?.toIso8601String(),
    });
  }

  void _startItemsListener() {
    late final StreamSubscription<List<MenuItemModel>> subscription;
    subscription = _service.streamMenuItems().listen(
      _applyItemsSnapshot,
      onError: (Object error, StackTrace stackTrace) {
        _log('Menu item stream failed', error, stackTrace);
        if (identical(_itemsSubscription, subscription)) {
          _itemsSubscription = null;
        }
        unawaited(subscription.cancel());
        _setStreamError(
          'Unable to receive live menu item updates.',
          isItems: true,
        );
      },
      onDone: () {
        if (identical(_itemsSubscription, subscription)) {
          _itemsSubscription = null;
          _setStreamError(
            'Live menu item updates have stopped.',
            isItems: true,
          );
        }
      },
    );
    _itemsSubscription = subscription;
  }

  void _startCategoriesListener() {
    late final StreamSubscription<List<CategoryModel>> subscription;
    subscription = _categoryService.streamCategories().listen(
      _applyCategoriesSnapshot,
      onError: (Object error, StackTrace stackTrace) {
        _log('Menu category stream failed', error, stackTrace);
        if (identical(_categoriesSubscription, subscription)) {
          _categoriesSubscription = null;
        }
        unawaited(subscription.cancel());
        _setStreamError(
          'Unable to receive live menu category updates.',
          isItems: false,
        );
      },
      onDone: () {
        if (identical(_categoriesSubscription, subscription)) {
          _categoriesSubscription = null;
          _setStreamError(
            'Live menu category updates have stopped.',
            isItems: false,
          );
        }
      },
    );
    _categoriesSubscription = subscription;
  }

  void _applyItemsSnapshot(List<MenuItemModel> snapshot) {
    final previousError = _itemsError;
    final previousById = {for (final item in _items) item.id: item};
    final List<MenuItemModel> updatedItems =
        snapshot.map<MenuItemModel>((item) {
      final previous = previousById[item.id];
      return previous != null && _sameMenuItem(previous, item)
          ? previous
          : item;
    }).toList(growable: false);

    final unchanged = _hasItemsSnapshot &&
        updatedItems.length == _items.length &&
        List.generate(
          updatedItems.length,
          (index) => identical(updatedItems[index], _items[index]),
        ).every((same) => same);
    _hasItemsSnapshot = true;
    _itemsError = null;
    if (unchanged) {
      if (previousError != null) _refreshLoadingState();
      return;
    }

    _items = updatedItems;
    _refreshLoadingState();
  }

  void _applyCategoriesSnapshot(List<CategoryModel> snapshot) {
    final previousError = _categoriesError;
    final previousById = {for (final item in _categoryList) item.id: item};
    final List<CategoryModel> updatedCategories =
        snapshot.map<CategoryModel>((category) {
      final previous = previousById[category.id];
      return previous != null && _sameCategory(previous, category)
          ? previous
          : category;
    }).toList(growable: false);
    final unchanged = _hasCategoriesSnapshot &&
        updatedCategories.length == _categoryList.length &&
        List.generate(
          updatedCategories.length,
          (index) => identical(updatedCategories[index], _categoryList[index]),
        ).every((same) => same);

    _hasCategoriesSnapshot = true;
    _categoriesError = null;
    if (unchanged) {
      if (previousError != null) _refreshLoadingState();
      return;
    }

    _categoryList = updatedCategories;
    if (selectedCategory != 'All' &&
        !_categoryList.any((category) => category.name == selectedCategory)) {
      selectedCategory = 'All';
    }
    _refreshLoadingState();
  }

  void _refreshLoadingState() {
    errorMessage = _itemsError ?? _categoriesError;
    isLoading = _itemsSubscription != null &&
        errorMessage == null &&
        (!_hasItemsSnapshot || !_hasCategoriesSnapshot);
    notifyListeners();
  }

  void _setStreamError(String message, {required bool isItems}) {
    if (isItems) {
      _itemsError = message;
    } else {
      _categoriesError = message;
    }
    isLoading = false;
    errorMessage = _itemsError ?? _categoriesError;
    notifyListeners();
  }

  void _log(String message, Object error, StackTrace stackTrace) {
    if (kDebugMode) debugPrint('[MenuProvider] $message: $error\n$stackTrace');
  }

  bool _sameMenuItem(MenuItemModel first, MenuItemModel second) {
    if (first.id != second.id ||
        first.name != second.name ||
        first.description != second.description ||
        first.image != second.image ||
        !listEquals(first.images, second.images) ||
        first.isAvailable != second.isAvailable ||
        first.showOnMobileApp != second.showOnMobileApp ||
        first.isFeatured != second.isFeatured ||
        first.sortOrder != second.sortOrder ||
        first.dietaryType != second.dietaryType ||
        first.preparationId != second.preparationId ||
        first.preparation != second.preparation ||
        first.primaryCategoryId != second.primaryCategoryId ||
        first.category != second.category ||
        first.subCategoryId != second.subCategoryId ||
        first.subCategory != second.subCategory ||
        first.regionalityId != second.regionalityId ||
        first.regionality != second.regionality ||
        first.itemType != second.itemType ||
        !listEquals(first.servedWithTargets, second.servedWithTargets) ||
        first.servedWithCategoryId != second.servedWithCategoryId ||
        first.servedWithCategory != second.servedWithCategory ||
        first.servedWithSubcategoryId != second.servedWithSubcategoryId ||
        first.servedWithSubcategory != second.servedWithSubcategory ||
        first.servedWithItemId != second.servedWithItemId ||
        first.servedWithItem != second.servedWithItem ||
        first.price != second.price ||
        first.createdAt != second.createdAt ||
        first.updatedAt != second.updatedAt ||
        !listEquals(first.tags, second.tags) ||
        !listEquals(first.ingredients, second.ingredients) ||
        first.sizes.length != second.sizes.length) {
      return false;
    }

    for (var index = 0; index < first.sizes.length; index++) {
      if (first.sizes[index].name != second.sizes[index].name ||
          first.sizes[index].price != second.sizes[index].price) {
        return false;
      }
    }
    return true;
  }

  bool _sameCategory(CategoryModel first, CategoryModel second) {
    if (first.id != second.id ||
        first.name != second.name ||
        first.menuType != second.menuType ||
        first.subcategories.length != second.subcategories.length) {
      return false;
    }

    for (var index = 0; index < first.subcategories.length; index++) {
      final firstSubcategory = first.subcategories[index];
      final secondSubcategory = second.subcategories[index];
      if (firstSubcategory.id != secondSubcategory.id ||
          firstSubcategory.name != secondSubcategory.name) {
        return false;
      }
    }
    return true;
  }

  /// Refreshes just the category list (e.g. after creating one elsewhere)
  /// without re-fetching every menu item.
  Future<void> loadCategories() => load();

  Future<MenuItemModel> getItemById(String id) {
    return _service.fetchItemById(id);
  }

  List<String> subCategoriesFor(String category) {
    final match = _categoryList.where((item) => item.name == category);
    if (match.isEmpty) return [];
    return match.first.subcategories.map((sub) => sub.name).toList();
  }

  String _categoryId(String category) {
    final match = _categoryList.where((item) => item.name == category);
    return match.isEmpty ? category : match.first.id;
  }

  void setCategory(String category) {
    selectedCategory = category;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    searchQuery = query;
    notifyListeners();
  }

  Future<bool> saveItem(
    MenuItemModel item, {
    bool createNew = false,
  }) async {
    return _persistItem(() async {
      await _service.saveItem(item, createNew: createNew);
    });
  }

  Future<bool> copyItem(MenuItemModel item) async {
    return _persistItem(() async {
      await _service.createItem(item, useGeneratedId: true);
    });
  }

  Future<bool> _persistItem(Future<void> Function() persist) async {
    errorMessage = null;
    notifyListeners();

    try {
      await persist();
      return true;
    } catch (error, stackTrace) {
      errorMessage = ErrorHandler.handle(
        error,
        stackTrace: stackTrace,
        context: 'MenuProvider',
        operation: 'saveItem',
      ).message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> toggleAvailability(MenuItemModel item) async {
    errorMessage = null;
    try {
      await _service.toggleAvailability(item.id, !item.available);
      final index =
          _menuScreenItems.indexWhere((loaded) => loaded.id == item.id);
      if (index >= 0) {
        _menuScreenItems[index] = item.copyWith(available: !item.available);
        menuScreenAvailableItems =
            (menuScreenAvailableItems + (item.available ? -1 : 1))
                .clamp(0, menuScreenTotalItems)
                .toInt();
        await _persistMenuScreenCache();
        notifyListeners();
      }
      return true;
    } catch (error, stackTrace) {
      _log('Updating menu item availability failed', error, stackTrace);
      errorMessage = 'Failed to update availability.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteItem(String id) async {
    errorMessage = null;
    try {
      await _service.deleteItem(id);
      final deletedIndex = _menuScreenItems.indexWhere((item) => item.id == id);
      if (deletedIndex >= 0) {
        final deletedItem = _menuScreenItems[deletedIndex];
        _menuScreenItems.removeWhere((item) => item.id == id);
        menuScreenTotalItems =
            (menuScreenTotalItems - 1).clamp(0, menuScreenTotalItems).toInt();
        if (deletedItem.available) {
          menuScreenAvailableItems = (menuScreenAvailableItems - 1)
              .clamp(0, menuScreenAvailableItems)
              .toInt();
        }
        notifyListeners();
        await _persistMenuScreenCache();
        await refreshMenuScreen();
      }
      return true;
    } catch (error, stackTrace) {
      _log('Deleting menu item failed', error, stackTrace);
      errorMessage = 'Failed to delete menu item.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateDisplaySettings({
    required MenuItemModel item,
    required bool showOnMobileApp,
    required bool featuredItem,
  }) async {
    errorMessage = null;
    try {
      await _service.updateDisplaySettings(
        id: item.id,
        showOnMobileApp: showOnMobileApp,
        featuredItem: featuredItem,
      );
      return true;
    } catch (error, stackTrace) {
      _log('Updating menu item display settings failed', error, stackTrace);
      errorMessage = 'Failed to update display settings.';
      notifyListeners();
      return false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _menuScreenRequestId++;
    final itemsSubscription = _itemsSubscription;
    final categoriesSubscription = _categoriesSubscription;
    _itemsSubscription = null;
    _categoriesSubscription = null;
    if (itemsSubscription != null) unawaited(itemsSubscription.cancel());
    if (categoriesSubscription != null) {
      unawaited(categoriesSubscription.cancel());
    }
    super.dispose();
  }
}

/// Riverpod provider wrapping [MenuProvider].
final menuProvider = ChangeNotifierProvider<MenuProvider>(
  (ref) => MenuProvider(MenuService()),
);
