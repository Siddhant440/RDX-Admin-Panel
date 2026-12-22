import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rdx_admin/screens/coupons/widgets/coupon_card.dart';
import 'package:rdx_admin/screens/coupons/create_offer_screen.dart';
import 'package:rdx_admin/screens/coupons/create_freebie_screen.dart';
import 'package:rdx_admin/widgets/dialogs/rdx_notice_dialog.dart';
import 'package:rdx_admin/widgets/dialogs/unsaved_changes_dialog.dart';
import '../../core/errors/error_handler.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/responsive_size.dart';
import '../../models/category_model.dart';
import '../../models/coupon_model.dart';
import '../../models/menu_item_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/coupon_provider.dart';
import '../../services/category_service.dart';
import '../../services/menu_service.dart';
import '../../widgets/buttons/rdx_action_button.dart';
import '../../widgets/buttons/rdx_toggle_button.dart';
import '../../widgets/reusable_widgets/rdx_dropdown.dart';
import '../../widgets/reusable_widgets/rdx_multi_select_dropdown.dart';
import '../../widgets/reusable_widgets/rdx_text_field.dart';
import '../../widgets/reusable_widgets/rdx_header.dart';
import '../../widgets/reusable_widgets/promotion_image_selector.dart';

const String _kNoneApplicabilityValue = '__none_applicability__';
const String _kAllCategoryValue = '__all_categories__';
const String _kAllSubCategoryValue = '__all_subcategories__';
const String _kAllItemValue = '__all_items__';

class CreateCouponScreen extends ConsumerStatefulWidget {
  final CouponModel? existing;
  final CouponModel? copyFrom;

  const CreateCouponScreen({
    super.key,
    this.existing,
    this.copyFrom,
  }) : assert(existing == null || copyFrom == null);

  @override
  ConsumerState<CreateCouponScreen> createState() => _CreateCouponScreenState();
}

class _CreateCouponScreenState extends ConsumerState<CreateCouponScreen> {
  final _formScrollController = ScrollController();
  final codeController = TextEditingController();
  final descriptionController = TextEditingController();
  final discountValueController = TextEditingController();
  final minOrderController = TextEditingController();
  final usageLimitController = TextEditingController();
  PromotionImageSelection _imageSelection =
      PromotionImageSelection.template(promotionImageTemplates.first);

  bool get isEdit => widget.existing != null && widget.existing!.id.isNotEmpty;

  // Percentage is the default selection
  DiscountType discountType = DiscountType.percentage;
  DateTime? startDate;
  DateTime? endDate;
  bool isActive = true;
  PromotionAudience audience = PromotionAudience.app;
  bool isLoading = false;
  late String _baselineSnapshot;
  bool _embeddedOfferDirty = false;
  bool _embeddedFreebieDirty = false;
  String? errorMessage;
  String _promotionType = 'Coupons';

  // ── Applicability (subcategory / item) ──────────────────────────────
  final _categoryService = CategoryService();
  final _menuService = MenuService();

  List<CategoryModel> _categories = [];
  bool _categoriesLoading = true;

  List<MenuItemModel> _menuItems = [];
  bool _itemsLoading = true;

  List<String> _selectedCategoryIds = [];
  List<String> _selectedSubCategoryIds = [];
  List<String> _selectedItemIds = [];
  bool _allCategoriesSelected = false;
  bool _allSubCategoriesSelected = false;
  bool _allItemsSelected = false;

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

  List<String> get _categoryOptions =>
      _categories.map((category) => category.id).toList(growable: false);

  List<SubcategoryModel> get _subcategoriesForSelectedCategories {
    final selectedCategories = _categories
        .where((category) => _selectedCategoryIds.contains(category.id));
    return _sortedByName(
      selectedCategories.expand((category) => category.subcategories),
      (subcategory) => subcategory.name,
    );
  }

  List<String> get _subcategoryOptions => _subcategoriesForSelectedCategories
      .map((subcategory) => subcategory.id)
      .toList(growable: false);

  List<MenuItemModel> get _itemsForSelectedSubcategories {
    final selectedSubcategories = _selectedSubCategoryIds.toSet();
    return _sortedByName(
      _menuItems
          .where((item) => selectedSubcategories.contains(item.subCategoryId)),
      (item) => item.name,
    );
  }

  List<String> get _itemOptions => _itemsForSelectedSubcategories
      .map((item) => item.id)
      .toList(growable: false);

  List<String> _orderedIds(
    Iterable<String> selected,
    Iterable<String> options,
  ) {
    final selectedSet = selected.toSet();
    return options.where(selectedSet.contains).toList();
  }

