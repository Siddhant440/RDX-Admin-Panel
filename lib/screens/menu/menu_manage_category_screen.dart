import 'dart:async';

import 'package:flutter/material.dart';
import 'package:rdx_admin/widgets/dialogs/category_dialog.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_table.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/responsive_size.dart';
import '../../core/store/menu_category_cache.dart';
import '../../models/category_model.dart';
import '../../models/category_page.dart';
import '../../models/preparation_model.dart';
import '../../models/regionality_model.dart';
import '../../models/tag_model.dart';
import '../../services/category_service.dart';
import '../../services/preparation_service.dart';
import '../../services/regionality_service.dart';
import '../../services/tag_service.dart';
import '../../widgets/dialogs/rdx_delete_dialog.dart';
import '../../widgets/reusable_widgets/rdx_header.dart';
import '../../widgets/buttons/rdx_action_button.dart';
import '../../widgets/buttons/rdx_header_action_button.dart';
import '../../widgets/reusable_widgets/loading_indicator.dart';

enum _CategorySection { category, preparation, regionality, tag }

/// "View all" screen for managing Category, Preparation Style,
/// Regionality, and Tag entries in one place. Editing reuses the same
/// dialog used to create each entry; deleting shows [RdxDeleteDialog].
///
/// Every create/edit/delete on THIS screen is immediate — unlike the
/// dropdown "+" on [CreateMenuScreen], where Regionality and Preparation
/// are deferred until the menu item form itself is saved. Here, all four
/// category types are standalone entities managed independently of any
/// menu item, so they persist to Firestore right away.
///
/// Tables keep the same layout at every screen size and scroll horizontally
/// when their minimum column widths exceed the available space.
class MenuManageCategoryScreen extends StatefulWidget {
  const MenuManageCategoryScreen({
    super.key,
    this.categoryService,
    this.preparationService,
    this.regionalityService,
    this.tagService,
    this.cache,
  });

  final CategoryService? categoryService;
  final PreparationService? preparationService;
  final RegionalityService? regionalityService;
  final TagService? tagService;
  final MenuCategoryCache? cache;

  @override
  State<MenuManageCategoryScreen> createState() =>
      _MenuManageCategoryScreenState();
}

class _MenuManageCategoryScreenState extends State<MenuManageCategoryScreen> {
  static const int _pageSize = 10;

  late final _categoryService = widget.categoryService ?? CategoryService();
  late final _preparationService =
      widget.preparationService ?? PreparationService();
  late final _regionalityService =
      widget.regionalityService ?? RegionalityService();
  late final _tagService = widget.tagService ?? TagService();
  late final _cache = widget.cache ?? MenuCategoryCache();

  _CategorySection _section = _CategorySection.category;
  bool _loading = true;
  bool _hasLoadedCache = false;
  String? _error;
  final Map<String, String> _streamErrors = {};

  List<CategoryModel> _categories = [];
  List<PreparationModel> _preparations = [];
  List<RegionalityModel> _regionalities = [];
  List<TagModel> _tags = [];
  final Map<String, int> _visibleCounts = {};
  final _preparationPage = _NamedPageState<PreparationModel>();
  final _regionalityPage = _NamedPageState<RegionalityModel>();
  final _tagPage = _NamedPageState<TagModel>();
  final Map<MenuCategoryType, _CategoryPageState> _categoryPages = {
    for (final type in MenuCategoryType.values) type: _CategoryPageState(),
  };
  final Map<MenuCategoryType, int> _categoryCounts = {};
  int _loadGeneration = 0;
  final Map<MenuCategoryType, StreamSubscription<CategoryPage>>
      _categorySubscriptions = {};
  StreamSubscription<MenuManagePage<PreparationModel>>?
      _preparationsSubscription;
  StreamSubscription<MenuManagePage<RegionalityModel>>?
      _regionalitiesSubscription;
  StreamSubscription<MenuManagePage<TagModel>>? _tagsSubscription;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    final generation = ++_loadGeneration;
    final subscriptions = [
      ..._categorySubscriptions.values,
      _preparationsSubscription,
      _regionalitiesSubscription,
      _tagsSubscription,
    ];
    _categorySubscriptions.clear();
    _preparationsSubscription = null;
    _regionalitiesSubscription = null;
    _tagsSubscription = null;

    setState(() {
      _loading = true;
      _error = null;
      _streamErrors.clear();
    });
    for (final subscription in subscriptions) {
      if (subscription != null) await subscription.cancel();
    }
    if (!mounted || generation != _loadGeneration) return;

    final cached = await _cache.read();
    if (!mounted || generation != _loadGeneration) return;
    if (cached != null) {
      setState(() {
        _hasLoadedCache = true;
        _restoreCategoryPages(cached);
        _preparations = _sortedByName(
          _decodeList(
            cached['preparations'],
            (map) => PreparationModel(
              id: '${map['id'] ?? ''}',
              name: '${map['name'] ?? ''}',
            ),
          ),
          (preparation) => preparation.name,
        );
        _restoreNamedPage(
          cached,
          'preparation_page',
          _preparationPage,
          _preparations,
          (map) => PreparationModel(
            id: '${map['id'] ?? ''}',
            name: '${map['name'] ?? ''}',
          ),
        );
        _regionalities = _sortedByName(
          _decodeList(
            cached['regionalities'],
            (map) => RegionalityModel(
              id: '${map['id'] ?? ''}',
              name: '${map['name'] ?? ''}',
            ),
          ),
          (regionality) => regionality.name,
        );
        _restoreNamedPage(
          cached,
          'regionality_page',
          _regionalityPage,
          _regionalities,
          (map) => RegionalityModel(
            id: '${map['id'] ?? ''}',
            name: '${map['name'] ?? ''}',
          ),
        );
        _tags = _sortedByName(
          _decodeList(
            cached['tags'],
            (map) => TagModel(
              id: '${map['id'] ?? ''}',
              name: '${map['name'] ?? ''}',
            ),
          ),
          (tag) => tag.name,
        );
        _restoreNamedPage(
          cached,
          'tag_page',
          _tagPage,
          _tags,
          (map) => TagModel(
            id: '${map['id'] ?? ''}',
            name: '${map['name'] ?? ''}',
          ),
        );
        final counts = cached['visible_counts'];
        if (counts is Map) {
          for (final entry in counts.entries) {
            final count = int.tryParse('${entry.value}');
            if (count != null && count > 0) {
              _visibleCounts['${entry.key}'] = count;
            }
          }
        }
        _loading = false;
      });
    }

