import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:rdx_admin/core/theme/text_styles.dart';
import 'package:rdx_admin/screens/menu/menu_manage_category_screen.dart';
import 'package:rdx_admin/screens/menu/widgets/menu_item_card.dart';
import 'package:rdx_admin/screens/menu/menu_price_input_formatter.dart';
import 'package:rdx_admin/widgets/dialogs/rdx_delete_dialog.dart';
import 'package:rdx_admin/widgets/dialogs/category_dialog.dart';
import 'package:rdx_admin/widgets/dialogs/rdx_notice_dialog.dart';
import 'package:rdx_admin/widgets/dialogs/unsaved_changes_dialog.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_action_menu_dialog.dart';
import '../../core/errors/error_handler.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/responsive_size.dart';
import '../../models/category_model.dart';
import '../../models/menu_item_model.dart';
import '../../models/preparation_model.dart';
import '../../models/regionality_model.dart';
import '../../models/tag_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/menu_provider.dart';
import '../../services/category_service.dart';
import '../../services/preparation_service.dart';
import '../../services/regionality_service.dart';
import '../../services/tag_service.dart';
import '../../widgets/reusable_widgets/rdx_header.dart';
import '../../widgets/buttons/rdx_action_button.dart';
import '../../widgets/reusable_widgets/rdx_dropdown.dart';
import '../../widgets/reusable_widgets/rdx_multi_select_dropdown.dart';
import '../../widgets/reusable_widgets/rdx_text_field.dart';
import '../../widgets/buttons/rdx_toggle_button.dart';
import '../../widgets/reusable_widgets/loading_indicator.dart';

/// Sentinel value placed as the first entry in the category dropdown.
/// Selecting it opens [CreateCategoryDialog] instead of setting a category.
const String _kCreateCategoryValue = '__create_category__';

/// Sentinel value placed as the first entry in the subcategory dropdown.
/// Only shown once a primary category is selected. Selecting it opens a
/// dialog to add one subcategory onto that category (persisted immediately).
const String _kCreateSubcategoryValue = '__create_subcategory__';

/// Sentinel value placed as the first entry in the regionality dropdown.
/// Selecting it opens [CreateRegionalityDialog].
const String _kCreateRegionalityValue = '__create_regionality__';

/// Sentinel value placed as the first entry in the preparation dropdown.
/// Selecting it opens [CreatePreparationDialog].
const String _kCreatePreparationValue = '__create_preparation__';

/// Local-only ID for a preparation style typed but not yet persisted.
const String _kPendingPreparationId = '__pending_preparation__';
const String _kClearDropdownValue = '__clear_dropdown__';

class _MenuPhoto {
  const _MenuPhoto({
    required this.url,
    this.storagePath,
    this.pendingBytes,
    this.contentType = 'image/jpeg',
    this.isShared = false,
  });

  final String url;
  final String? storagePath;
  final Uint8List? pendingBytes;
  final String contentType;
  final bool isShared;

  bool get isPending => pendingBytes != null;
}

