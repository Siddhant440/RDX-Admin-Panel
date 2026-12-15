import 'dart:async';

import 'package:flutter/material.dart';
import 'package:rdx_admin/core/theme/app_colors.dart';
import 'package:rdx_admin/core/theme/text_styles.dart';
import 'package:rdx_admin/core/utils/responsive_size.dart';
import 'package:rdx_admin/core/store/inventory_cache.dart';
import 'package:rdx_admin/models/inventory_category_model.dart';
import 'package:rdx_admin/models/inventory_page.dart';
import 'package:rdx_admin/models/unit_model.dart';
import 'package:rdx_admin/services/inventory_category_service.dart';
import 'package:rdx_admin/services/unit_service.dart';
import 'package:rdx_admin/widgets/dialogs/category_dialog.dart';
import 'package:rdx_admin/widgets/reusable_widgets/empty_state.dart';
import 'package:rdx_admin/widgets/reusable_widgets/loading_indicator.dart';
import 'package:rdx_admin/widgets/dialogs/rdx_delete_dialog.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_header.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_table.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_search_bar.dart';
import 'package:rdx_admin/widgets/buttons/rdx_header_action_button.dart';

enum _Section { category, unit }

typedef InventoryPageLoader<T> = Future<InventoryPage<T>> Function({
  InventoryPageCursor? cursor,
});

class InventoryManageCategoryScreen extends StatefulWidget {
  const InventoryManageCategoryScreen({
    super.key,
    this.fetchCategoryPage,
    this.fetchUnitPage,
    this.cache,
  });

  final InventoryPageLoader<InventoryCategoryModel>? fetchCategoryPage;
  final InventoryPageLoader<UnitModel>? fetchUnitPage;
  final InventoryCache? cache;

  @override
  State<InventoryManageCategoryScreen> createState() =>
      _InventoryManageCategoryScreenState();
}

