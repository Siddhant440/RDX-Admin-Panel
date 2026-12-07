import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/error_handler.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/responsive.dart';
import '../../core/router/app_router.dart';
import '../../models/menu_item_model.dart';
import '../../providers/cart_provider.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/dietary_badge.dart';
import '../../widgets/product_size_chip.dart';

/// Product / menu-item detail — layout matched to the reference design:
/// hero image (back), title, price, description, chips,
/// dietary badge, notes field, sticky qty + Add bar.
class ProductDetailScreen extends ConsumerStatefulWidget {
  /// Accepts [MenuItemModel] or [ProductModel] (or any object with the
  /// same fields used below).
  final dynamic product;
  final bool isCartAddOn;

  const ProductDetailScreen({
    super.key,
    required this.product,
    this.isCartAddOn = false,
  });

  @override
  ConsumerState<ProductDetailScreen> createState() =>
      _ProductDetailScreenState();
}

class _ProductDetailScreenState extends ConsumerState<ProductDetailScreen> {
  final _notesController = TextEditingController();
  bool _descExpanded = false;
  int _selectedQuantity = 1;
  int _currentImageIndex = 0;
  String? _selectedSizeName;
  dynamic get _product => widget.product;

  @override
  void initState() {
    super.initState();
    final sizes = _sizes;
    if (sizes.isNotEmpty) {
      _selectedSizeName = sizes
          .reduce(
            (a, b) => a.price <= b.price ? a : b,
          )
          .name;
    }
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  String get _name {
    final p = _product;
    try {
      final n = (p.name as String?)?.trim() ?? '';
      return n.isEmpty ? 'Untitled' : n;
    } catch (_) {
      return 'Untitled';
    }
  }

  String get _category {
    try {
      return (_product.category as String?)?.trim() ?? '';
    } catch (_) {
      return '';
    }
  }

  String get _productId {
    try {
      return (_product.id as String?)?.trim() ?? '';
    } catch (_) {
      return '';
    }
  }

  double get _price {
    try {
      return (_product.price as num?)?.toDouble() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  List<MenuItemSize> get _sizes {
    try {
      return (_product.sizes as List).cast<MenuItemSize>();
    } catch (_) {
      return const [];
    }
  }

  double get _selectedPrice {
    try {
      return (_product as MenuItemModel).priceForSize(_selectedSizeName);
    } catch (_) {
      return _price;
    }
  }

  String get _description {
    try {
      return (_product.description as String?)?.trim() ?? '';
    } catch (_) {
      return '';
    }
  }

  List<String> get _imageUrls {
    try {
      final gallery = (_product as MenuItemModel).galleryImages;
      if (gallery.isNotEmpty) return gallery;
    } catch (_) {
      // Fall back to the legacy single-image property for compatible objects.
    }
    try {
      final imageUrl = (_product.imageUrl as String?)?.trim() ?? '';
      return imageUrl.isEmpty ? const [] : [imageUrl];
    } catch (_) {
      return const [];
    }
  }

  List<String> get _ingredients {
    try {
      final list = _product.ingredients;
      if (list is List) {
        return list
            .map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toList();
      }
    } catch (_) {}
    return const [];
  }

  bool get _isVeg {
    try {
      return _product.isVeg == true;
    } catch (_) {
      return false;
    }
  }

  DietaryType get _dietaryType {
    try {
      final type = _product.dietaryType;
      if (type is DietaryType) return type;
    } catch (_) {}

    try {
      final type =
          (_product.dietaryTypeString as String?)?.trim().toLowerCase();
      if (type == 'veg') return DietaryType.veg;
      if (type == 'egg') return DietaryType.egg;
    } catch (_) {}

    return _isVeg ? DietaryType.veg : DietaryType.nonVeg;
  }

  bool _descriptionNeedsExpansion(BuildContext context) {
    final style = AppTextStyles.body(context)
        .copyWith(color: AppColors.textMuted, height: 1.45);
    final painter = TextPainter(
      text: TextSpan(text: _description, style: style),
      textDirection: Directionality.of(context),
      maxLines: 3,
      ellipsis: '…',
    )..layout(
        maxWidth: MediaQuery.sizeOf(context).width - context.screenGutter * 2,
      );
    final needsExpansion = painter.didExceedMaxLines;
    painter.dispose();
    return needsExpansion;
  }

  Future<void> _addToCart() async {
    try {
      await ref.read(cartControllerProvider.notifier).addProduct(
            _product,
            quantity:
                widget.isCartAddOn || _sizes.isNotEmpty ? _selectedQuantity : 1,
            notes: widget.isCartAddOn ? _notesController.text : '',
            selectedSize: _selectedSizeName,
          );
    } catch (error, stackTrace) {
      if (!mounted) return;
      final exception = ErrorHandler.handle(
        error,
        stackTrace: stackTrace,
        context: 'Product details',
        operation: 'add item to cart',
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(exception.message)),
      );
      return;
    }
    if (!mounted) return;
    if (widget.isCartAddOn && context.canPop()) {
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final heroHeight = MediaQuery.sizeOf(context).height * 0.32;
    final imageUrls = _imageUrls;
    final hasImage = imageUrls.any(
      (url) => url.startsWith('http://') || url.startsWith('https://'),
    );
    final cartItems = ref.watch(cartControllerProvider);
    final cartItemIndex = cartItems.indexWhere(
      (item) =>
          item.product.id == _productId &&
          item.selectedSize == _selectedSizeName,
    );
    final cartQuantity =
        cartItemIndex < 0 ? 0 : cartItems[cartItemIndex].quantity;
    final selectedLineKey =
        cartItemIndex < 0 ? _productId : cartItems[cartItemIndex].lineKey;
    final isInCart = cartQuantity > 0;
    final showQuantityControl =
        isInCart || widget.isCartAddOn || _sizes.isNotEmpty;
    final displayedQuantity = isInCart ? cartQuantity : _selectedQuantity;
    final showDescriptionToggle =
        _description.isNotEmpty && _descriptionNeedsExpansion(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              slivers: [
                // ── Hero ──────────────────────────────────────────────
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: heroHeight,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (hasImage)
                          PageView.builder(
                            itemCount: imageUrls.length,
                            onPageChanged: (index) {
                              setState(() => _currentImageIndex = index);
                            },
                            itemBuilder: (context, index) {
                              final url = imageUrls[index];
                              if (!url.startsWith('http://') &&
                                  !url.startsWith('https://')) {
                                return _imageFallback(context);
                              }
                              return CachedNetworkImage(
                                imageUrl: url,
                                fit: BoxFit.cover,
                                placeholder: (_, __) => Container(
                                  color: AppColors.surfaceLight,
                                ),
                                errorWidget: (_, __, ___) =>
                                    _imageFallback(context),
                              );
                            },
                          )
                        else
                          _imageFallback(context),
                        if (imageUrls.length > 1)
                          Positioned(
                            bottom: context.h(14),
                            left: 0,
                            right: 0,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(
                                imageUrls.length,
                                (index) => AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  margin: EdgeInsets.symmetric(horizontal: 3),
                                  width: index == _currentImageIndex ? 18 : 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(
                                      index == _currentImageIndex ? 1 : 0.6,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        // top gradient for icons
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          height: topInset + 72,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.black.withOpacity(0.45),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                        ),
                        // back
                        Positioned(
                          top: topInset + context.h(8),
                          left: context.screenGutter,
                          child: _roundIconBtn(
                            context: context,
                            icon: Icons.arrow_back,
                            onTap: () {
                              if (context.canPop()) context.pop();
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // ── Body ──────────────────────────────────────────────
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      context.screenGutter,
                      context.h(20),
                      context.screenGutter,
                      context.h(24),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_category.isNotEmpty) ...[
                          Text(
                            _category,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.bodySmallSemi(context)
                                .copyWith(color: AppColors.primaryRed),
                          ),
                          SizedBox(height: context.h(2)),
                        ],
                        Text(
                          _name,
                          style: AppTextStyles.h1(context),
                        ),
                        SizedBox(height: context.h(6)),
                        Text(
                          '₹${_selectedPrice.toStringAsFixed(2)}',
                          style: AppTextStyles.h2(context)
                              .copyWith(color: AppColors.primaryRed),
                        ),

                        SizedBox(height: context.h(16)),
                        const Divider(color: AppColors.border, height: 1),
                        SizedBox(height: context.h(16)),

                        if (_sizes.isNotEmpty) ...[
                          Text('Size', style: AppTextStyles.h3(context)),
                          SizedBox(height: context.h(10)),
                          Wrap(
                            spacing: context.w(8),
                            runSpacing: context.h(8),
                            children: _sizes.map((size) {
                              final selected = size.name == _selectedSizeName;
                              return ProductSizeChip(
                                size: size,
                                selected: selected,
                                onSelected: () => setState(
                                  () => _selectedSizeName = size.name,
                                ),
                              );
                            }).toList(),
                          ),
                          SizedBox(height: context.h(16)),
                          const Divider(color: AppColors.border, height: 1),
                          SizedBox(height: context.h(16)),
                        ],

                        // Description
                        Text('Description', style: AppTextStyles.h3(context)),
                        SizedBox(height: context.h(8)),
                        if (_description.isEmpty)
                          Text(
                            'No description available.',
                            style: AppTextStyles.body(context)
                                .copyWith(color: AppColors.textMuted),
                          )
                        else ...[
                          Text(
                            _description,
                            maxLines: _descExpanded ? null : 3,
                            overflow: _descExpanded
                                ? TextOverflow.visible
                                : TextOverflow.ellipsis,
                            style: AppTextStyles.body(context).copyWith(
                                color: AppColors.textMuted, height: 1.45),
                          ),
                          if (showDescriptionToggle) ...[
                            SizedBox(height: context.h(4)),
                            GestureDetector(
                              onTap: () => setState(
                                  () => _descExpanded = !_descExpanded),
                              child: Text(
                                _descExpanded ? 'Show less' : 'Read more',
                                style: AppTextStyles.bodySemi(context)
                                    .copyWith(color: AppColors.primaryRed),
                              ),
                            ),
                          ],
                        ],

                        SizedBox(height: context.h(16)),
                        const Divider(color: AppColors.border, height: 1),
                        SizedBox(height: context.h(16)),

                        // Ingredients
                        Text('Ingredients', style: AppTextStyles.h3(context)),
                        SizedBox(height: context.h(10)),
                        if (_ingredients.isEmpty)
                          Text(
                            '—',
                            style: AppTextStyles.body(context)
                                .copyWith(color: AppColors.textMuted),
                          )
                        else
                          Wrap(
                            spacing: context.w(8),
                            runSpacing: context.h(8),
                            children: _ingredients
                                .map(
                                  (ing) => Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: context.w(12),
                                      vertical: context.h(7),
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.surfaceLight,
                                      borderRadius:
                                          BorderRadius.circular(context.w(20)),
                                    ),
                                    child: Text(
                                      ing,
                                      style: AppTextStyles.bodySmall(context),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),

                        SizedBox(height: context.h(20)),

                        // Dietary
                        Text('Dietary Type', style: AppTextStyles.h3(context)),
                        SizedBox(height: context.h(10)),
                        _dietaryChip(context),

                        SizedBox(height: context.h(20)),

                        // Notes
                        Text('Notes', style: AppTextStyles.h3(context)),
                        SizedBox(height: context.h(6)),
                        Text(
                          'Any special request for this item?',
                          style: AppTextStyles.bodySmall(context)
                              .copyWith(color: AppColors.textMuted),
                        ),
                        SizedBox(height: context.h(10)),
                        TextField(
                          controller: _notesController,
                          maxLines: 3,
                          textCapitalization: TextCapitalization.sentences,
                          style: AppTextStyles.body(context),
                          decoration: InputDecoration(
                            hintText: 'Write your note here...',
                            hintStyle: AppTextStyles.bodySmall(context)
                                .copyWith(color: AppColors.textMuted),
                            filled: true,
                            fillColor: AppColors.surfaceLight,
                            border: OutlineInputBorder(
                              borderRadius:
                                  BorderRadius.circular(context.w(14)),
                              borderSide: BorderSide.none,
                            ),
                            contentPadding: EdgeInsets.all(context.w(14)),
                          ),
                        ),

                        // space above sticky bar
                        SizedBox(height: context.h(12)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── Sticky qty + Add ────────────────────────────────────────
          Container(
            padding: EdgeInsets.fromLTRB(
              context.screenGutter,
              context.h(10),
              context.screenGutter,
              context.h(10) + MediaQuery.paddingOf(context).bottom,
            ),
            decoration: const BoxDecoration(
              color: AppColors.background,
              border: Border(
                top: BorderSide(color: AppColors.border),
              ),
            ),
            child: Row(
              children: [
                if (showQuantityControl) ...[
                  Container(
                    width: context.w(172),
                    height: context.h(56),
                    padding: EdgeInsets.symmetric(horizontal: context.w(4)),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceLight,
                      borderRadius: BorderRadius.circular(context.w(50)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.max,
                      children: [
                        _qtyIcon(
                          context,
                          Icons.remove,
                          () async {
                            if (isInCart) {
                              try {
                                await ref
                                    .read(cartControllerProvider.notifier)
                                    .decrementQuantity(selectedLineKey);
                              } catch (error, stackTrace) {
                                if (context.mounted) {
                                  final exception = ErrorHandler.handle(
                                    error,
                                    stackTrace: stackTrace,
                                    context: 'Product details',
                                    operation: 'decrease cart quantity',
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(exception.message),
                                    ),
                                  );
                                }
                              }
                            } else {
                              setState(() {
                                _selectedQuantity =
                                    (_selectedQuantity - 1).clamp(1, 99);
                              });
                            }
                          },
                        ),
                        Expanded(
                          child: Center(
                            child: Text(
                              '$displayedQuantity',
                              style: AppTextStyles.bodyLargeSemi(context),
                            ),
                          ),
                        ),
                        _qtyIcon(
                          context,
                          Icons.add,
                          () async {
                            if (isInCart) {
                              try {
                                await ref
                                    .read(cartControllerProvider.notifier)
                                    .incrementQuantity(selectedLineKey);
                              } catch (error, stackTrace) {
                                if (context.mounted) {
                                  final exception = ErrorHandler.handle(
                                    error,
                                    stackTrace: stackTrace,
                                    context: 'Product details',
                                    operation: 'increase cart quantity',
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(exception.message),
                                    ),
                                  );
                                }
                              }
                            } else {
                              setState(() {
                                _selectedQuantity =
                                    (_selectedQuantity + 1).clamp(1, 99);
                              });
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: context.w(8)),
                ],
                // Add once, then offer checkout while the item is in cart.
                Expanded(
                  child: CustomButton(
                    label: isInCart ? 'Checkout' : 'Add',
                    trailingIcon: isInCart ? Icons.arrow_forward : null,
                    onPressed: isInCart
                        ? () => context.push(AppRoutes.checkout)
                        : _addToCart,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _dietaryChip(BuildContext context) {
    return DietaryBadge(
      type: _dietaryType,
      iconSize: 26,
      fontSize: 18,
      spacing: 7,
    );
  }

  Widget _qtyIcon(BuildContext context, IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(context.w(24)),
      child: SizedBox(
        width: context.w(48),
        height: context.h(56),
        child: Icon(icon, size: context.w(18), color: AppColors.textPrimary),
      ),
    );
  }

  Widget _roundIconBtn({
    required BuildContext context,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.black.withOpacity(0.35),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: context.w(56),
          height: context.w(56),
          child: Icon(icon, color: AppColors.textPrimary, size: context.w(28)),
        ),
      ),
    );
  }

  Widget _imageFallback(BuildContext context) {
    return Container(
      color: AppColors.surfaceLight,
      alignment: Alignment.center,
      child: Icon(
        Icons.restaurant_menu,
        size: context.w(56),
        color: AppColors.textMuted,
      ),
    );
  }
}
