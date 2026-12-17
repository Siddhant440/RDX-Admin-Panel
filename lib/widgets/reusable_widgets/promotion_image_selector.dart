import 'dart:math' as math;

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/responsive_size.dart';
import '../../screens/menu/widgets/menu_item_card.dart';
import '../buttons/rdx_action_button.dart';
import '../dialogs/rdx_delete_dialog.dart';
import 'rdx_action_menu_dialog.dart';

const promotionImageTemplates = [
  'assets/images/coupons/coupons1.png',
  'assets/images/coupons/coupons2.png',
  'assets/images/coupons/coupons3.png',
  'assets/images/coupons/coupons4.png',
];

ImageProvider<Object> promotionImageProviderFor(String path) {
  if (path.startsWith('assets/')) return AssetImage(path);
  return NetworkImage(path);
}

class PromotionImageSelection {
  const PromotionImageSelection({
    this.templateAsset,
    this.imageUrl,
    this.pendingBytes,
    this.fileName,
    this.contentType = 'image/jpeg',
  });

  factory PromotionImageSelection.template(String asset) =>
      PromotionImageSelection(templateAsset: asset, contentType: 'image/png');

  factory PromotionImageSelection.stored(String? url) {
    final trimmedUrl = url?.trim();
    if (trimmedUrl == null || trimmedUrl.isEmpty) {
      return PromotionImageSelection.template(promotionImageTemplates.first);
    }
    if (promotionImageTemplates.contains(trimmedUrl)) {
      return PromotionImageSelection.template(trimmedUrl);
    }
    return PromotionImageSelection(imageUrl: trimmedUrl);
  }

  factory PromotionImageSelection.upload({
    required Uint8List bytes,
    required String fileName,
    required String contentType,
  }) =>
      PromotionImageSelection(
        pendingBytes: bytes,
        fileName: fileName,
        contentType: contentType,
      );

  final String? templateAsset;
  final String? imageUrl;
  final Uint8List? pendingBytes;
  final String? fileName;
  final String contentType;

  String get identity =>
      templateAsset ?? imageUrl ?? 'upload:$fileName:${pendingBytes?.length}';

  String? get previewValue => templateAsset ?? imageUrl;

  ImageProvider<Object> get imageProvider {
    final bytes = pendingBytes;
    if (bytes != null) return MemoryImage(bytes);
    final asset = templateAsset;
    if (asset != null) return AssetImage(asset);
    final url = imageUrl;
    return promotionImageProviderFor(url ?? promotionImageTemplates.first);
  }
}

Future<String> uploadPromotionImage(
  PromotionImageSelection selection, {
  required String promotionName,
  required String promotionType,
}) async {
  final pendingBytes = selection.pendingBytes;
  final templateAsset = selection.templateAsset;
  if (pendingBytes == null && templateAsset == null) {
    final url = selection.imageUrl;
    if (url != null && url.isNotEmpty) return url;
    throw StateError('Select a promotion cover image before saving.');
  }

  final Uint8List bytes;
  if (pendingBytes != null) {
    bytes = pendingBytes;
  } else {
    final templateData = await rootBundle.load(templateAsset!);
    bytes = templateData.buffer.asUint8List(
      templateData.offsetInBytes,
      templateData.lengthInBytes,
    );
  }
  final contentType = selection.contentType.startsWith('image/')
      ? selection.contentType
      : 'image/jpeg';
  final fileNameParts = selection.fileName?.split('.') ?? const <String>[];
  final extension = fileNameParts.length > 1
      ? fileNameParts.last
      : contentType.substring('image/'.length);
  final safeExtension =
      extension.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').toLowerCase();
  final safeType = promotionType
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  final safeName = promotionName
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  final fileName = '${safeType.isEmpty ? 'promotion' : safeType}-'
      '${safeName.isEmpty ? 'cover' : safeName}-'
      '${DateTime.now().microsecondsSinceEpoch}.'
      '${safeExtension.isEmpty ? 'jpg' : safeExtension}';
  final storageRef =
      FirebaseStorage.instance.ref().child('promotion_images/$fileName');
  final uploaded = await storageRef.putData(
    bytes,
    SettableMetadata(contentType: contentType),
  );

  try {
    return await uploaded.ref.getDownloadURL();
  } catch (_) {
    try {
      await uploaded.ref.delete();
    } catch (error, stackTrace) {
      debugPrint(
        'Cleaning up an incomplete promotion image upload failed: '
        '$error\n$stackTrace',
      );
    }
    rethrow;
  }
}

class PromotionImageSelector extends StatefulWidget {
  const PromotionImageSelector({
    super.key,
    required this.selection,
    required this.onChanged,
  });

