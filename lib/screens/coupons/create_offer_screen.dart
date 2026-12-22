import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rdx_admin/screens/coupons/widgets/offer_card.dart';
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
import '../../models/offer_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/offer_provider.dart';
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

class CreateOfferScreen extends ConsumerStatefulWidget {
  final OfferModel? existing;
  final OfferModel? copyFrom;
  final VoidCallback? onCreated;
  final bool embedded;
  final String promotionType;
  final ValueChanged<String>? onPromotionTypeChanged;
  final PromotionAudience? sharedAudience;
  final ValueChanged<PromotionAudience>? onAudienceChanged;
  final ValueChanged<bool>? onDirtyChanged;

  const CreateOfferScreen({
    super.key,
    this.existing,
    this.copyFrom,
    this.onCreated,
    this.embedded = false,
    this.promotionType = 'Offers',
    this.onPromotionTypeChanged,
    this.sharedAudience,
    this.onAudienceChanged,
    this.onDirtyChanged,
  }) : assert(existing == null || copyFrom == null);

  @override
  ConsumerState<CreateOfferScreen> createState() => _CreateOfferScreenState();
}

class _CreateOfferScreenState extends ConsumerState<CreateOfferScreen> {
  final _formScrollController = ScrollController();
  final titleController = TextEditingController();
  final descriptionController = TextEditingController();
  final discountValueController = TextEditingController();
  final minOrderController = TextEditingController();
  final maxOrderValueController = TextEditingController();
  final maxDiscountController = TextEditingController();
  final usageLimitController = TextEditingController();
  PromotionImageSelection _imageSelection =
      PromotionImageSelection.template(promotionImageTemplates.first);
  final homePriorityController = TextEditingController(text: '1');

  bool get isEdit => widget.existing != null && widget.existing!.id.isNotEmpty;

  DiscountType discountType = DiscountType.percentage;
  DateTime? startDate;
  DateTime? endDate;
  bool isLoading = false;
  bool autoApply = false;
  bool showOnHome = false;
  bool isActive = true;
  PromotionAudience audience = PromotionAudience.app;
  String? _baselineSnapshot;
  bool? _lastReportedDirty;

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

  List<T> _sortedByName<T>(Iterable<T> items, String Function(T) nameOf) {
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
      _menuItems.where(
        (item) => selectedSubcategories.contains(item.subCategoryId),
      ),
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
    final match = _categories.where((c) => c.id == id).toList();
    return match.isEmpty ? id : match.first.name;
  }

