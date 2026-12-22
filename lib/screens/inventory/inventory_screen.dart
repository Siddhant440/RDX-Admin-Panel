import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rdx_admin/core/utils/responsive_size.dart';
import 'package:rdx_admin/widgets/buttons/rdx_action_button.dart';
import 'package:rdx_admin/widgets/buttons/rdx_header_action_button.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_table.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../models/inventory_item_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/inventory_provider.dart';
import '../../widgets/reusable_widgets/loading_indicator.dart';
import '../../widgets/reusable_widgets/rdx_search_bar.dart';
import '../../widgets/reusable_widgets/rdx_category_tabs.dart';
import 'add_material_screen.dart';
import 'inventory_item_detail_screen.dart';
import 'inventory_manage_category_screen.dart';
import 'widgets/inventory_stock_display.dart';

class InventoryScreen extends ConsumerStatefulWidget {
  const InventoryScreen({super.key});

  @override
  ConsumerState<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends ConsumerState<InventoryScreen> {
  static const int _categoryPageSize = 10;

  final _searchController = TextEditingController();
  final _categoryScrollController = ScrollController();
  int _visibleCategoryCount = _categoryPageSize;

  /// Separate controllers for Add vs Use so both can be entered at once.
  final Map<String, TextEditingController> _addStockControllers = {};
  final Map<String, TextEditingController> _addPortionControllers = {};
  final Map<String, TextEditingController> _useStockControllers = {};
  final Map<String, TextEditingController> _usePortionControllers = {};

  bool _savingStock = false;
  String? _savingStockActionKey;

  @override
  void initState() {
    super.initState();
    _categoryScrollController.addListener(_loadMoreCategoriesWhenNearEnd);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(inventoryProvider).load();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _categoryScrollController
      ..removeListener(_loadMoreCategoriesWhenNearEnd)
      ..dispose();
    for (final c in _addStockControllers.values) {
      c.dispose();
    }
    for (final c in _addPortionControllers.values) {
      c.dispose();
    }
    for (final c in _useStockControllers.values) {
      c.dispose();
    }
    for (final c in _usePortionControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = ref.watch(inventoryProvider);
    final canEditInventory = ref.watch(
      authProvider.select((auth) => auth.permissions.canEditInventory),
    );
    final colors = AppColors.of(context);
    final isMobile = Responsive.isMobile(context);
    final showCategorySidebar = MediaQuery.sizeOf(context).width >= 1000;
    final pagePad = context.defaultScreenPadding();
    if (provider.isLoading && !provider.hasLoadedOnce) {
      return Scaffold(
        backgroundColor: colors.background,
        body: const SafeArea(child: LoadingIndicator()),
      );
    }

    if (provider.errorMessage != null && provider.items.isEmpty) {
      return Scaffold(
        backgroundColor: colors.background,
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RdxActionButton(
                  label: 'Retry',
                  requiresInternet: true,
                  onPressed: () => provider.refresh(),
                  isPrimary: true,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                pagePad.left,
                pagePad.top,
                pagePad.right,
                context.h(0),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Inventory',
                              style: AppTextStyles.h2(context),
                            ),
                            SizedBox(height: context.h(isMobile ? 2 : 4)),
                            Text(
                              'Track materials, stock and replenishment alerts',
                              style: AppTextStyles.body(context)
                                  .copyWith(color: colors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: context.w(isMobile ? 6 : 12)),
                      if (canEditInventory)
                        RdxHeaderActionButton(
                          label: 'Add Item',
                          onPressed: () => _openAddMaterial(context),
                        ),
                    ],
                  ),
                  SizedBox(height: context.h(isMobile ? 12 : 20)),
                ],
              ),
            ),
            if (provider.refreshError != null ||
                (provider.errorMessage != null && provider.items.isNotEmpty))
              Padding(
                padding: EdgeInsets.fromLTRB(
                  pagePad.left,
                  context.h(8),
                  pagePad.right,
                  context.h(0),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    RdxActionButton(
                      label: 'Retry',
                      onPressed: provider.refreshError != null
                          ? provider.retryAutoRefresh
                          : provider.refresh,
                      isPrimary: true,
                    ),
                  ],
                ),
              ),
            SizedBox(
              height: context.h(52),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: pagePad.left),
                child: _buildFiltersRow(context, provider),
              ),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  pagePad.left,
                  context.h(12),
                  pagePad.right,
                  pagePad.bottom,
                ),
                child: Column(
                  children: [
                    if (!showCategorySidebar) ...[
                      _buildCompactCategoryFilter(context, provider),
                      SizedBox(height: context.h(10)),
                    ],
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (showCategorySidebar) ...[
                            SizedBox(
                              width: context.w(180),
                              child: _buildCategoryPanel(context, provider),
                            ),
                            SizedBox(width: context.w(10)),
                          ],
                          Expanded(
                            child: _buildInventoryTable(
                              context,
                              provider,
                              provider.filteredItems,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _buildStockActions(
                      context,
                      provider,
                      showCategorySidebar: showCategorySidebar,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Stock tabs and search.
  Widget _buildFiltersRow(
    BuildContext context,
    InventoryProvider provider,
  ) {
    return Row(
      children: [
        RdxCategoryTabs(
          labels: const ['Critical'],
          selectedLabel: provider.stockLevelFilter,
          allLabel: 'All',
          onSelected: (label) => _onStockLevelSelected(provider, label),
          expand: false,
        ),
        SizedBox(width: context.w(12)),
        Expanded(
          child: RdxSearchBar(
            controller: _searchController,
            hintText: 'Search materials or categories',
            submitOnSearch: true,
            onSubmitted: provider.setSearch,
            onClear: () => provider.setSearch(''),
            height: RdxSearchBar.standardHeight(context),
          ),
        ),
      ],
    );
  }

  /// Selecting a stock-level tag clears any activity-only stock filter.
  void _onStockLevelSelected(InventoryProvider provider, String label) {
    provider.setStockLevelFilter(label);
  }

  Widget _buildInventoryTable(
    BuildContext context,
    InventoryProvider provider,
    List<InventoryItemModel> items,
  ) {
    if (items.isEmpty && provider.isLoading) {
      return const LoadingIndicator();
    }
    if (items.isEmpty) {
      return Center(
        child: Text(
          'No materials match the current filters.',
          style: AppTextStyles.body(context),
        ),
      );
    }
    final canEdit = ref.watch(
      authProvider.select((auth) => auth.permissions.canEditInventory),
    );
    return RdxTable(
      showFooter: false,
      columns: [
        RdxTableColumn(
          title: 'RAW MATERIAL',
          minWidth: 140,
          flex: 0.8,
        ),
        RdxTableColumn(
          title: 'CURRENT STOCK',
          minWidth: 120,
          flex: 1,
        ),
        RdxTableColumn(
          title: 'ADD STOCK',
          minWidth: 160,
          flex: 1.2,
        ),
        RdxTableColumn(
          title: 'USE STOCK',
          minWidth: 160,
          flex: 1.2,
        ),
        RdxTableColumn(
          title: 'VARIANCE',
          minWidth: 120,
          flex: 0.6,
        ),
        RdxTableColumn(
          title: 'STOCK STATUS',
          minWidth: 120,
          flex: 0.9,
        ),
      ],
      rows: items.map((item) {
        final addController = _addStockControllers.putIfAbsent(
          item.id,
          TextEditingController.new,
        );
        final addPortionController = _addPortionControllers.putIfAbsent(
          item.id,
          TextEditingController.new,
        );
        final useController = _useStockControllers.putIfAbsent(
          item.id,
          TextEditingController.new,
        );
        final usePortionController = _usePortionControllers.putIfAbsent(
          item.id,
          TextEditingController.new,
        );
        return [
          Text(
            item.name,
            style: AppTextStyles.body(context),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            formatInventoryQuantity(item, item.quantity),
            style: AppTextStyles.body(context),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          canEdit
              ? _stockInputField(
                  context,
                  item,
                  addController,
                  addPortionController,
                  isAdd: true,
                  onProcess: () => _saveStockChanges(
                    provider,
                    onlyItemId: item.id,
                    onlyMode: InventoryStockMode.add,
                  ),
                )
              : Text('—', style: AppTextStyles.body(context)),
          canEdit
              ? _stockInputField(
                  context,
                  item,
                  useController,
                  usePortionController,
                  isAdd: false,
                  onProcess: () => _saveStockChanges(
                    provider,
                    onlyItemId: item.id,
                    onlyMode: InventoryStockMode.use,
                  ),
                )
              : Text('—', style: AppTextStyles.body(context)),
          _stockVariance(
            context,
            item,
            addController,
            addPortionController,
            useController,
            usePortionController,
          ),
          InventoryStockStatusBadge(status: item.status),
        ];
      }).toList(),
      scrollFooter: provider.isLoadingMore
          ? Padding(
              padding: EdgeInsets.symmetric(vertical: context.h(12)),
              child: Center(
                child: SizedBox(
                  height: context.h(20),
                  width: context.h(20),
                  child: const CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          : null,
      onScrollNearEnd: provider.hasMore ? provider.loadMore : null,
      onRowTap: (index) => _openItemDetails(context, items[index]),
    );
  }

  Widget _buildCategoryPanel(
    BuildContext context,
    InventoryProvider provider,
  ) {
    final colors = AppColors.of(context);
    final canEdit = ref.watch(
      authProvider.select((auth) => auth.permissions.canEditInventory),
    );
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(context.h(10)),
        border: Border.all(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            height: context.h(48),
            padding: EdgeInsets.symmetric(horizontal: context.w(14)),
            color: colors.surfaceVariant.withValues(alpha: 0.35),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'CATEGORIES',
                    style: AppTextStyles.bodySmallSemi(context).copyWith(
                      color: colors.textMuted,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
                if (canEdit)
                  TextButton(
                    onPressed: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const InventoryManageCategoryScreen(),
                        ),
                      );
                      if (context.mounted) await provider.refresh();
                    },
                    style: TextButton.styleFrom(
                      minimumSize: Size.zero,
                      padding: EdgeInsets.symmetric(
                        horizontal: context.w(4),
                        vertical: context.h(4),
                      ),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      'Edit',
                      style: AppTextStyles.bodySemi(context).copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Divider(height: context.h(1), color: colors.divider),
          Expanded(
            child: Scrollbar(
              controller: _categoryScrollController,
              child: ListView(
                controller: _categoryScrollController,
                primary: false,
                physics: const AlwaysScrollableScrollPhysics(
                  parent: ClampingScrollPhysics(),
                ),
                padding: EdgeInsets.zero,
                children: [
                  _categoryTile(context, provider, 'All'),
                  for (final category in provider.categories
                      .where((category) => category != 'All')
                      .take(_visibleCategoryCount))
                    _categoryTile(context, provider, category),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactCategoryFilter(
    BuildContext context,
    InventoryProvider provider,
  ) {
    return SizedBox(
      width: double.infinity,
      height: context.h(42),
      child: Align(
        alignment: Alignment.centerLeft,
        child: RdxCategoryTabs(
          labels: provider.categories
              .where((category) => category != 'All')
              .toList(),
          selectedLabel: provider.selectedCategory,
          allLabel: 'All',
          onSelected: provider.setCategory,
          expand: false,
          pageSize: _categoryPageSize,
        ),
      ),
    );
  }

  void _loadMoreCategoriesWhenNearEnd() {
    if (!_categoryScrollController.hasClients ||
        _categoryScrollController.position.extentAfter >= 120 ||
        _visibleCategoryCount >=
            ref
                .read(inventoryProvider)
                .categories
                .where((category) => category != 'All')
                .length) {
      return;
    }
    setState(() {
      _visibleCategoryCount += _categoryPageSize;
    });
  }

  Widget _categoryTile(
    BuildContext context,
    InventoryProvider provider,
    String category,
  ) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: provider.selectedCategory == category
              ? null
              : () => provider.setCategory(category),
          child: Container(
            constraints: BoxConstraints(
              minHeight: context.h(46),
            ),
            width: double.infinity,
            padding: EdgeInsets.symmetric(
              horizontal: context.w(12),
              vertical: context.h(10),
            ),
            decoration: BoxDecoration(
              color: provider.selectedCategory == category
                  ? AppColors.primary.withValues(alpha: 0.08)
                  : Colors.transparent,
              border: Border(
                left: BorderSide(
                  color: provider.selectedCategory == category
                      ? AppColors.primary
                      : Colors.transparent,
                  width: 3,
                ),
                bottom: BorderSide(color: AppColors.of(context).divider),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    category == 'All' ? 'All categories' : category,
                    style: provider.selectedCategory == category
                        ? AppTextStyles.bodySemi(context).copyWith(
                            color: AppColors.primary,
                          )
                        : AppTextStyles.body(context).copyWith(
                            color: AppColors.of(context).textPrimary,
                          ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (provider.selectedCategory == category) ...[
                  SizedBox(width: context.w(6)),
                  Icon(
                    Icons.check_circle_outline,
                    color: AppColors.primary,
                    size: context.h(17),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Shared input row for either Add (green) or Use (red).
  Widget _stockInputField(
    BuildContext context,
    InventoryItemModel item,
    TextEditingController controller,
    TextEditingController portionController, {
    required bool isAdd,
    required VoidCallback onProcess,
  }) {
    final hasPortions =
        item.portionSize > 0 && item.portionUnit?.isNotEmpty == true;
    final checkColor = isAdd ? AppColors.success : AppColors.danger;

    return Align(
      alignment: Alignment.centerLeft,
      child: SizedBox(
        width: context.w(168),
        child: Row(
          children: [
            Expanded(
              child: _stockQuantityField(
                context,
                controller,
                suffix: item.unit,
                onSubmitted: (_) => onProcess(),
              ),
            ),
            if (hasPortions) ...[
              Padding(
                padding: EdgeInsets.symmetric(horizontal: context.w(3)),
                child: Text('+', style: AppTextStyles.body(context)),
              ),
              Expanded(
                child: _stockQuantityField(
                  context,
                  portionController,
                  suffix: item.portionUnit!,
                  onSubmitted: (_) => onProcess(),
                ),
              ),
            ],
            AnimatedBuilder(
              animation: Listenable.merge([controller, portionController]),
              builder: (context, _) {
                final invalidUse = !isAdd &&
                    _enteredStockAmount(item, controller, portionController) >
                        item.quantity;
                return IconButton(
                  tooltip: invalidUse
                      ? 'Cannot use more than current stock'
                      : isAdd
                          ? 'Apply add stock'
                          : 'Apply use stock',
                  visualDensity: VisualDensity.compact,
                  constraints: BoxConstraints(
                    minWidth: context.w(30),
                    minHeight: context.h(30),
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: _savingStock || invalidUse ? null : onProcess,
                  icon: _savingStockActionKey ==
                          '${item.id}:${isAdd ? 'add' : 'use'}'
                      ? LoadingIndicator(size: context.h(14))
                      : Icon(
                          Icons.check_circle_outline,
                          size: context.h(20),
                          color: checkColor,
                        ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _stockQuantityField(
    BuildContext context,
    TextEditingController controller, {
    required String suffix,
    ValueChanged<String>? onSubmitted,
  }) {
    final colors = AppColors.of(context);
    return TextField(
      controller: controller,
      enabled: !_savingStock,
      textInputAction: TextInputAction.done,
      onSubmitted: onSubmitted,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [inventoryQuantityInputFormatter()],
      style: AppTextStyles.body(context),
      decoration: InputDecoration(
        suffixText: suffix,
        isDense: true,
        contentPadding: EdgeInsets.symmetric(
          horizontal: context.w(5),
          vertical: context.h(9),
        ),
        suffixStyle: AppTextStyles.bodySemi(context),
        filled: true,
        fillColor: colors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(context.h(8)),
          borderSide: BorderSide(color: colors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(context.h(8)),
          borderSide: BorderSide(color: colors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(context.h(8)),
          borderSide: const BorderSide(color: AppColors.primary),
        ),
      ),
    );
  }

  Widget _stockVariance(
    BuildContext context,
    InventoryItemModel item,
    TextEditingController addController,
    TextEditingController addPortionController,
    TextEditingController useController,
    TextEditingController usePortionController,
  ) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        addController,
        addPortionController,
        useController,
        usePortionController,
      ]),
      builder: (context, _) {
        return InventoryStockVariancePreview(
          item: item,
          addedQuantity: _enteredStockAmount(
            item,
            addController,
            addPortionController,
          ),
          usedQuantity: _enteredStockAmount(
            item,
            useController,
            usePortionController,
          ),
        );
      },
    );
  }

  double _enteredStockAmount(
    InventoryItemModel item,
    TextEditingController stockController,
    TextEditingController portionController,
  ) {
    final whole = double.tryParse(stockController.text.trim()) ?? 0;
    final portions = item.portionSize > 0
        ? double.tryParse(portionController.text.trim()) ?? 0
        : 0;
    return whole + (item.portionSize > 0 ? portions / item.portionSize : 0);
  }

  Widget _buildStockActions(
    BuildContext context,
    InventoryProvider provider, {
    required bool showCategorySidebar,
  }) {
    return Padding(
      padding: EdgeInsets.only(top: context.h(10)),
      child: Row(
        children: [
          if (showCategorySidebar)
            SizedBox(width: context.w(180) + context.w(10)),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    'Showing ${provider.items.length} of '
                    '${provider.totalMatching} '
                    '${provider.totalMatching == 1 ? 'item' : 'items'}'
                    '${provider.isOffline ? ' • offline' : ''}',
                    style: AppTextStyles.body(context).copyWith(
                      color: AppColors.of(context).textSecondary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Parse whole + portion fields into a positive quantity, or null if empty /
  /// invalid.
  double? _parseStockInput(
    InventoryItemModel item,
    TextEditingController? stockCtrl,
    TextEditingController? portionCtrl,
  ) {
    final stockText = stockCtrl?.text.trim() ?? '';
    final portionText = portionCtrl?.text.trim() ?? '';
    if (stockText.isEmpty && portionText.isEmpty) return null;

    final whole = stockText.isEmpty ? 0.0 : double.tryParse(stockText);
    final portions = item.portionSize <= 0
        ? 0.0
        : portionText.isEmpty
            ? 0.0
            : double.tryParse(portionText);

    if (whole == null ||
        portions == null ||
        whole < 0 ||
        portions < 0 ||
        (item.portionSize > 0 &&
            (item.portionUnit == null || item.portionUnit!.isEmpty))) {
      return null;
    }

    final quantity =
        item.portionSize > 0 ? whole + portions / item.portionSize : whole;
    return quantity > 0 ? quantity : null;
  }

  Future<void> _saveStockChanges(
    InventoryProvider provider, {
    String? onlyItemId,
    InventoryStockMode? onlyMode,
  }) async {
    final addChanges = <String, InventoryStockChange>{};
    final useChanges = <String, InventoryStockChange>{};

    for (final item in provider.items) {
      if (onlyItemId != null && item.id != onlyItemId) continue;

      if (onlyMode == null || onlyMode == InventoryStockMode.add) {
        final qty = _parseStockInput(
          item,
          _addStockControllers[item.id],
          _addPortionControllers[item.id],
        );
        // null from validation error → abort entire save
        if (qty == null &&
            ((_addStockControllers[item.id]?.text.trim().isNotEmpty ?? false) ||
                (_addPortionControllers[item.id]?.text.trim().isNotEmpty ??
                    false))) {
          return;
        }
        if (qty != null) {
          addChanges[item.id] = InventoryStockChange(
            mode: InventoryStockMode.add,
            quantity: qty,
            purchaseCost: qty * item.unitCost,
          );
        }
      }

      if (onlyMode == null || onlyMode == InventoryStockMode.use) {
        final qty = _parseStockInput(
          item,
          _useStockControllers[item.id],
          _usePortionControllers[item.id],
        );
        if (qty == null &&
            ((_useStockControllers[item.id]?.text.trim().isNotEmpty ?? false) ||
                (_usePortionControllers[item.id]?.text.trim().isNotEmpty ??
                    false))) {
          return;
        }
        if (qty != null) {
          if (qty > item.quantity) {
            return;
          }
          useChanges[item.id] = InventoryStockChange(
            mode: InventoryStockMode.use,
            quantity: qty,
            purchaseCost: null,
          );
        }
      }
    }

    if (addChanges.isEmpty && useChanges.isEmpty) {
      return;
    }

    setState(() {
      _savingStock = true;
      _savingStockActionKey = onlyItemId != null && onlyMode != null
          ? '$onlyItemId:${onlyMode.name}'
          : null;
    });
    try {
      final failures = <String, String>{};

      // Apply adds first, then uses, so a same-row add+use nets correctly.
      if (addChanges.isNotEmpty) {
        failures.addAll(await provider.applyStockChanges(addChanges));
      }
      if (useChanges.isNotEmpty) {
        failures.addAll(await provider.applyStockChanges(useChanges));
      }

      if (!mounted) return;

      for (final id in {...addChanges.keys, ...useChanges.keys}) {
        if (failures.containsKey(id)) continue;
        if (addChanges.containsKey(id)) {
          _addStockControllers[id]?.clear();
          _addPortionControllers[id]?.clear();
        }
        if (useChanges.containsKey(id)) {
          _useStockControllers[id]?.clear();
          _usePortionControllers[id]?.clear();
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _savingStock = false;
          _savingStockActionKey = null;
        });
      }
    }
  }

  void _openAddMaterial(BuildContext context, {InventoryItemModel? item}) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AddMaterialScreen(existing: item),
      ),
    );
  }

  void _openItemDetails(
    BuildContext context,
    InventoryItemModel item,
  ) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => InventoryItemDetailScreen(item: item),
      ),
    );
  }
}