  final PromotionImageSelection selection;
  final ValueChanged<PromotionImageSelection> onChanged;

  @override
  State<PromotionImageSelector> createState() => _PromotionImageSelectorState();
}

class _PromotionImageSelectorState extends State<PromotionImageSelector> {
  bool _isPicking = false;
  String? _errorMessage;
  String? _templateBeforeUpload;

  Future<void> _pickImage() async {
    if (_isPicking) return;
    setState(() {
      _isPicking = true;
      _errorMessage = null;
    });

    try {
      await WidgetsBinding.instance.endOfFrame;
      final selected = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 90,
        maxWidth: 2400,
        maxHeight: 2400,
      );
      if (selected == null || !mounted) return;

      final bytes = await selected.readAsBytes();
      if (!mounted) return;
      final useImage = await _showImageReview(
        title: 'Upload promotion image',
        imageProvider: MemoryImage(bytes),
        message:
            'Add this image to the promotion now? It will be uploaded when '
            'you save the form.',
        allowSave: true,
      );
      if (useImage != true || !mounted) return;

      _templateBeforeUpload ??= widget.selection.templateAsset;
      widget.onChanged(
        PromotionImageSelection.upload(
          bytes: bytes,
          fileName: selected.name,
          contentType: selected.mimeType?.startsWith('image/') == true
              ? selected.mimeType!
              : 'image/jpeg',
        ),
      );
    } catch (error, stackTrace) {
      debugPrint(
        'Selecting promotion cover image failed: $error\n$stackTrace',
      );
      if (mounted) {
        setState(() {
          _errorMessage = 'Unable to select this image. Please try another.';
        });
      }
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  Future<bool?> _showImageReview({
    required String title,
    required ImageProvider<Object> imageProvider,
    String? message,
    required bool allowSave,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: !allowSave,
      builder: (dialogContext) {
        final colors = AppColors.of(dialogContext);
        final screenSize = MediaQuery.sizeOf(dialogContext);
        final dialogWidth = math
            .min(480.0, screenSize.width - dialogContext.w(32))
            .clamp(0.0, 480.0);
        final dialogHeight = math
            .min(620.0, screenSize.height - dialogContext.h(32))
            .clamp(0.0, 620.0);
        final imageHeight = math.min(
          280.0,
          math.max(120.0, screenSize.height * 0.35),
        );

        return Dialog(
          backgroundColor: colors.surface,
          insetPadding: EdgeInsets.all(dialogContext.w(12).clamp(6.0, 12.0)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(dialogContext.h(12)),
          ),
          child: SizedBox(
            width: dialogWidth,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: dialogHeight),
              child: SingleChildScrollView(
                padding: EdgeInsets.all(dialogContext.w(20)),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.bodyLargeSemi(dialogContext)
                          .copyWith(color: colors.textPrimary),
                    ),
                    SizedBox(height: dialogContext.h(14)),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(dialogContext.h(10)),
                      child: Container(
                        height: imageHeight,
                        width: double.infinity,
                        color: colors.surfaceVariant,
                        child: Image(
                          image: imageProvider,
                          fit: BoxFit.contain,
                          errorBuilder: (_, error, ___) {
                            debugPrint(
                              'Promotion image confirmation failed '
                              '(${error.runtimeType}).',
                            );
                            return const Center(
                              child: Icon(Icons.broken_image_outlined),
                            );
                          },
                        ),
                      ),
                    ),
                    if (message != null) ...[
                      SizedBox(height: dialogContext.h(14)),
                      Text(
                        message,
                        style: AppTextStyles.body(dialogContext)
                            .copyWith(color: colors.textSecondary),
                      ),
                    ],
                    SizedBox(height: dialogContext.h(18)),
                    if (allowSave)
                      Row(
                        children: [
                          Expanded(
                            child: RdxActionButton.discard(
                              onPressed: () =>
                                  Navigator.of(dialogContext).pop(false),
                            ),
                          ),
                          SizedBox(width: dialogContext.w(10)),
                          Expanded(
                            child: RdxActionButton.save(
                              label: 'Save',
                              requiresInternet: false,
                              onPressed: () =>
                                  Navigator.of(dialogContext).pop(true),
                            ),
                          ),
                        ],
                      )
                    else
                      Align(
                        alignment: Alignment.centerRight,
                        child: RdxActionButton(
                          label: 'Close',
                          isPrimary: false,
                          onPressed: () =>
                              Navigator.of(dialogContext).pop(false),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _showPhotoPreview() async {
    final fileName = widget.selection.fileName;
    await _showImageReview(
      title: fileName?.isNotEmpty == true ? fileName! : 'Promotion cover image',
      imageProvider: widget.selection.imageProvider,
      allowSave: false,
    );
  }

  void _showPhotoActions(BuildContext buttonContext) {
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
              onTap: _pickImage,
            ),
            RdxActionMenuItem(
              title: 'Delete',
              textColor: AppColors.danger,
              onTap: _confirmDeletePhoto,
            ),
          ],
        );
      },
    );
  }

  Future<void> _confirmDeletePhoto() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => RdxDeleteDialog(
        title: 'Delete Photo',
        itemName: widget.selection.fileName ?? 'Promotion cover image',
        warningMessage:
            'This photo will be removed from the promotion when you save.',
        deleteButtonLabel: 'Delete photo',
      ),
    );
    if (confirmed != true || !mounted) return;