  String _categoryOptionLabel(String id) {
    if (id == _kNoneApplicabilityValue) return 'None';
    if (id == _kAllCategoryValue) return 'All';
    return _categoryLabel(id);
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

  @override
  void initState() {
    super.initState();
    if (!ref.read(authProvider).permissions.canEditCoupons) return;

    final existing = widget.existing ?? widget.copyFrom;
    if (existing != null) {
      titleController.text = existing.title;
      descriptionController.text = existing.description;
      discountValueController.text = existing.discountValue.toString();
      minOrderController.text = existing.minOrderValue?.toString() ?? '';
      maxOrderValueController.text = existing.maxOrderValue?.toString() ?? '';
      maxDiscountController.text = existing.maxDiscount?.toString() ?? '';
      usageLimitController.text = existing.usageLimit?.toString() ?? '';
      _imageSelection = PromotionImageSelection.stored(existing.imageUrl);
      discountType = existing.discountType;
      startDate = existing.startDate;
      endDate = existing.endDate;
      isActive = existing.isActive;
      audience = existing.audience;
      autoApply = existing.autoApply;
      showOnHome = existing.showOnHome;
      homePriorityController.text = existing.homePriority.toString();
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
    if (existing == null && widget.sharedAudience != null) {
      audience = widget.sharedAudience!;
    }

    _baselineSnapshot = _currentFormSnapshot();
    _loadCategories();
    _loadMenuItems();

    for (final control in [
      titleController,
      descriptionController,
      discountValueController,
      minOrderController,
      maxOrderValueController,
      maxDiscountController,
      usageLimitController,
      homePriorityController,
    ]) {
      control.addListener(() => setState(() {}));
    }

    discountValueController.addListener(_clampPercentage);
  }

  String _currentFormSnapshot() => jsonEncode({
        'title': titleController.text,
        'description': descriptionController.text,
        'discountValue': discountValueController.text,
        'minOrder': minOrderController.text,
        'maxOrder': maxOrderValueController.text,
        'maxDiscount': maxDiscountController.text,
        'usageLimit': usageLimitController.text,
        'image': _imageSelection.identity,
        'homePriority': homePriorityController.text,
        'discountType': discountType.name,
        'startDate': startDate?.toIso8601String(),
        'endDate': endDate?.toIso8601String(),
        'active': isActive,
        'audience': audience.name,
        'autoApply': autoApply,
        'showOnHome': showOnHome,
        'categories': _selectedCategoryIds,
        'subcategories': _selectedSubCategoryIds,
        'items': _selectedItemIds,
        'allCategories': _allCategoriesSelected,
        'allSubcategories': _allSubCategoriesSelected,
        'allItems': _allItemsSelected,
      });

  bool get _hasUnsavedChanges =>
      _baselineSnapshot != null && _currentFormSnapshot() != _baselineSnapshot;

  void _reportDirtyChange() {
    final callback = widget.onDirtyChanged;
    if (callback == null) return;
    final isDirty = _hasUnsavedChanges;
    if (_lastReportedDirty == isDirty) return;
    _lastReportedDirty = isDirty;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) callback(isDirty);
    });
  }

  Future<void> _handleBack() async {
    if (isLoading) return;
    if (_hasUnsavedChanges && !await confirmDiscardUnsavedChanges(context)) {
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void didUpdateWidget(covariant CreateOfferScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final sharedAudience = widget.sharedAudience;
    if (sharedAudience != null &&
        sharedAudience != oldWidget.sharedAudience &&
        audience != sharedAudience) {
      audience = sharedAudience;
    }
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
    final title = titleController.text.trim();
    final description = descriptionController.text.trim();
    final discountText = discountValueController.text.trim();
    final minOrderText = minOrderController.text.trim();
    final maxOrderValueText = maxOrderValueController.text.trim();
    final maxDiscountText = maxDiscountController.text.trim();
    final usageLimitText = usageLimitController.text.trim();
    final homePriorityText = homePriorityController.text.trim();

    final discountValue = double.tryParse(discountText);
    final minOrderValue = double.tryParse(minOrderText);
    final parsedMaxOrderValue =
        maxOrderValueText.isEmpty ? null : double.tryParse(maxOrderValueText);
    final parsedMaxDiscount =
        maxDiscountText.isEmpty ? null : double.tryParse(maxDiscountText);
    final maxOrderValue =
        discountType == DiscountType.percentage ? parsedMaxOrderValue : null;
    final maxDiscount =
        discountType == DiscountType.percentage ? parsedMaxDiscount : null;
    final usageLimit =
        usageLimitText.isEmpty ? null : int.tryParse(usageLimitText);
    final homePriority = int.tryParse(homePriorityText) ?? 0;

    if (title.isEmpty) {
      await _showNotice('Please enter an offer title.');
      return;
    }
    if (discountValue == null) {
      await _showNotice('Please enter a discount value.');
      return;
    }
    if (discountValue <= 0) {
      await _showNotice('Discount value must be greater than 0.');
      return;
    }
    if (discountType == DiscountType.percentage && discountValue > 100) {
      await _showNotice('Discount percentage cannot be more than 100.');
      return;
    }
    if (minOrderValue == null) {
      await _showNotice('Please enter a minimum order value.');
      return;
    }
    if (minOrderValue < 0) {
      await _showNotice('Minimum order value cannot be negative.');
      return;
    }
    if (discountType == DiscountType.percentage &&
        maxOrderValueText.isNotEmpty &&
        (parsedMaxOrderValue == null || parsedMaxOrderValue <= 0)) {
      await _showNotice('Maximum order value must be greater than 0.');
      return;
    }
    if (discountType == DiscountType.percentage &&
        maxDiscountText.isNotEmpty &&
        (parsedMaxDiscount == null || parsedMaxDiscount <= 0)) {
      await _showNotice('Maximum discount must be greater than 0.');
      return;
    }
    if (maxOrderValue != null && maxOrderValue < minOrderValue) {
      await _showNotice(
        'Maximum order value cannot be less than the minimum order value.',
      );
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
    if (showOnHome && homePriority < 0) {
      await _showNotice('Home priority must be 0 or greater.');
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      final imageUrl = await uploadPromotionImage(
        _imageSelection,
        promotionName: title,
        promotionType: 'offer',
      );
      final offer = OfferModel(
        id: isEdit ? widget.existing!.id : '',
        title: title,
        description: description,
        discountType: discountType,
        discountValue: discountValue,
        minOrderValue: minOrderValue,
        maxOrderValue: maxOrderValue,
        maxDiscount: maxDiscount,
        usageLimit: usageLimit,
        startDate: startDate,
        endDate: endDate,
        isActive: isActive,
        audience: audience,
        imageUrl: imageUrl,
        status: !isActive
            ? CouponStatus.inactive
            : startDate?.isAfter(DateTime.now()) == true
                ? CouponStatus.scheduled
                : CouponStatus.active,
        autoApply: autoApply,
        showOnHome: showOnHome,
        homePriority: homePriority,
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
      final success = isEdit
          ? await ref.read(offerProvider).updateOffer(offer)
          : await ref.read(offerProvider).createOffer(offer);

      if (!mounted) return;
      setState(() => isLoading = false);

      if (success) {
        _baselineSnapshot = _currentFormSnapshot();
        if (widget.onCreated != null) {
          widget.onCreated!.call();
        } else {
          Navigator.of(context).pop(true);
        }
      } else {
        await _showNotice(
          ref.read(offerProvider).errorMessage ??
              'Could not save the offer. Please try again.',
        );
        return;
      }
    } catch (error, stackTrace) {
      if (!mounted) return;
      setState(() => isLoading = false);
      final mappedError = ErrorHandler.handle(
        error,
        stackTrace: stackTrace,
        context: 'CreateOfferScreen',
        operation: 'saveOffer',
      );
      await _showNotice(mappedError.message);
    }
  }

  @override
  void dispose() {
    discountValueController.removeListener(_clampPercentage);
    for (final control in [
      titleController,
      descriptionController,
      discountValueController,
      minOrderController,
      maxOrderValueController,
      maxDiscountController,
      usageLimitController,
      homePriorityController,
    ]) {
      control.dispose();
    }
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
    _reportDirtyChange();
    final colors = AppColors.of(context);
    final narrow = MediaQuery.sizeOf(context).width < 900;
    final parsedDiscount = double.tryParse(discountValueController.text.trim());

    final previewOffer = OfferModel(
      id: 'draft',
      title: titleController.text.trim().isEmpty
          ? 'Flat ₹ OFF'
          : titleController.text.trim(),
      description: descriptionController.text.trim(),
      discountType: discountType,
      discountValue: parsedDiscount ?? 0,
      minOrderValue: double.tryParse(minOrderController.text.trim()),
      maxOrderValue: discountType == DiscountType.percentage
          ? double.tryParse(maxOrderValueController.text.trim())
          : null,
      maxDiscount: discountType == DiscountType.percentage
          ? double.tryParse(maxDiscountController.text.trim())
          : null,
      usageLimit: int.tryParse(usageLimitController.text.trim()),
      startDate: startDate,
      endDate: endDate,
      isActive: isActive,
      audience: audience,
      imageUrl: _imageSelection.previewValue,
      status: !isActive
          ? CouponStatus.inactive
          : startDate?.isAfter(DateTime.now()) == true
              ? CouponStatus.scheduled
              : CouponStatus.active,
      autoApply: autoApply,
      showOnHome: showOnHome,
      homePriority: int.tryParse(homePriorityController.text.trim()) ?? 1,
    );

    final preview = OfferCard(
      offer: previewOffer,
      previewImageProvider: _imageSelection.imageProvider,
      onActions: (_) {},
    );

    final scaffold = Scaffold(
      backgroundColor: colors.background,
      body: Column(
        children: [
          if (!widget.embedded)
            RdxHeader(
              title: isEdit ? 'Edit Offer' : 'Create Promotion',
              showBackButton: true,
              onBack: _handleBack,
            ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final form = _formContent(context, colors);
                final pagePadding = Responsive.pagePadding(context);
                final columns = Responsive.gridColumns(context);
                final spacing = context.w(16);
                final previewCardWidth = (constraints.maxWidth -
                        pagePadding.horizontal -
                        ((columns - 1) * spacing)) /
                    columns;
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
                            padding: EdgeInsets.only(right: context.w(22)),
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
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'Preview',
                                style: AppTextStyles.bodyLargeSemi(context)
                                    .copyWith(color: colors.textPrimary),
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
          ),
        ],
      ),
    );
    if (widget.embedded) return scaffold;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _handleBack();
      },
      child: scaffold,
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
              hint: 'Select where this offer is available',
              onChanged: (value) {
                if (value == null) return;
                setState(() {
                  audience = PromotionAudienceX.fromString(value);
                });
                widget.onAudienceChanged?.call(audience);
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
                      color: isActive
                          ? AppColors.success
                          : AppColors.of(context).textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        if (widget.embedded && !isEdit) ...[
          SizedBox(height: context.h(20)),
          _sectionCard(
            context,
            icon: Icons.tune,
            title: 'Promotion Type',
            children: [
              RdxDropdown<String>(
                label: 'What would you like to create? *',
                value: widget.promotionType,
                items: const ['Coupons', 'Offers', 'Freebies'],
                labelBuilder: (value) => value,
                onChanged: (value) {
                  if (value != null) {
                    widget.onPromotionTypeChanged?.call(value);
                  }
                },
              ),
            ],
          ),
        ],
        SizedBox(height: context.h(20)),
        _sectionCard(
          context,
          icon: Icons.local_offer_outlined,
          title: 'Offer Basics',
          children: [
            RdxTextField(
              controller: titleController,
              label: 'Offer Title *',
              hint: 'Enter offer title',
              maxLength: 40,
            ),
            SizedBox(height: context.h(16)),
            RdxTextField(
              controller: descriptionController,
              label: 'Description',
              maxLines: 3,
              hint: 'Enter offer description',
              maxLength: 60,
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
                    ? 'Enter discount percentage'
                    : 'Enter flat amount',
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
        if (discountType == DiscountType.percentage) ...[
          _sectionCard(
            context,
            icon: Icons.price_change_outlined,
            title: 'Discount Limits (Optional)',
            children: [
              Text(
                'Set a maximum order value to limit the amount used to '
                'calculate the percentage discount. Set a maximum discount '
                'to cap the final discount amount. Leave either field blank '
                'for no limit.',
                style: AppTextStyles.bodySmall(context)
                    .copyWith(color: colors.textSecondary),
              ),
              SizedBox(height: context.h(16)),
              LayoutBuilder(builder: (context, c) {
                final stack = c.maxWidth < 420;
                final maxOrderField = RdxTextField(
                  controller: maxOrderValueController,
                  maxLength: 8,
                  label: 'Max Order Value for Discount (₹)',
                  hint: 'Optional calculation cap',
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                  ],
                );
                final maxDiscountField = RdxTextField(
                  controller: maxDiscountController,
                  maxLength: 8,
                  label: 'Maximum Discount (₹)',
                  hint: 'Optional discount cap',
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                  ],
                );
                if (stack) {
                  return Column(
                    children: [
                      maxOrderField,
                      SizedBox(height: context.h(16)),
                      maxDiscountField,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: maxOrderField),
                    SizedBox(width: context.w(16)),
                    Expanded(child: maxDiscountField),
                  ],
                );
              }),
            ],
          ),
          SizedBox(height: context.h(20)),
        ],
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
            LayoutBuilder(builder: (context, c) {
              final stack = c.maxWidth < 420;
              final startCol = _optionalDateField(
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
              final endCol = _optionalDateField(
                context,
                label: 'End Date (Optional)',
                date: endDate,
                onPick: (date) => setState(() => endDate = date),
                onClear: () => setState(() => endDate = null),
                firstDate: startDate ?? DateTime(2024),
              );

              if (stack) {
                return Column(
                  children: [
                    startCol,
                    SizedBox(height: context.h(16)),
                    endCol,
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(child: startCol),
                  SizedBox(width: context.w(16)),
                  Expanded(child: endCol),
                ],
              );
            }),
          ],
        ),
        // SizedBox(height: context.h(20)),
        // _sectionCard(
        //   context,
        //   icon: Icons.visibility_outlined,
        //   title: 'Display & Behavior',
        //   children: [
        //     _switchRow(
        //       context,
        //       label: 'Auto Apply',
        //       value: autoApply,
        //       onChanged: (value) => setState(() => autoApply = value),
        //     ),
        //     SizedBox(height: context.h(12)),
        //     _switchRow(
        //       context,
        //       label: 'Show on Home',
        //       value: showOnHome,
        //       onChanged: (value) => setState(() => showOnHome = value),
        //     ),
        //     SizedBox(height: context.h(16)),
        //     RdxTextField(
        //       controller: homePriorityController,
        //       label: 'Home Priority',
        //       hint: '0 = default / lower priority',
        //       maxLength: 3,
        //       keyboardType: TextInputType.number,
        //       inputFormatters: [
        //         FilteringTextInputFormatter.digitsOnly,
        //       ],
        //     ),
        //   ],
        // ),
      ],
    );
  }

  Widget _switchRow(
    BuildContext context, {
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final colors = AppColors.of(context);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: context.w(12),
        vertical: context.h(8),
      ),
      decoration: BoxDecoration(
        color: colors.surfaceVariant,
        borderRadius: BorderRadius.circular(context.h(8)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppTextStyles.body(context)
                  .copyWith(color: colors.textPrimary),
            ),
          ),
          RdxToggleButton(
            value: value,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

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
