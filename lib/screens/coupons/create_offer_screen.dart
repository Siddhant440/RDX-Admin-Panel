import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:rdx_admin/screens/coupons/widgets/offer_card.dart';
import 'package:rdx_admin/widgets/dialogs/rdx_delete_dialog.dart';
import 'package:rdx_admin/widgets/dialogs/rdx_notice_dialog.dart';
import 'package:rdx_admin/widgets/dialogs/unsaved_changes_dialog.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_action_menu_dialog.dart';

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
import '../../services/promotion_image_service.dart';
import '../../widgets/buttons/rdx_action_button.dart';
import '../../widgets/buttons/rdx_toggle_button.dart';
import '../../widgets/reusable_widgets/rdx_dropdown.dart';
import '../../widgets/reusable_widgets/rdx_text_field.dart';
import '../../widgets/reusable_widgets/rdx_header.dart';

const String _kNoneCategoryValue = '__none_category__';
const String _kNoneSubCategoryValue = '__none_subcategory__';
const String _kNoneItemValue = '__none_item__';

class CreateOfferScreen extends ConsumerStatefulWidget {
  final OfferModel? existing;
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
    this.onCreated,
    this.embedded = false,
    this.promotionType = 'Offers',
    this.onPromotionTypeChanged,
    this.sharedAudience,
    this.onAudienceChanged,
    this.onDirtyChanged,
  });

  @override
  ConsumerState<CreateOfferScreen> createState() => _CreateOfferScreenState();
}

class _CreateOfferScreenState extends ConsumerState<CreateOfferScreen> {
  final _previewId = 'draft-${DateTime.now().microsecondsSinceEpoch}';
  final _promotionImageService = PromotionImageService();
  final _formScrollController = ScrollController();
  final titleController = TextEditingController();
  final descriptionController = TextEditingController();
  final discountValueController = TextEditingController();
  final minOrderController = TextEditingController();
  final maxOrderValueController = TextEditingController();
  final maxDiscountController = TextEditingController();
  final usageLimitController = TextEditingController();
  final imageController = TextEditingController();
  final homePriorityController = TextEditingController(text: '1');
  Uint8List? _pendingImageBytes;
  String _pendingImageContentType = 'image/jpeg';
  bool _isPickingImage = false;

  bool get isEdit => widget.existing != null && widget.existing!.id.isNotEmpty;
  String get _promotionImageSeed => isEdit ? widget.existing!.id : _previewId;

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

  String _selectedCategoryId = _kNoneCategoryValue;
  String _selectedSubCategoryId = _kNoneSubCategoryValue;
  String _selectedItemId = _kNoneItemValue;

  List<T> _sortedByName<T>(Iterable<T> items, String Function(T) nameOf) {
    final list = List<T>.from(items);
    list.sort(
      (a, b) => nameOf(a).toLowerCase().compareTo(nameOf(b).toLowerCase()),
    );
    return list;
  }

  CategoryModel? get _selectedCategory {
    if (_selectedCategoryId == _kNoneCategoryValue) return null;
    final matches =
        _categories.where((c) => c.id == _selectedCategoryId).toList();
    return matches.isEmpty ? null : matches.first;
  }

  List<SubcategoryModel> get _subcategoriesForSelectedCategory {
    final subs = _selectedCategory?.subcategories ?? [];
    return _sortedByName(subs, (s) => s.name);
  }

  CategoryModel? _categoryForSubcategoryId(String subCategoryId) {
    for (final category in _categories) {
      if (category.subcategories.any((s) => s.id == subCategoryId)) {
        return category;
      }
    }
    return null;
  }

  List<MenuItemModel> get _itemsForSelectedSubCategory {
    if (_selectedSubCategoryId == _kNoneSubCategoryValue) return [];
    return _sortedByName(
      _menuItems.where((item) => item.subCategoryId == _selectedSubCategoryId),
      (item) => item.name,
    );
  }

  String _categoryLabel(String id) {
    if (id == _kNoneCategoryValue) return 'None';
    final match = _categories.where((c) => c.id == id).toList();
    return match.isEmpty ? id : match.first.name;
  }

  String _subCategoryLabel(String id) {
    if (id == _kNoneSubCategoryValue) return 'None';
    final match = _categories
        .expand((c) => c.subcategories)
        .where((s) => s.id == id)
        .toList();
    return match.isEmpty ? id : match.first.name;
  }

