import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/router/app_router.dart';
import '../../core/errors/error_handler.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/error_utils.dart';
import '../../core/utils/responsive.dart';
import '../../models/address_model.dart';
import '../../models/menu_item_model.dart';
import '../../providers/address_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/category_provider.dart';
import '../../providers/filter_provider.dart';
import '../../providers/offer_provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/reward_provider.dart';
import '../../widgets/filter_chip.dart';
import '../../widgets/rdx_header.dart';
import '../../widgets/empty_state_message.dart';
import '../../widgets/rdx_search_bar.dart';
import '../../widgets/priority_bottom_sheet.dart';
import '../../widgets/custom_button.dart';
import 'widgets/menu_item_card.dart';
import '../../widgets/screen_loading_shimmers.dart';

class MenuScreen extends ConsumerStatefulWidget {
  const MenuScreen({super.key});

  @override
  ConsumerState<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends ConsumerState<MenuScreen> {
  final _searchController = TextEditingController();
  int _filterRequestSequence = 0;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _addToCart(MenuItemModel product) async {
    try {
      await ref.read(cartControllerProvider.notifier).addProduct(product);
    } catch (error, stackTrace) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not save your cart change: '
            '${ErrorHandler.handle(error, stackTrace: stackTrace, context: 'Menu', operation: 'add item to cart').message}',
          ),
        ),
      );
    }
  }

  void _submitSearch([String? value]) {
    final query = (value ?? _searchController.text).trim();
    ref.read(searchQueryProvider.notifier).state = query;
  }

  void _clearSearch() {
    ref.read(searchQueryProvider.notifier).state = '';
  }

  Future<void> _openAddressSelector(BuildContext context) async {
    final address = await context.push<AddressModel>(
      AppRoutes.savedAddresses,
      extra: true,
    );
    if (address != null) {
      ref.read(selectedAddressProvider.notifier).state = address;
    }
  }

  List<String> _preparationFilterOptions(
    List<String> configuredOptions,
    List<MenuItemModel> products,
  ) {
    final options = <String>{};
    for (final option in configuredOptions) {
      final value = option.trim();
      if (value.isNotEmpty) options.add(value);
    }

    final productOptions = products
        .map((product) => product.preparation.trim())
        .where((preparation) => preparation.isNotEmpty)
        .toSet()
        .toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    options.addAll(productOptions);
    return options.toList();
  }

  Future<bool> _applyMenuFilters({
    required MenuFilterType filterType,
    required String? filterValue,
    required MenuSortOrder sortOrder,
  }) async {
    final requestSequence = ++_filterRequestSequence;
    final resultController = ref.read(menuFilterResultProvider.notifier);
    resultController.state = const AsyncLoading<List<String>>();

    try {
      final itemIds = await ref.read(productServiceProvider).filterMenuItemIds(
            filterType: filterType.name,
            filterValue: filterValue,
            sortOrder: sortOrder.name,
          );
      if (!mounted || requestSequence != _filterRequestSequence) return false;

      ref.read(selectedFilterTypeProvider.notifier).state = filterType;
      ref.read(selectedFilterValueProvider.notifier).state = filterValue;
      ref.read(selectedMenuSortOrderProvider.notifier).state = sortOrder;
      ref.read(menuProvider.notifier).state = null;
      resultController.state = AsyncData(itemIds);
      return true;
    } catch (error, stackTrace) {
      if (!mounted || requestSequence != _filterRequestSequence) return false;
      final exception = ErrorHandler.handle(
        error,
        stackTrace: stackTrace,
        context: 'Menu',
        operation: 'apply menu filters',
      );
      resultController.state = AsyncError<List<String>>(exception, stackTrace);
      return false;
    }
  }

  Future<void> _selectFilterValue(String? value) async {
    await _applyMenuFilters(
      filterType: ref.read(selectedFilterTypeProvider),
      filterValue: value,
      sortOrder: ref.read(selectedMenuSortOrderProvider),
    );
  }

  void _openFilterSheet(BuildContext context) {
    showPriorityBottomSheet<void>(
      context: context,
      ref: ref,
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(context.w(30)),
        ),
      ),
      builder: (sheetContext) => _FilterTypeSheet(
        onApply: (filterType, sortOrder) => _applyMenuFilters(
          filterType: filterType,
          filterValue: filterType == ref.read(selectedFilterTypeProvider)
              ? ref.read(selectedFilterValueProvider)
              : null,
          sortOrder: sortOrder,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filterType = ref.watch(selectedFilterTypeProvider);
    final filterValue = ref.watch(selectedFilterValueProvider);
    final sortOrder = ref.watch(selectedMenuSortOrderProvider);
    final hasCartOffer = ref.watch(cartProgressOfferProvider) != null;
    final allProductsAsync = ref.watch(productsProvider);
    final preparationsAsync = ref.watch(preparationsProvider);
    final configuredPreparationOptions = preparationsAsync.asData?.value
            .map((preparation) => preparation.name)
            .toList() ??
        const <String>[];
    final allProducts =
        allProductsAsync.asData?.value ?? const <MenuItemModel>[];
    final productPreparationOptions = allProducts
        .map((product) => product.preparation.trim())
        .where((preparation) => preparation.isNotEmpty)
        .toSet()
        .toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    final preparationOptions = _preparationFilterOptions(
      configuredPreparationOptions,
      allProducts,
    );
    final AsyncValue<List<String>> preparationOptionsAsync =
        preparationsAsync.when<AsyncValue<List<String>>>(
      data: (_) => AsyncData<List<String>>(preparationOptions),
      loading: () => const AsyncLoading<List<String>>(),
      error: (error, stackTrace) => productPreparationOptions.isNotEmpty
          ? AsyncData<List<String>>(productPreparationOptions)
          : allProductsAsync.isLoading
              ? const AsyncLoading<List<String>>()
              : AsyncError<List<String>>(error, stackTrace),
    );
    final filterValueOptionsAsync = switch (filterType) {
      MenuFilterType.tag => allProductsAsync.whenData(
          (products) => products
              .expand((product) => product.tags)
              .where((tag) => tag.trim().isNotEmpty)
              .toSet()
              .toList()
            ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase())),
        ),
      MenuFilterType.preparation => preparationOptionsAsync,
      _ => ref.watch(filterValueOptionsProvider),
    };
    final productsAsync = ref.watch(menuProductsProvider);
    final addressesAsync = ref.watch(addressControllerProvider);
    final addresses = addressesAsync.valueOrNull ?? const <AddressModel>[];
    final defaultAddress =
        addresses.where((address) => address.isDefault).firstOrNull;
    final selectedAddress = ref.watch(selectedAddressProvider) ??
        defaultAddress ??
        (addresses.isEmpty ? null : addresses.first);
    final rewardWallet = ref.watch(rewardWalletProvider(0));
    final serverProgressAsync = ref.watch(serverCartOfferProgressProvider);
    final filterResult = ref.watch(menuFilterResultProvider);
    final hasNoProducts = productsAsync.asData?.value.isEmpty ?? false;
    final screenError = screenErrorForValues(
      values: <AsyncValue<dynamic>>[
        allProductsAsync,
        filterValueOptionsAsync,
        productsAsync,
        addressesAsync,
        rewardWallet,
        serverProgressAsync,
        if (filterResult != null) filterResult,
      ],
      onRetry: () {
        ref.invalidate(productsProvider);
        ref.invalidate(categoriesProvider);
        ref.invalidate(tagsProvider);
        ref.invalidate(preparationsProvider);
        ref.invalidate(regionalitiesProvider);
        ref.invalidate(filterValueOptionsProvider);
        ref.invalidate(addressControllerProvider);
        ref.invalidate(rewardWalletProvider(0));
        ref.invalidate(serverCartOfferProgressProvider);
        if (filterResult?.hasError == true) {
          unawaited(
            _applyMenuFilters(
              filterType: filterType,
              filterValue: filterValue,
              sortOrder: sortOrder,
            ),
          );
        }
      },
    );
    if (screenError != null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: screenError,
      );
    }

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        slivers: [
          // Same header box as the home screen (56 + 28 tall below the status
          // bar, same horizontal gutter) so the header doesn't shift when
          // switching between Home and Menu.
          SliverToBoxAdapter(
            child: SizedBox(
              height: context.h(56) + context.h(28),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: context.screenGutter),
                child: RdxHeader(
                  address: selectedAddress,
                  rewardWallet: rewardWallet,
                  onAddressTap: () => _openAddressSelector(context),
                  onRewardsTap: () => context.push(AppRoutes.rewards),
                  onNotificationsTap: () =>
                      context.push(AppRoutes.notifications),
                ),
              ),
            ),
          ),
          SliverPersistentHeader(
            pinned: true,
            delegate: _MenuSearchFilterHeaderDelegate(
              height: context.h(111),
              child: Container(
                color: AppColors.background,
                padding: EdgeInsets.fromLTRB(
                  context.screenGutter,
                  context.h(1),
                  context.screenGutter,
                  context.h(5),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: RdxSearchBar(
                            controller: _searchController,
                            showClearButton: true,
                            onChanged: (_) => setState(() {}),
                            onSubmitted: _submitSearch,
                            onSearch: _submitSearch,
                            onClear: _clearSearch,
                          ),
                        ),
                        SizedBox(width: context.w(8)),
                        Material(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(context.w(12)),
                          child: InkWell(
                            onTap: () => _openFilterSheet(context),
                            borderRadius: BorderRadius.circular(context.w(20)),
                            child: Container(
                              height: context.h(48),
                              width: context.h(48),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceLight,
                                borderRadius:
                                    BorderRadius.circular(context.w(20)),
                                border: Border.all(color: AppColors.border),
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                Icons.tune,
                                color: filterType == MenuFilterType.category &&
                                        sortOrder == MenuSortOrder.none
                                    ? AppColors.textPrimary
                                    : AppColors.primaryRed,
                                size: context.w(24),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: context.h(9)),
                    SizedBox(
                      height: context.h(40),
                      child: filterValueOptionsAsync.when(
                        loading: () => const MenuFilterLoadingShimmer(),
                        error: (err, _) => Text(
                          'Could not load ${filterType.label.toLowerCase()}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.bodySmall(context)
                              .copyWith(color: AppColors.textMuted),
                        ),
                        data: (options) {
                          return Align(
                            alignment: Alignment.centerLeft,
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (filterType == MenuFilterType.category)
                                    Padding(
                                      padding:
                                          EdgeInsets.only(right: context.w(8)),
                                      child: AppFilterChip(
                                        label: 'All',
                                        isSelected: filterValue == null,
                                        onTap: () => _selectFilterValue(null),
                                      ),
                                    ),
                                  ...options.map((value) {
                                    final isSelected = filterValue == value;
                                    return Padding(
                                      padding:
                                          EdgeInsets.only(right: context.w(8)),
                                      child: AppFilterChip(
                                        label: value,
                                        isSelected: isSelected,
                                        onTap: () => _selectFilterValue(value),
                                      ),
                                    );
                                  }),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (hasNoProducts)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Transform.translate(
                offset: Offset(0, -context.h(40)),
                child: const EmptyStateMessage(message: 'No items found'),
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                context.screenGutter,
                context.h(5),
                context.screenGutter,
                context.h(72) + (hasCartOffer ? context.h(60) : 0),
              ),
              sliver: SliverToBoxAdapter(
                child: Column(
                  children: [
                    // Catalogue from Firestore `menu_items`, filtered above.
                    // Grouped by subcategory (headers); cards still show category.
                    productsAsync.when(
                      loading: () => const MenuCatalogLoadingShimmer(),
                      error: (err, _) => Padding(
                        padding: EdgeInsets.symmetric(
                          vertical: context.h(60),
                        ),
                        child: Column(
                          children: [
                            Text(
                              'Could not load menu',
                              style: AppTextStyles.bodyLarge(context),
                            ),
                            SizedBox(height: context.h(10)),
                            Text(
                              err.toString(),
                              style: AppTextStyles.bodySmall(context)
                                  .copyWith(color: AppColors.textMuted),
                              textAlign: TextAlign.center,
                            ),
                            SizedBox(height: context.h(20)),
                            TextButton(
                              onPressed: () {
                                ref.invalidate(productsProvider);
                              },
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                      data: (products) {
                        return LayoutBuilder(
                          builder: (context, constraints) {
                            final spacing = context.w(10);
                            final cardWidth =
                                (constraints.maxWidth - spacing) / 2;

                            return SizedBox(
                              width: constraints.maxWidth,
                              child: Wrap(
                                alignment: WrapAlignment.start,
                                crossAxisAlignment: WrapCrossAlignment.start,
                                spacing: spacing,
                                runSpacing: context.h(8),
                                children: products
                                    .map(
                                      (p) => SizedBox(
                                        width: cardWidth,
                                        child: MenuItemCard(
                                          product: p,
                                          onAdd: () => _addToCart(p),
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                            );
                          },
                        );
                      },
                    ),

                    SizedBox(height: context.h(20)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MenuSearchFilterHeaderDelegate extends SliverPersistentHeaderDelegate {
  final double height;
  final Widget child;

  const _MenuSearchFilterHeaderDelegate({
    required this.height,
    required this.child,
  });

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) =>
      child;

  @override
  bool shouldRebuild(covariant _MenuSearchFilterHeaderDelegate oldDelegate) =>
      height != oldDelegate.height || child != oldDelegate.child;
}

/// Bottom sheet stages selections locally and only applies them on Done.
class _FilterTypeSheet extends ConsumerStatefulWidget {
  final Future<bool> Function(MenuFilterType, MenuSortOrder) onApply;

  const _FilterTypeSheet({required this.onApply});

  @override
  ConsumerState<_FilterTypeSheet> createState() => _FilterTypeSheetState();
}

class _FilterTypeSheetState extends ConsumerState<_FilterTypeSheet> {
  late MenuFilterType _filterType;
  late MenuSortOrder _sortOrder;
  bool _isApplying = false;

  @override
  void initState() {
    super.initState();
    _filterType = ref.read(selectedFilterTypeProvider);
    _sortOrder = ref.read(selectedMenuSortOrderProvider);
  }

  Future<void> _apply() async {
    setState(() => _isApplying = true);
    await widget.onApply(_filterType, _sortOrder);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Widget _option({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final context = this.context;
    return Padding(
      padding: EdgeInsets.only(bottom: context.h(7)),
      child: GestureDetector(
        onTap: _isApplying ? null : onTap,
        child: Container(
          constraints: BoxConstraints(minHeight: context.h(38)),
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: context.w(8),
            vertical: context.h(7),
          ),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.primaryRed.withValues(alpha: 0.12)
                : AppColors.surfaceLight,
            borderRadius: BorderRadius.circular(context.w(10)),
            border: isSelected ? Border.all(color: AppColors.primaryRed) : null,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: isSelected
                      ? AppTextStyles.bodySmallSemi(context)
                          .copyWith(color: AppColors.primaryRed)
                      : AppTextStyles.bodySmall(context)
                          .copyWith(color: AppColors.textPrimary),
                ),
              ),
              if (isSelected) ...[
                SizedBox(width: context.w(3)),
                Icon(
                  Icons.check,
                  color: AppColors.primaryRed,
                  size: context.w(15),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Filter by', style: AppTextStyles.bodyLarge(context)),
                    SizedBox(height: context.h(10)),
                    ...MenuFilterType.values.map((type) {
                      return _option(
                        label: type.label,
                        isSelected: _filterType == type,
                        onTap: () => setState(() => _filterType = type),
                      );
                    }),
                  ],
                ),
              ),
              SizedBox(width: context.w(10)),
              Container(
                width: 1,
                height: context.h(190),
                color: AppColors.border,
              ),
              SizedBox(width: context.w(10)),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Sort by', style: AppTextStyles.bodyLarge(context)),
                    SizedBox(height: context.h(10)),
                    ...MenuSortOrder.values.map((order) {
                      return _option(
                        label: order.label,
                        isSelected: _sortOrder == order,
                        onTap: () => setState(() => _sortOrder = order),
                      );
                    }),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: context.h(8)),
          CustomButton(
            label: 'Done',
            onPressed: _apply,
            isLoading: _isApplying,
          ),
        ],
      ),
    );
  }
}