    for (final type in MenuCategoryType.values) {
      _listenCategoryPage(type, generation);
    }
    unawaited(_refreshCategoryCounts(generation));

    late final StreamSubscription<MenuManagePage<PreparationModel>>
        preparationsSubscription;
    preparationsSubscription =
        _preparationService.streamPreparationPage().listen(
      (page) {
        if (!mounted ||
            !identical(_preparationsSubscription, preparationsSubscription)) {
          return;
        }
        setState(() {
          _applyNamedFirstPage(
            _preparationPage,
            page,
            (items) =>
                _preparations = _sortedByName(items, (item) => item.name),
          );
          _streamErrors.remove('preparation styles');
          _refreshStreamError();
          _loading = false;
        });
        unawaited(_persistCache());
      },
      onError: (Object error, StackTrace stackTrace) {
        _handleStreamError(
          preparationsSubscription,
          _preparationsSubscription,
          'preparation styles',
          error,
          stackTrace,
        );
      },
    );
    _preparationsSubscription = preparationsSubscription;

    late final StreamSubscription<MenuManagePage<RegionalityModel>>
        regionalitiesSubscription;
    regionalitiesSubscription =
        _regionalityService.streamRegionalityPage().listen(
      (page) {
        if (!mounted ||
            !identical(_regionalitiesSubscription, regionalitiesSubscription)) {
          return;
        }
        setState(() {
          _applyNamedFirstPage(
            _regionalityPage,
            page,
            (items) =>
                _regionalities = _sortedByName(items, (item) => item.name),
          );
          _streamErrors.remove('regionalities');
          _refreshStreamError();
          _loading = false;
        });
        unawaited(_persistCache());
      },
      onError: (Object error, StackTrace stackTrace) {
        _handleStreamError(
          regionalitiesSubscription,
          _regionalitiesSubscription,
          'regionalities',
          error,
          stackTrace,
        );
      },
    );
    _regionalitiesSubscription = regionalitiesSubscription;