  String _itemLabel(String id) {
    if (id == _kNoneItemValue) return 'None';
    final match = _menuItems.where((i) => i.id == id).toList();
    return match.isEmpty ? id : match.first.name;
  }

  Future<void> _loadCategories() async {
    setState(() => _categoriesLoading = true);
    try {
      final categories = await _categoryService.fetchCategories();
      if (!mounted) return;
      final baselineWasUnchanged = _currentFormSnapshot() == _baselineSnapshot;
      setState(() {
        _categories = _sortedByName(categories, (c) => c.name);
        _categoriesLoading = false;
        if (_selectedSubCategoryId != _kNoneSubCategoryValue) {
          final owner = _categoryForSubcategoryId(_selectedSubCategoryId);
          _selectedCategoryId = owner?.id ?? _kNoneCategoryValue;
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
      setState(() {
        _menuItems = _sortedByName(items, (i) => i.name);
        _itemsLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _itemsLoading = false);
    }
  }

  @override
  void initState() {
    super.initState();
    if (!ref.read(authProvider).permissions.canEditCoupons) return;

    final existing = widget.existing;
    if (existing != null) {
      titleController.text = existing.title;
      descriptionController.text = existing.description;
      discountValueController.text = existing.discountValue.toString();
      minOrderController.text = existing.minOrderValue?.toString() ?? '';
      maxOrderValueController.text = existing.maxOrderValue?.toString() ?? '';
      maxDiscountController.text = existing.maxDiscount?.toString() ?? '';
      usageLimitController.text = existing.usageLimit?.toString() ?? '';
      imageController.text = existing.imageUrl ?? '';
      discountType = existing.discountType;
      startDate = existing.startDate;
      endDate = existing.endDate;
      isActive = existing.isActive;
      audience = existing.audience;
      autoApply = existing.autoApply;
      showOnHome = existing.showOnHome;
      homePriorityController.text = existing.homePriority.toString();
      _selectedSubCategoryId =
          existing.applicableSubCategoryId ?? _kNoneSubCategoryValue;
      _selectedItemId = existing.applicableItemId ?? _kNoneItemValue;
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
      imageController,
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
        'image': imageController.text,
        'pendingImage': _pendingImageBytes == null
            ? null
            : '${_pendingImageBytes!.length}:'
                '${_pendingImageBytes.hashCode}:$_pendingImageContentType',
        'homePriority': homePriorityController.text,
        'discountType': discountType.name,
        'startDate': startDate?.toIso8601String(),
        'endDate': endDate?.toIso8601String(),
        'active': isActive,
        'audience': audience.name,
        'autoApply': autoApply,
        'showOnHome': showOnHome,
        'category': _selectedCategoryId,
        'subcategory': _selectedSubCategoryId,
        'item': _selectedItemId,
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

  Future<void> _pickOfferImage() async {
    if (!mounted || _isPickingImage || isLoading) return;
    setState(() => _isPickingImage = true);

    try {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;

      final selected = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 90,
        maxWidth: 2400,
        maxHeight: 2400,
      );
      if (selected == null || !mounted) return;

      final bytes = await selected.readAsBytes();
      if (!mounted) return;

      final previewWidth =
          (MediaQuery.sizeOf(context).width - 72).clamp(160.0, 420.0);
      final accepted = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Upload offer photo'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image(
                  image: MemoryImage(bytes),
                  width: previewWidth,
                  height: 240,
                  fit: BoxFit.contain,
                  errorBuilder: (_, error, ___) {
                    debugPrint(
                      'Offer photo review failed (${error.runtimeType}).',
                    );
                    return const SizedBox(
                      height: 240,
                      child: Center(child: Icon(Icons.broken_image_outlined)),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'This photo will be uploaded when you save the offer.',
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Discard'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Use photo'),
            ),
          ],
        ),
      );
      if (accepted != true || !mounted) return;

      imageController.clear();
      setState(() {
        _pendingImageBytes = bytes;
        _pendingImageContentType =
            selected.mimeType?.startsWith('image/') == true
                ? selected.mimeType!
                : 'image/jpeg';
      });
    } catch (error, stackTrace) {
      debugPrint('Selecting offer photo failed: $error\n$stackTrace');
      final message = error is MissingPluginException
          ? 'Photo selection is not available on this device.'
          : error is PlatformException && error.code == 'photo_access_denied'
              ? 'Allow photo access in device settings, then try again.'
              : 'Unable to open this photo. Please try another image.';
      await _showNotice(message);
    } finally {
      if (mounted) setState(() => _isPickingImage = false);
    }
  }

  ImageProvider<Object>? _offerImageProvider() {
    final pendingBytes = _pendingImageBytes;
    if (pendingBytes != null) return MemoryImage(pendingBytes);

    final imageUrl = imageController.text.trim();
    return imageUrl.isEmpty ? null : NetworkImage(imageUrl);
  }

  Future<void> _showOfferPhotoPreview() async {
    if (isLoading) return;
    final imageProvider = _offerImageProvider();
    if (imageProvider == null) return;
    final previewWidth =
        (MediaQuery.sizeOf(context).width - 72).clamp(160.0, 420.0);

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Offer photo'),
        content: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image(
            image: imageProvider,
            width: previewWidth,
            height: 280,
            fit: BoxFit.contain,
            errorBuilder: (_, error, ___) {
              debugPrint('Offer photo preview failed (${error.runtimeType}).');
              return const SizedBox(
                height: 280,
                child: Center(child: Icon(Icons.broken_image_outlined)),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showOfferPhotoActions(BuildContext buttonContext) {
    if (isLoading) return;
    final renderObject = buttonContext.findRenderObject();
    if (renderObject is! RenderBox) return;

    final buttonPosition = renderObject.localToGlobal(Offset.zero);
    showGeneralDialog<void>(
      context: buttonContext,
      barrierDismissible: true,
      barrierLabel: 'Offer photo actions',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 120),
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        return RdxActionMenuDialog(
          position: buttonPosition,
          gap: 6,
          items: [
            RdxActionMenuItem(
              title: 'Reupload',
              onTap: _pickOfferImage,
            ),
            RdxActionMenuItem(
              title: 'Delete',
              textColor: AppColors.danger,
              onTap: _confirmDeleteOfferPhoto,
            ),
          ],
        );
      },
    );
  }

  Future<void> _confirmDeleteOfferPhoto() async {
    if (isLoading) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => RdxDeleteDialog(
        title: 'Delete Photo',
        itemName: titleController.text.trim().isEmpty
            ? 'Offer photo'
            : titleController.text.trim(),
        warningMessage:
            'This photo will be removed from the offer when you save.',
        deleteButtonLabel: 'Delete photo',
      ),
    );
    if (confirmed != true || !mounted) return;

    imageController.clear();
    setState(() {
      _pendingImageBytes = null;
      _pendingImageContentType = 'image/jpeg';
    });
  }

  Widget _offerImageField(BuildContext context, AppColorScheme colors) {
    final imageProvider = _offerImageProvider();
    final hasImage = imageProvider != null;
    final width = context.w(260).clamp(160.0, 260.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Offer Image',
          style: AppTextStyles.body(context)
              .copyWith(color: AppColors.of(context).textMuted),
        ),
        SizedBox(height: context.h(6)),
        SizedBox(
          width: width,
          child: AspectRatio(
            aspectRatio: context.isNarrow ? 1.7 : 1.55,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: hasImage ? _showOfferPhotoPreview : _pickOfferImage,
                    borderRadius: BorderRadius.circular(context.h(10)),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(context.h(10)),
                        border: Border.all(color: colors.border),
                      ),
                      child: imageProvider == null
                          ? Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (_isPickingImage)
                                  SizedBox(
                                    width: context.h(26),
                                    height: context.h(26),
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: colors.primary,
                                    ),
                                  )
                                else
                                  Icon(
                                    Icons.add_photo_alternate_outlined,
                                    color: colors.primary,
                                    size: context.h(26),
                                  ),
                                SizedBox(height: context.h(5)),
                                Text(
                                  'Photo 1',
                                  style: AppTextStyles.bodySmall(context),
                                ),
                              ],
                            )
                          : ClipRRect(
                              borderRadius: BorderRadius.circular(context.h(9)),
                              child: Image(
                                image: imageProvider,
                                fit: BoxFit.cover,
                                loadingBuilder: (context, child, progress) {
                                  if (progress == null) return child;
                                  return Center(
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: colors.primary,
                                    ),
                                  );
                                },
                                errorBuilder: (_, error, ___) {
                                  debugPrint(
                                    'Offer photo picker image failed '
                                    '(${error.runtimeType}).',
                                  );
                                  return const Center(
                                    child: Icon(Icons.broken_image_outlined),
                                  );
                                },
                              ),
                            ),
                    ),
                  ),
                ),
                if (hasImage && _isPickingImage)
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black26,
                        borderRadius: BorderRadius.circular(context.h(10)),
                      ),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AppColors.white,
                        ),
                      ),
                    ),
                  ),
                if (hasImage)
                  Positioned(
                    top: context.h(6),
                    right: context.w(6),
                    child: Builder(
                      builder: (buttonContext) => Material(
                        color: AppColors.white,
                        shape: const CircleBorder(),
                        elevation: context.h(2),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => _showOfferPhotoActions(buttonContext),
                          child: SizedBox(
                            width: context.w(34),
                            height: context.h(34),
                            child: Icon(
                              Icons.more_vert_rounded,
                              size: context.h(18),
                              color: colors.textMuted,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<UploadedPromotionImage> _uploadPendingOfferImage(String title) async {
    final bytes = _pendingImageBytes;
    if (bytes == null) {
      throw StateError('No pending offer image is available to upload.');
    }

    final safeTitle = title
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final rawExtension = _pendingImageContentType.split('/').last;
    final extension = rawExtension
        .replaceAll('jpeg', 'jpg')
        .replaceAll(RegExp(r'[^a-z0-9]'), '');
    final fileName = 'offer-${safeTitle.isEmpty ? 'promotion' : safeTitle}-'
        '${DateTime.now().microsecondsSinceEpoch}.'
        '${extension.isEmpty ? 'jpg' : extension}';

    return _promotionImageService.uploadBytes(
      bytes,
      fileName: fileName,
      contentType: _pendingImageContentType,
    );
  }

  Future<void> _save() async {
    if (_isPickingImage) return;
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
    if (_selectedCategoryId != _kNoneCategoryValue &&
        _selectedSubCategoryId == _kNoneSubCategoryValue) {
      await _showNotice(
        'Please select a subcategory, or set the category back to None.',
      );
      return;
    }
    if (showOnHome && homePriority < 0) {
      await _showNotice('Home priority must be 0 or greater.');
      return;
    }

    final existingImageUrl = imageController.text.trim();
    final pendingImageBytes = _pendingImageBytes;
    final needsDefaultImage =
        existingImageUrl.isEmpty && pendingImageBytes == null;
    setState(() {
      isLoading = true;
    });

    UploadedPromotionImage? uploadedImage;
    try {
      if (pendingImageBytes != null) {
        uploadedImage = await _uploadPendingOfferImage(title);
      } else if (needsDefaultImage) {
        uploadedImage = await _promotionImageService.uploadDefaultImage(
          seed: _promotionImageSeed,
          fileNamePrefix: 'offer-${title.toLowerCase()}',
        );
      }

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
        imageUrl: uploadedImage?.url ??
            (existingImageUrl.isEmpty ? null : existingImageUrl),
        status: !isActive
            ? CouponStatus.inactive
            : startDate?.isAfter(DateTime.now()) == true
                ? CouponStatus.scheduled
                : CouponStatus.active,
        autoApply: autoApply,
        showOnHome: showOnHome,
        homePriority: homePriority,
        applicableSubCategoryId:
            _selectedSubCategoryId == _kNoneSubCategoryValue
                ? null
                : _selectedSubCategoryId,
        applicableItemId:
            _selectedItemId == _kNoneItemValue ? null : _selectedItemId,
      );

      final success = isEdit
          ? await ref.read(offerProvider).updateOffer(offer)
          : await ref.read(offerProvider).createOffer(offer);

      if (!success) {
        if (uploadedImage != null) {
          try {
            await _promotionImageService
                .deleteUploadedImage(uploadedImage.storagePath);
          } catch (error, stackTrace) {
            debugPrint(
              'Cleaning up an unsaved offer image failed: '
              '$error\n$stackTrace',
            );
          }
        }
        if (mounted) setState(() => isLoading = false);
        return;
      }

      final previousImageUrl = widget.existing?.imageUrl;
      if (previousImageUrl != null &&
          previousImageUrl != offer.imageUrl &&
          previousImageUrl.trim().isNotEmpty) {
        try {
          await _promotionImageService.deleteStoredImageUrl(previousImageUrl);
        } catch (error, stackTrace) {
          debugPrint(
            'Deleting a replaced offer image failed: $error\n$stackTrace',
          );
          await _showNotice(
            'The offer was saved, but its previous image could not be '
            'deleted from storage.',
          );
        }
      }

      if (!mounted) return;
      setState(() => isLoading = false);
      _baselineSnapshot = _currentFormSnapshot();
      if (widget.onCreated != null) {
        widget.onCreated!.call();
      } else {
        Navigator.of(context).pop(true);
      }
    } catch (error, stackTrace) {
      debugPrint('Saving offer failed: $error\n$stackTrace');
      if (uploadedImage != null) {
        try {
          await _promotionImageService
              .deleteUploadedImage(uploadedImage.storagePath);
        } catch (cleanupError, cleanupStackTrace) {
          debugPrint(
            'Cleaning up an unsaved offer image failed: '
            '$cleanupError\n$cleanupStackTrace',
          );
        }
      }
      if (!mounted) return;
      setState(() => isLoading = false);
      await _showNotice(
        needsDefaultImage && uploadedImage == null
            ? 'Default offer image upload failed: $error'
            : 'Unable to save offer. Please try again.',
      );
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
      imageController,
      homePriorityController,
    ]) {
      control.dispose();
    }
    _formScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(authProvider).permissions.canEditCoupons) {
      return const Scaffold(
        body: Center(child: Text('Coupons and offers are admin-only.')),
      );
    }
    _reportDirtyChange();
    final colors = AppColors.of(context);
    final narrow = MediaQuery.sizeOf(context).width < 900;
    final parsedDiscount = double.tryParse(discountValueController.text.trim());

    final previewOffer = OfferModel(
      id: isEdit ? widget.existing!.id : _previewId,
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
      imageUrl: imageController.text.trim().isEmpty
          ? null
          : imageController.text.trim(),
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
                label: 'What would you like to create?',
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
            _offerImageField(context, colors),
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
              'Restrict this offer to a specific subcategory or item. Select Category first.',
              style: AppTextStyles.body(context)
                  .copyWith(color: colors.textSecondary),
            ),
            SizedBox(height: context.h(16)),
            RdxDropdown<String>(
              label: 'Category',
              value: _selectedCategoryId,
              items: [
                _kNoneCategoryValue,
                ..._categories.map((c) => c.id),
              ],
              labelBuilder: _categoryLabel,
              hint: _categoriesLoading ? 'Loading...' : 'Select category',
              onChanged: _categoriesLoading
                  ? null
                  : (v) {
                      if (v == null) return;
                      setState(() {
                        _selectedCategoryId = v;
                        _selectedSubCategoryId = _kNoneSubCategoryValue;
                        _selectedItemId = _kNoneItemValue;
                      });
                    },
            ),
            SizedBox(height: context.h(16)),
            LayoutBuilder(builder: (context, c) {
              final stack = c.maxWidth < 420;
              final subCategoryField = RdxDropdown<String>(
                label: _selectedCategoryId == _kNoneCategoryValue
                    ? 'Subcategory'
                    : 'Subcategory *',
                value: _selectedSubCategoryId,
                items: [
                  _kNoneSubCategoryValue,
                  ..._subcategoriesForSelectedCategory.map((s) => s.id),
                ],
                labelBuilder: _subCategoryLabel,
                hint: _selectedCategoryId == _kNoneCategoryValue
                    ? 'Select a category first'
                    : _categoriesLoading
                        ? 'Loading...'
                        : 'Select subcategory',
                onChanged: (_categoriesLoading ||
                        _selectedCategoryId == _kNoneCategoryValue)
                    ? null
                    : (v) {
                        if (v == null) return;
                        setState(() {
                          _selectedSubCategoryId = v;
                          _selectedItemId = _kNoneItemValue;
                        });
                      },
              );
              final itemField = RdxDropdown<String>(
                label: 'Item',
                value: _selectedItemId,
                items: [
                  _kNoneItemValue,
                  ..._itemsForSelectedSubCategory.map((i) => i.id),
                ],
                labelBuilder: _itemLabel,
                hint: _selectedSubCategoryId == _kNoneSubCategoryValue
                    ? 'Select a subcategory first'
                    : _itemsLoading
                        ? 'Loading...'
                        : 'Select item',
                onChanged: (_itemsLoading ||
                        _selectedSubCategoryId == _kNoneSubCategoryValue)
                    ? null
                    : (v) {
                        if (v == null) return;
                        setState(() => _selectedItemId = v);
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
              onPressed: _isPickingImage ? null : _save,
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