  String _categoryLabel(String id) {
    final match = _categories.where((category) => category.id == id).toList();
    return match.isEmpty ? id : match.first.name;
  }

  String _categoryOptionLabel(String id) {
    if (id == _kNoneApplicabilityValue) return 'None';
    if (id == _kAllCategoryValue) return 'All';
    return _categoryLabel(id);
  }

  Future<void> _loadCategories() async {
    setState(() => _categoriesLoading = true);
    try {
      final categories = _sortedByName(
          await _categoryService.fetchCategories(), (c) => c.name);
      if (!mounted) return;
      final baselineWasUnchanged = _currentFormSnapshot() == _baselineSnapshot;
      setState(() {
        _categories = categories;
        _categoriesLoading = false;
        if (!_allCategoriesSelected &&
            _selectedCategoryIds.isEmpty &&
            _selectedSubCategoryIds.isNotEmpty) {
          _selectedCategoryIds = _categories
              .where((category) => category.subcategories.any(
                    (subcategory) =>
                        _selectedSubCategoryIds.contains(subcategory.id),
                  ))
              .map((category) => category.id)
              .toList();
        }

        if (_allCategoriesSelected) {
          _selectedCategoryIds = _categoryOptions;
        } else {
          _selectedCategoryIds =
              _orderedIds(_selectedCategoryIds, _categoryOptions);
        }

        if (_allCategoriesSelected) {
          _allSubCategoriesSelected = true;
          _selectedSubCategoryIds = _subcategoryOptions;
          _allItemsSelected = true;
          if (!_itemsLoading) _selectedItemIds = _itemOptions;
        } else {
          if (_allSubCategoriesSelected) {
            _selectedSubCategoryIds = _subcategoryOptions;
          } else {
            _selectedSubCategoryIds =
                _orderedIds(_selectedSubCategoryIds, _subcategoryOptions);
          }
          if (!_itemsLoading) {
            if (_allItemsSelected) {
              _selectedItemIds = _itemOptions;
            } else {
              _selectedItemIds = _orderedIds(_selectedItemIds, _itemOptions);
            }
          }
        }
      });
      if (baselineWasUnchanged) {
        _baselineSnapshot = _currentFormSnapshot();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _categoriesLoading = false);
    }
  }

  Future<void> _loadMenuItems() async {
    setState(() => _itemsLoading = true);
    try {
      final items = await _menuService.fetchMenuItems();
      if (!mounted) return;
      final baselineWasUnchanged = _currentFormSnapshot() == _baselineSnapshot;
      setState(() {
        _menuItems = _sortedByName(items, (i) => i.name);
        _itemsLoading = false;
        if (!_categoriesLoading) {
          if (_allItemsSelected) {
            _selectedItemIds = _itemOptions;
          } else {
            _selectedItemIds = _orderedIds(_selectedItemIds, _itemOptions);
          }
        }
      });
      if (baselineWasUnchanged) {
        _baselineSnapshot = _currentFormSnapshot();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _itemsLoading = false);
    }
  }

  String _subCategoryLabel(String id) {
    if (id == _kNoneApplicabilityValue) return 'None';
    if (id == _kAllSubCategoryValue) return 'All';
    final match = _categories
        .expand((c) => c.subcategories)
        .where((s) => s.id == id)
        .toList();
    return match.isEmpty ? id : match.first.name;
  }

  String _itemLabel(String id) {
    if (id == _kNoneApplicabilityValue) return 'None';
    if (id == _kAllItemValue) return 'All';
    final match = _menuItems.where((i) => i.id == id).toList();
    return match.isEmpty ? id : match.first.name;
  }

  @override
  void initState() {
    super.initState();
    if (!ref.read(authProvider).permissions.canEditCoupons) return;

    final existing = widget.existing ?? widget.copyFrom;

    if (existing != null) {
      if (widget.copyFrom == null) {
        codeController.text = existing.code;
      }
      descriptionController.text = existing.description;
      discountValueController.text = existing.discountValue.toString();
      minOrderController.text = existing.minOrderValue?.toString() ?? '';
      usageLimitController.text = existing.usageLimit?.toString() ?? '';
      _imageSelection = PromotionImageSelection.stored(existing.imageUrl);

      discountType = existing.discountType;
      startDate = existing.startDate;
      endDate = existing.endDate;
      isActive = existing.isActive;
      audience = existing.audience;

      _selectedCategoryIds = List<String>.from(existing.applicableCategories);
      _selectedSubCategoryIds = {
        ...existing.applicableSubCategories,
        if (existing.applicableSubCategoryId?.isNotEmpty ?? false)
          existing.applicableSubCategoryId!,
      }.toList();
      _selectedItemIds = {
        ...existing.applicableItemIds,
        if (existing.applicableItemId?.isNotEmpty ?? false)
          existing.applicableItemId!,
      }.toList();
      _allCategoriesSelected = existing.allCategoriesSelected;
      _allSubCategoriesSelected = existing.allSubCategoriesSelected;
      _allItemsSelected = existing.allItemsSelected;
    }

    _baselineSnapshot = _currentFormSnapshot();
    _loadCategories();
    _loadMenuItems();

    for (final c in [
      codeController,
      descriptionController,
      discountValueController,
      minOrderController,
      usageLimitController,
    ]) {
      c.addListener(() => setState(() {}));
    }

    // Clamp percentage value to max 100 while typing
    discountValueController.addListener(_clampPercentage);
  }