    widget.onChanged(
      PromotionImageSelection.template(
        _templateBeforeUpload ?? promotionImageTemplates.first,
      ),
    );
    _templateBeforeUpload = null;
  }

  Widget _templateOption(AppColorScheme colors, int index, double width) {
    final asset = promotionImageTemplates[index];
    final isSelected = widget.selection.templateAsset == asset;

    return SizedBox(
      width: width,
      child: Semantics(
        button: true,
        selected: isSelected,
        label: 'Use coupon template ${index + 1}',
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {
            _templateBeforeUpload = null;
            widget.onChanged(PromotionImageSelection.template(asset));
          },
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: AspectRatio(
              aspectRatio: 1.5,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    asset,
                    fit: BoxFit.cover,
                    cacheWidth: 320,
                    errorBuilder: (_, __, ___) => Center(
                      child: Icon(
                        Icons.broken_image_outlined,
                        color: colors.textMuted,
                      ),
                    ),
                  ),
                  if (isSelected) ...[
                    const ColoredBox(color: Colors.black54),
                    Center(
                      child: Text(
                        'Selected',
                        style: AppTextStyles.body(context).copyWith(
                          color: AppColors.warning,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final hasUploadSelection = widget.selection.imageUrl != null ||
        widget.selection.pendingBytes != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Choose Cover Image',
          style: AppTextStyles.body(context).copyWith(color: colors.textMuted),
        ),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, constraints) {
            const spacing = 16.0;
            final itemWidth = (constraints.maxWidth - spacing * 3) / 4;
            final templates = [
              for (var index = 0;
                  index < promotionImageTemplates.length;
                  index++)
                _templateOption(colors, index, itemWidth),
            ];
            if (constraints.maxWidth < 620) {
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: templates,
              );
            }
            return Row(
              children: [
                for (var index = 0; index < templates.length; index++) ...[
                  if (index > 0) const SizedBox(width: spacing),
                  Expanded(child: templates[index]),
                ],
              ],
            );
          },
        ),
        const SizedBox(height: 36),
        Center(
          child: Text(
            'Or',
            style: AppTextStyles.bodySmall(context)
                .copyWith(color: colors.textMuted),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Upload Cover Image',
          style: AppTextStyles.body(context).copyWith(color: colors.textMuted),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final tileWidth = context.w(260).clamp(160.0, 260.0).toDouble();
            return SizedBox(
              width: tileWidth,
              child: AspectRatio(
                aspectRatio: MenuItemCard.imageAspectRatioFor(context),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: _isPicking
                            ? null
                            : hasUploadSelection
                                ? _showPhotoPreview
                                : _pickImage,
                        borderRadius: BorderRadius.circular(context.h(10)),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: AppColors.white,
                            borderRadius: BorderRadius.circular(context.h(10)),
                            border: Border.all(color: colors.border),
                          ),
                          child: hasUploadSelection
                              ? ClipRRect(
                                  borderRadius:
                                      BorderRadius.circular(context.h(9)),
                                  child: Image(
                                    image: widget.selection.imageProvider,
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
                                        'Promotion photo picker image failed '
                                        '(${error.runtimeType}).',
                                      );
                                      return const Center(
                                        child: Icon(
                                          Icons.broken_image_outlined,
                                        ),
                                      );
                                    },
                                  ),
                                )
                              : Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (_isPicking)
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
                                      'Photo',
                                      style: AppTextStyles.bodySmall(context),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                    if (hasUploadSelection)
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
                              onTap: () => _showPhotoActions(buttonContext),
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
                    if (hasUploadSelection && _isPicking)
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
                  ],
                ),
              ),
            );
          },
        ),
        if (_errorMessage != null) ...[
          const SizedBox(height: 6),
          Text(
            _errorMessage!,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: colors.danger),
          ),
        ],
      ],
    );
  }
}
