import 'dart:convert';
import 'dart:math' as math;

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:rdx_admin/screens/coupons/widgets/coupon_card.dart';
import 'package:rdx_admin/screens/coupons/create_offer_screen.dart';
import 'package:rdx_admin/screens/coupons/create_freebie_screen.dart';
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
import '../../providers/auth_provider.dart';
import '../../providers/coupon_provider.dart';
import '../../services/category_service.dart';
import '../../services/menu_service.dart';
import '../../services/promotion_image_service.dart';
import '../../widgets/buttons/rdx_action_button.dart';
import '../../widgets/buttons/rdx_toggle_button.dart';
import '../../widgets/reusable_widgets/rdx_dropdown.dart';
import '../../widgets/reusable_widgets/rdx_text_field.dart';
import '../../widgets/reusable_widgets/rdx_header.dart';

/// Sentinel for an unrestricted category selection.
const String _kNoneCategoryValue = '__none_category__';

/// Sentinel for all subcategories in the selected category.
const String _kNoneSubCategoryValue = '__none_subcategory__';

/// Sentinel for all items in the selected subcategory.
const String _kNoneItemValue = '__none_item__';

class _StagedCouponPhoto {
  const _StagedCouponPhoto({
    required this.pendingBytes,
    required this.contentType,
  });

  final Uint8List pendingBytes;
  final String contentType;
}

String _photoUploadFailureMessage(Object error) {
  if (error is! FirebaseException) {
    return 'Photo upload failed: $error';
  }

  final code = error.code.replaceFirst('storage/', '');
  switch (code) {
    case 'unauthorized':
      return 'Firebase Storage denied this upload. Check that the Storage '
          'rules are deployed, your account has admin access, and the image '
          'is under 10 MB.';
    case 'unauthenticated':
      return 'Your session has expired. Sign in again and retry.';
    case 'quota-exceeded':
      return 'Firebase Storage quota has been exceeded.';
    case 'retry-limit-exceeded':
      return 'The upload could not complete after retries. Check your '
          'connection and try again.';
    default:
      final details = error.message?.trim();
      return details == null || details.isEmpty
          ? 'Photo upload failed (${error.code}). Please try again.'
          : 'Photo upload failed (${error.code}): $details';
  }
}

class _CouponPhotoReviewDialog extends StatefulWidget {
  const _CouponPhotoReviewDialog({
    required this.title,
    required this.imageProvider,
    this.message,
    this.onUpload,
  });

  final String title;
  final ImageProvider imageProvider;
  final String? message;
  final Future<_StagedCouponPhoto> Function()? onUpload;

  @override
  State<_CouponPhotoReviewDialog> createState() =>
      _CouponPhotoReviewDialogState();
}

class _CouponPhotoReviewDialogState extends State<_CouponPhotoReviewDialog> {
  bool _isUploading = false;
  String? _uploadError;