class _InventoryManageCategoryScreenState
    extends State<InventoryManageCategoryScreen> {
  static const int _pageSize = 10;
  static const String _cacheKey = 'inventory_manage_category_tables';

  final _itemSearchController = TextEditingController();
  late final InventoryCache _cache;
  InventoryCategoryService? _categoryService;
  UnitService? _unitService;

  _Section _section = _Section.category;
  bool _loading = true;
  bool _hasLoadedData = false;
  bool _hasLoadError = false;
  int _loadGeneration = 0;

  /// Filters the rows shown inside the active table (category or unit names).
  String _itemQuery = '';

  List<InventoryCategoryModel> _categories = [];
  List<UnitModel> _units = [];
  InventoryPageCursor? _categoryCursor;
  InventoryPageCursor? _unitCursor;
  bool _hasMoreCategories = false;
  bool _hasMoreUnits = false;
  bool _loadingMoreCategories = false;
  bool _loadingMoreUnits = false;
  String? _categoryPageError;
  String? _unitPageError;

  InventoryCategoryService get _categoriesApi =>
      _categoryService ??= InventoryCategoryService();

  UnitService get _unitsApi => _unitService ??= UnitService();

  @override
  void initState() {
    super.initState();
    _cache = widget.cache ?? InventoryCache();
    _loadAll();
  }

  @override
  void dispose() {
    _itemSearchController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    final generation = ++_loadGeneration;
    setState(() {
      _loading = !_hasLoadedData;
      _hasLoadError = false;
    });
    try {
      final cached = await _cache.read(_cacheKey);
      if (!mounted || generation != _loadGeneration) return;
      if (cached != null) {
        setState(() {
          _restoreCache(cached);
          _hasLoadedData = true;
          _loading = false;
        });
      }

      final categoryDepth =
          _categories.length < _pageSize ? _pageSize : _categories.length;
      final unitDepth = _units.length < _pageSize ? _pageSize : _units.length;
      final results = await Future.wait<dynamic>([
        _fetchToDepth<InventoryCategoryModel>(
          _fetchCategoryPage,
          categoryDepth,
        ),
        _fetchToDepth<UnitModel>(
          _fetchUnitPage,
          unitDepth,
        ),
      ]);
      if (!mounted || generation != _loadGeneration) return;
      final categoryPages =
          results[0] as _LoadedInventoryPages<InventoryCategoryModel>;
      final unitPages = results[1] as _LoadedInventoryPages<UnitModel>;
      setState(() {
        _categories = _sortedByName(
          categoryPages.items,
          (c) => c.name,
        );
        _units = _sortedByName(unitPages.items, (u) => u.name);
        _categoryCursor = categoryPages.cursor;
        _unitCursor = unitPages.cursor;
        _hasMoreCategories = categoryPages.hasMore;
        _hasMoreUnits = unitPages.hasMore;
        _categoryPageError = null;
        _unitPageError = null;
        _loadingMoreCategories = false;
        _loadingMoreUnits = false;
        _hasLoadedData = true;
        _loading = false;
      });
      await _persistCache();
    } catch (e, st) {
      debugPrint('InventoryManageCategoryScreen._loadAll failed: $e\n$st');
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _loading = false;
        _hasLoadError = true;
      });
    }
  }

  void _restoreCache(Map<String, dynamic> cached) {
    final cachedCategories = _decodeList(
      cached['categories'],
      (map) => InventoryCategoryModel(
        id: '${map['id'] ?? ''}',
        name: '${map['name'] ?? ''}',
      ),
    );
    final cachedUnits = _decodeList(
      cached['units'],
      (map) => UnitModel(
        id: '${map['id'] ?? ''}',
        name: '${map['name'] ?? ''}',
      ),
    );
    final hasCategoryPageMetadata = cached['category_has_more'] is bool;
    final hasUnitPageMetadata = cached['unit_has_more'] is bool;

    _categories = _sortedByName(
      hasCategoryPageMetadata
          ? cachedCategories
          : cachedCategories.take(_pageSize),
      (category) => category.name,
    );
    _units = _sortedByName(
      hasUnitPageMetadata ? cachedUnits : cachedUnits.take(_pageSize),
      (unit) => unit.name,
    );
    _categoryCursor = _decodeCursor(cached['category_cursor']) ??
        (_categories.isEmpty ? null : _categoryCursorFor(_categories.last));
    _unitCursor = _decodeCursor(cached['unit_cursor']) ??
        (_units.isEmpty ? null : _unitCursorFor(_units.last));
    _hasMoreCategories = hasCategoryPageMetadata
        ? cached['category_has_more'] == true
        : cachedCategories.length > _categories.length;
    _hasMoreUnits = hasUnitPageMetadata
        ? cached['unit_has_more'] == true
        : cachedUnits.length > _units.length;
  }

  InventoryPageCursor? _decodeCursor(dynamic raw) {
    if (raw is! Map) return null;
    return InventoryPageCursor.fromJson(Map<String, dynamic>.from(raw));
  }

  InventoryPageCursor _categoryCursorFor(InventoryCategoryModel category) =>
      InventoryPageCursor(name: category.name, id: category.id);

  InventoryPageCursor _unitCursorFor(UnitModel unit) =>
      InventoryPageCursor(name: unit.name, id: unit.id);

  Future<InventoryPage<InventoryCategoryModel>> _fetchCategoryPage({
    InventoryPageCursor? cursor,
  }) {
    final fetcher = widget.fetchCategoryPage;
    return fetcher == null
        ? _categoriesApi.fetchCategoryPage(cursor: cursor)
        : fetcher(cursor: cursor);
  }

  Future<InventoryPage<UnitModel>> _fetchUnitPage({
    InventoryPageCursor? cursor,
  }) {
    final fetcher = widget.fetchUnitPage;
    return fetcher == null
        ? _unitsApi.fetchUnitPage(cursor: cursor)
        : fetcher(cursor: cursor);
  }

  Future<_LoadedInventoryPages<T>> _fetchToDepth<T>(
    InventoryPageLoader<T> fetchPage,
    int targetCount,
  ) async {
    final items = <T>[];
    InventoryPageCursor? cursor;
    var hasMore = false;
    do {
      final page = await fetchPage(cursor: cursor);
      if (page.items.isEmpty) {
        hasMore = false;
        break;
      }
      items.addAll(page.items);
      cursor = page.cursor ?? cursor;
      hasMore = page.hasMore;
    } while (items.length < targetCount && hasMore && cursor != null);

    return _LoadedInventoryPages(
      items: items,
      cursor: cursor,
      hasMore: hasMore,
    );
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

  Future<void> _persistCache() {
    return _cache.write(_cacheKey, {
      'categories': [
        for (final category in _categories)
          {...category.toFirestore(), 'id': category.id},
      ],
      'units': [
        for (final unit in _units) {...unit.toFirestore(), 'id': unit.id},
      ],
      'category_cursor': _categoryCursor?.toJson(),
      'category_has_more': _hasMoreCategories,
      'unit_cursor': _unitCursor?.toJson(),
      'unit_has_more': _hasMoreUnits,
    });
  }

  Widget? _pageFooter(
    BuildContext context, {
    required bool isLoading,
    required String? error,
    required VoidCallback onRetry,
  }) {
    if (isLoading) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: context.h(12)),
        child: Center(
          child: SizedBox(
            height: context.h(20),
            width: context.h(20),
            child: const CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    if (error == null) return null;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: context.h(8)),
      child: Center(
        child: TextButton(
          onPressed: onRetry,
          child: const Text('Retry'),
        ),
      ),
    );
  }

  Future<void> _loadMoreCategories() async {
    if (!_hasMoreCategories ||
        _loadingMoreCategories ||
        _categoryCursor == null) {
      return;
    }
    setState(() {
      _loadingMoreCategories = true;
      _categoryPageError = null;
    });
    try {
      final page = await _fetchCategoryPage(cursor: _categoryCursor);
      if (!mounted) return;
      setState(() {
        final seen = _categories.map((category) => category.id).toSet();
        _categories = _sortedByName(
          [
            ..._categories,
            ...page.items.where((category) => !seen.contains(category.id)),
          ],
          (category) => category.name,
        );
        _categoryCursor = page.cursor ?? _categoryCursor;
        _hasMoreCategories = page.hasMore;
        _loadingMoreCategories = false;
      });
      await _persistCache();
    } catch (error, stackTrace) {
      debugPrint('InventoryManageCategoryScreen category page failed: '
          '$error\n$stackTrace');
      if (!mounted) return;
      setState(() {
        _loadingMoreCategories = false;
        _categoryPageError = 'Unable to load more categories.';
      });
    }
  }

  Future<void> _loadMoreUnits() async {
    if (!_hasMoreUnits || _loadingMoreUnits || _unitCursor == null) return;
    setState(() {
      _loadingMoreUnits = true;
      _unitPageError = null;
    });
    try {
      final page = await _fetchUnitPage(cursor: _unitCursor);
      if (!mounted) return;
      setState(() {
        final seen = _units.map((unit) => unit.id).toSet();
        _units = _sortedByName(
          [..._units, ...page.items.where((unit) => !seen.contains(unit.id))],
          (unit) => unit.name,
        );
        _unitCursor = page.cursor ?? _unitCursor;
        _hasMoreUnits = page.hasMore;
        _loadingMoreUnits = false;
      });
      await _persistCache();
    } catch (error, stackTrace) {
      debugPrint('InventoryManageCategoryScreen unit page failed: '
          '$error\n$stackTrace');
      if (!mounted) return;
      setState(() {
        _loadingMoreUnits = false;
        _unitPageError = 'Unable to load more units.';
      });
    }
  }

  void _upsertCategory(InventoryCategoryModel category) {
    final oldLength = _categories.length;
    final exists = _categories.any((item) => item.id == category.id);
    final categories = _sortedByName(
      [
        ..._categories.where((item) => item.id != category.id),
        category,
      ],
      (item) => item.name,
    );
    if (categories.length > oldLength && oldLength > 0) {
      categories.removeRange(oldLength, categories.length);
      _hasMoreCategories = true;
    }
    _categories = categories;
    _categoryCursor =
        _categories.isEmpty ? null : _categoryCursorFor(_categories.last);
    if (!exists && oldLength == 0) {
      _hasMoreCategories = false;
    }
  }

  void _upsertUnit(UnitModel unit) {
    final oldLength = _units.length;
    final exists = _units.any((item) => item.id == unit.id);
    final units = _sortedByName(
      [..._units.where((item) => item.id != unit.id), unit],
      (item) => item.name,
    );
    if (units.length > oldLength && oldLength > 0) {
      units.removeRange(oldLength, units.length);
      _hasMoreUnits = true;
    }
    _units = units;
    _unitCursor = _units.isEmpty ? null : _unitCursorFor(_units.last);
    if (!exists && oldLength == 0) {
      _hasMoreUnits = false;
    }
  }

  // ── Category actions ──────────────────────────────────────────────

  Future<void> _createCategory() async {
    final created = await CategoryEntryDialog.show<InventoryCategoryModel>(
      context,
      title: 'Create Category',
      editTitle: 'Edit Category',
      nameLabel: 'Category Name *',
      nameHint: 'e.g. Fresh Produce',
      onSave: (name, _) => _categoriesApi.createCategory(name: name),
    );
    if (created == null || !mounted) return;
    setState(() => _upsertCategory(created));
    await _persistCache();
  }

  Future<void> _editCategory(InventoryCategoryModel category) async {
    final updated = await CategoryEntryDialog.show<InventoryCategoryModel>(
      context,
      title: 'Create Category',
      editTitle: 'Edit Category',
      nameLabel: 'Category Name *',
      nameHint: 'e.g. Fresh Produce',
      initialName: category.name,
      onSave: (name, _) async {
        final updated = InventoryCategoryModel(id: category.id, name: name);
        await _categoriesApi.updateCategory(updated);
        return updated;
      },
    );
    if (updated == null || !mounted) return;
    setState(() => _upsertCategory(updated));
    await _persistCache();
  }

  Future<void> _deleteCategory(InventoryCategoryModel category) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => RdxDeleteDialog(
        title: 'Delete Category',
        itemName: category.name,
        deleteButtonLabel: 'Delete Category',
        warningMessage:
            'Materials using this category will keep the old name until re-saved.',
      ),
    );
    if (confirmed != true || !mounted) return;
    await _categoriesApi.deleteCategory(category.id);
    if (!mounted) return;
    setState(() {
      _categories = _categories.where((c) => c.id != category.id).toList();
      _categoryCursor =
          _categories.isEmpty ? null : _categoryCursorFor(_categories.last);
    });
    await _persistCache();
    if (_hasMoreCategories) unawaited(_loadMoreCategories());
  }

  // ── Unit actions ──────────────────────────────────────────────────

  Future<void> _createUnit() async {
    final created = await CategoryEntryDialog.show<UnitModel>(
      context,
      title: 'Create Unit of Measurement',
      editTitle: 'Edit Unit',
      nameLabel: 'Unit Name *',
      nameHint: 'e.g. kg, L, box',
      onSave: (name, _) => _unitsApi.createUnit(name: name),
    );
    if (created == null || !mounted) return;
    setState(() => _upsertUnit(created));
    await _persistCache();
  }

  Future<void> _editUnit(UnitModel unit) async {
    final updated = await CategoryEntryDialog.show<UnitModel>(
      context,
      title: 'Create Unit of Measurement',
      editTitle: 'Edit Unit',
      nameLabel: 'Unit Name *',
      nameHint: 'e.g. kg, L, box',
      initialName: unit.name,
      onSave: (name, _) async {
        final updated = UnitModel(id: unit.id, name: name);
        await _unitsApi.updateUnit(updated);
        return updated;
      },
    );
    if (updated == null || !mounted) return;
    setState(() => _upsertUnit(updated));
    await _persistCache();
  }

  Future<void> _deleteUnit(UnitModel unit) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => RdxDeleteDialog(
        title: 'Delete Unit',
        itemName: unit.name,
        deleteButtonLabel: 'Delete',
        warningMessage:
            'Materials using this unit will keep the old name until re-saved.',
      ),
    );
    if (confirmed != true || !mounted) return;
    await _unitsApi.deleteUnit(unit.id);
    if (!mounted) return;
    setState(() {
      _units = _units.where((u) => u.id != unit.id).toList();
      _unitCursor = _units.isEmpty ? null : _unitCursorFor(_units.last);
    });
    await _persistCache();
    if (_hasMoreUnits) unawaited(_loadMoreUnits());
  }

  // ── Filtering helpers ───────────────────────────────────────────────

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

  List<InventoryCategoryModel> get _filteredCategories {
    final source = _itemQuery.trim().isEmpty
        ? _categories
        : _categories
            .where((c) =>
                c.name.toLowerCase().contains(_itemQuery.trim().toLowerCase()))
            .toList();
    return _sortedByName(source, (c) => c.name);
  }

  List<UnitModel> get _filteredUnits {
    final source = _itemQuery.trim().isEmpty
        ? _units
        : _units
            .where((u) =>
                u.name.toLowerCase().contains(_itemQuery.trim().toLowerCase()))
            .toList();
    return _sortedByName(source, (u) => u.name);
  }

  void _submitSearch(String value) {
    final query = value.trim();
    setState(() => _itemQuery = query);
    if (query.isNotEmpty) unawaited(_loadUntilSearchMatch(query, _section));
  }

  Future<void> _loadUntilSearchMatch(String query, _Section section) async {
    while (mounted && query == _itemQuery && section == _section) {
      final matches = section == _Section.category
          ? _filteredCategories.isNotEmpty
          : _filteredUnits.isNotEmpty;
      final hasMore =
          section == _Section.category ? _hasMoreCategories : _hasMoreUnits;
      if (matches || !hasMore) return;

      final loadedCount =
          section == _Section.category ? _categories.length : _units.length;
      if (section == _Section.category) {
        await _loadMoreCategories();
        if (_categoryPageError != null || _categories.length == loadedCount) {
          return;
        }
      } else {
        await _loadMoreUnits();
        if (_unitPageError != null || _units.length == loadedCount) return;
      }
    }
  }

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
            title: 'Manage Inventory Category',
            showBackButton: true,
          ),
          SizedBox(height: context.h(isNarrow ? 10 : 14)),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: horizontal),
            child: Row(
              children: [
                Expanded(child: _itemSearchBar(context)),
                SizedBox(width: context.w(8)),
                _addButton(context),
              ],
            ),
          ),
          SizedBox(height: context.h(10)),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: horizontal),
            child: Align(
              alignment: Alignment.centerLeft,
              child: _tabs(context, colors),
            ),
          ),
          SizedBox(height: context.h(isNarrow ? 10 : 14)),
          Expanded(
            child: _loading && !_hasLoadedData
                ? const LoadingIndicator()
                : _hasLoadError && !_hasLoadedData
                    ? Center(
                        child: Padding(
                          padding: EdgeInsets.all(context.w(24)),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TextButton(
                                onPressed: _loadAll,
                                child: Text(
                                  'Retry',
                                ),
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
                            if (_hasLoadError)
                              Padding(
                                padding: EdgeInsets.only(
                                  bottom: context.h(8),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    TextButton(
                                      onPressed: _loadAll,
                                      child: Text(
                                        'Retry',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            Expanded(
                              child: _section == _Section.category
                                  ? _categoryContent(context)
                                  : _unitContent(context),
                            ),
                          ],
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  /// Search bar that filters the rows inside the active table.
  Widget _itemSearchBar(BuildContext context) {
    return RdxSearchBar(
      controller: _itemSearchController,
      hintText:
          _section == _Section.category ? 'Search categories' : 'Search units',
      height: RdxSearchBar.standardHeight(context),
      submitOnSearch: true,
      onSubmitted: _submitSearch,
      onClear: () => setState(() => _itemQuery = ''),
    );
  }

  /// Scrollable row of sections.
  Widget _tabs(BuildContext context, AppColorScheme colors) {
    const tags = <(_Section, String)>[
      (_Section.category, 'Categories'),
      (_Section.unit, 'Units of Measurement'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (int i = 0; i < tags.length; i++) ...[
            _tab(context, colors, tags[i].$1, tags[i].$2),
            if (i != tags.length - 1) SizedBox(width: context.w(8)),
          ],
        ],
      ),
    );
  }

  Widget _tab(
    BuildContext context,
    AppColorScheme colors,
    _Section section,
    String label,
  ) {
    final selected = _section == section;
    return InkWell(
      onTap: () {
        setState(() => _section = section);
        if (_itemQuery.isNotEmpty) {
          unawaited(_loadUntilSearchMatch(_itemQuery, section));
        }
      },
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

  Widget _addButton(BuildContext context) {
    final (label, onTap) = switch (_section) {
      _Section.category => ('Add category', _createCategory),
      _Section.unit => ('Add unit', _createUnit),
    };

    return RdxHeaderActionButton(
      label: label,
      onPressed: onTap,
    );
  }

  Widget _categoryContent(BuildContext context) {
    final categories = _filteredCategories;
    if (categories.isEmpty) {
      if (_loadingMoreCategories) return const LoadingIndicator();
      if (_categoryPageError != null) {
        return Center(
          child: TextButton(
            onPressed: () => unawaited(
              _loadUntilSearchMatch(_itemQuery, _Section.category),
            ),
            child: const Text('Retry'),
          ),
        );
      }
      return EmptyState(
        message: _categories.isEmpty
            ? 'No categories yet.'
            : 'No categories match your search.',
      );
    }
    return RdxTable(
      columns: [
        RdxTableColumn(title: 'Category', minWidth: 180, flex: 3),
        RdxTableColumn(
          title: 'Actions',
          minWidth: 90,
          alignment: Alignment.centerRight,
        ),
      ],
      rows: [
        for (final c in categories)
          [
            Text(c.name, style: AppTextStyles.body(context)),
            _actions(
              onEdit: () => _editCategory(c),
              onDelete: () => _deleteCategory(c),
            ),
          ],
      ],
      onScrollNearEnd: _hasMoreCategories ? _loadMoreCategories : null,
      scrollFooter: _pageFooter(
        context,
        isLoading: _loadingMoreCategories,
        error: _categoryPageError,
        onRetry: _loadMoreCategories,
      ),
    );
  }

  Widget _unitContent(BuildContext context) {
    final units = _filteredUnits;
    if (units.isEmpty) {
      if (_loadingMoreUnits) return const LoadingIndicator();
      if (_unitPageError != null) {
        return Center(
          child: TextButton(
            onPressed: () => unawaited(
              _loadUntilSearchMatch(_itemQuery, _Section.unit),
            ),
            child: const Text('Retry'),
          ),
        );
      }
      return EmptyState(
        message:
            _units.isEmpty ? 'No units yet.' : 'No units match your search.',
      );
    }
    return RdxTable(
      columns: [
        RdxTableColumn(title: 'Unit of Measurement', minWidth: 180, flex: 3),
        RdxTableColumn(
          title: 'Actions',
          minWidth: 90,
          alignment: Alignment.centerRight,
        ),
      ],
      rows: [
        for (final u in units)
          [
            Text(u.name, style: AppTextStyles.body(context)),
            _actions(
              onEdit: () => _editUnit(u),
              onDelete: () => _deleteUnit(u),
            ),
          ],
      ],
      onScrollNearEnd: _hasMoreUnits ? _loadMoreUnits : null,
      scrollFooter: _pageFooter(
        context,
        isLoading: _loadingMoreUnits,
        error: _unitPageError,
        onRetry: _loadMoreUnits,
      ),
    );
  }

  Widget _actions({
    required VoidCallback onEdit,
    required VoidCallback onDelete,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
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

class _LoadedInventoryPages<T> {
  const _LoadedInventoryPages({
    required this.items,
    required this.cursor,
    required this.hasMore,
  });

  final List<T> items;
  final InventoryPageCursor? cursor;
  final bool hasMore;
}
