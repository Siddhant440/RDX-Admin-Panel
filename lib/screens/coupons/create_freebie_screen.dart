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
import '../../models/coupon_model.dart';
import '../../models/menu_item_model.dart';
import '../../models/offer_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/offer_provider.dart';
import '../../services/menu_service.dart';
import '../../widgets/buttons/rdx_action_button.dart';
import '../../widgets/buttons/rdx_toggle_button.dart';
import '../../widgets/reusable_widgets/rdx_dropdown.dart';
import '../../widgets/reusable_widgets/rdx_header.dart';
import '../../widgets/reusable_widgets/rdx_text_field.dart';
import '../../widgets/reusable_widgets/promotion_image_selector.dart';

class CreateFreebieScreen extends ConsumerStatefulWidget {
  final OfferModel? existing;
  final OfferModel? copyFrom;
  final VoidCallback? onCreated;
  final bool embedded;
  final String promotionType;
  final ValueChanged<String>? onPromotionTypeChanged;
  final PromotionAudience? sharedAudience;
  final ValueChanged<PromotionAudience>? onAudienceChanged;
  final ValueChanged<bool>? onDirtyChanged;

  const CreateFreebieScreen({
    super.key,
    this.existing,
    this.copyFrom,
    this.onCreated,
    this.embedded = false,
    this.promotionType = 'Freebies',
    this.onPromotionTypeChanged,
    this.sharedAudience,
    this.onAudienceChanged,
    this.onDirtyChanged,
  }) : assert(existing == null || copyFrom == null);

  @override
  ConsumerState<CreateFreebieScreen> createState() =>
      _CreateFreebieScreenState();
}

class _CreateFreebieScreenState extends ConsumerState<CreateFreebieScreen> {
  static const int _maxQualifyingItems = 5;
  static const int _maxFreeItems = 5;

  final _menuService = MenuService();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _usageLimitController = TextEditingController();
  final _menuScrollController = ScrollController();
  PromotionImageSelection _imageSelection =
      PromotionImageSelection.template(promotionImageTemplates.first);

  List<MenuItemModel> _menuItems = [];
  List<String?> _qualifyingItemIds = [null];
  List<String?> _qualifyingItemSizes = [null];
  List<String?> _freeItemIds = [null];
  List<String?> _freeItemSizes = [null];
  String? _itemsError;
  DateTime? _startDate;
  DateTime? _endDate;
  PromotionAudience _audience = PromotionAudience.app;
  bool _isActive = true;
  bool _itemsLoading = true;
  bool _isSaving = false;
  String? _baselineSnapshot;
  bool? _lastReportedDirty;

  bool get _isEdit => widget.existing != null && widget.existing!.id.isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (!ref.read(authProvider).permissions.canEditCoupons) return;

    final existing = widget.existing ?? widget.copyFrom;
    if (existing != null) {
      _titleController.text = existing.title;
      _descriptionController.text = existing.description;
      _usageLimitController.text = existing.usageLimit?.toString() ?? '';
      _qualifyingItemIds = existing.effectiveQualifyingItemIds.isEmpty
          ? [null]
          : existing.effectiveQualifyingItemIds
              .map<String?>((id) => id)
              .toList();
      _qualifyingItemSizes =
          existing.qualifyingItemSizes.length == _qualifyingItemIds.length
              ? List<String?>.from(existing.qualifyingItemSizes)
              : List<String?>.filled(_qualifyingItemIds.length, null);
      _freeItemIds = existing.freeItemIds.isEmpty
          ? [null]
          : List<String?>.from(existing.freeItemIds);
      _freeItemSizes = existing.freeItemSizes.length == _freeItemIds.length
          ? List<String?>.from(existing.freeItemSizes)
          : List<String?>.filled(_freeItemIds.length, null);
      _startDate = existing.startDate;
      _endDate = existing.endDate;
      _audience = existing.audience;
      _isActive = existing.isActive;
      _imageSelection = PromotionImageSelection.stored(existing.imageUrl);
    }
    if (existing == null && widget.sharedAudience != null) {
      _audience = widget.sharedAudience!;
    }