  Future<void> _upload() async {
    final upload = widget.onUpload;
    if (upload == null || _isUploading) return;

    setState(() {
      _isUploading = true;
      _uploadError = null;
    });

    try {
      final photo = await upload();
      if (mounted) Navigator.of(context).pop(photo);
    } catch (error, stackTrace) {
      debugPrint('Staging coupon photo failed: $error\n$stackTrace');
      if (mounted) {
        setState(() {
          _isUploading = false;
          _uploadError = _photoUploadFailureMessage(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final screenSize = MediaQuery.sizeOf(context);
    final dialogWidth =
        math.min(480.0, screenSize.width - context.w(32)).clamp(0.0, 480.0);
    final dialogHeight =
        math.min(620.0, screenSize.height - context.h(32)).clamp(0.0, 620.0);
    final imageHeight = math.min(
      280.0,
      math.max(120.0, screenSize.height * 0.35),
    );

    return PopScope(
      canPop: !_isUploading,
      child: Dialog(
        backgroundColor: colors.surface,
        insetPadding: EdgeInsets.all(context.w(12).clamp(6.0, 12.0)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(context.h(12)),
        ),
        child: SizedBox(
          width: dialogWidth,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: dialogHeight),
            child: SingleChildScrollView(
              padding: EdgeInsets.all(context.w(20)),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    widget.title,
                    style: AppTextStyles.bodyLargeSemi(context)
                        .copyWith(color: colors.textPrimary),
                  ),
                  SizedBox(height: context.h(14)),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(context.h(10)),
                    child: Container(
                      height: imageHeight,
                      width: double.infinity,
                      color: colors.surfaceVariant,
                      child: Image(
                        image: widget.imageProvider,
                        fit: BoxFit.contain,
                        errorBuilder: (_, error, ___) {
                          debugPrint(
                            'Coupon photo confirmation image failed '
                            '(${error.runtimeType}).',
                          );
                          return const Center(
                            child: Icon(Icons.broken_image_outlined),
                          );
                        },
                      ),
                    ),
                  ),
                  if (widget.message != null) ...[
                    SizedBox(height: context.h(14)),
                    Text(
                      widget.message!,
                      style: AppTextStyles.body(context)
                          .copyWith(color: colors.textSecondary),
                    ),
                  ],
                  if (_uploadError != null) ...[
                    SizedBox(height: context.h(10)),
                    Text(
                      _uploadError!,
                      style: AppTextStyles.bodySmall(context)
                          .copyWith(color: colors.danger),
                    ),
                  ],
                  SizedBox(height: context.h(18)),
                  if (widget.onUpload == null)
                    Align(
                      alignment: Alignment.centerRight,
                      child: RdxActionButton(
                        label: 'Close',
                        isPrimary: false,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: RdxActionButton(
                            label: 'Discard',
                            isPrimary: false,
                            onPressed: _isUploading
                                ? null
                                : () => Navigator.of(context).pop(),
                          ),
                        ),
                        SizedBox(width: context.w(10)),
                        Expanded(
                          child: RdxActionButton(
                            label: 'Save',
                            isLoading: _isUploading,
                            onPressed: _isUploading ? null : _upload,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CreateCouponScreen extends ConsumerStatefulWidget {
  final CouponModel? existing;
  const CreateCouponScreen({
    super.key,
    this.existing,
  });

  @override
  ConsumerState<CreateCouponScreen> createState() => _CreateCouponScreenState();
}

class _CreateCouponScreenState extends ConsumerState<CreateCouponScreen> {
  final _previewId = 'draft-${DateTime.now().microsecondsSinceEpoch}';
  final _promotionImageService = PromotionImageService();
  final _formScrollController = ScrollController();
  final codeController = TextEditingController();
  final descriptionController = TextEditingController();
  final discountValueController = TextEditingController();
  final minOrderController = TextEditingController();
  final usageLimitController = TextEditingController();
  final imageController = TextEditingController();
  Uint8List? _pendingImageBytes;
  String _pendingImageContentType = 'image/jpeg';
  bool _isPickingImage = false;

  bool get isEdit => widget.existing != null && widget.existing!.id.isNotEmpty;
  String get _promotionImageSeed => isEdit ? widget.existing!.id : _previewId;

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

  String _selectedCategoryId = _kNoneCategoryValue;
  String _selectedSubCategoryId = _kNoneSubCategoryValue;
  String _selectedItemId = _kNoneItemValue;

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

  /// The currently selected category, or null if none is selected.
  CategoryModel? get _selectedCategory {
    if (_selectedCategoryId == _kNoneCategoryValue) return null;
    final match =
        _categories.where((c) => c.id == _selectedCategoryId).toList();
    return match.isEmpty ? null : match.first;
  }

  /// Subcategories belonging to the currently selected category only,
  /// sorted alphabetically by name.
  List<SubcategoryModel> get _subcategoriesForSelectedCategory {
    final subs = _selectedCategory?.subcategories ?? [];
    return _sortedByName(subs, (s) => s.name);
  }

  /// Finds which category owns a given subcategory id. Used to restore
  /// the category selection when editing an existing coupon.
  CategoryModel? _categoryForSubcategoryId(String subCategoryId) {
    for (final category in _categories) {
      if (category.subcategories.any((s) => s.id == subCategoryId)) {
        return category;
      }
    }
    return null;
  }

  /// Menu items belonging to the currently selected subcategory, sorted
  /// alphabetically by name. Empty until a subcategory is chosen.
  List<MenuItemModel> get _itemsForSelectedSubCategory {
    if (_selectedSubCategoryId == _kNoneSubCategoryValue) return [];
    return _sortedByName(
      _menuItems.where((item) => item.subCategoryId == _selectedSubCategoryId),
      (item) => item.name,
    );
  }

  String _categoryLabel(String id) {
    if (id == _kNoneCategoryValue) return 'All';
    final match = _categories.where((c) => c.id == id).toList();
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
        // Older coupons may only have stored a subcategory id. Restore its
        // owning category when one is available.
        if (_selectedSubCategoryId != _kNoneSubCategoryValue) {
          final owner = _categoryForSubcategoryId(_selectedSubCategoryId);
          if (owner != null) {
            _selectedCategoryId = owner.id;
          }
        } else if (_selectedCategoryId != _kNoneCategoryValue &&
            !_categories.any((c) => c.id == _selectedCategoryId)) {
          _selectedCategoryId = _kNoneCategoryValue;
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

  String _subCategoryLabel(String id) {
    if (id == _kNoneSubCategoryValue) return 'All';
    final match = _categories
        .expand((c) => c.subcategories)
        .where((s) => s.id == id)
        .toList();
    return match.isEmpty ? id : match.first.name;
  }

  String _itemLabel(String id) {
    if (id == _kNoneItemValue) return 'All';
    final match = _menuItems.where((i) => i.id == id).toList();
    return match.isEmpty ? id : match.first.name;
  }

  @override
  void initState() {
    super.initState();
    if (!ref.read(authProvider).permissions.canEditCoupons) return;

    final existing = widget.existing;

    if (existing != null) {
      codeController.text = existing.code;
      descriptionController.text = existing.description;
      discountValueController.text = existing.discountValue.toString();
      minOrderController.text = existing.minOrderValue?.toString() ?? '';
      usageLimitController.text = existing.usageLimit?.toString() ?? '';
      imageController.text = existing.imageUrl ?? '';

      discountType = existing.discountType;
      startDate = existing.startDate;
      endDate = existing.endDate;
      isActive = existing.isActive;
      audience = existing.audience;

      _selectedSubCategoryId =
          existing.applicableSubCategoryId ?? _kNoneSubCategoryValue;
      _selectedItemId = existing.applicableItemId ?? _kNoneItemValue;
      if (existing.applicableCategories.isNotEmpty) {
        _selectedCategoryId = existing.applicableCategories.first;
      }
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
      imageController,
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
        'image': imageController.text,
        'pendingImage': _pendingImageBytes != null,
        'discountType': discountType.name,
        'startDate': startDate?.toIso8601String(),
        'endDate': endDate?.toIso8601String(),
        'isActive': isActive,
        'audience': audience.name,
        'promotionType': _promotionType,
        'category': _selectedCategoryId,
        'subcategory': _selectedSubCategoryId,
        'item': _selectedItemId,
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

  Future<void> _pickCouponImage() async {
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

      final stagedPhoto = await showDialog<_StagedCouponPhoto>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _CouponPhotoReviewDialog(
          title: 'Upload coupon photo',
          imageProvider: MemoryImage(bytes),
          message:
              'Add this image to the coupon now? It will be uploaded when you '
              'save the form.',
          onUpload: () async => _StagedCouponPhoto(
            pendingBytes: bytes,
            contentType: selected.mimeType?.startsWith('image/') == true
                ? selected.mimeType!
                : 'image/jpeg',
          ),
        ),
      );
      if (stagedPhoto == null || !mounted) return;

      imageController.clear();
      setState(() {
        _pendingImageBytes = stagedPhoto.pendingBytes;
        _pendingImageContentType = stagedPhoto.contentType;
      });
    } catch (error, stackTrace) {
      debugPrint('Selecting coupon photo failed: $error\n$stackTrace');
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

  ImageProvider<Object>? _couponImageProvider() {
    final pendingBytes = _pendingImageBytes;
    if (pendingBytes != null) return MemoryImage(pendingBytes);

    final imageUrl = imageController.text.trim();
    return imageUrl.isEmpty ? null : NetworkImage(imageUrl);
  }

  Future<void> _showCouponPhotoPreview() async {
    if (isLoading) return;
    final imageProvider = _couponImageProvider();
    if (imageProvider == null) return;

    await showDialog<void>(
      context: context,
      builder: (_) => _CouponPhotoReviewDialog(
        title: 'Coupon photo',
        imageProvider: imageProvider,
      ),
    );
  }

  void _showCouponPhotoActions(BuildContext buttonContext) {
    if (isLoading) return;
    final renderObject = buttonContext.findRenderObject();
    if (renderObject is! RenderBox) return;

    final buttonPosition = renderObject.localToGlobal(Offset.zero);
    showGeneralDialog<void>(
      context: buttonContext,
      barrierDismissible: true,
      barrierLabel: 'Coupon photo actions',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 120),
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        return RdxActionMenuDialog(
          position: buttonPosition,
          gap: 6,
          items: [
            RdxActionMenuItem(
              title: 'Reupload',
              onTap: _pickCouponImage,
            ),
            RdxActionMenuItem(
              title: 'Delete',
              textColor: AppColors.danger,
              onTap: _confirmDeleteCouponPhoto,
            ),
          ],
        );
      },
    );
  }

  Future<void> _confirmDeleteCouponPhoto() async {
    if (isLoading) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => RdxDeleteDialog(
        title: 'Delete Photo',
        itemName: codeController.text.trim().isEmpty
            ? 'Coupon photo'
            : codeController.text.trim(),
        warningMessage:
            'This photo will be removed from the coupon when you save.',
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

  Future<UploadedPromotionImage> _uploadPendingImage() async {
    final bytes = _pendingImageBytes;
    if (bytes == null) {
      throw StateError('No staged coupon image is available to upload.');
    }

    final fileExtension = _pendingImageContentType
        .substring('image/'.length)
        .replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
    final code = codeController.text.trim().toLowerCase();
    final safeCode = code
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final fileName = 'coupon-${safeCode.isEmpty ? 'image' : safeCode}-'
        '${DateTime.now().microsecondsSinceEpoch}.'
        '${fileExtension.isEmpty ? 'jpg' : fileExtension}';
    return _promotionImageService.uploadBytes(
      bytes,
      fileName: fileName,
      contentType: _pendingImageContentType,
    );
  }

  Future<void> _deleteStoredCouponImage(String imageUrl) async {
    final uri = Uri.tryParse(imageUrl);
    if (uri == null) return;

    final isFirebaseStorageUrl = uri.scheme == 'gs' ||
        uri.host == 'firebasestorage.googleapis.com' ||
        uri.host == 'storage.googleapis.com';
    if (!isFirebaseStorageUrl) return;

    final reference = FirebaseStorage.instance.refFromURL(imageUrl);
    try {
      await reference.delete();
    } on FirebaseException catch (error) {
      if (error.code.replaceFirst('storage/', '') != 'object-not-found') {
        rethrow;
      }
    }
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

    final existingImageUrl = imageController.text.trim();
    final needsDefaultImage =
        existingImageUrl.isEmpty && _pendingImageBytes == null;
    UploadedPromotionImage? uploadedImage;
    try {
      if (_pendingImageBytes != null) {
        uploadedImage = await _uploadPendingImage();
      } else if (needsDefaultImage) {
        uploadedImage = await _promotionImageService.uploadDefaultImage(
          seed: _promotionImageSeed,
          fileNamePrefix: 'coupon-${code.toLowerCase()}',
        );
      }

      final imageUrl = uploadedImage?.url ??
          (existingImageUrl.isEmpty ? null : existingImageUrl);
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
        applicableCategories: _selectedCategoryId == _kNoneCategoryValue
            ? const []
            : [_selectedCategoryId],
        applicableSubCategoryId:
            _selectedSubCategoryId == _kNoneSubCategoryValue
                ? null
                : _selectedSubCategoryId,
        applicableItemId:
            _selectedItemId == _kNoneItemValue ? null : _selectedItemId,
      );

      final provider = ref.read(couponProvider);

      final success = isEdit
          ? await provider.updateCoupon(coupon)
          : await provider.createCoupon(coupon);

      if (!success) {
        if (uploadedImage != null) {
          try {
            await FirebaseStorage.instance
                .ref(uploadedImage.storagePath)
                .delete();
          } catch (error, stackTrace) {
            debugPrint(
              'Cleaning up an unsaved coupon image failed: '
              '$error\n$stackTrace',
            );
          }
        }
        if (mounted) setState(() => isLoading = false);
        return;
      }

      final previousImageUrl = widget.existing?.imageUrl;
      if (previousImageUrl != null &&
          previousImageUrl != imageUrl &&
          previousImageUrl.trim().isNotEmpty) {
        try {
          await _deleteStoredCouponImage(previousImageUrl);
        } catch (error, stackTrace) {
          debugPrint(
            'Deleting a replaced coupon image failed: $error\n$stackTrace',
          );
          await _showNotice(
            'The coupon was saved, but its previous image could not be '
            'deleted from storage.',
          );
        }
      }

      if (!mounted) return;
      setState(() => isLoading = false);
      _baselineSnapshot = _currentFormSnapshot();
      Navigator.of(context).pop(true);
    } catch (error, stackTrace) {
      debugPrint('Saving coupon failed: $error\n$stackTrace');
      if (uploadedImage != null) {
        try {
          await FirebaseStorage.instance
              .ref(uploadedImage.storagePath)
              .delete();
        } catch (cleanupError, cleanupStackTrace) {
          debugPrint(
            'Cleaning up an unsaved coupon image failed: '
            '$cleanupError\n$cleanupStackTrace',
          );
        }
      }
      if (!mounted) return;
      setState(() => isLoading = false);
      final message = uploadedImage == null &&
              (_pendingImageBytes != null || needsDefaultImage)
          ? _photoUploadFailureMessage(error)
          : 'Unable to save coupon. Please try again.';
      await _showNotice(message);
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
    imageController.dispose();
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
                        id: isEdit ? widget.existing!.id : _previewId,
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
                        imageUrl: imageController.text.trim().isEmpty
                            ? null
                            : imageController.text.trim(),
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

  Widget _couponImageField(BuildContext context, AppColorScheme colors) {
    final imageProvider = _couponImageProvider();
    final hasImage = imageProvider != null;
    final width = context.w(260).clamp(160.0, 260.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Coupon Image',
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
                    onTap:
                        hasImage ? _showCouponPhotoPreview : _pickCouponImage,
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
                                    'Coupon photo preview failed '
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
                          onTap: () => _showCouponPhotoActions(buttonContext),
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
            _couponImageField(context, colors),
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
              'By default, this coupon applies to all categories, '
              'subcategories, and items. Choose a category or narrow it further.',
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
                        // A new (or cleared) category invalidates any
                        // previously selected subcategory and item, since
                        // both are scoped to a single category.
                        _selectedSubCategoryId = _kNoneSubCategoryValue;
                        _selectedItemId = _kNoneItemValue;
                      });
                    },
            ),
            SizedBox(height: context.h(16)),
            LayoutBuilder(builder: (context, c) {
              final stack = c.maxWidth < 420;
              final subCategoryField = RdxDropdown<String>(
                label: 'Subcategory',
                value: _selectedSubCategoryId,
                items: [
                  _kNoneSubCategoryValue,
                  ..._subcategoriesForSelectedCategory.map((s) => s.id),
                ],
                labelBuilder: _subCategoryLabel,
                hint: _selectedCategoryId == _kNoneCategoryValue
                    ? 'All'
                    : _categoriesLoading
                        ? 'Loading...'
                        : 'All',
                onChanged: (_categoriesLoading ||
                        _selectedCategoryId == _kNoneCategoryValue)
                    ? null
                    : (v) {
                        if (v == null) return;
                        setState(() {
                          _selectedSubCategoryId = v;
                          // A new subcategory invalidates any previously
                          // selected item, since items are scoped to a
                          // single subcategory.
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
                    ? 'All'
                    : _itemsLoading
                        ? 'Loading...'
                        : 'All',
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
            label: 'What would you like to create?',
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