ImageProvider<Object> _menuPhotoImageProvider(_MenuPhoto photo) {
  final bytes = photo.pendingBytes;
  if (bytes != null) return MemoryImage(bytes);
  return NetworkImage(photo.url);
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

class _PhotoReviewDialog extends StatefulWidget {
  const _PhotoReviewDialog({
    required this.title,
    required this.imageProvider,
    this.message,
    this.onUpload,
  });

  final String title;
  final ImageProvider imageProvider;
  final String? message;
  final Future<_MenuPhoto> Function()? onUpload;

  @override
  State<_PhotoReviewDialog> createState() => _PhotoReviewDialogState();
}

class _PhotoReviewDialogState extends State<_PhotoReviewDialog> {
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
      debugPrint('Uploading menu item photo failed: $error\n$stackTrace');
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
                            'Menu photo confirmation image failed '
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
                            requiresInternet: true,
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

class CreateMenuScreen extends ConsumerStatefulWidget {
  final String? itemId;
  final MenuItemModel? copyFrom;
  const CreateMenuScreen({super.key, this.itemId, this.copyFrom})
      : assert(itemId == null || copyFrom == null);

  @override
  ConsumerState<CreateMenuScreen> createState() => _CreateMenuScreenState();
}

class _CreateMenuScreenState extends ConsumerState<CreateMenuScreen> {
  static const _kNoneServedCategory = ServedWithTarget(
    type: ServedWithTargetType.category,
    categoryId: '__none_served_category__',
    categoryName: 'None',
  );
  static const _kAllServedCategory = ServedWithTarget(
    type: ServedWithTargetType.category,
    categoryId: '__all_served_category__',
    categoryName: 'All',
  );
  static const _kNoneServedSubcategory = ServedWithTarget(
    type: ServedWithTargetType.subcategory,
    categoryId: '__none_served_subcategory__',
    categoryName: 'None',
  );
  static const _kAllServedSubcategory = ServedWithTarget(
    type: ServedWithTargetType.subcategory,
    categoryId: '__all_served_subcategory__',
    categoryName: 'All',
  );
  static const _kNoneServedItem = ServedWithTarget(
    type: ServedWithTargetType.item,
    categoryId: '__none_served_item__',
    categoryName: 'None',
  );
  static const _kAllServedItem = ServedWithTarget(
    type: ServedWithTargetType.item,
    categoryId: '__all_served_item__',
    categoryName: 'All',
  );

  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _image = TextEditingController();
  final List<_MenuPhoto?> _photos = [null];
  final Set<int> _photoLoadingSlots = {};
  final List<_MenuPhoto> _photosToDeleteAfterSave = [];
  final _price = TextEditingController();
  final _sortOrder = TextEditingController(text: '0');
  final _ingredientInput = TextEditingController();

  /// When true, item uses size-based pricing instead of a single price.
  bool _hasSizes = false;

  /// Controllers for each size row (max 5). Paired with [_sizePriceControllers].
  final List<TextEditingController> _sizeNameControllers = [];
  final List<TextEditingController> _sizePriceControllers = [];

  static const int _maxSizes = 5;

  String? _primaryCategory;
  String? _subcategory;
  DietaryType? _dietaryType;
  String? _preparation;
  final Set<String> _tags = {};
  final List<String> _ingredients = [];
  bool _available = true;
  bool _showOnMobileApp = true;
  bool _loading = false;
  String? _baselineSnapshot;

  MenuItemType _itemType = MenuItemType.main;
  final Set<ServedWithTarget> _servedWithTargets = {};

  final _categoryService = CategoryService();
  List<CategoryModel> _categories = [];
  bool _categoriesLoading = true;

  final _regionalityService = RegionalityService();
  List<RegionalityModel> _regionalities = [];
  bool _regionalitiesLoading = true;
  String? _regionality;

  final _preparationService = PreparationService();
  List<PreparationModel> _preparations = [];
  bool _preparationsLoading = true;

  /// Name typed into the preparation dialog, held locally and only written
  /// to Firestore when the menu item itself is saved.
  String? _pendingPreparationName;

  final _tagService = TagService();
  List<TagModel> _customTags = [];
  bool _customTagsLoading = true;
  StreamSubscription<List<CategoryModel>>? _categoriesSubscription;
  StreamSubscription<List<RegionalityModel>>? _regionalitiesSubscription;
  StreamSubscription<List<PreparationModel>>? _preparationsSubscription;
  StreamSubscription<List<TagModel>>? _customTagsSubscription;

  static const _tagOptions = [
    'Featured',
    'Bestseller',
    'New',
    'Popular',
  ];

  bool get _editing => widget.itemId != null;

  List<_MenuPhoto> get _uploadedPhotos =>
      _photos.whereType<_MenuPhoto>().toList(growable: false);

  MenuCategoryType get _menuCategoryType => _itemType == MenuItemType.main
      ? MenuCategoryType.main
      : MenuCategoryType.side;

  List<CategoryModel> get _itemCategoryOptions => _categories
      .where((category) =>
          category.menuType == _menuCategoryType ||
          category.id == _primaryCategory)
      .toList();

  List<SubcategoryModel> get _subcategories {
    if (_primaryCategory == null) return [];
    final category =
        _categories.where((item) => item.id == _primaryCategory).toList();
    if (category.isEmpty) return [];
    return _sortedByName(category.first.subcategories, (s) => s.name);
  }

  List<ServedWithTarget> get _servedWithCategoryOptions => _categories
      .where((category) => category.menuType == MenuCategoryType.main)
      .map(
        (category) => ServedWithTarget(
          type: ServedWithTargetType.category,
          categoryId: category.id,
          categoryName: category.name,
        ),
      )
      .toList();

  List<ServedWithTarget> get _servedWithSubcategoryOptions {
    final selectedCategories = _servedWithTargets
        .where((target) => target.type == ServedWithTargetType.category)
        .map((target) => target.categoryId)
        .toSet();
    return _sortedByName([
      for (final category in _categories.where(
        (category) => selectedCategories.contains(category.id),
      ))
        for (final subcategory in category.subcategories)
          ServedWithTarget(
            type: ServedWithTargetType.subcategory,
            categoryId: category.id,
            categoryName: category.name,
            subcategoryId: subcategory.id,
            subcategoryName: subcategory.name,
          ),
    ], (target) => target.subcategoryName);
  }

  bool get _allServedCategoriesSelected =>
      _servedWithTargets.contains(_kAllServedCategory);

  bool get _allServedSubcategoriesSelected =>
      _servedWithTargets.contains(_kAllServedSubcategory);

  List<ServedWithTarget> _servedWithItemOptions(
    List<MenuItemModel> allItems,
  ) {
    final selectedCategories = _servedWithTargets
        .where((target) => target.type == ServedWithTargetType.category)
        .map((target) => target.categoryId)
        .toSet();
    if (selectedCategories.isEmpty) return const [];

    final categoriesById = {
      for (final category in _categories) category.id: category,
    };
    return _sortedByName(
      allItems.where((item) {
        if (item.id == widget.itemId || item.itemType != MenuItemType.main) {
          return false;
        }
        final categoryId = item.primaryCategoryId.trim();
        if (selectedCategories.contains(categoryId)) return true;
        final itemCategory = item.category.trim().toLowerCase();
        return selectedCategories.any(
          (id) => categoriesById[id]?.name.trim().toLowerCase() == itemCategory,
        );
      }).map((item) {
        final category = categoriesById[item.primaryCategoryId];
        final matchedCategory = category ??
            _categories.firstWhere(
              (candidate) =>
                  candidate.name.trim().toLowerCase() ==
                  item.category.trim().toLowerCase(),
              orElse: () => const CategoryModel(id: '', name: ''),
            );
        final subcategory = matchedCategory.subcategories
            .where((value) =>
                value.id == item.subCategoryId ||
                value.name.trim().toLowerCase() ==
                    item.subCategory.trim().toLowerCase())
            .toList();
        return ServedWithTarget(
          type: ServedWithTargetType.item,
          categoryId: matchedCategory.id,
          categoryName: matchedCategory.name,
          subcategoryId: subcategory.isEmpty ? '' : subcategory.first.id,
          subcategoryName: subcategory.isEmpty ? '' : subcategory.first.name,
          itemId: item.id,
          itemName: item.name,
        );
      }),
      (target) => target.itemName,
    );
  }

  List<ServedWithTarget> get _selectedServedWithTargets {
    if (_itemType != MenuItemType.side) return const [];
    return _servedWithTargets.toList();
  }

  void _updateServedWithCategories(List<ServedWithTarget> selected) {
    if (selected.contains(_kAllServedCategory)) {
      setState(() {
        _servedWithTargets
          ..removeWhere((target) =>
              target.type == ServedWithTargetType.category ||
              target.type == ServedWithTargetType.subcategory ||
              target.type == ServedWithTargetType.item)
          ..add(_kAllServedCategory);
      });
      return;
    }
    if (selected.isEmpty ||
        selected.every((target) => target == _kNoneServedCategory)) {
      setState(() {
        _servedWithTargets.removeWhere((target) =>
            target.type == ServedWithTargetType.category ||
            target.type == ServedWithTargetType.subcategory ||
            target.type == ServedWithTargetType.item);
      });
      return;
    }
    final categoryIds = selected.map((target) => target.categoryId).toSet();
    setState(() {
      _servedWithTargets
        ..removeWhere((target) =>
            target.type == ServedWithTargetType.category ||
            !categoryIds.contains(target.categoryId))
        ..addAll(selected);
    });
  }

  void _updateServedWithTargets(
    ServedWithTargetType type,
    List<ServedWithTarget> selected,
  ) {
    if (selected.contains(_kAllServedSubcategory) &&
        type == ServedWithTargetType.subcategory) {
      setState(() {
        _servedWithTargets
          ..removeWhere((target) =>
              target.type == ServedWithTargetType.subcategory ||
              target.type == ServedWithTargetType.item)
          ..add(_kAllServedSubcategory);
      });
      return;
    }
    if (selected.contains(_kAllServedItem) &&
        type == ServedWithTargetType.item) {
      setState(() {
        _servedWithTargets
          ..removeWhere((target) => target.type == ServedWithTargetType.item)
          ..add(_kAllServedItem);
      });
      return;
    }
    if (selected.isEmpty) {
      setState(() {
        _servedWithTargets.removeWhere((target) => target.type == type);
      });
      return;
    }
    setState(() {
      _servedWithTargets.removeWhere((target) => target.type == type);
      _servedWithTargets.addAll(selected);
    });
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

  void _loadCategories() {
    _categoriesSubscription = _categoryService.streamCategories().listen(
      (categories) {
        if (!mounted) return;
        setState(() {
          _categories = _sortedByName(categories, (c) => c.name);
          _categoriesLoading = false;
          if (_primaryCategory != null &&
              !_categories.any((category) => category.id == _primaryCategory)) {
            _primaryCategory = null;
            _subcategory = null;
          } else if (_subcategory != null &&
              !_categories
                  .where((category) => category.id == _primaryCategory)
                  .any((category) => category.subcategories
                      .any((subcategory) => subcategory.id == _subcategory))) {
            _subcategory = null;
          }
          _servedWithTargets.removeWhere((target) {
            final category = _categories
                .where((item) => item.id == target.categoryId)
                .toList();
            if (category.isEmpty ||
                category.first.menuType != MenuCategoryType.main) {
              return true;
            }
            return target.type == ServedWithTargetType.subcategory &&
                !category.first.subcategories
                    .any((item) => item.id == target.subcategoryId);
          });
        });
      },
      onError: (Object error, StackTrace stackTrace) {
        debugPrint(
            'CreateMenuScreen category stream failed: $error\n$stackTrace');
        if (!mounted) return;
        setState(() => _categoriesLoading = false);
      },
    );
  }

  void _loadRegionalities() {
    _regionalitiesSubscription =
        _regionalityService.streamRegionalities().listen(
      (regionalities) {
        if (!mounted) return;
        setState(() {
          _regionalities = _sortedByName(regionalities, (r) => r.name);
          _regionalitiesLoading = false;
          if (_regionality != null &&
              !_regionalities.any((item) => item.id == _regionality)) {
            _regionality = null;
          }
        });
      },
      onError: (Object error, StackTrace stackTrace) {
        debugPrint(
          'CreateMenuScreen regionality stream failed: $error\n$stackTrace',
        );
        if (!mounted) return;
        setState(() => _regionalitiesLoading = false);
      },
    );
  }

  Future<void> _openCreateCategoryDialog() async {
    final created = await CategoryEntryDialog.show<CategoryModel>(
      context,
      title: 'Create Category',
      editTitle: 'Edit Category',
      nameLabel: 'Category Name *',
      nameHint: 'Enter Category Name',
      initialSubItems: const [],
      // One text field at a time — user can add as many subcategories as needed.
      subItemsLabel: 'Subcategories (optional)',
      subItemHintBuilder: (_) => 'Add a subcategory and press Add',
      onSave: (name, subNames) async {
        final id = await _categoryService.createCategory(
          name: name,
          subcategoryNames: subNames,
          menuType: _menuCategoryType,
        );
        return CategoryModel(
          id: id,
          name: name,
          menuType: _menuCategoryType,
          subcategories: [
            for (final subName in subNames)
              SubcategoryModel(id: subName, name: subName),
          ],
        );
      },
    );
    if (created == null || !mounted) return;
    setState(() {
      _categories = _sortedByName([..._categories, created], (c) => c.name);
      _primaryCategory = created.id;
      _subcategory = null;
    });
  }

  /// Adds a single subcategory to the currently selected primary category.
  /// Only available once [_primaryCategory] is set (the dropdown option is
  /// gated the same way). Persists immediately via [CategoryService.updateCategory].
  Future<void> _openCreateSubcategoryDialog() async {
    if (_primaryCategory == null) return;

    final categoryMatch =
        _categories.where((c) => c.id == _primaryCategory).toList();
    if (categoryMatch.isEmpty) return;
    final category = categoryMatch.first;

    final created = await CategoryEntryDialog.show<SubcategoryModel>(
      context,
      title: 'Add Subcategory',
      nameLabel: 'Subcategory Name *',
      nameHint: 'e.g. Noodles',
      description:
          'Added to "${category.name}" and saved right away so it can be '
          'reused on other items.',
      onSave: (name, _) async {
        final trimmed = name.trim();
        if (trimmed.isEmpty) {
          throw ArgumentError('Subcategory name cannot be empty.');
        }
        final alreadyExists = category.subcategories.any(
          (s) => s.name.toLowerCase() == trimmed.toLowerCase(),
        );
        if (alreadyExists) {
          throw ArgumentError(
            'A subcategory named "$trimmed" already exists in this category.',
          );
        }

        final subId =
            '${category.id}-${trimmed.toLowerCase().replaceAll(RegExp(r'\s+'), '-')}';
        final newSub = SubcategoryModel(id: subId, name: trimmed);
        final updated = CategoryModel(
          id: category.id,
          name: category.name,
          menuType: category.menuType,
          subcategories: [...category.subcategories, newSub],
        );
        await _categoryService.updateCategory(updated);
        return newSub;
      },
    );
    if (created == null || !mounted) return;

    setState(() {
      _categories = [
        for (final item in _categories)
          if (item.id == category.id)
            CategoryModel(
              id: item.id,
              name: item.name,
              menuType: item.menuType,
              subcategories: _sortedByName(
                [...item.subcategories, created],
                (s) => s.name,
              ),
            )
          else
            item,
      ];
      _subcategory = created.id;
    });
  }

  Future<void> _openCreateRegionalityDialog() async {
    final created = await CategoryEntryDialog.show<RegionalityModel>(
      context,
      title: 'Add Regionality',
      nameLabel: 'Regionality *',
      nameHint: 'e.g. Punjabi',
      description: 'Add a regionality to the reusable options for menu items.',
      onSave: (name, _) => _regionalityService.createRegionality(name: name),
    );
    if (created == null || !mounted) return;

    setState(() {
      if (!_regionalities.any((item) => item.id == created.id)) {
        _regionalities =
            _sortedByName([..._regionalities, created], (item) => item.name);
      }
      _regionality = created.id;
    });
  }

  Future<void> _openCreatePreparationDialog() async {
    final enteredName = await CategoryEntryDialog.show<String>(
      context,
      title: 'Add Preparation Style',
      editTitle: 'Edit Preparation Style',
      nameLabel: 'Preparation Style',
      nameHint: 'e.g. Tandoori',
      description: 'e.g. Tandoori, Gravy, Steam. Saved along with this '
          'item once you submit the form.',
      initialName: _pendingPreparationName,
      onSave: (name, _) async => name,
    );
    if (enteredName == null || enteredName.trim().isEmpty || !mounted) return;

    setState(() {
      _pendingPreparationName = enteredName.trim();
      _preparation = _kPendingPreparationId;
    });
  }

  Future<void> _showErrorDialog(String message) async {
    if (!mounted) return;
    await RdxNoticeDialog.show(context, message: message);
  }

  Future<void> _pickAndUploadPhoto(int index) async {
    if (!mounted || _photoLoadingSlots.contains(index)) return;
    setState(() => _photoLoadingSlots.add(index));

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

      _image.clear();
      setState(() {});

      final bytes = await selected.readAsBytes();
      if (!mounted) return;

      final uploadedPhoto = await showDialog<_MenuPhoto>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _PhotoReviewDialog(
          title: 'Upload item photo',
          imageProvider: MemoryImage(bytes),
          message:
              'Add this image to the item now? It will be uploaded when you '
              'save the form.',
          onUpload: () async => _MenuPhoto(
            url: '',
            pendingBytes: bytes,
            contentType: selected.mimeType?.startsWith('image/') == true
                ? selected.mimeType!
                : 'image/jpeg',
          ),
        ),
      );
      if (uploadedPhoto == null || !mounted) return;

      setState(() {
        final previousPhoto = _photos[index];
        if (previousPhoto != null &&
            !previousPhoto.isPending &&
            !previousPhoto.isShared) {
          _photosToDeleteAfterSave.add(previousPhoto);
        }
        _photos[index] = uploadedPhoto;
        _photoLoadingSlots.remove(index);
      });
    } catch (error, stackTrace) {
      debugPrint(
        'Selecting menu item photo failed: $error\n$stackTrace',
      );
      final message = error is MissingPluginException
          ? 'Photo selection is not available on this device.'
          : error is PlatformException && error.code == 'photo_access_denied'
              ? 'Allow photo access in device settings, then try again.'
              : 'Unable to open this photo. Please try another image.';
      await _showErrorDialog(message);
    } finally {
      if (mounted && _photoLoadingSlots.contains(index)) {
        setState(() => _photoLoadingSlots.remove(index));
      }
    }
  }

  Future<_MenuPhoto> _uploadPhoto(
    Uint8List bytes,
    int index,
    String? mimeType,
  ) async {
    final contentType =
        mimeType?.startsWith('image/') == true ? mimeType! : 'image/jpeg';
    final fileExtension = contentType
        .substring('image/'.length)
        .replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
    final itemName = _name.text.trim().toLowerCase();
    final safeItemName = itemName
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final fileName =
        'img-${safeItemName.isEmpty ? 'item' : safeItemName}-${index + 1}-'
        '${DateTime.now().microsecondsSinceEpoch}.'
        '${fileExtension.isEmpty ? 'jpg' : fileExtension}';
    final storageRef =
        FirebaseStorage.instance.ref().child('menu_item_images/$fileName');
    final uploaded = await storageRef.putData(
      bytes,
      SettableMetadata(contentType: contentType),
    );

    try {
      return _MenuPhoto(
        url: await uploaded.ref.getDownloadURL(),
        storagePath: uploaded.ref.fullPath,
      );
    } catch (_) {
      try {
        await uploaded.ref.delete();
      } catch (error, stackTrace) {
        debugPrint(
          'Cleaning up an incomplete menu photo upload failed: '
          '$error\n$stackTrace',
        );
      }
      rethrow;
    }
  }

  Future<List<_MenuPhoto>> _uploadPendingPhotosForSave(
    List<_MenuPhoto> uploadedDuringSave,
  ) async {
    final photosToSave = <_MenuPhoto>[];
    for (var index = 0; index < _photos.length; index++) {
      final photo = _photos[index];
      if (photo == null) continue;

      final bytes = photo.pendingBytes;
      if (bytes == null) {
        photosToSave.add(photo);
        continue;
      }

      final uploaded = await _uploadPhoto(bytes, index, photo.contentType);
      uploadedDuringSave.add(uploaded);
      photosToSave.add(uploaded);
    }
    return photosToSave;
  }

  String _photoDialogTitle(int index) {
    final itemName = _name.text.trim();
    return 'img-${itemName.isEmpty ? 'item' : itemName}-${index + 1}';
  }

  Future<void> _showPhotoPreview(int index) async {
    final photo = _photos[index];
    if (photo == null) return;

    await showDialog<void>(
      context: context,
      builder: (_) => _PhotoReviewDialog(
        title: _photoDialogTitle(index),
        imageProvider: _menuPhotoImageProvider(photo),
      ),
    );
  }

  void _showPhotoActions(BuildContext buttonContext, int index) {
    final renderObject = buttonContext.findRenderObject();
    if (renderObject is! RenderBox) return;

    final buttonPosition = renderObject.localToGlobal(Offset.zero);
    showGeneralDialog<void>(
      context: buttonContext,
      barrierDismissible: true,
      barrierLabel: 'Photo actions',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 120),
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        return RdxActionMenuDialog(
          position: buttonPosition,
          gap: 6,
          items: [
            RdxActionMenuItem(
              title: 'Reupload',
              onTap: () => _pickAndUploadPhoto(index),
            ),
            RdxActionMenuItem(
              title: 'Delete',
              textColor: AppColors.danger,
              onTap: () => _confirmDeletePhoto(index),
            ),
          ],
        );
      },
    );
  }

  Future<void> _confirmDeletePhoto(int index) async {
    final photo = _photos[index];
    if (photo == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => RdxDeleteDialog(
        title: 'Delete Photo',
        itemName: _photoDialogTitle(index),
        warningMessage:
            'This photo will be removed from the menu item when you save.',
        deleteButtonLabel: 'Delete photo',
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      if (!photo.isPending && !photo.isShared) {
        _photosToDeleteAfterSave.add(photo);
      }
      _photos.removeAt(index);
      if (_photos.isEmpty) _photos.add(null);
    });
  }

  Widget _photoPickerTile(BuildContext context, int index) {
    final photo = _photos[index];
    final colors = AppColors.of(context);
    final width = context.w(260).clamp(160.0, 260.0);

    return SizedBox(
      width: width,
      child: AspectRatio(
        aspectRatio: MenuItemCard.imageAspectRatioFor(context),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: photo == null
                    ? () => _pickAndUploadPhoto(index)
                    : () => _showPhotoPreview(index),
                borderRadius: BorderRadius.circular(context.h(10)),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(context.h(10)),
                    border: Border.all(color: colors.border),
                  ),
                  child: photo == null
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (_photoLoadingSlots.contains(index))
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
                              'Photo ${index + 1}',
                              style: AppTextStyles.bodySmall(context),
                            ),
                          ],
                        )
                      : ClipRRect(
                          borderRadius: BorderRadius.circular(context.h(9)),
                          child: Image(
                            image: _menuPhotoImageProvider(photo),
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
                                'Menu photo picker image failed for '
                                '${widget.itemId ?? 'new item'} '
                                'slot ${index + 1} (${error.runtimeType}).',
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
            if (photo != null && _photoLoadingSlots.contains(index))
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
            if (photo == null &&
                index > 0 &&
                !_photoLoadingSlots.contains(index))
              Positioned(
                top: context.h(6),
                right: context.w(6),
                child: Material(
                  color: AppColors.white,
                  shape: const CircleBorder(),
                  elevation: context.h(2),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => setState(() => _photos.removeAt(index)),
                    child: SizedBox(
                      width: context.w(34),
                      height: context.h(34),
                      child: Icon(
                        Icons.close_rounded,
                        size: context.h(18),
                        color: colors.textMuted,
                      ),
                    ),
                  ),
                ),
              ),
            if (photo != null)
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
                      onTap: () => _showPhotoActions(buttonContext, index),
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
    );
  }

  Future<void> _deletePhotoStorage(_MenuPhoto photo) async {
    final storage = FirebaseStorage.instance;
    Reference? reference;
    if (photo.storagePath case final path?) {
      reference = storage.ref(path);
    } else {
      final uri = Uri.tryParse(photo.url);
      if (uri?.scheme == 'gs' ||
          uri?.host == 'firebasestorage.googleapis.com' ||
          uri?.host == 'storage.googleapis.com') {
        reference = storage.refFromURL(photo.url);
      }
    }

    if (reference == null) return;

    try {
      await reference.delete();
    } on FirebaseException catch (error) {
      if (error.code.replaceFirst('storage/', '') != 'object-not-found') {
        rethrow;
      }
    }
  }

  Future<bool> _cleanupPhotoUploads(List<_MenuPhoto> photos) async {
    var cleanupFailed = false;
    for (final photo in photos) {
      final path = photo.storagePath;
      if (path == null) continue;
      try {
        await FirebaseStorage.instance.ref(path).delete();
      } catch (error, stackTrace) {
        cleanupFailed = true;
        debugPrint(
            'Cleaning up an unsaved menu photo failed: $error\n$stackTrace');
      }
    }
    return cleanupFailed;
  }

  Future<String?> _finalizePhotoChangesAfterSave() async {
    var deletionFailed = false;
    for (final photo in _photosToDeleteAfterSave.toList()) {
      try {
        await _deletePhotoStorage(photo);
        _photosToDeleteAfterSave.remove(photo);
      } catch (error, stackTrace) {
        deletionFailed = true;
        debugPrint(
            'Deleting a replaced menu photo failed: $error\n$stackTrace');
      }
    }

    if (deletionFailed) {
      return 'The menu item was saved, but one or more old photos could not '
          'be deleted from storage.';
    }
    return null;
  }

  Future<void> _openCreateTagDialog() async {
    if (_customTags.length >= TagService.maxCustomTags) {
      await _showErrorDialog(
        'You can only create up to ${TagService.maxCustomTags} custom tags.',
      );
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

    setState(() {
      _customTags = _sortedByName([..._customTags, created], (t) => t.name);
      _tags.add(created.name);
    });
  }

//Fetching options is done in parallel, so they can fail independently.

  void _loadPreparations() {
    _preparationsSubscription = _preparationService.streamPreparations().listen(
      (preparations) {
        if (!mounted) return;
        setState(() {
          _preparations = _sortedByName(preparations, (p) => p.name);
          _preparationsLoading = false;
          if (_preparation != null &&
              _preparation != _kPendingPreparationId &&
              !_preparations.any((item) => item.id == _preparation)) {
            _preparation = null;
          }
        });
      },
      onError: (Object error, StackTrace stackTrace) {
        debugPrint(
          'CreateMenuScreen preparation stream failed: $error\n$stackTrace',
        );
        if (!mounted) return;
        setState(() => _preparationsLoading = false);
      },
    );
  }

  void _loadCustomTags() {
    _customTagsSubscription = _tagService.streamTags().listen(
      (tags) {
        if (!mounted) return;
        setState(() {
          final renamedSelections = <String>{};
          for (final oldTag in _customTags) {
            final renamed = tags.where((tag) => tag.id == oldTag.id).toList();
            if (renamed.isNotEmpty && renamed.first.name != oldTag.name) {
              if (_tags.contains(oldTag.name)) {
                _tags.remove(oldTag.name);
                renamedSelections.add(renamed.first.name);
              }
            }
          }
          _customTags = _sortedByName(tags, (t) => t.name);
          _customTagsLoading = false;
          final availableTags = _customTags.map((tag) => tag.name).toSet();
          _tags.removeWhere(
            (tag) => !_tagOptions.contains(tag) && !availableTags.contains(tag),
          );
          _tags.addAll(renamedSelections);
        });
      },
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('CreateMenuScreen tag stream failed: $error\n$stackTrace');
        if (!mounted) return;
        setState(() => _customTagsLoading = false);
      },
    );
  }

  List<MenuItemSize> get _currentSizes {
    final result = <MenuItemSize>[];
    for (var i = 0; i < _sizeNameControllers.length; i++) {
      final name = _sizeNameControllers[i].text.trim();
      final price = double.tryParse(_sizePriceControllers[i].text.trim());
      if (name.isEmpty || price == null || price < 0) continue;
      result.add(MenuItemSize(name: name, price: price));
    }
    return result;
  }

  double get _resolvedPrice {
    if (_hasSizes) {
      final sizes = _currentSizes;
      if (sizes.isEmpty) return 0.0;
      return sizes.map((s) => s.price).reduce((a, b) => a < b ? a : b);
    }
    return double.tryParse(_price.text.trim()) ?? 0.0;
  }

  void _addSizeRow({String name = '', String price = ''}) {
    if (_sizeNameControllers.length >= _maxSizes) return;
    setState(() {
      _sizeNameControllers.add(TextEditingController(text: name));
      _sizePriceControllers.add(TextEditingController(text: price));
    });
  }

  void _removeSizeRow() {
    if (_sizeNameControllers.length <= 1) return;
    setState(() {
      _sizeNameControllers.removeLast().dispose();
      _sizePriceControllers.removeLast().dispose();
    });
  }

  void _setHasSizes(bool value) {
    setState(() {
      _hasSizes = value;
      if (value && _sizeNameControllers.isEmpty) {
        _sizeNameControllers.add(TextEditingController());
        _sizePriceControllers.add(TextEditingController());
      }
    });
  }

  void _setItemType(MenuItemType value) {
    setState(() {
      _itemType = value;
      if (value == MenuItemType.side) {
        _hasSizes = false;
      }
      if (value == MenuItemType.main) {
        _servedWithTargets.clear();
      }

      final selectedCategory = _categories
          .where((category) => category.id == _primaryCategory)
          .toList();
      if (selectedCategory.isNotEmpty &&
          selectedCategory.first.menuType != _menuCategoryType) {
        _primaryCategory = null;
        _subcategory = null;
      }
    });
  }

  MenuItemModel get _previewItem {
    final sizes = _hasSizes ? _currentSizes : const <MenuItemSize>[];
    final price = _resolvedPrice;
    final served = _legacyServedWith();
    final photoUrls = _uploadedPhotos
        .where((photo) => !photo.isPending)
        .map((photo) => photo.url)
        .toList();

    return MenuItemModel(
      id: widget.itemId ?? 'preview',
      name: _name.text.trim().isEmpty ? 'Item Name' : _name.text.trim(),
      description: _description.text.trim(),
      imageUrl: photoUrls.isNotEmpty ? photoUrls.first : _image.text.trim(),
      images: photoUrls,
      available: _available,
      showOnMobileApp: _showOnMobileApp,
      featuredItem: _tags.contains('Featured'),
      sortOrder: int.tryParse(_sortOrder.text) ?? 0,
      dietaryType: _dietaryType ?? DietaryType.veg,
      preparationId: _preparation ?? '',
      preparation: _preparationLabel(_preparation),
      price: price,
      sizes: sizes,
      category: _primaryCategory == null
          ? 'Category'
          : _categoryLabel(_primaryCategory!),
      subCategoryId: _subcategory ?? '',
      subCategory: _subcategory == null ? '' : _categoryLabel(_subcategory!),
      regionalityId: _regionality ?? '',
      regionality: _regionalityLabel(_regionality),
      itemType: _itemType,
      servedWithTargets: _selectedServedWithTargets,
      servedWithCategoryId: served.categoryId,
      servedWithCategory: served.categoryName,
      servedWithSubcategoryId: served.subcategoryId,
      servedWithSubcategory: served.subcategoryName,
      servedWithItemId: served.itemId,
      servedWithItem: served.itemName,
      tags: _tags
          .where((tag) => tag != 'Featured')
          .map((tag) => tag.toLowerCase().replaceAll(' ', '_'))
          .toList(),
      ingredients: List<String>.from(_ingredients),
    );
  }

  ({
    String categoryId,
    String categoryName,
    String subcategoryId,
    String subcategoryName,
    String itemId,
    String itemName,
  }) _legacyServedWith() {
    final targets = _selectedServedWithTargets;
    if (targets.isEmpty) {
      return (
        categoryId: '',
        categoryName: '',
        subcategoryId: '',
        subcategoryName: '',
        itemId: '',
        itemName: '',
      );
    }

    final target = targets.first;
    final hasSubcategory = target.subcategoryId.isNotEmpty;
    final hasItem = target.type == ServedWithTargetType.item;

    return (
      categoryId: target.categoryId,
      categoryName: target.categoryName,
      subcategoryId: hasSubcategory ? target.subcategoryId : '__served_all__',
      subcategoryName: hasSubcategory ? target.subcategoryName : 'All',
      itemId: hasItem ? target.itemId : '__served_all__',
      itemName: hasItem ? target.itemName : 'All',
    );
  }

  @override
  void initState() {
    super.initState();
    if (!ref.read(authProvider).permissions.canEditMenu) return;
    _loadCategories();
    _loadRegionalities();
    _loadPreparations();
    _loadCustomTags();
    // Load menu items for the Served With item selector.
    ref.read(menuProvider).load();
    if (_editing) {
      _load();
    } else if (widget.copyFrom != null) {
      _applyItemToForm(widget.copyFrom!, copy: true);
      _baselineSnapshot = _currentFormSnapshot();
    } else {
      _baselineSnapshot = _currentFormSnapshot();
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final item = await ref.read(menuProvider).getItemById(widget.itemId!);
      _applyItemToForm(item);
      _baselineSnapshot = _currentFormSnapshot();
    } catch (_) {
      if (mounted) {
        setState(() => _loading = false);
        return;
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  void _applyItemToForm(MenuItemModel item, {bool copy = false}) {
    _name.text = item.name;
    _description.text = item.description;
    final galleryImages = item.galleryImages;
    _photos
      ..clear()
      ..addAll(
        galleryImages.map(
          (url) => _MenuPhoto(url: url, isShared: copy),
        ),
      );
    if (_photos.isEmpty) _photos.add(null);
    _image.text = galleryImages.isEmpty ? item.imageUrl : '';
    _price.text = item.price.toString();
    _sortOrder.text = item.sortOrder.toString();
    _primaryCategory = item.primaryCategoryId;
    _subcategory = item.subCategoryId.isEmpty ? null : item.subCategoryId;
    _regionality = item.regionalityId.isEmpty ? null : item.regionalityId;
    _dietaryType = item.dietaryType;
    _preparation = item.preparationId.isEmpty ? null : item.preparationId;
    _pendingPreparationName = null;
    final loadedTags = item.tags.map(_titleCase).toList();
    if (item.featuredItem) loadedTags.insert(0, 'Featured');
    _tags
      ..clear()
      ..addAll(loadedTags.take(4));
    _ingredients
      ..clear()
      ..addAll(item.ingredients);
    _available = item.available;
    _showOnMobileApp = item.showOnMobileApp;
    _itemType = item.itemType;
    _servedWithTargets
      ..clear()
      ..addAll(item.servedWithTargets);

    for (final controller in _sizeNameControllers) {
      controller.dispose();
    }
    for (final controller in _sizePriceControllers) {
      controller.dispose();
    }
    _sizeNameControllers.clear();
    _sizePriceControllers.clear();
    if (item.sizes.isNotEmpty && item.itemType == MenuItemType.main) {
      _hasSizes = true;
      for (final size in item.sizes.take(_maxSizes)) {
        _sizeNameControllers.add(TextEditingController(text: size.name));
        _sizePriceControllers.add(
          TextEditingController(
            text: size.price == size.price.roundToDouble()
                ? size.price.toInt().toString()
                : size.price.toString(),
          ),
        );
      }
    } else {
      _hasSizes = false;
    }
  }

  String _currentFormSnapshot() => jsonEncode({
        'name': _name.text,
        'description': _description.text,
        'imageUrl': _image.text,
        'photos': _photos.map(_photoSnapshot).toList(),
        'price': _price.text,
        'sortOrder': _sortOrder.text,
        'hasSizes': _hasSizes,
        'sizes': List.generate(
          _sizeNameControllers.length,
          (index) => [
            _sizeNameControllers[index].text,
            _sizePriceControllers[index].text,
          ],
        ),
        'category': _primaryCategory,
        'subcategory': _subcategory,
        'regionality': _regionality,
        'dietaryType': _dietaryType?.name,
        'preparation': _preparation,
        'pendingPreparation': _pendingPreparationName,
        'tags': _tags.toList()..sort(),
        'ingredients': _ingredients,
        'available': _available,
        'showOnMobileApp': _showOnMobileApp,
        'itemType': _itemType.name,
        'servedWithTargets':
            _servedWithTargets.map((target) => target.toJson()).toList(),
      });

  String? _photoSnapshot(_MenuPhoto? photo) {
    if (photo == null) return null;
    final bytes = photo.pendingBytes;
    if (bytes != null) {
      return 'pending:${bytes.length}:${bytes.hashCode}:${photo.contentType}';
    }
    return photo.url;
  }

  bool get _hasUnsavedChanges {
    final baseline = _baselineSnapshot;
    return baseline != null && _currentFormSnapshot() != baseline;
  }

  Future<void> _handleBack() async {
    if (_loading && _baselineSnapshot != null) return;
    if (_hasUnsavedChanges && !await confirmDiscardUnsavedChanges(context)) {
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  void _addIngredient() {
    final value = _ingredientInput.text.trim();
    if (value.isEmpty) return;
    if (_ingredients.length >= 10) return;
    if (_ingredients.any((e) => e.toLowerCase() == value.toLowerCase())) {
      _ingredientInput.clear();
      return;
    }
    setState(() {
      _ingredients.add(value);
      _ingredientInput.clear();
    });
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      await _showErrorDialog('Please enter an item name.');
      return;
    }

    double price;
    List<MenuItemSize> sizes = const [];

    if (_hasSizes) {
      sizes = _currentSizes;
      if (sizes.isEmpty) {
        await _showErrorDialog(
          'Please add at least one size with a valid name and price.',
        );
        return;
      }
      if (_sizeNameControllers.any((c) => c.text.trim().isEmpty) ||
          _sizePriceControllers.any((c) {
            final p = double.tryParse(c.text.trim());
            return p == null || p < 0;
          })) {
        await _showErrorDialog(
          'Each size needs a name and a valid price.',
        );
        return;
      }
      price = sizes.map((s) => s.price).reduce((a, b) => a < b ? a : b);
    } else {
      final parsed = double.tryParse(_price.text.trim());
      if (parsed == null || parsed < 0) {
        await _showErrorDialog('Please enter a valid price.');
        return;
      }
      price = parsed;
    }

    if (_primaryCategory == null) {
      await _showErrorDialog('Please select a category.');
      return;
    }

    if (_dietaryType == null) {
      await _showErrorDialog('Please select a dietary type.');
      return;
    }

    if (_itemType == MenuItemType.side && _selectedServedWithTargets.isEmpty) {
      await _showErrorDialog(
        'Please select at least one Served With category, subcategory, or Main item.',
      );
      return;
    }

    setState(() {
      _loading = true;
    });

    final regionalityId = _regionality ?? '';
    final regionalityName = _regionalityLabel(_regionality);

    // Same deferred-creation handling for a preparation typed via its
    // dialog.
    var preparationId = _preparation ?? '';
    var preparationName = _preparationLabel(_preparation);

    if (_preparation == _kPendingPreparationId &&
        _pendingPreparationName != null &&
        _pendingPreparationName!.trim().isNotEmpty) {
      try {
        final created = await _preparationService.createPreparation(
          name: _pendingPreparationName!,
        );
        preparationId = created.id;
        preparationName = created.name;
        if (mounted) {
          setState(() {
            _preparations =
                _sortedByName([..._preparations, created], (p) => p.name);
            _preparation = created.id;
            _pendingPreparationName = null;
          });
        }
      } catch (error, stackTrace) {
        final mappedError = ErrorHandler.handle(
          error,
          stackTrace: stackTrace,
          context: 'CreateMenuScreen',
          operation: 'createPreparation',
        );
        if (!mounted) return;
        setState(() => _loading = false);
        await _showErrorDialog(mappedError.message);
        return;
      }
    }

    final uploadedDuringSave = <_MenuPhoto>[];
    late final List<_MenuPhoto> photosToSave;
    try {
      photosToSave = await _uploadPendingPhotosForSave(uploadedDuringSave);
    } catch (error, stackTrace) {
      debugPrint(
        'Uploading staged menu photos during save failed: $error\n$stackTrace',
      );
      final cleanupFailed = await _cleanupPhotoUploads(uploadedDuringSave);
      if (!mounted) return;
      setState(() => _loading = false);
      final message = _photoUploadFailureMessage(error);
      await _showErrorDialog(
        cleanupFailed
            ? '$message Some temporary uploads could not be removed.'
            : message,
      );
      return;
    }

    final uploadedImageUrls = photosToSave.map((photo) => photo.url).toList();

    final served = _legacyServedWith();
    final isCopy = widget.copyFrom != null;
    final item = MenuItemModel(
      id: isCopy ? '' : widget.itemId ?? '',
      name: _name.text.trim(),
      description: _description.text.trim(),
      imageUrl: uploadedImageUrls.isNotEmpty
          ? uploadedImageUrls.first
          : _image.text.trim(),
      images: uploadedImageUrls,
      available: _available,
      showOnMobileApp: _showOnMobileApp,
      featuredItem: _tags.contains('Featured'),
      sortOrder: int.tryParse(_sortOrder.text) ?? 0,
      dietaryType: _dietaryType!,
      preparationId: preparationId,
      preparation: preparationName,
      price: price,
      sizes: sizes,
      primaryCategoryId: _primaryCategory!,
      category: _categoryLabel(_primaryCategory!),
      subCategoryId: _subcategory ?? '',
      subCategory: _subcategory == null ? '' : _categoryLabel(_subcategory!),
      regionalityId: regionalityId,
      regionality: regionalityName,
      itemType: _itemType,
      servedWithTargets: _selectedServedWithTargets,
      servedWithCategoryId: served.categoryId,
      servedWithCategory: served.categoryName,
      servedWithSubcategoryId: served.subcategoryId,
      servedWithSubcategory: served.subcategoryName,
      servedWithItemId: served.itemId,
      servedWithItem: served.itemName,
      tags: _tags
          .where((tag) => tag != 'Featured')
          .map((tag) => tag.toLowerCase().replaceAll(' ', '_'))
          .toList(),
      ingredients: List<String>.from(_ingredients),
    );

    final menu = ref.read(menuProvider);
    final success =
        isCopy ? await menu.copyItem(item) : await menu.saveItem(item);
    if (success) {
      _baselineSnapshot = _currentFormSnapshot();
      final cleanupError = await _finalizePhotoChangesAfterSave();
      if (!mounted) return;
      if (cleanupError != null) await _showErrorDialog(cleanupError);
      if (!mounted) return;
      Navigator.pop(context, true);
    } else {
      final cleanupFailed = await _cleanupPhotoUploads(uploadedDuringSave);
      if (!mounted) return;
      setState(() => _loading = false);
      final message = menu.errorMessage ??
          'The menu item could not be saved. Check your connection and try again.';
      await _showErrorDialog(
        cleanupFailed
            ? '$message Some temporary uploads could not be removed.'
            : message,
      );
    }
  }

  @override
  void dispose() {
    if (_categoriesSubscription != null) {
      unawaited(_categoriesSubscription!.cancel());
    }
    if (_regionalitiesSubscription != null) {
      unawaited(_regionalitiesSubscription!.cancel());
    }
    if (_preparationsSubscription != null) {
      unawaited(_preparationsSubscription!.cancel());
    }
    if (_customTagsSubscription != null) {
      unawaited(_customTagsSubscription!.cancel());
    }
    _name.dispose();
    _description.dispose();
    _image.dispose();
    _price.dispose();
    _sortOrder.dispose();
    _ingredientInput.dispose();
    for (final c in _sizeNameControllers) {
      c.dispose();
    }
    for (final c in _sizePriceControllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(
      authProvider.select((auth) => auth.permissions.canEditMenu),
    )) {
      return const Scaffold(
        body: Center(child: Text('Menu management is admin-only.')),
      );
    }
    final colors = AppColors.of(context);
    final narrow = MediaQuery.sizeOf(context).width < 900;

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
              title: _editing ? 'Edit Menu Item' : 'Add Menu Item',
              showBackButton: true,
              onBack: _handleBack,
            ),
            Expanded(
              child: _loading && _editing
                  ? const LoadingIndicator()
                  : Form(
                      key: _formKey,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final pagePadding = Responsive.pagePadding(context);
                          final columns = Responsive.gridColumns(context);
                          final spacing = context.w(16);
                          final previewCardWidth = (constraints.maxWidth -
                                  pagePadding.horizontal -
                                  ((columns - 1) * spacing)) /
                              columns;
                          final preview = _previewCard(previewCardWidth);

                          return narrow
                              ? SingleChildScrollView(
                                  padding: EdgeInsets.fromLTRB(
                                    Responsive.pageHorizontal(context),
                                    context.h(16),
                                    Responsive.pageHorizontal(context),
                                    context.h(28),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      _mainColumn(context, colors),
                                      SizedBox(height: context.h(16)),
                                      Center(
                                        child: Text(
                                          'Preview',
                                          style: AppTextStyles.bodyLargeSemi(
                                                  context)
                                              .copyWith(
                                                  color: colors.textPrimary),
                                        ),
                                      ),
                                      SizedBox(height: context.h(10)),
                                      Center(child: preview),
                                      SizedBox(height: context.h(14)),
                                      _actionButtons(context, colors),
                                    ],
                                  ),
                                )
                              : Padding(
                                  padding: EdgeInsets.fromLTRB(
                                    Responsive.pageHorizontal(context),
                                    context.h(16),
                                    Responsive.pageHorizontal(context),
                                    context.h(24),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Expanded(
                                        child: SingleChildScrollView(
                                          padding: EdgeInsets.only(
                                              right: context.w(22)),
                                          child: _mainColumn(context, colors),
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
                                          padding: EdgeInsets.only(
                                              left: context.w(22)),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: [
                                              Text(
                                                'Preview',
                                                style: AppTextStyles
                                                        .bodyLargeSemi(context)
                                                    .copyWith(
                                                        color:
                                                            colors.textPrimary),
                                              ),
                                              SizedBox(height: context.h(10)),
                                              preview,
                                              const Spacer(),
                                              _actionButtons(context, colors),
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
            ),
          ],
        ),
      ),
    );
  }

  Widget _previewCard(double width) {
    final photos = _uploadedPhotos;
    return SizedBox(
      width: width,
      child: MenuItemCard(
        item: _previewItem,
        imageProvider:
            photos.isEmpty ? null : _menuPhotoImageProvider(photos.first),
        categorySelected: _primaryCategory != null,
        dietarySelected: _dietaryType != null,
        hasTags: _tags.any((t) => t != 'Featured') || _preparation != null,
        onToggleAvailability: () {
          setState(() => _available = !_available);
        },
        onActions: (_) {},
      ),
    );
  }

  Widget _actionButtons(BuildContext context, AppColorScheme colors) => Row(
        children: [
          Expanded(
            child: RdxActionButton.discard(
              onPressed: _loading ? null : _handleBack,
            ),
          ),
          SizedBox(width: context.w(10)),
          Expanded(
            child: RdxActionButton.save(
              isLoading: _loading,
              onPressed:
                  _loading || _photoLoadingSlots.isNotEmpty ? null : _save,
            ),
          ),
        ],
      );

  Widget _mainColumn(BuildContext context, AppColorScheme colors) => Column(
        children: [
          _panel(context, colors, 'Basic Information',
              Icons.description_outlined, [
            _dropdown<MenuItemType>(
              'Served As',
              _itemType,
              MenuItemType.values,
              (value) {
                if (value == null) return;
                _setItemType(value);
              },
              (type) => type == MenuItemType.main ? 'Main' : 'Side',
              required: true,
            ),
            SizedBox(height: context.h(15)),
            LayoutBuilder(builder: (context, c) {
              final stack = c.maxWidth < 400;
              final nameField = RdxTextField(
                controller: _name,
                maxLength: 50,
                label: 'Item Name *',
                hint: 'Enter item name',
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() {}),
              );
              if (_hasSizes) {
                return nameField;
              }
              final priceField = RdxTextField(
                controller: _price,
                maxLength: 4,
                label: 'Price *',
                hint: 'Enter price',
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [MenuPriceInputFormatter()],
                textCapitalization: TextCapitalization.none,
                prefixText: '₹',
                onChanged: (_) => setState(() {}),
              );
              if (stack) {
                return Column(
                  children: [
                    nameField,
                    SizedBox(height: context.h(14)),
                    priceField,
                  ],
                );
              }
              return Row(children: [
                Expanded(flex: 3, child: nameField),
                SizedBox(width: context.w(14)),
                // Wider share for price so it scales with the name field
                // instead of a narrow fixed width.
                Expanded(flex: 2, child: priceField),
              ]);
            }),
            if (_itemType == MenuItemType.main) ...[
              SizedBox(height: context.h(15)),
              Row(
                children: [
                  Expanded(
                    child: _switch(
                      context,
                      colors,
                      'Sizes',
                      _hasSizes,
                      _setHasSizes,
                    ),
                  ),
                  if (_hasSizes)
                    Text(
                      '${_sizeNameControllers.length}/$_maxSizes',
                      style: AppTextStyles.bodySmall(context)
                          .copyWith(color: colors.textMuted),
                    ),
                ],
              ),
              if (_hasSizes) ...[
                SizedBox(height: context.h(12)),
                for (var i = 0; i < _sizeNameControllers.length; i++)
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: context.h(3),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 3,
                          child: RdxTextField(
                            controller: _sizeNameControllers[i],
                            maxLength: 20,
                            label: i == 0 ? 'Size *' : '',
                            hint: 'Enter Size',
                            textCapitalization: TextCapitalization.sentences,
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        SizedBox(width: context.w(10)),
                        Expanded(
                          flex: 2,
                          child: RdxTextField(
                            controller: _sizePriceControllers[i],
                            maxLength: 4,
                            label: i == 0 ? 'Price *' : '',
                            hint: 'Price',
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: [MenuPriceInputFormatter()],
                            textCapitalization: TextCapitalization.none,
                            prefixText: '₹',
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                      ],
                    ),
                  ),
                SizedBox(height: context.h(4)),
                Row(
                  children: [
                    RdxActionButton(
                      label: '−',
                      onPressed: _sizeNameControllers.length <= 1
                          ? null
                          : _removeSizeRow,
                      isPrimary: false,
                      height: context.h(35).clamp(30.0, 35.0),
                      minWidth: context.w(48).clamp(38.0, 48.0),
                    ),
                    SizedBox(width: context.w(8)),
                    RdxActionButton(
                      label: '+',
                      enabled: _sizeNameControllers.length < _maxSizes &&
                          _sizeNameControllers.last.text.trim().isNotEmpty &&
                          _sizePriceControllers.last.text.trim().isNotEmpty,
                      onPressed: _addSizeRow,
                      isPrimary: true,
                      height: context.h(35).clamp(30.0, 35.0),
                      minWidth: context.w(48).clamp(38.0, 48.0),
                    ),
                  ],
                ),
              ],
            ],
            SizedBox(height: context.h(15)),

            // ── Ingredients ────────────────────────────────────────
            Row(
              children: [
                Text(
                  'Ingredients',
                  style: AppTextStyles.body(context)
                      .copyWith(color: colors.textMuted),
                ),
                const Spacer(),
                Text(
                  '${_ingredients.length}/10',
                  style: AppTextStyles.bodySmall(context)
                      .copyWith(color: colors.textMuted),
                ),
              ],
            ),
            SizedBox(height: context.h(8)),
            Row(
              children: [
                Expanded(
                  child: RdxTextField(
                    controller: _ingredientInput,
                    maxLength: 25,
                    hint: 'Enter ingredient and tap +',
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _addIngredient(),
                  ),
                ),
                SizedBox(width: context.w(8)),
                IconButton(
                  tooltip: 'Add ingredient',
                  onPressed: _ingredientInput.text.trim().isEmpty ||
                          _ingredients.length >= 10
                      ? null
                      : _addIngredient,
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.white,
                    disabledBackgroundColor: const Color(0xFFE0E0E0),
                    disabledForegroundColor: const Color(0xFF757575),
                    fixedSize: Size.square(context.w(40).clamp(32.0, 40.0)),
                    shape: const CircleBorder(),
                    padding: EdgeInsets.zero,
                  ),
                  icon: Icon(
                    Icons.add,
                    size: context.h(20).clamp(16.0, 20.0),
                  ),
                ),
              ],
            ),
            if (_ingredients.isNotEmpty) ...[
              SizedBox(height: context.h(10)),
              Wrap(
                spacing: context.w(8),
                runSpacing: context.h(8),
                children: [
                  for (final ing in _ingredients)
                    _IngredientChip(
                      label: ing,
                      onDeleted: () => setState(() => _ingredients.remove(ing)),
                    ),
                ],
              ),
            ],

            SizedBox(height: context.h(15)),
            RdxTextField(
              controller: _description,
              maxLength: 300,
              label: 'Description',
              maxLines: 5,
              hint: 'Add item description',
              counterText: '${_description.text.length}/300',
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() {}),
            ),
            SizedBox(height: context.h(15)),
            Text(
              'Item photos',
              style: AppTextStyles.body(context)
                  .copyWith(color: AppColors.of(context).textMuted),
            ),
            SizedBox(height: context.h(6)),
            Wrap(
              spacing: context.w(10),
              runSpacing: context.h(10),
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (var index = 0; index < _photos.length; index++)
                  _photoPickerTile(context, index),
                if (_photos.length < 3)
                  SizedBox(
                    width: context.w(40).clamp(32.0, 40.0),
                    height: context.w(40).clamp(32.0, 40.0),
                    child: IconButton(
                      tooltip: 'Add another photo',
                      onPressed: _uploadedPhotos.isEmpty ||
                              _photos.any((photo) => photo == null)
                          ? null
                          : () => setState(() => _photos.add(null)),
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.white,
                        disabledBackgroundColor: const Color(0xFFE0E0E0),
                        disabledForegroundColor: const Color(0xFF757575),
                        fixedSize: Size.square(
                          context.w(40).clamp(32.0, 40.0),
                        ),
                        shape: const CircleBorder(),
                        padding: EdgeInsets.zero,
                      ),
                      icon: Icon(
                        Icons.add,
                        size: context.h(20).clamp(16.0, 20.0),
                      ),
                    ),
                  ),
              ],
            ),
            SizedBox(height: context.h(12)),
            Center(
              child: Text(
                'Or',
                style: AppTextStyles.bodySmall(context)
                    .copyWith(color: colors.textMuted),
              ),
            ),
            SizedBox(height: context.h(8)),
            RdxTextField(
              controller: _image,
              maxLength: 120,
              label: 'Image URL',
              hint: 'Enter image URL',
              enabled: _uploadedPhotos.isEmpty,
              textCapitalization: TextCapitalization.none,
              onChanged: (_) => setState(() {}),
            ),
          ]),
          SizedBox(height: context.h(16)),
          _panel(
            context,
            colors,
            'Item Details',
            Icons.assignment_outlined,
            [
              LayoutBuilder(builder: (context, c) {
                final stack = c.maxWidth < 400;
                final cat = _dropdown(
                  'Category',
                  _primaryCategory,
                  [
                    _kCreateCategoryValue,
                    ..._itemCategoryOptions.map((item) => item.id),
                  ],
                  (value) {
                    if (value == _kCreateCategoryValue) {
                      _openCreateCategoryDialog();
                      return;
                    }
                    setState(() {
                      _primaryCategory = value;
                      _subcategory = null;
                    });
                  },
                  _categoryLabel,
                  required: true,
                  searchable: true,
                  hint: _categoriesLoading
                      ? 'Loading categories...'
                      : 'Select category',
                );
                final sub = _dropdown(
                  'Subcategory',
                  _subcategory,
                  [
                    // "+ Create subcategory" only appears once a category is chosen.
                    if (_primaryCategory != null) _kCreateSubcategoryValue,
                    ..._subcategories.map((item) => item.id),
                  ],
                  (value) {
                    if (value == _kCreateSubcategoryValue) {
                      _openCreateSubcategoryDialog();
                      return;
                    }
                    setState(() => _subcategory = value);
                  },
                  _categoryLabel,
                  searchable: true,
                  clearable: true,
                  clearValue: _kClearDropdownValue,
                  hint: _primaryCategory == null
                      ? 'Select a category first'
                      : 'Select subcategory',
                );
                if (stack) {
                  return Column(children: [
                    cat,
                    SizedBox(height: context.h(14)),
                    sub,
                  ]);
                }
                return Row(children: [
                  Expanded(child: cat),
                  SizedBox(width: context.w(14)),
                  Expanded(child: sub),
                ]);
              }),
              SizedBox(height: context.h(15)),
              LayoutBuilder(builder: (context, c) {
                final regionality = _dropdown(
                  'Regionality',
                  _regionality,
                  [
                    _kCreateRegionalityValue,
                    ..._regionalities.map((item) => item.id),
                  ],
                  (value) {
                    if (value == _kCreateRegionalityValue) {
                      _openCreateRegionalityDialog();
                      return;
                    }
                    setState(() => _regionality = value);
                  },
                  _regionalityLabel,
                  searchable: true,
                  clearable: true,
                  clearValue: _kClearDropdownValue,
                  hint: _regionalitiesLoading
                      ? 'Loading regionalities...'
                      : 'Select regionality',
                );
                return regionality;
              }),
              SizedBox(height: context.h(15)),
              LayoutBuilder(builder: (context, c) {
                final stack = c.maxWidth < 400;
                final diet = _dropdown(
                  'Dietary Type',
                  _dietaryType,
                  _sortedByName(
                    DietaryType.values,
                    _dietaryTypeLabel,
                  ),
                  (value) => setState(() => _dietaryType = value),
                  _dietaryTypeLabel,
                  required: true,
                );
                final prep = _dropdown(
                  'Preparation Style',
                  _preparation,
                  [
                    _kCreatePreparationValue,
                    ..._preparations.map((item) => item.id),
                    if (_pendingPreparationName != null) _kPendingPreparationId,
                  ],
                  (value) {
                    if (value == _kCreatePreparationValue) {
                      _openCreatePreparationDialog();
                      return;
                    }
                    setState(() {
                      _preparation = value;
                      if (value != _kPendingPreparationId) {
                        _pendingPreparationName = null;
                      }
                    });
                  },
                  _preparationLabel,
                  searchable: true,
                  clearable: true,
                  clearValue: _kClearDropdownValue,
                  hint: _preparationsLoading
                      ? 'Loading preparation styles...'
                      : 'Select preparation style',
                );
                if (stack) {
                  return Column(children: [
                    diet,
                    SizedBox(height: context.h(14)),
                    prep,
                  ]);
                }
                return Row(children: [
                  Expanded(child: diet),
                  SizedBox(width: context.w(14)),
                  Expanded(child: prep),
                ]);
              }),
              SizedBox(height: context.h(15)),
              Row(
                children: [
                  Text(
                    'Tags',
                    style: AppTextStyles.body(context)
                        .copyWith(color: colors.textMuted),
                  ),
                ],
              ),
              SizedBox(height: context.h(7)),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: context.w(8),
                runSpacing: context.h(8),
                children: [
                  for (final tag in _tagOptions) _tagChip(context, colors, tag),
                  for (final tag in _customTags)
                    _tagChip(context, colors, tag.name),
                  Tooltip(
                    message: 'Create custom tag',
                    child: IconButton(
                      onPressed:
                          _customTagsLoading ? null : _openCreateTagDialog,
                      padding: EdgeInsets.zero,
                      constraints: BoxConstraints.tightFor(
                        width: context.w(26).clamp(22.0, 28.0),
                        height: context.w(26).clamp(22.0, 28.0),
                      ),
                      visualDensity: VisualDensity.compact,
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.white,
                        shape: const CircleBorder(),
                        padding: EdgeInsets.zero,
                      ),
                      icon: Icon(
                        Icons.add_rounded,
                        size: context.h(14).clamp(12.0, 14.0),
                      ),
                    ),
                  ),
                ],
              ),
            ],
            headerTrailing: TextButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const MenuManageCategoryScreen(),
                  ),
                );
              },
              child: Text(
                'Create & Manage Category',
              ),
            ),
          ),
          SizedBox(height: context.h(16)),
          if (_itemType == MenuItemType.side)
            _panel(
              context,
              colors,
              'Served With *',
              Icons.restaurant_menu_outlined,
              [
                Text(
                  'Required. Choose at least one category, subcategory, or '
                  'Main menu item this side should be served with.',
                  style: AppTextStyles.bodySmall(context)
                      .copyWith(color: colors.textMuted),
                ),
                SizedBox(height: context.h(14)),
                RdxMultiDropdown<ServedWithTarget>(
                  label: 'Categories',
                  items: [
                    _kNoneServedCategory,
                    _kAllServedCategory,
                    ..._servedWithCategoryOptions,
                  ],
                  value: _selectedServedWithTargets
                      .where((target) =>
                          target.type == ServedWithTargetType.category)
                      .toList(),
                  labelBuilder: _servedWithTargetLabel,
                  onChanged: _updateServedWithCategories,
                  allOptionValue: _kAllServedCategory,
                  clearOptionValue: _kNoneServedCategory,
                  selectedOptionsFirst: true,
                  searchable: true,
                  searchHint: 'Search categories...',
                  hint: _categoriesLoading
                      ? 'Loading categories...'
                      : 'Select categories',
                ),
                SizedBox(height: context.h(14)),
                RdxMultiDropdown<ServedWithTarget>(
                  label: 'Subcategories',
                  items: [
                    _kNoneServedSubcategory,
                    _kAllServedSubcategory,
                    ..._servedWithSubcategoryOptions,
                  ],
                  value: _selectedServedWithTargets
                      .where((target) =>
                          target.type == ServedWithTargetType.subcategory)
                      .toList(),
                  labelBuilder: _servedWithTargetLabel,
                  onChanged: (selected) => _updateServedWithTargets(
                    ServedWithTargetType.subcategory,
                    selected,
                  ),
                  allOptionValue: _kAllServedSubcategory,
                  clearOptionValue: _kNoneServedSubcategory,
                  selectedOptionsFirst: true,
                  enabled: !_allServedCategoriesSelected &&
                      _servedWithSubcategoryOptions.isNotEmpty,
                  searchable: true,
                  searchHint: 'Search subcategories...',
                  hint: _allServedCategoriesSelected
                      ? 'Included by All categories'
                      : 'Select categories first',
                ),
                SizedBox(height: context.h(14)),
                Builder(builder: (context) {
                  final itemOptions =
                      _servedWithItemOptions(ref.watch(menuProvider).items);
                  return RdxMultiDropdown<ServedWithTarget>(
                    label: 'Menu Items',
                    items: [
                      _kNoneServedItem,
                      _kAllServedItem,
                      ...itemOptions,
                    ],
                    value: _selectedServedWithTargets
                        .where((target) =>
                            target.type == ServedWithTargetType.item)
                        .toList(),
                    labelBuilder: _servedWithTargetLabel,
                    onChanged: (selected) => _updateServedWithTargets(
                      ServedWithTargetType.item,
                      selected,
                    ),
                    allOptionValue: _kAllServedItem,
                    clearOptionValue: _kNoneServedItem,
                    selectedOptionsFirst: true,
                    enabled: !_allServedCategoriesSelected &&
                        !_allServedSubcategoriesSelected &&
                        itemOptions.isNotEmpty,
                    searchable: true,
                    searchHint: 'Search menu items...',
                    hint: _allServedCategoriesSelected
                        ? 'Included by All categories'
                        : _allServedSubcategoriesSelected
                            ? 'Included by All subcategories'
                            : 'Select categories first',
                  );
                }),
              ],
            ),
          SizedBox(height: context.h(16)),
          _panel(context, colors, 'Display Settings',
              Icons.desktop_windows_outlined, [
            Row(children: [
              Expanded(
                child: _switch(
                  context,
                  colors,
                  'Available on Menu',
                  _available,
                  (value) => setState(() => _available = value),
                ),
              ),
            ]),
          ]),
          SizedBox(height: context.h(12)),
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(
              horizontal: context.w(14),
              vertical: context.h(11),
            ),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF1EA),
              borderRadius: BorderRadius.circular(context.h(7)),
            ),
            child: Row(
              children: [
                Icon(Icons.lightbulb_outline,
                    size: context.h(18), color: AppColors.primary),
                SizedBox(width: context.w(8)),
                Expanded(
                  child: Text(
                    'Tip: Add high quality images and detailed descriptions to attract more customers.',
                    style: AppTextStyles.bodySmall(context)
                        .copyWith(color: colors.primary),
                  ),
                ),
              ],
            ),
          ),
        ],
      );

  Widget _panel(
    BuildContext context,
    AppColorScheme colors,
    String title,
    IconData icon,
    List<Widget> children, {
    Widget? headerTrailing,
  }) =>
      Container(
        width: double.infinity,
        padding: EdgeInsets.all(context.h(14)),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(context.h(8)),
          border: Border.all(color: colors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: context.h(18), color: AppColors.primary),
                SizedBox(width: context.w(8)),
                Expanded(
                  child: Text(
                    title,
                    style: AppTextStyles.bodyLargeSemi(context)
                        .copyWith(color: colors.textPrimary),
                  ),
                ),
                if (headerTrailing != null) headerTrailing,
              ],
            ),
            SizedBox(height: context.h(16)),
            ...children,
          ],
        ),
      );

  Widget _dropdown<T>(
    String label,
    T? value,
    List<T> values,
    ValueChanged<T?> onChanged,
    String Function(T) labelFor, {
    String? hint,
    bool required = false,
    bool searchable = false,
    bool clearable = false,
    T? clearValue,
    String clearLabel = 'None',
  }) {
    final options = <T>[
      if (clearValue != null) clearValue,
      ...values,
    ];
    return RdxDropdown<T>(
      label: required ? '$label *' : label,
      value: options.contains(value) ? value : null,
      items: options,
      labelBuilder: (item) => item == clearValue ? clearLabel : labelFor(item),
      hint: hint ?? 'Select $label',
      onChanged: (selected) =>
          onChanged(selected == clearValue ? null : selected),
      searchable: searchable,
      clearOptionLabel: clearable && clearValue == null ? clearLabel : null,
    );
  }

  String _dietaryTypeLabel(DietaryType type) {
    return switch (type) {
      DietaryType.veg => 'Veg',
      DietaryType.nonVeg => 'Non-Veg',
      DietaryType.egg => 'Contains Egg',
    };
  }

  /// Title + toggle sit on the same row, hugging each other with only a
  /// small fixed gap (not spread across the row), then the subtitle
  /// wraps below at full width.
  Widget _switch(
    BuildContext context,
    AppColorScheme colors,
    String title,
    bool value,
    ValueChanged<bool> onChanged,
  ) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: AppTextStyles.body(context)
                    .copyWith(color: colors.textMuted),
              ),
              SizedBox(width: context.w(8)),
              RdxToggleButton(
                value: value,
                onChanged: onChanged,
              ),
            ],
          ),
        ],
      );

  Widget _tagChip(BuildContext context, AppColorScheme colors, String tag) =>
      FilterChip(
        label: Text(
          tag,
          style: AppTextStyles.bodySemi(context).copyWith(
            color: _tags.contains(tag) ? AppColors.primary : colors.textPrimary,
          ),
        ),
        selected: _tags.contains(tag),
        showCheckmark: true,
        checkmarkColor: AppColors.primary,
        backgroundColor: colors.surfaceVariant,
        selectedColor: AppColors.white,
        side: BorderSide(
          color: _tags.contains(tag) ? AppColors.primary : colors.border,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(context.h(8)),
        ),
        padding: EdgeInsets.symmetric(
          horizontal: context.w(9),
          vertical: context.h(5),
        ),
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        onSelected: _tags.length >= 4 && !_tags.contains(tag)
            ? null
            : (selected) => setState(() {
                  if (selected) {
                    _tags.add(tag);
                  } else {
                    _tags.remove(tag);
                  }
                }),
      );

  String _categoryLabel(String id) {
    if (id == _kCreateCategoryValue) return '+ Create your category';
    if (id == _kCreateSubcategoryValue) return '+ Create subcategory';

    final match = _categories.where((item) => item.id == id).toList();
    if (match.isNotEmpty) return match.first.name;

    final subMatch = _subcategories.where((item) => item.id == id).toList();
    if (subMatch.isNotEmpty) return subMatch.first.name;

    return id;
  }

  /// Label for the regionality dropdown's add action and saved options.
  String _regionalityLabel(String? id) {
    if (id == null) return '';
    if (id == _kCreateRegionalityValue) return '+ Add regionality';

    final match = _regionalities.where((item) => item.id == id).toList();
    return match.isEmpty ? id : match.first.name;
  }

  /// Label for the preparation dropdown — same shape as
  /// [_regionalityLabel] (sentinel, pending entry, saved value).
  String _preparationLabel(String? id) {
    if (id == null) return '';
    if (id == _kCreatePreparationValue) return '+ Add preparation style';
    if (id == _kPendingPreparationId) {
      return _pendingPreparationName ?? '';
    }

    final match = _preparations.where((item) => item.id == id).toList();
    return match.isEmpty ? id : match.first.name;
  }

  String _servedWithTargetLabel(ServedWithTarget target) {
    if (target.categoryId == '__none_served_category__' ||
        target.categoryId == '__all_served_category__') {
      return target.categoryName;
    }
    if (target.categoryId == '__none_served_subcategory__' ||
        target.categoryId == '__all_served_subcategory__') {
      return target.categoryName;
    }
    if (target.categoryId == '__none_served_item__' ||
        target.categoryId == '__all_served_item__') {
      return target.categoryName;
    }
    switch (target.type) {
      case ServedWithTargetType.category:
        return target.categoryName;
      case ServedWithTargetType.subcategory:
        return '${target.categoryName} > ${target.subcategoryName}';
      case ServedWithTargetType.item:
        final parent = target.subcategoryName.isEmpty
            ? target.categoryName
            : '${target.categoryName} > ${target.subcategoryName}';
        return '$parent > ${target.itemName}';
    }
  }

  String _titleCase(String value) => value
      .replaceAll('_', ' ')
      .split(' ')
      .map((part) =>
          part.isEmpty ? part : '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');
}

class _IngredientChip extends ConsumerWidget {
  final String label;
  final VoidCallback onDeleted;

  const _IngredientChip({
    required this.label,
    required this.onDeleted,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    return Container(
      padding: EdgeInsets.only(
        left: context.w(14),
        right: context.w(4),
        top: context.h(8),
        bottom: context.h(8),
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(context.h(20)),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: AppTextStyles.bodySemi(context)
                .copyWith(color: colors.textSecondary),
          ),
          SizedBox(width: context.w(4)),
          InkWell(
            onTap: onDeleted,
            borderRadius: BorderRadius.circular(context.h(20)),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: context.w(4),
                vertical: context.h(2),
              ),
              child: Icon(
                Icons.close_rounded,
                size: context.h(14),
                color: colors.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