    _baselineSnapshot = _currentFormSnapshot();
    _loadMenuItems();
    for (final controller in [_titleController, _descriptionController]) {
      controller.addListener(_refreshPreview);
    }
  }

  String _currentFormSnapshot() => jsonEncode({
        'title': _titleController.text,
        'description': _descriptionController.text,
        'usageLimit': _usageLimitController.text,
        'image': _imageSelection.identity,
        'freeItems': _freeItemIds,
        'freeSizes': _freeItemSizes,
        'qualifyingItems': _qualifyingItemIds,
        'qualifyingSizes': _qualifyingItemSizes,
        'startDate': _startDate?.toIso8601String(),
        'endDate': _endDate?.toIso8601String(),
        'audience': _audience.name,
        'active': _isActive,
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
    if (_isSaving) return;
    if (_hasUnsavedChanges && !await confirmDiscardUnsavedChanges(context)) {
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  void _refreshPreview() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant CreateFreebieScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final sharedAudience = widget.sharedAudience;
    if (sharedAudience != null &&
        sharedAudience != oldWidget.sharedAudience &&
        _audience != sharedAudience) {
      _audience = sharedAudience;
    }
  }

  Future<void> _loadMenuItems() async {
    setState(() {
      _itemsLoading = true;
      _itemsError = null;
    });
    try {
      final items = await _menuService.fetchMenuItems();
      if (!mounted) return;
      setState(() {
        _menuItems = items;
        _itemsLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _itemsLoading = false;
        _itemsError = 'Could not load menu items: $error';
      });
    }
  }

  String _itemLabel(String id) {
    for (final item in _menuItems) {
      if (item.id == id) return item.name;
    }
    return id;
  }

  List<String> _availableRewardIds(int rowIndex) {
    final selectedElsewhere = _freeItemIds
        .asMap()
        .entries
        .where((entry) => entry.key != rowIndex && entry.value != null)
        .map((entry) => entry.value!)
        .toSet();
    return _menuItems
        .map((item) => item.id)
        .where((id) => !selectedElsewhere.contains(id))
        .toList(growable: false);
  }

  List<String> _availableQualifyingIds(int rowIndex) {
    final selectedElsewhere = _qualifyingItemIds
        .asMap()
        .entries
        .where((entry) => entry.key != rowIndex && entry.value != null)
        .map((entry) => entry.value!)
        .toSet();
    return _menuItems
        .map((item) => item.id)
        .where((id) => !selectedElsewhere.contains(id))
        .toList(growable: false);
  }

  List<String> _availableSizes(List<String?> itemIds, int rowIndex) {
    final itemId = itemIds[rowIndex];
    if (itemId == null) return const [];
    return _menuItems
        .where((item) => item.id == itemId)
        .expand((item) => item.sizes)
        .map((size) => size.name)
        .toList(growable: false);
  }

  Future<void> _showNotice(String message) async {
    if (!mounted) return;
    await RdxNoticeDialog.show(context, message: message);
  }

  Future<void> _save() async {
    final title = _titleController.text.trim();
    final usageLimitText = _usageLimitController.text.trim();
    final usageLimit =
        usageLimitText.isEmpty ? null : int.tryParse(usageLimitText);
    final qualifyingItemIds = _qualifyingItemIds.whereType<String>().toList();
    final freeItemIds = _freeItemIds.whereType<String>().toList();

    if (title.isEmpty) {
      await _showNotice('Please enter a Freebie title.');
      return;
    }
    if (_itemsLoading || _itemsError != null) {
      return;
    }
    if (qualifyingItemIds.isEmpty ||
        qualifyingItemIds.length != _qualifyingItemIds.length ||
        qualifyingItemIds.any(
          (id) => !_menuItems.any((item) => item.id == id),
        )) {
      await _showNotice('Please select an item in each criteria row.');
      return;
    }
    for (var index = 0; index < qualifyingItemIds.length; index++) {
      final item = _menuItems.firstWhere(
        (item) => item.id == qualifyingItemIds[index],
      );
      final size = _qualifyingItemSizes[index];
      if (item.sizes.isNotEmpty &&
          (size == null || !item.sizes.any((option) => option.name == size))) {
        await _showNotice('Select a size for each sized criteria item.');
        return;
      }
    }
    if (freeItemIds.isEmpty || freeItemIds.length != _freeItemIds.length) {
      await _showNotice('Select an item in each free item row.');
      return;
    }
    if (freeItemIds.any(
      (id) => !_menuItems.any((item) => item.id == id),
    )) {
      await _showNotice('Choose valid menu items for the free item rows.');
      return;
    }
    for (var index = 0; index < freeItemIds.length; index++) {
      final item = _menuItems.firstWhere(
        (item) => item.id == freeItemIds[index],
      );
      final size = _freeItemSizes[index];
      if (item.sizes.isNotEmpty &&
          (size == null || !item.sizes.any((option) => option.name == size))) {
        await _showNotice('Select a size for each sized free item.');
        return;
      }
    }
    if (freeItemIds.toSet().length != freeItemIds.length) {
      await _showNotice('Each free item must be different.');
      return;
    }
    if (usageLimitText.isNotEmpty && (usageLimit == null || usageLimit < 1)) {
      await _showNotice('Usage limit must be greater than 0 when provided.');
      return;
    }
    if (_startDate != null &&
        _endDate != null &&
        _endDate!.isBefore(_startDate!)) {
      await _showNotice('End date cannot be before the start date.');
      return;
    }

    setState(() => _isSaving = true);
    try {
      final imageUrl = await uploadPromotionImage(
        _imageSelection,
        promotionName: title,
        promotionType: 'freebie',
      );
      final now = DateTime.now();
      final offer = OfferModel(
        id: _isEdit ? widget.existing!.id : '',
        title: title,
        description: _descriptionController.text.trim(),
        discountType: DiscountType.flat,
        discountValue: 0,
        usageLimit: usageLimit,
        usageCount: widget.existing?.usageCount ?? 0,
        startDate: _startDate,
        endDate: _endDate,
        status: !_isActive
            ? CouponStatus.inactive
            : _startDate?.isAfter(now) == true
                ? CouponStatus.scheduled
                : CouponStatus.active,
        isActive: _isActive,
        audience: _audience,
        imageUrl: imageUrl,
        isFreebie: true,
        qualifyingItemId: qualifyingItemIds.first,
        qualifyingItemIds: qualifyingItemIds,
        qualifyingItemSizes: _qualifyingItemSizes,
        qualifyingItemQuantity:
            (widget.existing ?? widget.copyFrom)?.qualifyingItemQuantity ?? 1,
        freeItemIds: freeItemIds,
        freeItemSizes: _freeItemSizes,
      );
      final provider = ref.read(offerProvider);
      final success = _isEdit
          ? await provider.updateOffer(offer)
          : await provider.createOffer(offer);
      if (!mounted) return;
      setState(() => _isSaving = false);
      if (!success) {
        await _showNotice(
          provider.errorMessage ??
              'Could not save the freebie. Please try again.',
        );
        return;
      }
      _baselineSnapshot = _currentFormSnapshot();
      if (widget.onCreated != null) {
        widget.onCreated!.call();
      } else {
        Navigator.of(context).pop(true);
      }
    } catch (error, stackTrace) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      final mappedError = ErrorHandler.handle(
        error,
        stackTrace: stackTrace,
        context: 'CreateFreebieScreen',
        operation: 'saveFreebie',
      );
      await _showNotice(mappedError.message);
    }
  }

  @override
  void dispose() {
    _titleController.removeListener(_refreshPreview);
    _descriptionController.removeListener(_refreshPreview);
    _titleController.dispose();
    _descriptionController.dispose();
    _usageLimitController.dispose();
    _menuScrollController.dispose();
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
    final previewOffer = OfferModel(
      id: 'draft',
      title: _titleController.text.trim().isEmpty
          ? 'Freebie offer'
          : _titleController.text.trim(),
      description: _descriptionController.text.trim(),
      imageUrl: _imageSelection.previewValue,
      discountType: DiscountType.flat,
      discountValue: 0,
      usageLimit: int.tryParse(_usageLimitController.text.trim()),
      startDate: _startDate,
      endDate: _endDate,
      status: !_isActive
          ? CouponStatus.inactive
          : _startDate?.isAfter(DateTime.now()) == true
              ? CouponStatus.scheduled
              : CouponStatus.active,
      isActive: _isActive,
      audience: _audience,
      isFreebie: true,
      qualifyingItemId: _qualifyingItemIds.whereType<String>().isEmpty
          ? null
          : _qualifyingItemIds.whereType<String>().first,
      qualifyingItemIds:
          _qualifyingItemIds.whereType<String>().toList(growable: false),
      qualifyingItemSizes: _qualifyingItemSizes,
      qualifyingItemQuantity:
          (widget.existing ?? widget.copyFrom)?.qualifyingItemQuantity ?? 1,
      freeItemIds: _freeItemIds.whereType<String>().toList(),
      freeItemSizes: _freeItemSizes,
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
              title: _isEdit ? 'Edit Offer' : 'Create Promotion',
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
                    controller: _menuScrollController,
                    thumbVisibility: true,
                    child: SingleChildScrollView(
                      controller: _menuScrollController,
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
                          controller: _menuScrollController,
                          thumbVisibility: true,
                          child: SingleChildScrollView(
                            controller: _menuScrollController,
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
              value: _audience.name,
              items: const ['app', 'pos'],
              labelBuilder: (value) => value == 'pos' ? 'Live POS' : 'User App',
              hint: 'Select where this offer is available',
              onChanged: (value) {
                if (value != null) {
                  setState(() {
                    _audience = PromotionAudienceX.fromString(value);
                  });
                  widget.onAudienceChanged?.call(_audience);
                }
              },
            ),
            SizedBox(height: context.h(16)),
            Row(
              children: [
                RdxToggleButton(
                  value: _isActive,
                  activeColor: AppColors.primary,
                  onChanged: (value) => setState(() => _isActive = value),
                ),
                SizedBox(width: context.w(10)),
                Expanded(
                  child: Text(
                    _isActive ? 'Active' : 'Inactive',
                    style: AppTextStyles.body(context).copyWith(
                      color: _isActive ? AppColors.success : colors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        if (widget.embedded && !_isEdit) ...[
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
              controller: _titleController,
              label: 'Offer Title *',
              hint: 'Enter offer title',
              maxLength: 40,
            ),
            SizedBox(height: context.h(16)),
            RdxTextField(
              controller: _descriptionController,
              label: 'Description',
              hint: 'Enter offer description',
              maxLines: 3,
              maxLength: 60,
            ),
            SizedBox(height: context.h(16)),
            PromotionImageSelector(
              selection: _imageSelection,
              onChanged: (selection) =>
                  setState(() => _imageSelection = selection),
            ),
          ],
        ),
        SizedBox(height: context.h(20)),
        _sectionCard(
          context,
          icon: Icons.shopping_bag_outlined,
          title: 'Qualifying Purchase',
          children: [
            if (_itemsError != null) ...[
              Text(
                _itemsError!,
                style: AppTextStyles.bodySmall(context)
                    .copyWith(color: AppColors.danger),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: _itemsLoading ? null : _loadMenuItems,
                  child: Text(
                    'Retry',
                  ),
                ),
              ),
              SizedBox(height: context.h(8)),
            ],
            for (var index = 0; index < _qualifyingItemIds.length; index++) ...[
              if (index > 0) SizedBox(height: context.h(16)),
              RdxDropdown<String>(
                label: 'Criteria Item ${index + 1} *',
                value: _qualifyingItemIds[index],
                items: _availableQualifyingIds(index),
                labelBuilder: _itemLabel,
                hint:
                    _itemsLoading ? 'Loading menu items...' : 'Select an item',
                searchable: true,
                searchHint: 'Search all menu items',
                enabled: !_itemsLoading && _itemsError == null,
                onChanged: (value) {
                  setState(() {
                    _qualifyingItemIds[index] = value;
                    _qualifyingItemSizes[index] = null;
                  });
                },
              ),
              if (_availableSizes(_qualifyingItemIds, index).isNotEmpty) ...[
                SizedBox(height: context.h(12)),
                RdxDropdown<String>(
                  label: 'Criteria Size ${index + 1} *',
                  value: _qualifyingItemSizes[index],
                  items: _availableSizes(_qualifyingItemIds, index),
                  labelBuilder: (size) => size,
                  hint: 'Select a size',
                  onChanged: (value) {
                    setState(() => _qualifyingItemSizes[index] = value);
                  },
                ),
              ],
            ],
            SizedBox(height: context.h(16)),
            Row(
              children: [
                RdxActionButton(
                  label: '−',
                  onPressed: _qualifyingItemIds.length <= 1
                      ? null
                      : () => setState(() {
                            _qualifyingItemIds.removeLast();
                            _qualifyingItemSizes.removeLast();
                          }),
                  isPrimary: false,
                  height: context.h(35).clamp(30.0, 35.0),
                  minWidth: context.w(48).clamp(38.0, 48.0),
                ),
                SizedBox(width: context.w(8)),
                RdxActionButton(
                  label: '+',
                  enabled: _qualifyingItemIds.length < _maxQualifyingItems &&
                      _qualifyingItemIds.last != null,
                  onPressed: () => setState(() {
                    _qualifyingItemIds.add(null);
                    _qualifyingItemSizes.add(null);
                  }),
                  isPrimary: true,
                  height: context.h(35).clamp(30.0, 35.0),
                  minWidth: context.w(48).clamp(38.0, 48.0),
                ),
              ],
            ),
          ],
        ),
        SizedBox(height: context.h(20)),
        _sectionCard(
          context,
          icon: Icons.redeem_outlined,
          title: 'Free Items',
          children: [
            Text(
              'All selected items are granted together when the qualifying '
              'quantity is reached.',
              style: AppTextStyles.body(context)
                  .copyWith(color: colors.textSecondary),
            ),
            SizedBox(height: context.h(16)),
            for (var index = 0; index < _freeItemIds.length; index++) ...[
              if (index > 0) SizedBox(height: context.h(16)),
              RdxDropdown<String>(
                label: 'Free Item ${index + 1} *',
                value: _freeItemIds[index],
                items: _availableRewardIds(index),
                labelBuilder: _itemLabel,
                hint: _itemsLoading
                    ? 'Loading menu items...'
                    : 'Select a free item',
                searchable: true,
                searchHint: 'Search all menu items',
                enabled: !_itemsLoading && _itemsError == null,
                onChanged: (value) {
                  setState(() {
                    _freeItemIds[index] = value;
                    _freeItemSizes[index] = null;
                  });
                },
              ),
              if (_availableSizes(_freeItemIds, index).isNotEmpty) ...[
                SizedBox(height: context.h(12)),
                RdxDropdown<String>(
                  label: 'Free Item Size ${index + 1} *',
                  value: _freeItemSizes[index],
                  items: _availableSizes(_freeItemIds, index),
                  labelBuilder: (size) => size,
                  hint: 'Select a size',
                  onChanged: (value) {
                    setState(() => _freeItemSizes[index] = value);
                  },
                ),
              ],
            ],
            SizedBox(height: context.h(16)),
            Row(
              children: [
                RdxActionButton(
                  label: '−',
                  onPressed: _freeItemIds.length <= 1
                      ? null
                      : () => setState(() {
                            _freeItemIds.removeLast();
                            _freeItemSizes.removeLast();
                          }),
                  isPrimary: false,
                  height: context.h(35).clamp(30.0, 35.0),
                  minWidth: context.w(48).clamp(38.0, 48.0),
                ),
                SizedBox(width: context.w(8)),
                RdxActionButton(
                  label: '+',
                  enabled: _freeItemIds.length < _maxFreeItems &&
                      _freeItemIds.last != null,
                  onPressed: () => setState(() {
                    _freeItemIds.add(null);
                    _freeItemSizes.add(null);
                  }),
                  isPrimary: true,
                  height: context.h(35).clamp(30.0, 35.0),
                  minWidth: context.w(48).clamp(38.0, 48.0),
                ),
              ],
            ),
          ],
        ),
        SizedBox(height: context.h(20)),
        _sectionCard(
          context,
          icon: Icons.confirmation_number_outlined,
          title: 'Usage Limit (Optional)',
          children: [
            RdxTextField(
              controller: _usageLimitController,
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
            LayoutBuilder(
              builder: (context, constraints) {
                final startField = _optionalDateField(
                  context,
                  label: 'Start Date (Optional)',
                  date: _startDate,
                  onPick: (date) => setState(() {
                    _startDate = date;
                    if (_endDate != null && _endDate!.isBefore(date)) {
                      _endDate = null;
                    }
                  }),
                  onClear: () => setState(() => _startDate = null),
                );
                final endField = _optionalDateField(
                  context,
                  label: 'End Date (Optional)',
                  date: _endDate,
                  firstDate: _startDate ?? DateTime(2024),
                  onPick: (date) => setState(() => _endDate = date),
                  onClear: () => setState(() => _endDate = null),
                );
                if (constraints.maxWidth < 420) {
                  return Column(
                    children: [
                      startField,
                      SizedBox(height: context.h(16)),
                      endField,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: startField),
                    SizedBox(width: context.w(16)),
                    Expanded(child: endField),
                  ],
                );
              },
            ),
          ],
        ),
      ],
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
                    color: date == null ? colors.textMuted : colors.textPrimary,
                  ),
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

  Widget _actionButtons(BuildContext context) => Row(
        children: [
          Expanded(
            child: RdxActionButton.discard(
              onPressed: _isSaving ? null : _handleBack,
            ),
          ),
          SizedBox(width: context.w(10)),
          Expanded(
            child: RdxActionButton.save(
              label: _isEdit ? 'Update' : 'Done',
              isLoading: _isSaving,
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
              Text(title, style: AppTextStyles.bodyLargeSemi(context)),
            ],
          ),
          SizedBox(height: context.h(16)),
          ...children,
        ],
      ),
    );
  }
}
