import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/text_styles.dart';
import '../../../core/utils/responsive.dart';
import '../../../models/menu_item_model.dart';
import '../../../widgets/dietary_badge.dart';

class FoodItemCard extends StatelessWidget {
  final MenuItemModel product;
  final VoidCallback? onTap;
  final Widget? imageAction;
  final Widget? footerAction;
  final String? categoryLabel;
  final String? priceLabel;
  final double imageHeight;
  final bool reserveTagSpace;
  final double reservedTagHeight;
  final bool reserveDescriptionSpace;
  final double contentBottomPadding;

  const FoodItemCard({
    super.key,
    required this.product,
    this.onTap,
    this.imageAction,
    this.footerAction,
    this.categoryLabel,
    this.priceLabel,
    this.imageHeight = 155,
    this.reserveTagSpace = false,
    this.reservedTagHeight = 52,
    this.reserveDescriptionSpace = false,
    this.contentBottomPadding = 6,
  });

  @override
  Widget build(BuildContext context) {
    final imageUrl = product.imageUrl.trim();
    final imageUri = Uri.tryParse(imageUrl);
    final hasImage = imageUri != null &&
        imageUri.hasScheme &&
        (imageUri.scheme == 'https' || imageUri.scheme == 'http') &&
        imageUri.host.isNotEmpty;
    final tags = product.tags
        .where((tag) => tag.toLowerCase() != 'featured')
        .take(2)
        .toList();
    final description = product.ingredients.isNotEmpty
        ? product.ingredients.join(', ')
        : product.description;
    final radius = BorderRadius.circular(context.w(12));
    final category = categoryLabel ?? product.category;

    return Material(
      color: AppColors.surface,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: context.h(imageHeight),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (hasImage)
                      CachedNetworkImage(
                        imageUrl: imageUrl,
                        fit: BoxFit.cover,
                        placeholder: (_, __) => _imagePlaceholder(context),
                        errorWidget: (_, __, ___) => _imagePlaceholder(context),
                      )
                    else
                      _imagePlaceholder(context),
                    if (imageAction != null)
                      Positioned(
                        top: context.h(6),
                        right: context.w(6),
                        child: imageAction!,
                      ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  context.w(10),
                  context.h(6),
                  context.w(10),
                  context.h(contentBottomPadding),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        if (category.isNotEmpty)
                          Expanded(
                            child: Text(
                              category,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.bodySmallSemi(context)
                                  .copyWith(color: AppColors.primaryRedDark),
                            ),
                          )
                        else
                          const Spacer(),
                        if (product.dietaryTypeString.isNotEmpty)
                          DietaryBadge(type: product.dietaryType),
                      ],
                    ),
                    if (category.isNotEmpty) SizedBox(height: context.h(6)),
                    Text(
                      product.name.isEmpty ? 'Untitled' : product.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyLargeSemi(context)
                          .copyWith(color: AppColors.textPrimary, height: 1.3),
                    ),
                    if (reserveDescriptionSpace)
                      SizedBox(
                        height: context.h(20),
                        child: description.isEmpty
                            ? null
                            : Padding(
                                padding: EdgeInsets.only(top: context.h(2)),
                                child: Text(
                                  description,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.bodySmall(context)
                                      .copyWith(color: AppColors.textMuted),
                                ),
                              ),
                      )
                    else if (description.isNotEmpty) ...[
                      SizedBox(height: context.h(2)),
                      Text(
                        description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodySmall(context)
                            .copyWith(color: AppColors.textMuted),
                      ),
                    ],
                    if (reserveTagSpace)
                      SizedBox(
                        height: context.h(reservedTagHeight),
                        child: tags.isEmpty
                            ? null
                            : ClipRect(
                                child: _buildTags(context, tags),
                              ),
                      )
                    else if (tags.isNotEmpty)
                      _buildTags(context, tags),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            priceLabel ??
                                '₹${product.displayPrice.toStringAsFixed(0)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.bodyLargeSemi(context)
                                .copyWith(
                                    color: AppColors.primaryRedDark,
                                    height: 1.3),
                          ),
                        ),
                        if (footerAction != null) footerAction!,
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTags(BuildContext context, List<String> tags) {
    return Padding(
      padding: EdgeInsets.only(top: context.h(5)),
      child: Wrap(
        spacing: context.w(4),
        runSpacing: context.h(3),
        children: tags
            .map(
              (tag) => Container(
                padding: EdgeInsets.symmetric(
                  horizontal: context.w(9),
                  vertical: context.h(5),
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(context.h(10)),
                ),
                child: Text(
                  tag,
                  style: AppTextStyles.overline(context)
                      .copyWith(color: AppColors.textMuted),
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _imagePlaceholder(BuildContext context) {
    return Container(
      color: AppColors.surfaceLight,
      alignment: Alignment.center,
      child: Icon(
        Icons.restaurant_menu,
        size: context.w(32),
        color: AppColors.textMuted,
      ),
    );
  }
}