    late final StreamSubscription<MenuManagePage<TagModel>> tagsSubscription;
    tagsSubscription = _tagService.streamTagPage().listen(
      (page) {
        if (!mounted || !identical(_tagsSubscription, tagsSubscription)) {
          return;
        }
        setState(() {
          _applyNamedFirstPage(
            _tagPage,
            page,
            (items) => _tags = _sortedByName(items, (item) => item.name),
          );
          _streamErrors.remove('tags');
          _refreshStreamError();
          _loading = false;
        });
        unawaited(_persistCache());
      },
      onError: (Object error, StackTrace stackTrace) {
        _handleStreamError(
          tagsSubscription,
          _tagsSubscription,
          'tags',
          error,
          stackTrace,
        );
      },
    );
    _tagsSubscription = tagsSubscription;
  }

  void _handleStreamError(
    StreamSubscription<dynamic> subscription,
    StreamSubscription<dynamic>? activeSubscription,
    String collectionName,
    Object error,
    StackTrace stackTrace,
  ) {
    debugPrint(
      'MenuManageCategoryScreen $collectionName stream failed: '
      '$error\n$stackTrace',
    );
    if (!mounted || !identical(activeSubscription, subscription)) return;
    setState(() {
      _loading = false;
      _streamErrors[collectionName] =
          'Failed to receive live $collectionName updates.';
      _refreshStreamError();
    });
  }

  void _refreshStreamError() {
    _error = _streamErrors.values.isEmpty ? null : _streamErrors.values.first;
  }

  List<T> _decodeList<T>(
    dynamic value,
    T Function(Map<String, dynamic>) decode,
  ) {
    if (value is! List) return [];
    return value
        .whereType<Map>()
        .map((item) => decode(Map<String, dynamic>.from(item)))
        .toList();
  }

  void _restoreNamedPage<T>(
    Map<String, dynamic> cached,
    String key,
    _NamedPageState<T> state,
    List<T> oldItems,
    T Function(Map<String, dynamic>) decode,
  ) {
    final saved = cached[key];
    final items = saved is Map
        ? _decodeList(saved['items'], decode)
        : oldItems.take(_pageSize).toList();
    state
      ..items = _sortedByName(items, (item) {
        if (item is PreparationModel) return item.name;
        if (item is RegionalityModel) return item.name;
        if (item is TagModel) return item.name;
        return '';
      })
      ..cursor = saved is Map && saved['cursor'] is Map
          ? MenuManagePageCursor.fromJson(
              Map<String, dynamic>.from(saved['cursor'] as Map),
            )
          : items.isEmpty
              ? null
              : MenuManagePageCursor(
                  name: _namedName(items.last),
                  id: _namedId(items.last),
                )
      ..hasMore = saved is Map
          ? saved['has_more'] == true
          : oldItems.length > items.length;
  }

  void _applyNamedFirstPage<T>(
    _NamedPageState<T> state,
    MenuManagePage<T> page,
    void Function(List<T>) apply,
  ) {
    final firstIds = page.items.map(_namedId).toSet();
    final older = state.items
        .where((item) => !firstIds.contains(_namedId(item)))
        .toList();
    final items = _sortedByName(
      [...page.items, ...older],
      _namedName,
    );
    state
      ..items = items
      ..cursor = items.isEmpty ? page.cursor : _namedCursor(items.last)
      ..hasMore = page.hasMore;
    apply(items);
  }

  String _namedName<T>(T item) {
    if (item is PreparationModel) return item.name;
    if (item is RegionalityModel) return item.name;
    if (item is TagModel) return item.name;
    return '';
  }

  String _namedId<T>(T item) {
    if (item is PreparationModel) return item.id;
    if (item is RegionalityModel) return item.id;
    if (item is TagModel) return item.id;
    return '';
  }

  MenuManagePageCursor _namedCursor<T>(T item) =>
      MenuManagePageCursor(name: _namedName(item), id: _namedId(item));

  CategoryModel _decodeCategory(Map<String, dynamic> map) {
    return CategoryModel(
      id: '${map['id'] ?? ''}',
      name: '${map['name'] ?? ''}',
      menuType: MenuCategoryType.values.firstWhere(
        (type) => type.name == map['menu_type'],
        orElse: () => MenuCategoryType.main,
      ),
      subcategories: (map['subcategories'] as List? ?? const [])
          .whereType<Map>()
          .map((sub) => SubcategoryModel.fromMap(
                Map<String, dynamic>.from(sub),
              ))
          .toList(),
    );
  }

  void _restoreCategoryPages(Map<String, dynamic> cached) {
    final savedPages = cached['category_pages'];
    if (savedPages is Map) {
      for (final type in MenuCategoryType.values) {
        final savedPage = savedPages[type.name];
        if (savedPage is! Map) continue;

        final items = _sortedCategories(
          _decodeList(savedPage['items'], _decodeCategory),
        );
        final rawCursor = savedPage['cursor'];
        final cursor = rawCursor is Map
            ? CategoryPageCursor.fromJson(Map<String, dynamic>.from(rawCursor))
            : items.isEmpty
                ? null
                : _categoryCursor(items.last);
        final totalCount =
            int.tryParse('${savedPage['total_count']}') ?? items.length;
        _categoryPages[type] = _CategoryPageState(
          items: items,
          cursor: cursor,
          hasMore: savedPage['has_more'] == true || totalCount > items.length,
          totalCount: totalCount,
        );
        _categoryCounts[type] = totalCount;
      }
    } else {
      final oldItems = _sortedCategories(
        _decodeList(cached['categories'], _decodeCategory),
      );
      for (final type in MenuCategoryType.values) {
        final items =
            oldItems.where((category) => category.menuType == type).toList();
        final pageItems = items.take(CategoryService.categoryPageSize).toList();
        final cursor =
            pageItems.isEmpty ? null : _categoryCursor(pageItems.last);
        _categoryPages[type] = _CategoryPageState(
          items: pageItems,
          cursor: cursor,
          hasMore: items.length > pageItems.length,
          totalCount: items.length,
        );
        _categoryCounts[type] = items.length;
      }
    }
    _syncLoadedCategories();
  }

  void _listenCategoryPage(MenuCategoryType type, int generation) {
    late final StreamSubscription<CategoryPage> subscription;
    subscription = _categoryService.streamCategoryPage(menuType: type).listen(
      (page) {
        if (!mounted ||
            generation != _loadGeneration ||
            !identical(_categorySubscriptions[type], subscription)) {
          return;
        }
        setState(() {
          final state = _categoryPages[type]!;
          final firstPageIds = page.items.map((item) => item.id).toSet();
          final olderItems = page.hasMore
              ? state.items
                  .where((item) => !firstPageIds.contains(item.id))
                  .toList()
              : <CategoryModel>[];
          final items = _sortedCategories([...page.items, ...olderItems]);
          final totalCount = _categoryCounts[type];
          state
            ..items = items
            ..cursor = items.isEmpty ? page.cursor : _categoryCursor(items.last)
            ..hasMore = page.hasMore &&
                (totalCount == null || totalCount > items.length)
            ..error = null;
          _syncLoadedCategories();
          _streamErrors.remove('${type.name} categories');
          _refreshStreamError();
          _loading = false;
        });
        unawaited(_persistCache());
      },
      onError: (Object error, StackTrace stackTrace) {
        _handleStreamError(
          subscription,
          _categorySubscriptions[type],
          '${type.name} categories',
          error,
          stackTrace,
        );
      },
    );
    _categorySubscriptions[type] = subscription;
  }

  Future<void> _refreshCategoryCounts(int generation) async {
    try {
      final counts = await Future.wait(
        MenuCategoryType.values.map(
          (type) => _categoryService.countCategories(menuType: type),
        ),
      );
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        for (var index = 0; index < MenuCategoryType.values.length; index++) {
          final type = MenuCategoryType.values[index];
          final count = counts[index];
          _categoryCounts[type] = count;
          _categoryPages[type]!
            ..totalCount = count
            ..hasMore = count > _categoryPages[type]!.items.length;
        }
        _streamErrors.remove('category counts');
        _refreshStreamError();
      });
      unawaited(_persistCache());
    } catch (error, stackTrace) {
      debugPrint('MenuManageCategoryScreen category counts failed: '
          '$error\n$stackTrace');
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _streamErrors['category counts'] = 'Failed to load category counts.';
        _refreshStreamError();
      });
    }
  }

  Future<void> _loadMoreCategory(MenuCategoryType type) async {
    final state = _categoryPages[type]!;
    if (!state.hasMore || state.isLoading || state.cursor == null) return;

    setState(() {
      state
        ..isLoading = true
        ..error = null;
    });
    try {
      final page = await _categoryService.fetchCategoryPage(
        menuType: type,
        cursor: state.cursor!,
      );
      if (!mounted) return;
      setState(() {
        final totalCount = state.totalCount ?? _categoryCounts[type];
        state
          ..items = _sortedCategories([...state.items, ...page.items])
          ..cursor = page.cursor ?? state.cursor
          ..hasMore = page.hasMore &&
              (totalCount == null || totalCount > state.items.length)
          ..isLoading = false
          ..error = null;
        _syncLoadedCategories();
      });
      await _persistCache();
    } catch (error, stackTrace) {
      debugPrint('MenuManageCategoryScreen ${type.name} category page failed: '
          '$error\n$stackTrace');
      if (!mounted) return;
      setState(() {
        state
          ..isLoading = false
          ..error = 'Unable to load more ${type.name} categories.';
      });
    }
  }

  Widget? _categoryPageFooter(BuildContext context, MenuCategoryType type) {
    final state = _categoryPages[type]!;
    if (state.isLoading) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: context.h(12)),
        child: const Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    if (state.error == null) return null;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: context.h(8)),
      child: Center(
        child: TextButton(
          onPressed: () => _loadMoreCategory(type),
          child: const Text('Retry'),
        ),
      ),
    );
  }

  Future<void> _loadMoreNamedPage<T>({
    required _NamedPageState<T> state,
    required Future<MenuManagePage<T>> Function(MenuManagePageCursor? cursor)
        fetchPage,
    required void Function(List<T>) apply,
  }) async {
    if (!state.hasMore || state.isLoading) return;
    setState(() {
      state
        ..isLoading = true
        ..error = null;
    });
    try {
      final page = await fetchPage(state.cursor);
      if (!mounted) return;
      setState(() {
        final ids = state.items.map(_namedId).toSet();
        final items = _sortedByName(
          [
            ...state.items,
            ...page.items.where((item) => !ids.contains(_namedId(item))),
          ],
          _namedName,
        );
        state
          ..items = items
          ..cursor = page.cursor ?? state.cursor
          ..hasMore = page.hasMore
          ..isLoading = false
          ..error = null;
        apply(items);
      });
      await _persistCache();
    } catch (error, stackTrace) {
      debugPrint('MenuManageCategoryScreen named page failed: '
          '$error\n$stackTrace');
      if (!mounted) return;
      setState(() {
        state
          ..isLoading = false
          ..error = 'Unable to load more items.';
      });
    }
  }

  Widget? _namedPageFooter<T>(
    BuildContext context,
    _NamedPageState<T> state,
    VoidCallback onRetry,
  ) {
    if (state.isLoading) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: context.h(12)),
        child: const Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    if (state.error == null) return null;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: context.h(8)),
      child: Center(
        child: TextButton(onPressed: onRetry, child: const Text('Retry')),
      ),
    );
  }

  List<CategoryModel> _sortedCategories(Iterable<CategoryModel> items) {
    final categories = List<CategoryModel>.from(items);
    categories.sort((a, b) {
      final nameOrder = a.name.toLowerCase().compareTo(b.name.toLowerCase());
      return nameOrder != 0 ? nameOrder : a.id.compareTo(b.id);
    });
    return categories;
  }

  CategoryPageCursor _categoryCursor(CategoryModel category) =>
      CategoryPageCursor(name: category.name, id: category.id);

  void _syncLoadedCategories() {
    _categories = _sortedCategories(
      _categoryPages.values.expand((page) => page.items),
    );
  }

  void _upsertCategory(CategoryModel category) {
    final existingIndex =
        _categories.indexWhere((item) => item.id == category.id);
    final existing = existingIndex < 0 ? null : _categories[existingIndex];
    if (existing == null) {
      _updateCategoryCount(category.menuType, 1);
    } else if (existing.menuType != category.menuType) {
      _categoryPages[existing.menuType]!
          .items
          .removeWhere((item) => item.id == category.id);
      _updateCategoryCount(existing.menuType, -1);
      _updateCategoryCount(category.menuType, 1);
    }

    final target = _categoryPages[category.menuType]!;
    final loadedCount = target.items.length;
    for (final page in _categoryPages.values) {
      page.items.removeWhere((item) => item.id == category.id);
    }
    target.items = _sortedCategories([...target.items, category]);
    final maximumLoaded = loadedCount == 0 ? 1 : loadedCount;
    if (target.items.length > maximumLoaded) {
      target.items.removeRange(maximumLoaded, target.items.length);
    }
    target.cursor =
        target.items.isEmpty ? null : _categoryCursor(target.items.last);
    target.totalCount =
        _categoryCounts[category.menuType] ?? target.items.length;
    target.hasMore = target.totalCount! > target.items.length;
    _syncLoadedCategories();
  }

  void _updateCategoryCount(MenuCategoryType type, int delta) {
    final state = _categoryPages[type]!;
    final current =
        _categoryCounts[type] ?? state.totalCount ?? state.items.length;
    final count = current + delta;
    _categoryCounts[type] = count < 0 ? 0 : count;
    state
      ..totalCount = _categoryCounts[type]
      ..hasMore = _categoryCounts[type]! > state.items.length;
  }

  void _removeCategory(CategoryModel category) {
    final state = _categoryPages[category.menuType]!;
    state.items.removeWhere((item) => item.id == category.id);
    _updateCategoryCount(category.menuType, -1);
    state.cursor =
        state.items.isEmpty ? null : _categoryCursor(state.items.last);
    _syncLoadedCategories();
  }

  void _upsertNamed<T>(
    _NamedPageState<T> state,
    List<T> current,
    T item,
    void Function(List<T>) apply,
  ) {
    final id = _namedId(item);
    final items = _sortedByName(
      [...current.where((entry) => _namedId(entry) != id), item],
      _namedName,
    );
    state.items = items.take(_pageSize).toList();
    state.cursor = state.items.isEmpty ? null : _namedCursor(state.items.last);
    state.hasMore = items.length > state.items.length;
    apply(state.items);
  }

  void _removeNamed<T>(
    _NamedPageState<T> state,
    List<T> current,
    T item,
    void Function(List<T>) apply,
  ) {
    final id = _namedId(item);
    final items = current.where((entry) => _namedId(entry) != id).toList();
    state.items = items.take(_pageSize).toList();
    state.cursor = state.items.isEmpty ? null : _namedCursor(state.items.last);
    apply(state.items);
  }

  Future<void> _persistCache() {
    return _cache.write({
      'categories': [
        for (final item in _categories) {...item.toFirestore(), 'id': item.id},
      ],
      'category_pages': {
        for (final type in MenuCategoryType.values)
          type.name: {
            'items': [
              for (final item in _categoryPages[type]!.items)
                {...item.toFirestore(), 'id': item.id},
            ],
            'cursor': _categoryPages[type]!.cursor?.toJson(),
            'has_more': _categoryPages[type]!.hasMore,
            'total_count': _categoryPages[type]!.totalCount ??
                _categoryCounts[type] ??
                _categoryPages[type]!.items.length,
          },
      },
      'preparations': [
        for (final item in _preparations)
          {...item.toFirestore(), 'id': item.id},
      ],
      'regionalities': [
        for (final item in _regionalities)
          {...item.toFirestore(), 'id': item.id},
      ],
      'tags': [
        for (final item in _tags) {...item.toFirestore(), 'id': item.id},
      ],
      'preparation_page': {
        'items': [
          for (final item in _preparationPage.items)
            {...item.toFirestore(), 'id': item.id},
        ],
        'cursor': _preparationPage.cursor?.toJson(),
        'has_more': _preparationPage.hasMore,
      },
      'regionality_page': {
        'items': [
          for (final item in _regionalityPage.items)
            {...item.toFirestore(), 'id': item.id},
        ],
        'cursor': _regionalityPage.cursor?.toJson(),
        'has_more': _regionalityPage.hasMore,
      },
      'tag_page': {
        'items': [
          for (final item in _tagPage.items)
            {...item.toFirestore(), 'id': item.id},
        ],
        'cursor': _tagPage.cursor?.toJson(),
        'has_more': _tagPage.hasMore,
      },
      'visible_counts': _visibleCounts,
    });
  }

  @override
  void dispose() {
    final subscriptions = [
      ..._categorySubscriptions.values,
      _preparationsSubscription,
      _regionalitiesSubscription,
      _tagsSubscription,
    ];
    _categorySubscriptions.clear();
    for (final subscription in subscriptions) {
      if (subscription != null) unawaited(subscription.cancel());
    }
    super.dispose();
  }

  // ─── Category actions ─────────────────────────────────────────────

  // ─── Category actions ─────────────────────────────────────────────

  Future<void> _createCategory() async {
    var menuType = MenuCategoryType.main;
    final created = await CategoryEntryDialog.show<CategoryModel>(
      context,
      title: 'Create Category',
      editTitle: 'Edit Category',
      nameLabel: 'Category Name *',
      nameHint: 'e.g. Beverages',
      initialSubItems: const [],
      // One text field at a time — user can add as many subcategories as needed.
      subItemsLabel: 'Subcategories (optional)',
      subItemHintBuilder: (_) => 'Add a subcategory and press Add',
      selectionLabel: 'Category Type',
      selectionOptions: const ['Main', 'Side'],
      initialSelection: _categoryTypeLabel(menuType),
      onSelectionChanged: (value) => menuType = _categoryTypeFromLabel(value),
      onSave: (name, subNames) async {
        final id = await _categoryService.createCategory(
          name: name,
          subcategoryNames: subNames,
          menuType: menuType,
        );
        return CategoryModel(
          id: id,
          name: name,
          menuType: menuType,
          subcategories: [
            for (final subName in subNames)
              SubcategoryModel(id: subName, name: subName),
          ],
        );
      },
    );
    if (created == null || !mounted) return;
    setState(() => _upsertCategory(created));
    await _persistCache();
  }

  Future<void> _editCategory(CategoryModel category) async {
    var menuType = category.menuType;
    final updated = await CategoryEntryDialog.show<CategoryModel>(
      context,
      title: 'Create Category',
      editTitle: 'Edit Category',
      nameLabel: 'Category Name *',
      nameHint: 'e.g. Beverages',
      initialName: category.name,
      initialSubItems: category.subcategories.map((s) => s.name).toList(),
      // One text field at a time — user can add as many subcategories as needed.
      subItemsLabel: 'Subcategories (optional)',
      subItemHintBuilder: (_) => 'Add a subcategory and press Add',
      selectionLabel: 'Category Type',
      selectionOptions: const ['Main', 'Side'],
      initialSelection: _categoryTypeLabel(menuType),
      onSelectionChanged: (value) => menuType = _categoryTypeFromLabel(value),
      onSave: (name, subNames) async {
        final preservedSubcategories = <SubcategoryModel>[
          for (var index = 0; index < subNames.length; index++)
            () {
              final subName = subNames[index].trim();
              final exact = category.subcategories.where(
                (sub) => sub.name.trim().toLowerCase() == subName.toLowerCase(),
              );
              final matched = exact.isNotEmpty
                  ? exact.first
                  : index < category.subcategories.length
                      ? category.subcategories[index]
                      : null;
              return SubcategoryModel(
                id: matched?.id ??
                    '${category.id}-${subName.toLowerCase().replaceAll(RegExp(r'\s+'), '-')}',
                name: subName,
              );
            }(),
        ];
        final updated = CategoryModel(
          id: category.id,
          name: name,
          menuType: menuType,
          subcategories: preservedSubcategories,
        );
        await _categoryService.updateCategory(updated);
        return updated;
      },
    );
    if (updated == null || !mounted) return;
    setState(() => _upsertCategory(updated));
    await _persistCache();
  }

  Future<void> _deleteCategory(CategoryModel category) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => RdxDeleteDialog(
        title: 'Delete Category',
        itemName: category.name,
        itemDetails: category.subcategories.isEmpty
            ? const []
            : [
                Text(
                  '${category.subcategories.length} subcategor${category.subcategories.length == 1 ? 'y' : 'ies'}',
                  style: AppTextStyles.body(context).copyWith(
                    color: AppColors.of(context).textSecondary,
                  ),
                ),
              ],
        deleteButtonLabel: 'Delete Category',
        warningMessage:
            'Deleting this category also removes all of its subcategories. '
            'Menu items using it will keep the old category name until '
            're-saved.',
      ),
    );
    if (confirmed != true || !mounted) return;
    await _categoryService.deleteCategory(category.id);
    if (!mounted) return;
    setState(() => _removeCategory(category));
    await _persistCache();
    if (_categoryPages[category.menuType]!.hasMore) {
      unawaited(_loadMoreCategory(category.menuType));
    }
  }

  // ─── Preparation actions ──────────────────────────────────────────

  // ─── Preparation actions ──────────────────────────────────────────

  Future<void> _createPreparation() async {
    final created = await CategoryEntryDialog.show<PreparationModel>(
      context,
      title: 'Add Preparation Style',
      nameLabel: 'Preparation Style',
      nameHint: 'e.g. Tandoori',
      description:
          'e.g. Tandoori, Gravy, Steam. Saved right away for use across items.',
      onSave: (name, _) => _preparationService.createPreparation(name: name),
    );
    if (created == null || !mounted) return;
    setState(() => _upsertNamed(
          _preparationPage,
          _preparations,
          created,
          (items) => _preparations = items,
        ));
    await _persistCache();
  }

  Future<void> _editPreparation(PreparationModel preparation) async {
    final updated = await CategoryEntryDialog.show<PreparationModel>(
      context,
      title: 'Add Preparation Style',
      editTitle: 'Edit Preparation Style',
      nameLabel: 'Preparation Style',
      nameHint: 'e.g. Tandoori',
      initialName: preparation.name,
      onSave: (name, _) async {
        final updated = PreparationModel(id: preparation.id, name: name);
        await _preparationService.updatePreparation(updated);
        return updated;
      },
    );
    if (updated == null || !mounted) return;
    setState(() => _upsertNamed(
          _preparationPage,
          _preparations,
          updated,
          (items) => _preparations = items,
        ));
    await _persistCache();
  }

  Future<void> _deletePreparation(PreparationModel preparation) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => RdxDeleteDialog(
        title: 'Delete Preparation Style',
        itemName: preparation.name,
        deleteButtonLabel: 'Delete',
        warningMessage:
            'Deleting this preparation style will permanently remove it. '
            'Menu items using it will keep the old name until re-saved.',
      ),
    );
    if (confirmed != true || !mounted) return;
    await _preparationService.deletePreparation(preparation.id);
    if (!mounted) return;
    setState(() => _removeNamed(
          _preparationPage,
          _preparations,
          preparation,
          (items) => _preparations = items,
        ));
    await _persistCache();
  }

  // ─── Regionality actions ────────────────────────────────────────────
  //
  // Same immediate create/edit/delete contract as Preparation above.
  // This is the only place a regionality can be edited or deleted; the
  // "+ Add regionality" flow on CreateMenuScreen only ever *creates* one,
  // and only persists it once the menu item form is saved.

  // ─── Regionality actions ────────────────────────────────────────────

  Future<void> _createRegionality() async {
    final created = await CategoryEntryDialog.show<RegionalityModel>(
      context,
      title: 'Add Regionality',
      nameLabel: 'Regionality',
      nameHint: 'e.g. Punjabi',
      description:
          'e.g. Punjabi, Indo-Chinese, South Indian. Saved right away for use across items.',
      onSave: (name, _) => _regionalityService.createRegionality(name: name),
    );
    if (created == null || !mounted) return;
    setState(() => _upsertNamed(
          _regionalityPage,
          _regionalities,
          created,
          (items) => _regionalities = items,
        ));
    await _persistCache();
  }

  Future<void> _editRegionality(RegionalityModel regionality) async {
    final updated = await CategoryEntryDialog.show<RegionalityModel>(
      context,
      title: 'Add Regionality',
      editTitle: 'Edit Regionality',
      nameLabel: 'Regionality',
      nameHint: 'e.g. Punjabi',
      initialName: regionality.name,
      onSave: (name, _) async {
        final updated = RegionalityModel(id: regionality.id, name: name);
        await _regionalityService.updateRegionality(updated);
        return updated;
      },
    );
    if (updated == null || !mounted) return;
    setState(() => _upsertNamed(
          _regionalityPage,
          _regionalities,
          updated,
          (items) => _regionalities = items,
        ));
    await _persistCache();
  }

  Future<void> _deleteRegionality(RegionalityModel regionality) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => RdxDeleteDialog(
        title: 'Delete Regionality',
        itemName: regionality.name,
        deleteButtonLabel: 'Delete',
        warningMessage:
            'Deleting this regionality will permanently remove it. Menu '
            'items using it will keep the old name until re-saved.',
      ),
    );
    if (confirmed != true || !mounted) return;
    await _regionalityService.deleteRegionality(regionality.id);
    if (!mounted) return;
    setState(() => _removeNamed(
          _regionalityPage,
          _regionalities,
          regionality,
          (items) => _regionalities = items,
        ));
    await _persistCache();
  }

  // ─── Tag actions ───────────────────────────────────────────────────

  // ─── Tag actions ───────────────────────────────────────────────────

  Future<void> _createTag() async {
    if (_tags.length >= TagService.maxCustomTags) {
      return;
    }
    final created = await CategoryEntryDialog.show<TagModel>(
      context,
      title: 'Create Tag',
      nameLabel: 'Tag Name',
      nameHint: "e.g. Chef's Special",
      description:
          'Custom tags are saved right away so they can be reused on other items.',
      onSave: (name, _) => _tagService.createTag(name: name),
    );
    if (created == null || !mounted) return;
    setState(() => _upsertNamed(
          _tagPage,
          _tags,
          created,
          (items) => _tags = items,
        ));
    await _persistCache();
  }

  Future<void> _editTag(TagModel tag) async {
    final updated = await CategoryEntryDialog.show<TagModel>(
      context,
      title: 'Create Tag',
      editTitle: 'Edit Tag',
      nameLabel: 'Tag Name',
      nameHint: "e.g. Chef's Special",
      initialName: tag.name,
      onSave: (name, _) async {
        final updated = TagModel(id: tag.id, name: name);
        await _tagService.updateTag(updated);
        return updated;
      },
    );
    if (updated == null || !mounted) return;
    setState(() => _upsertNamed(
          _tagPage,
          _tags,
          updated,
          (items) => _tags = items,
        ));
    await _persistCache();
  }

  Future<void> _deleteTag(TagModel tag) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => RdxDeleteDialog(
        title: 'Delete Tag',
        itemName: tag.name,
        deleteButtonLabel: 'Delete',
        warningMessage:
            'Deleting this tag will permanently remove it. Menu items '
            'using it will keep showing it until re-saved.',
      ),
    );
    if (confirmed != true || !mounted) return;
    await _tagService.deleteTag(tag.id);
    if (!mounted) return;
    setState(() => _removeNamed(
          _tagPage,
          _tags,
          tag,
          (items) => _tags = items,
        ));
    await _persistCache();
  }

  // ─── Build ──────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isNarrow = Responsive.isNarrow(context);
    final horizontal = Responsive.pageHorizontal(context);

    return Scaffold(
      backgroundColor: colors.background,
      body: Column(
        children: [
          const RdxHeader(
            title: 'Manage Category',
            showBackButton: true,
          ),
          SizedBox(height: context.h(isNarrow ? 10 : 14)),
          // Tabs + Add button on the same row
          Padding(
            padding: EdgeInsets.symmetric(horizontal: horizontal),
            child: _tabsAndAddRow(context, colors),
          ),
          SizedBox(height: context.h(isNarrow ? 10 : 14)),
          Expanded(
            child: _loading
                ? const LoadingIndicator()
                : _error != null && !_hasLoadedCache
                    ? Center(
                        child: Padding(
                          padding: EdgeInsets.all(context.w(24)),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              RdxActionButton(
                                label: 'Retry',
                                onPressed: _loadAll,
                                isPrimary: true,
                              ),
                            ],
                          ),
                        ),
                      )
                    : Padding(
                        padding: EdgeInsets.fromLTRB(
                          horizontal,
                          context.h(0),
                          horizontal,
                          context.h(20),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_error != null && _hasLoadedCache)
                              Align(
                                alignment: Alignment.centerRight,
                                child: RdxActionButton(
                                  label: 'Retry',
                                  onPressed: _loadAll,
                                  isPrimary: true,
                                ),
                              ),
                            Expanded(child: _sectionContent(context, colors)),
                          ],
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  /// Tabs on the left (scrollable) + the current section’s “+ Add” button on the right.
  Widget _tabsAndAddRow(BuildContext context, AppColorScheme colors) {
    return Row(
      children: [
        Expanded(child: _sectionTabs(context, colors)),
        SizedBox(width: context.w(8)),
        _currentAddButton(context),
      ],
    );
  }

  Widget _sectionTabs(BuildContext context, AppColorScheme colors) {
    final entries = <_CategorySection, String>{
      _CategorySection.category: 'Categories',
      _CategorySection.preparation: 'Preparation Styles',
      _CategorySection.regionality: 'Regionalities',
      _CategorySection.tag: 'Tags',
    };

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final entry in entries.entries) ...[
            _sectionTab(context, colors, entry.key, entry.value),
            SizedBox(width: context.w(8)),
          ],
        ],
      ),
    );
  }

  Widget _sectionTab(
    BuildContext context,
    AppColorScheme colors,
    _CategorySection section,
    String label,
  ) {
    final selected = _section == section;
    return InkWell(
      onTap: () => setState(() => _section = section),
      borderRadius: BorderRadius.circular(context.h(20)),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: context.w(14),
          vertical: context.h(9),
        ),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : colors.surface,
          borderRadius: BorderRadius.circular(context.h(20)),
          border: Border.all(
            color: selected ? AppColors.primary : colors.border,
          ),
        ),
        child: Text(
          label,
          style: AppTextStyles.bodySemi(context)
              .copyWith(color: selected ? AppColors.white : colors.textPrimary),
        ),
      ),
    );
  }

  Widget _currentAddButton(BuildContext context) {
    final (String label, VoidCallback onTap) = switch (_section) {
      _CategorySection.category => ('Add category', _createCategory),
      _CategorySection.preparation => (
          'Add preparation style',
          _createPreparation
        ),
      _CategorySection.regionality => ('Add regionality', _createRegionality),
      _CategorySection.tag => ('Add tag', _createTag),
    };

    return RdxHeaderActionButton(
      label: label,
      onPressed: onTap,
    );
  }

  Widget _sectionContent(
    BuildContext context,
    AppColorScheme colors,
  ) {
    switch (_section) {
      case _CategorySection.category:
        return _categorySection(context, colors);
      case _CategorySection.preparation:
        return _preparationSection(context);
      case _CategorySection.regionality:
        return _regionalitySection(context);
      case _CategorySection.tag:
        return _tagSection(context);
    }
  }

  // ─── Categories ─────────────────────────────────────────────────────

  Widget _categorySection(
    BuildContext context,
    AppColorScheme colors,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: _categoryTypeTable(
            context,
            colors,
            MenuCategoryType.main,
            'Main Category',
          ),
        ),
        SizedBox(width: context.w(16)),
        Expanded(
          child: _categoryTypeTable(
            context,
            colors,
            MenuCategoryType.side,
            'Side Category',
          ),
        ),
      ],
    );
  }

  Widget _categoryTypeTable(
    BuildContext context,
    AppColorScheme colors,
    MenuCategoryType menuType,
    String title,
  ) {
    final categories =
        _categories.where((category) => category.menuType == menuType).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _categoryTable(
            context,
            colors,
            categories,
            columnTitle: title,
            emptyMessage: 'No ${menuType.name} categories yet.',
            onScrollNearEnd: () => _loadMoreCategory(menuType),
            scrollFooter: _categoryPageFooter(context, menuType),
          ),
        ),
      ],
    );
  }

  /// Case-insensitive alphabetical sort for named entities.
  List<T> _sortedByName<T>(
    Iterable<T> items,
    String Function(T) nameOf,
  ) {
    final list = List<T>.from(items);
    list.sort(
      (a, b) => nameOf(a).toLowerCase().compareTo(nameOf(b).toLowerCase()),
    );
    return list;
  }

  Widget _subcategoryCell(
    BuildContext context,
    AppColorScheme colors,
    CategoryModel category,
  ) {
    if (category.subcategories.isEmpty) {
      return Text('—', style: AppTextStyles.body(context));
    }

    return Wrap(
      spacing: context.w(4),
      runSpacing: context.h(2),
      children: [
        for (final subcategory
            in _sortedByName(category.subcategories, (item) => item.name))
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: context.w(10),
              vertical: context.h(5),
            ),
            decoration: BoxDecoration(
              color: colors.surfaceVariant.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(context.h(16)),
              border: Border.all(color: colors.border),
            ),
            child: Text(
              subcategory.name,
              style: AppTextStyles.body(context)
                  .copyWith(color: colors.textSecondary),
            ),
          ),
      ],
    );
  }

  Widget _categoryTable(
    BuildContext context,
    AppColorScheme colors,
    List<CategoryModel> categories, {
    required String columnTitle,
    required String emptyMessage,
    required VoidCallback onScrollNearEnd,
    Widget? scrollFooter,
  }) {
    return RdxTable(
      columns: [
        RdxTableColumn(title: columnTitle, minWidth: 180, flex: 2),
        RdxTableColumn(title: 'Subcategories', minWidth: 200, flex: 3),
        RdxTableColumn(
          title: 'Actions',
          minWidth: 90,
          alignment: Alignment.centerRight,
        ),
      ],
      rows: [
        for (final category in categories)
          [
            Text(category.name, style: AppTextStyles.body(context)),
            _subcategoryCell(context, colors, category),
            _actionsCell(
              onEdit: () => _editCategory(category),
              onDelete: () => _deleteCategory(category),
            ),
          ],
      ],
      emptyState: categories.isEmpty
          ? Text(
              emptyMessage,
              textAlign: TextAlign.center,
              style:
                  AppTextStyles.body(context).copyWith(color: colors.textMuted),
            )
          : null,
      onScrollNearEnd: onScrollNearEnd,
      scrollFooter: scrollFooter,
    );
  }

  String _categoryTypeLabel(MenuCategoryType type) =>
      type == MenuCategoryType.main ? 'Main' : 'Side';

  MenuCategoryType _categoryTypeFromLabel(String label) =>
      label == 'Side' ? MenuCategoryType.side : MenuCategoryType.main;

  // ─── Preparation ────────────────────────────────────────────────────

  Widget _preparationSection(BuildContext context) =>
      _preparationTable(context);

  Widget _preparationTable(BuildContext context) {
    final visible = _preparationPage.items.isEmpty
        ? _preparations.take(_pageSize).toList()
        : _preparationPage.items;
    return RdxTable(
      columns: [
        RdxTableColumn(title: 'Preparation Style', minWidth: 220, flex: 3),
        RdxTableColumn(
          title: 'Actions',
          minWidth: 90,
          alignment: Alignment.centerRight,
        ),
      ],
      rows: [
        for (final preparation in visible)
          [
            Text(preparation.name, style: AppTextStyles.body(context)),
            _actionsCell(
              onEdit: () => _editPreparation(preparation),
              onDelete: () => _deletePreparation(preparation),
            ),
          ],
      ],
      emptyState: _preparations.isEmpty
          ? _emptyTableMessage(context, 'No preparation styles yet.')
          : null,
      onScrollNearEnd: _preparationPage.hasMore
          ? () => _loadMoreNamedPage(
                state: _preparationPage,
                fetchPage: (cursor) =>
                    _preparationService.fetchPreparationPage(cursor: cursor),
                apply: (items) => _preparations = items,
              )
          : null,
      scrollFooter: _namedPageFooter(
        context,
        _preparationPage,
        () => _loadMoreNamedPage(
          state: _preparationPage,
          fetchPage: (cursor) =>
              _preparationService.fetchPreparationPage(cursor: cursor),
          apply: (items) => _preparations = items,
        ),
      ),
    );
  }

  // ─── Regionality ────────────────────────────────────────────────────

  Widget _regionalitySection(BuildContext context) =>
      _regionalityTable(context);

  Widget _regionalityTable(BuildContext context) {
    final visible = _regionalityPage.items.isEmpty
        ? _regionalities.take(_pageSize).toList()
        : _regionalityPage.items;
    return RdxTable(
      columns: [
        RdxTableColumn(title: 'Regionality', minWidth: 220, flex: 3),
        RdxTableColumn(
          title: 'Actions',
          minWidth: 90,
          alignment: Alignment.centerRight,
        ),
      ],
      rows: [
        for (final regionality in visible)
          [
            Text(regionality.name, style: AppTextStyles.body(context)),
            _actionsCell(
              onEdit: () => _editRegionality(regionality),
              onDelete: () => _deleteRegionality(regionality),
            ),
          ],
      ],
      emptyState: _regionalities.isEmpty
          ? _emptyTableMessage(context, 'No regionalities yet.')
          : null,
      onScrollNearEnd: _regionalityPage.hasMore
          ? () => _loadMoreNamedPage(
                state: _regionalityPage,
                fetchPage: (cursor) =>
                    _regionalityService.fetchRegionalityPage(cursor: cursor),
                apply: (items) => _regionalities = items,
              )
          : null,
      scrollFooter: _namedPageFooter(
        context,
        _regionalityPage,
        () => _loadMoreNamedPage(
          state: _regionalityPage,
          fetchPage: (cursor) =>
              _regionalityService.fetchRegionalityPage(cursor: cursor),
          apply: (items) => _regionalities = items,
        ),
      ),
    );
  }

  // ─── Tags ───────────────────────────────────────────────────────────

  Widget _tagSection(BuildContext context) => _tagTable(context);

  Widget _tagTable(BuildContext context) {
    final visible = _tagPage.items.isEmpty
        ? _tags.take(_pageSize).toList()
        : _tagPage.items;
    return RdxTable(
      columns: [
        RdxTableColumn(title: 'Tag', minWidth: 200, flex: 3),
        RdxTableColumn(
          title: 'Actions',
          minWidth: 90,
          alignment: Alignment.centerRight,
        ),
      ],
      rows: [
        for (final tag in visible)
          [
            Text(tag.name, style: AppTextStyles.body(context)),
            _actionsCell(
              onEdit: () => _editTag(tag),
              onDelete: () => _deleteTag(tag),
            ),
          ],
      ],
      emptyState: _tags.isEmpty
          ? _emptyTableMessage(context, 'No custom tags yet.')
          : null,
      onScrollNearEnd: _tagPage.hasMore
          ? () => _loadMoreNamedPage(
                state: _tagPage,
                fetchPage: (cursor) => _tagService.fetchTagPage(cursor: cursor),
                apply: (items) => _tags = items,
              )
          : null,
      scrollFooter: _namedPageFooter(
        context,
        _tagPage,
        () => _loadMoreNamedPage(
          state: _tagPage,
          fetchPage: (cursor) => _tagService.fetchTagPage(cursor: cursor),
          apply: (items) => _tags = items,
        ),
      ),
    );
  }

  Widget _emptyTableMessage(BuildContext context, String message) => Text(
        message,
        textAlign: TextAlign.center,
        style: AppTextStyles.body(context)
            .copyWith(color: AppColors.of(context).textMuted),
      );

  Widget _actionsCell({
    required VoidCallback onEdit,
    required VoidCallback onDelete,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        RdxTableActionButton(
          icon: Icons.edit_outlined,
          tooltip: 'Edit',
          onPressed: onEdit,
        ),
        RdxTableActionButton(
          icon: Icons.delete_outline_rounded,
          tooltip: 'Delete',
          onPressed: onDelete,
        ),
      ],
    );
  }
}

class _CategoryPageState {
  _CategoryPageState({
    List<CategoryModel> items = const [],
    this.cursor,
    this.hasMore = false,
    this.totalCount,
  }) : items = List<CategoryModel>.from(items);

  List<CategoryModel> items;
  CategoryPageCursor? cursor;
  bool hasMore;
  int? totalCount;
  bool isLoading = false;
  String? error;
}

class _NamedPageState<T> {
  List<T> items = [];
  MenuManagePageCursor? cursor;
  bool hasMore = false;
  bool isLoading = false;
  String? error;
}
