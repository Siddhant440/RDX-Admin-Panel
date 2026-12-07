import 'package:flutter/material.dart';
import 'package:rdx_admin/core/theme/app_colors.dart';
import 'package:rdx_admin/core/theme/text_styles.dart';
import 'package:rdx_admin/core/utils/responsive_size.dart';
import 'package:rdx_admin/core/store/inventory_cache.dart';
import 'package:rdx_admin/models/inventory_category_model.dart';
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

class InventoryManageCategoryScreen extends StatefulWidget {
  const InventoryManageCategoryScreen({
    super.key,
    this.fetchCategories,
    this.fetchUnits,
    this.cache,
  });

  final Future<List<InventoryCategoryModel>> Function()? fetchCategories;
  final Future<List<UnitModel>> Function()? fetchUnits;
  final InventoryCache? cache;

  @override
  State<InventoryManageCategoryScreen> createState() =>
      _InventoryManageCategoryScreenState();
}

class _InventoryManageCategoryScreenState
    extends State<InventoryManageCategoryScreen> {
  static const int _pageSize = 5;
  static const String _cacheKey = 'inventory_manage_category_tables';

  final _itemSearchController = TextEditingController();
  late final InventoryCache _cache;
  InventoryCategoryService? _categoryService;
  UnitService? _unitService;

  _Section _section = _Section.category;
  bool _loading = true;
  bool _hasLoadedData = false;
  bool _hasLoadError = false;

  /// Filters the rows shown inside the active table (category or unit names).
  String _itemQuery = '';

  List<InventoryCategoryModel> _categories = [];
  List<UnitModel> _units = [];
  final Map<String, int> _visibleCounts = {};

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
    setState(() {
      _loading = !_hasLoadedData;
      _hasLoadError = false;
    });
    try {
      final cached = await _cache.read(_cacheKey);
      if (!mounted) return;
      if (cached != null) {
        setState(() {
          _restoreCache(cached);
          _hasLoadedData = true;
          _loading = false;
        });
      }

      final results = await Future.wait([
        widget.fetchCategories?.call() ?? _categoriesApi.fetchCategories(),
        widget.fetchUnits?.call() ?? _unitsApi.fetchUnits(),
      ]);
      if (!mounted) return;
      setState(() {
        _categories = _sortedByName(
          results[0] as List<InventoryCategoryModel>,
          (c) => c.name,
        );
        _units = _sortedByName(results[1] as List<UnitModel>, (u) => u.name);
        _hasLoadedData = true;
        _loading = false;
      });
      await _persistCache();
    } catch (e, st) {
      debugPrint('InventoryManageCategoryScreen._loadAll failed: $e\n$st');
      if (!mounted) return;
      setState(() {
        _loading = false;
        _hasLoadError = true;
      });
    }
  }

  void _restoreCache(Map<String, dynamic> cached) {
    _categories = _sortedByName(
      _decodeList(
        cached['categories'],
        (map) => InventoryCategoryModel(
          id: '${map['id'] ?? ''}',
          name: '${map['name'] ?? ''}',
        ),
      ),
      (category) => category.name,
    );
    _units = _sortedByName(
      _decodeList(
        cached['units'],
        (map) => UnitModel(
          id: '${map['id'] ?? ''}',
          name: '${map['name'] ?? ''}',
        ),
      ),
      (unit) => unit.name,
    );
    _visibleCounts.clear();
    final counts = cached['visible_counts'];
    if (counts is Map) {
      for (final entry in counts.entries) {
        final count = int.tryParse('${entry.value}');
        if (count != null && count > 0) {
          _visibleCounts['${entry.key}'] = count;
        }
      }
    }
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
      'visible_counts': _visibleCounts,
    });
  }

  int _visibleCount(String key, int total) =>
      (_visibleCounts[key] ?? _pageSize).clamp(0, total);

  Future<void> _loadMore(String key) async {
    setState(() {
      _visibleCounts[key] = (_visibleCounts[key] ?? _pageSize) + _pageSize;
    });
    await _persistCache();
  }

  Widget? _loadMoreFooter(
    BuildContext context,
    String key,
    int totalCount,
  ) {
    if (_visibleCount(key, totalCount) >= totalCount) return null;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: context.h(8)),
      child: Align(
        alignment: Alignment.center,
        child: OutlinedButton.icon(
          onPressed: () => _loadMore(key),
          icon: Icon(Icons.expand_more_rounded, size: context.h(18)),
          label: const Text('Load more'),
        ),
      ),
    );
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
    setState(
      () =>
          _categories = _sortedByName([..._categories, created], (c) => c.name),
    );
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
    setState(() {
      _categories = _sortedByName(
        [
          for (final c in _categories)
            if (c.id == updated.id) updated else c,
        ],
        (c) => c.name,
      );
    });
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
    });
    await _persistCache();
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
    setState(() => _units = _sortedByName([..._units, created], (u) => u.name));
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
    setState(() {
      _units = _sortedByName(
        [
          for (final u in _units)
            if (u.id == updated.id) updated else u,
        ],
        (u) => u.name,
      );
    });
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
    });
    await _persistCache();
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
      onSubmitted: (value) => setState(() => _itemQuery = value.trim()),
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
      return EmptyState(
        message: _categories.isEmpty
            ? 'No categories yet.'
            : 'No categories match your search.',
      );
    }
    final visibleCategories =
        categories.take(_visibleCount('categories', categories.length));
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
        for (final c in visibleCategories)
          [
            Text(c.name, style: AppTextStyles.body(context)),
            _actions(
              onEdit: () => _editCategory(c),
              onDelete: () => _deleteCategory(c),
            ),
          ],
      ],
      scrollFooter: _loadMoreFooter(
        context,
        'categories',
        categories.length,
      ),
    );
  }

  Widget _unitContent(BuildContext context) {
    final units = _filteredUnits;
    if (units.isEmpty) {
      return EmptyState(
        message:
            _units.isEmpty ? 'No units yet.' : 'No units match your search.',
      );
    }
    final visibleUnits = units.take(_visibleCount('units', units.length));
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
        for (final u in visibleUnits)
          [
            Text(u.name, style: AppTextStyles.body(context)),
            _actions(
              onEdit: () => _editUnit(u),
              onDelete: () => _deleteUnit(u),
            ),
          ],
      ],
      scrollFooter: _loadMoreFooter(context, 'units', units.length),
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