  String _currentFormSnapshot() => jsonEncode({
        'code': codeController.text,
        'description': descriptionController.text,
        'discountValue': discountValueController.text,
        'minOrder': minOrderController.text,
        'usageLimit': usageLimitController.text,
        'image': _imageSelection.identity,
        'discountType': discountType.name,
        'startDate': startDate?.toIso8601String(),
        'endDate': endDate?.toIso8601String(),
        'isActive': isActive,
        'audience': audience.name,
        'promotionType': _promotionType,
        'categories': _selectedCategoryIds,
        'subcategories': _selectedSubCategoryIds,
        'items': _selectedItemIds,
        'allCategories': _allCategoriesSelected,
        'allSubcategories': _allSubCategoriesSelected,
        'allItems': _allItemsSelected,
      });

  bool get _hasUnsavedChanges =>
      _currentFormSnapshot() != _baselineSnapshot ||
      _embeddedOfferDirty ||
      _embeddedFreebieDirty;

  Future<void> _handleBack() async {
    if (isLoading) return;
    if (_hasUnsavedChanges && !await confirmDiscardUnsavedChanges(context)) {
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  void _clampPercentage() {
    if (discountType != DiscountType.percentage) return;
    final text = discountValueController.text.trim();
    if (text.isEmpty) return;
    final value = double.tryParse(text);
    if (value != null && value > 100) {
      discountValueController.text = '100';
      discountValueController.selection = TextSelection.fromPosition(
        const TextPosition(offset: 3),
      );
    }
  }

  Future<void> _showNotice(String message) async {
    if (!mounted) return;
    await RdxNoticeDialog.show(context, message: message);
  }

  Future<void> _save() async {
    final code = codeController.text.trim();
    final description = descriptionController.text.trim();
    final discountText = discountValueController.text.trim();
    final minOrderText = minOrderController.text.trim();
    final usageLimitText = usageLimitController.text.trim();

    final discountValue = double.tryParse(discountText);
    final minOrderValue = double.tryParse(minOrderText);
    // Usage limit is optional — empty means unlimited.
    final usageLimit =
        usageLimitText.isEmpty ? null : int.tryParse(usageLimitText);

    if (code.isEmpty) {
      await _showNotice('Please enter a coupon code.');
      return;
    }
    // Description is optional — no validation required.
    if (discountValue == null) {
      await _showNotice('Please enter a discount value.');
      return;
    }
    if (minOrderValue == null) {
      await _showNotice('Please enter a minimum order value.');
      return;
    }
    if (code.length > 15) {
      await _showNotice('Coupon code cannot be longer than 15 characters.');
      return;
    }

    if (discountType == DiscountType.percentage && discountValue > 100) {
      await _showNotice('Discount percentage cannot be more than 100.');
      return;
    }

    if (discountValue <= 0) {
      await _showNotice('Discount value must be greater than 0.');
      return;
    }

    if (minOrderValue < 0) {
      await _showNotice('Minimum order value cannot be negative.');
      return;
    }

    if (usageLimitText.isNotEmpty && (usageLimit == null || usageLimit <= 0)) {
      await _showNotice('Usage limit must be greater than 0 when provided.');
      return;
    }

    if (startDate != null && endDate != null && endDate!.isBefore(startDate!)) {
      await _showNotice('End date cannot be before the start date.');
      return;
    }

    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final imageUrl = await uploadPromotionImage(
        _imageSelection,
        promotionName: code,
        promotionType: 'coupon',
      );
      final coupon = CouponModel(
        // Keep existing ID while editing.
        id: isEdit
            ? widget.existing!.id
            : 'c${DateTime.now().millisecondsSinceEpoch}',
        code: code.toUpperCase(),
        description: description, // may be empty — allowed
        discountType: discountType,
        discountValue: discountValue,
        minOrderValue: minOrderValue,
        usageLimit: usageLimit,
        startDate: startDate,
        endDate: endDate,
        imageUrl: imageUrl,
        isActive: isActive,
        audience: audience,
        status: !isActive
            ? CouponStatus.inactive
            : startDate?.isAfter(DateTime.now()) == true
                ? CouponStatus.scheduled
                : CouponStatus.active,
        applicableCategories:
            _allCategoriesSelected ? const [] : _selectedCategoryIds,
        applicableSubCategories:
            _allSubCategoriesSelected ? const [] : _selectedSubCategoryIds,
        applicableSubCategoryId:
            !_allSubCategoriesSelected && _selectedSubCategoryIds.length == 1
                ? _selectedSubCategoryIds.single
                : null,
        applicableItemIds: _allItemsSelected ? const [] : _selectedItemIds,
        applicableItemId: !_allItemsSelected && _selectedItemIds.length == 1
            ? _selectedItemIds.single
            : null,
        allCategoriesSelected: _allCategoriesSelected,
        allSubCategoriesSelected: _allSubCategoriesSelected,
        allItemsSelected: _allItemsSelected,
      );
      final provider = ref.read(couponProvider);

      final success = isEdit
          ? await provider.updateCoupon(coupon)
          : await provider.createCoupon(coupon);

      if (!mounted) return;

      setState(() => isLoading = false);

      if (success) {
        _baselineSnapshot = _currentFormSnapshot();
        Navigator.of(context).pop(true);
      } else {
        await _showNotice(
          provider.errorMessage ??
              'Could not save the coupon. Check your connection and try again.',
        );
        return;
      }
    } catch (error, stackTrace) {
      if (!mounted) return;
      setState(() => isLoading = false);
      final mappedError = ErrorHandler.handle(
        error,
        stackTrace: stackTrace,
        context: 'CreateCouponScreen',
        operation: 'saveCoupon',
      );
      await _showNotice(
        mappedError.message,
      );
    } finally {
      if (mounted && isLoading) {
        setState(() => isLoading = false);
      }
    }
  }

  @override
  void dispose() {
    discountValueController.removeListener(_clampPercentage);
    codeController.dispose();
    descriptionController.dispose();
    discountValueController.dispose();
    minOrderController.dispose();
    usageLimitController.dispose();
    _formScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(
      authProvider.select((auth) => auth.permissions.canEditCoupons),
    )) {
      return const Scaffold(
        body: Center(child: Text('Coupons and offers are admin-only.')),
      );
    }
    final colors = AppColors.of(context);
    final narrow = MediaQuery.sizeOf(context).width < 900;

    final parsedDiscount = double.tryParse(discountValueController.text.trim());

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        backgroundColor: colors.background,
        body: Column(
          children: [
            RdxHeader(
              title: isEdit ? 'Edit Coupon' : 'Create Promotion',
              showBackButton: true,
              onBack: _handleBack,
            ),
            Expanded(
              child: IndexedStack(
                index: !isEdit
                    ? switch (_promotionType) {
                        'Offers' => 1,
                        'Freebies' => 2,
                        _ => 0,
                      }
                    : 0,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final form = _formContent(context, colors);
                      final pagePadding = Responsive.pagePadding(context);
                      final columns = Responsive.gridColumns(context);
                      final spacing = context.w(16);
                      final previewCardWidth = (constraints.maxWidth -
                              pagePadding.horizontal -
                              ((columns - 1) * spacing)) /
                          columns;
                      final previewCoupon = CouponModel(
                        id: 'draft',
                        code: codeController.text.trim().isEmpty
                            ? 'ABC123'
                            : codeController.text.trim().toUpperCase(),
                        description: descriptionController.text.trim(),
                        discountType: discountType,
                        discountValue: parsedDiscount ?? 0,
                        minOrderValue:
                            double.tryParse(minOrderController.text.trim()),
                        usageLimit:
                            int.tryParse(usageLimitController.text.trim()),
                        startDate: startDate,
                        endDate: endDate,
                        imageUrl: _imageSelection.previewValue,
                        isActive: isActive,
                        audience: audience,
                        status: !isActive
                            ? CouponStatus.inactive
                            : startDate?.isAfter(DateTime.now()) == true
                                ? CouponStatus.scheduled
                                : CouponStatus.active,
                      );
                      final preview = CouponCard(
                        coupon: previewCoupon,
                        previewImageProvider: _imageSelection.imageProvider,
                        onActions: (_) {},
                      );

                      // ── Narrow (mobile / tablet) ───────────────────────────────
                      if (narrow) {
                        return Scrollbar(
                          controller: _formScrollController,
                          thumbVisibility: true,
                          child: SingleChildScrollView(
                            controller: _formScrollController,
                            padding: EdgeInsets.fromLTRB(
                              Responsive.pageHorizontal(context),
                              context.h(16),
                              Responsive.pageHorizontal(context),
                              context.h(28),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                form,
                                SizedBox(height: context.h(20)),
                                Center(
                                  child: Text(
                                    'Preview',
                                    style: AppTextStyles.bodyLargeSemi(context)
                                        .copyWith(color: colors.textPrimary),
                                  ),
                                ),
                                SizedBox(height: context.h(10)),
                                SizedBox(
                                  width: double.infinity,
                                  child: Center(
                                    child: SizedBox(
                                      width: previewCardWidth,
                                      child: preview,
                                    ),
                                  ),
                                ),
                                SizedBox(height: context.h(20)),
                                _actionButtons(context),
                              ],
                            ),
                          ),
                        );
                      }

                      // ── Wide (desktop) ─────────────────────────────────────────
                      return Padding(
                        padding: EdgeInsets.fromLTRB(
                          Responsive.pageHorizontal(context),
                          context.h(16),
                          Responsive.pageHorizontal(context),
                          context.h(24),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: Scrollbar(
                                controller: _formScrollController,
                                thumbVisibility: true,
                                child: SingleChildScrollView(
                                  controller: _formScrollController,
                                  padding:
                                      EdgeInsets.only(right: context.w(22)),
                                  child: form,
                                ),
                              ),
                            ),
                            VerticalDivider(
                              width: context.w(1),
                              thickness: context.h(1),
                              color: colors.border,
                            ),
                            SizedBox(
                              width: previewCardWidth + context.w(22),
                              child: Padding(
                                padding: EdgeInsets.only(left: context.w(22)),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      'Preview',
                                      style:
                                          AppTextStyles.bodyLargeSemi(context)
                                              .copyWith(
                                                  color: colors.textPrimary),
                                    ),
                                    SizedBox(height: context.h(10)),
                                    SizedBox(
                                      width: previewCardWidth,
                                      child: preview,
                                    ),
                                    const Spacer(),
                                    _actionButtons(context),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  if (!isEdit)
                    CreateOfferScreen(
                      embedded: true,
                      promotionType: _promotionType,
                      sharedAudience: audience,
                      onAudienceChanged: (value) {
                        setState(() => audience = value);
                      },
                      onPromotionTypeChanged: (value) {
                        setState(() => _promotionType = value);
                      },
                      onDirtyChanged: (dirty) {
                        if (_embeddedOfferDirty != dirty) {
                          setState(() => _embeddedOfferDirty = dirty);
                        }
                      },
                      onCreated: () {
                        if (mounted) Navigator.of(context).pop();
                      },
                    ),
                  if (!isEdit)
                    CreateFreebieScreen(
                      embedded: true,
                      promotionType: _promotionType,
                      sharedAudience: audience,
                      onAudienceChanged: (value) {
                        setState(() => audience = value);
                      },
                      onPromotionTypeChanged: (value) {
                        setState(() => _promotionType = value);
                      },
                      onDirtyChanged: (dirty) {
                        if (_embeddedFreebieDirty != dirty) {
                          setState(() => _embeddedFreebieDirty = dirty);
                        }
                      },
                      onCreated: () {
                        if (mounted) Navigator.of(context).pop();
                      },
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _formContent(BuildContext context, AppColorScheme colors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionCard(
          context,
          icon: Icons.visibility_outlined,
          title: 'Promotion Channel',
          children: [
            RdxDropdown<String>(
              label: 'Show On *',
              value: audience.name,
              items: const ['app', 'pos'],
              labelBuilder: (value) => value == 'pos' ? 'Live POS' : 'User App',
              hint: 'Select where this coupon is available',
              onChanged: (value) {
                if (value == null) return;
                setState(() {
                  audience = PromotionAudienceX.fromString(value);
                });
              },
            ),
            SizedBox(height: context.h(16)),
            Row(
              children: [
                RdxToggleButton(
                  value: isActive,
                  activeColor: AppColors.primary,
                  onChanged: (value) => setState(() => isActive = value),
                ),
                SizedBox(width: context.w(10)),
                Expanded(
                  child: Text(
                    isActive ? 'Active' : 'Inactive',
                    style: AppTextStyles.body(context).copyWith(
                      color: isActive ? AppColors.success : colors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        if (!isEdit) ...[
          SizedBox(height: context.h(20)),
          _promotionTypeSection(context),
        ],
        SizedBox(height: context.h(20)),
        _sectionCard(
          context,
          icon: Icons.local_offer_outlined,
          title: 'Coupon Basics',
          children: [
            RdxTextField(
              controller: codeController,
              label: 'Coupon Code *',
              hint: 'Create coupon code',
              maxLength: 10,
              inputFormatters: [
                LengthLimitingTextInputFormatter(15),
                FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9]')),
              ],
            ),
            SizedBox(height: context.h(16)),
            RdxTextField(
              controller: descriptionController,
              maxLength: 30,
              label: 'Description',
              maxLines: 3,
              hint: 'Enter coupon description',
            ),
            SizedBox(height: context.h(16)),
            PromotionImageSelector(
              selection: _imageSelection,
              onChanged: (selection) =>
                  setState(() => _imageSelection = selection),
            ),
            SizedBox(height: context.h(16)),
            LayoutBuilder(builder: (context, c) {
              final stack = c.maxWidth < 420;
              final typeField = _discountTypeDropdown(context, colors);
              final valueField = RdxTextField(
                controller: discountValueController,
                maxLength: 4,
                label: 'Discount Value *',
                hint: discountType == DiscountType.percentage
                    ? 'Enter Discount Percentage'
                    : 'Enter Discount Amount',
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                ],
              );
              if (stack) {
                return Column(
                  children: [
                    typeField,
                    SizedBox(height: context.h(16)),
                    valueField,
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: typeField),
                  SizedBox(width: context.w(16)),
                  Expanded(child: valueField),
                ],
              );
            }),
            SizedBox(height: context.h(16)),
            RdxTextField(
              controller: minOrderController,
              maxLength: 8,
              label: 'Minimum Order Value (₹) *',
              hint: 'Enter minimum eligible order amount',
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
              ],
            ),
          ],
        ),
        SizedBox(height: context.h(20)),
        _sectionCard(
          context,
          icon: Icons.category_outlined,
          title: 'Applicability (Optional)',
          children: [
            Text(
              'Choose one or more categories, subcategories, and items. '
              'Select All at a level to include everything below it.',
              style: AppTextStyles.body(context)
                  .copyWith(color: colors.textSecondary),
            ),
            SizedBox(height: context.h(16)),
            RdxMultiDropdown<String>(
              label: 'Category',
              value: _allCategoriesSelected
                  ? const [_kAllCategoryValue]
                  : _selectedCategoryIds,
              items: [
                _kNoneApplicabilityValue,
                _kAllCategoryValue,
                ..._categoryOptions,
              ],
              labelBuilder: _categoryOptionLabel,
              hint: _categoriesLoading ? 'Loading...' : 'Select categories',
              allOptionValue: _kAllCategoryValue,
              clearOptionValue: _kNoneApplicabilityValue,
              selectedOptionsFirst: true,
              searchable: true,
              searchHint: 'Search categories',
              enabled: !_categoriesLoading,
              onChanged: _categoriesLoading
                  ? null
                  : (values) {
                      if (values.contains(_kAllCategoryValue)) {
                        setState(() {
                          _selectedCategoryIds = _categoryOptions;
                          _allCategoriesSelected = true;
                          _selectedSubCategoryIds = _subcategoryOptions;
                          _allSubCategoriesSelected = true;
                          _selectedItemIds = _itemOptions;
                          _allItemsSelected = true;
                        });
                        return;
                      }
                      final selected = _orderedIds(
                        values.where((value) =>
                            value != _kNoneApplicabilityValue &&
                            value != _kAllCategoryValue),
                        _categoryOptions,
                      );
                      setState(() {
                        _selectedCategoryIds = selected;
                        _allCategoriesSelected = false;
                        _selectedSubCategoryIds = [];
                        _allSubCategoriesSelected = false;
                        _selectedItemIds = [];
                        _allItemsSelected = false;
                      });
                    },
            ),
            SizedBox(height: context.h(16)),
            LayoutBuilder(builder: (context, c) {
              final stack = c.maxWidth < 420;
              final subCategoryEnabled = !_categoriesLoading &&
                  !_allCategoriesSelected &&
                  _selectedCategoryIds.isNotEmpty;
              final subCategoryField = RdxMultiDropdown<String>(
                label: 'Subcategory',
                value: _allSubCategoriesSelected
                    ? const [_kAllSubCategoryValue]
                    : _selectedSubCategoryIds,
                items: [
                  _kNoneApplicabilityValue,
                  _kAllSubCategoryValue,
                  ..._subcategoryOptions,
                ],
                labelBuilder: _subCategoryLabel,
                allOptionValue: _kAllSubCategoryValue,
                clearOptionValue: _kNoneApplicabilityValue,
                selectedOptionsFirst: true,
                searchable: true,
                searchHint: 'Search subcategories',
                hint:
                    _categoriesLoading ? 'Loading...' : 'Select subcategories',
                enabled: subCategoryEnabled,
                onChanged: !subCategoryEnabled
                    ? null
                    : (values) {
                        if (values.contains(_kAllSubCategoryValue)) {
                          setState(() {
                            _selectedSubCategoryIds = _subcategoryOptions;
                            _allSubCategoriesSelected = true;
                            _selectedItemIds = _itemOptions;
                            _allItemsSelected = true;
                          });
                          return;
                        }
                        final selected = _orderedIds(
                          values.where((value) =>
                              value != _kNoneApplicabilityValue &&
                              value != _kAllSubCategoryValue),
                          _subcategoryOptions,
                        );
                        setState(() {
                          _selectedSubCategoryIds = selected;
                          _allSubCategoriesSelected = false;
                          _selectedItemIds = [];
                          _allItemsSelected = false;
                        });
                      },
              );
              final itemEnabled = !_itemsLoading &&
                  !_allCategoriesSelected &&
                  !_allSubCategoriesSelected &&
                  _selectedSubCategoryIds.isNotEmpty;
              final itemField = RdxMultiDropdown<String>(
                label: 'Item',
                value: _allItemsSelected
                    ? const [_kAllItemValue]
                    : _selectedItemIds,
                items: [
                  _kNoneApplicabilityValue,
                  _kAllItemValue,
                  ..._itemOptions,
                ],
                labelBuilder: _itemLabel,
                allOptionValue: _kAllItemValue,
                clearOptionValue: _kNoneApplicabilityValue,
                selectedOptionsFirst: true,
                searchable: true,
                searchHint: 'Search items',
                hint: _itemsLoading ? 'Loading...' : 'Select items',
                enabled: itemEnabled,
                onChanged: !itemEnabled
                    ? null
                    : (values) {
                        if (values.contains(_kAllItemValue)) {
                          setState(() {
                            _selectedItemIds = _itemOptions;
                            _allItemsSelected = true;
                          });
                          return;
                        }
                        final selected = _orderedIds(
                          values.where((value) =>
                              value != _kNoneApplicabilityValue &&
                              value != _kAllItemValue),
                          _itemOptions,
                        );
                        setState(() {
                          _selectedItemIds = selected;
                          _allItemsSelected = false;
                        });
                      },
              );
              if (stack) {
                return Column(
                  children: [
                    subCategoryField,
                    SizedBox(height: context.h(16)),
                    itemField,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: subCategoryField),
                  SizedBox(width: context.w(16)),
                  Expanded(child: itemField),
                ],
              );
            }),
          ],
        ),
        SizedBox(height: context.h(20)),
        _sectionCard(
          context,
          icon: Icons.confirmation_number_outlined,
          title: 'Usage Limit (Optional)',
          children: [
            RdxTextField(
              controller: usageLimitController,
              maxLength: 5,
              label: 'Usage Limit',
              hint: 'Leave empty for unlimited uses',
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            ),
          ],
        ),
        SizedBox(height: context.h(20)),
        _sectionCard(
          context,
          icon: Icons.event_outlined,
          title: 'Validity (Optional)',
          children: [
            LayoutBuilder(builder: (context, constraints) {
              final startDateField = _optionalDateField(
                context,
                label: 'Start Date (Optional)',
                date: startDate,
                onPick: (date) => setState(() {
                  startDate = date;
                  if (endDate != null && endDate!.isBefore(date)) {
                    endDate = null;
                  }
                }),
                onClear: () => setState(() => startDate = null),
              );
              final endDateField = _optionalDateField(
                context,
                label: 'End Date (Optional)',
                date: endDate,
                onPick: (date) => setState(() => endDate = date),
                onClear: () => setState(() => endDate = null),
                firstDate: startDate ?? DateTime(2024),
              );
              if (constraints.maxWidth < 420) {
                return Column(
                  children: [
                    startDateField,
                    SizedBox(height: context.h(16)),
                    endDateField,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: startDateField),
                  SizedBox(width: context.w(16)),
                  Expanded(child: endDateField),
                ],
              );
            }),
          ],
        ),
      ],
    );
  }

  Widget _promotionTypeSection(BuildContext context) => _sectionCard(
        context,
        icon: Icons.tune,
        title: 'Promotion Type',
        children: [
          RdxDropdown<String>(
            label: 'What would you like to create? *',
            value: _promotionType,
            items: const ['Coupons', 'Offers', 'Freebies'],
            labelBuilder: (value) => value,
            onChanged: (value) {
              if (value == null || value == _promotionType) return;
              setState(() => _promotionType = value);
            },
          ),
        ],
      );

  Widget _actionButtons(BuildContext context) => Row(
        children: [
          Expanded(
            child: RdxActionButton.discard(
              onPressed: isLoading ? null : _handleBack,
            ),
          ),
          SizedBox(width: context.w(10)),
          Expanded(
            child: RdxActionButton.save(
              label: isEdit ? 'Update' : 'Done',
              isLoading: isLoading,
              onPressed: _save,
            ),
          ),
        ],
      );

  Widget _sectionCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required List<Widget> children,
  }) {
    final colors = AppColors.of(context);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(context.h(20)),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(context.h(14)),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: context.h(18), color: AppColors.primary),
              SizedBox(width: context.w(8)),
              Text(
                title,
                style: AppTextStyles.bodyLargeSemi(context),
              ),
            ],
          ),
          SizedBox(height: context.h(16)),
          ...children,
        ],
      ),
    );
  }

  Widget _discountTypeDropdown(BuildContext context, AppColorScheme colors) {
    return RdxDropdown<DiscountType>(
      label: 'Discount Type *',
      value: discountType,
      items: const [DiscountType.percentage, DiscountType.flat],
      labelBuilder: (v) =>
          v == DiscountType.percentage ? 'Percentage (%)' : 'Flat Amount (₹)',
      onChanged: (v) {
        if (v != null) {
          setState(() {
            discountType = v;
            // Re-clamp if switching back to percentage
            if (v == DiscountType.percentage) {
              _clampPercentage();
            }
          });
        }
      },
    );
  }

  Widget _datePickerField(
    DateTime? date,
    ValueChanged<DateTime> onPick, {
    DateTime? firstDate,
  }) {
    return Builder(builder: (context) {
      final colors = AppColors.of(context);
      final fieldHeight = RdxTextField.singleLineHeight(context);
      final minimumDate = firstDate ?? DateTime(2024);
      final lastDate = DateTime(2030);
      final today = DateTime.now();
      final initialDate = today.isBefore(minimumDate)
          ? minimumDate
          : today.isAfter(lastDate)
              ? lastDate
              : today;
      return InkWell(
        borderRadius: BorderRadius.circular(context.h(8)),
        onTap: () async {
          final picked = await showDatePicker(
            context: context,
            initialDate: initialDate,
            firstDate: minimumDate,
            lastDate: lastDate,
            builder: (context, child) {
              final theme = Theme.of(context);
              return Theme(
                data: theme.copyWith(
                  colorScheme: theme.colorScheme.copyWith(
                    primary: colors.primary,
                    onPrimary: AppColors.white,
                    surface: colors.surface,
                    onSurface: colors.textPrimary,
                  ),
                  datePickerTheme: DatePickerThemeData(
                    backgroundColor: colors.surface,
                    surfaceTintColor: Colors.transparent,
                    headerBackgroundColor: colors.primary,
                    headerForegroundColor: AppColors.white,
                    todayBackgroundColor: WidgetStatePropertyAll(
                      colors.primary.withValues(alpha: 0.12),
                    ),
                    todayForegroundColor: WidgetStatePropertyAll(
                      colors.primary,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(context.h(16)),
                    ),
                  ),
                  dialogTheme: DialogThemeData(
                    backgroundColor: colors.surface,
                    surfaceTintColor: Colors.transparent,
                    elevation: 10,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(context.h(16)),
                    ),
                  ),
                ),
                child: child!,
              );
            },
          );
          if (picked != null) onPick(picked);
        },
        child: SizedBox(
          height: fieldHeight,
          child: Container(
            alignment: Alignment.centerLeft,
            padding: EdgeInsets.symmetric(
              horizontal: RdxTextField.horizontalPad(context),
            ),
            decoration: BoxDecoration(
              color: date != null ? colors.surface : colors.surfaceVariant,
              borderRadius: BorderRadius.circular(context.h(8).clamp(6.0, 8.0)),
              border: Border.all(color: colors.border),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.calendar_today_outlined,
                  size: context.h(14),
                  color: colors.textMuted,
                ),
                SizedBox(width: context.w(8)),
                Text(
                  date == null ? 'Select date' : Formatters.date(date),
                  style: AppTextStyles.body(context).copyWith(
                      color:
                          date == null ? colors.textMuted : colors.textPrimary),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _optionalDateField(
    BuildContext context, {
    required String label,
    required DateTime? date,
    required ValueChanged<DateTime> onPick,
    required VoidCallback onClear,
    DateTime? firstDate,
  }) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyles.body(context).copyWith(color: colors.textMuted),
        ),
        SizedBox(height: context.h(6)),
        Row(
          children: [
            Expanded(
              child: _datePickerField(
                date,
                onPick,
                firstDate: firstDate,
              ),
            ),
            if (date != null)
              IconButton(
                tooltip: 'Clear date',
                onPressed: onClear,
                icon: Icon(
                  Icons.close_rounded,
                  color: colors.textMuted,
                  size: context.h(18),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
