import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:rdx_app/core/theme/app_colors.dart';
import 'package:rdx_app/core/theme/text_styles.dart';
import 'package:rdx_app/core/utils/responsive.dart';
import 'package:rdx_app/models/menu_item_model.dart';

/// Shared full-bleed image card used by promo carousel and Popular Right Now.
///
/// Promo mode: badge top-left, optional copy, title + subtitle + meta lines.
/// Product mode: no top-left badge, title + red price + dietary text + tags.
class PromoStyleCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? badge;
  final String? imageUrl;
  final String? secondaryLine;
  final String? tertiaryLine;
  final bool showCopyButton;
  final String? copyValue;
  final VoidCallback? onTap;
  final BorderRadius? borderRadius;

  /// Product-only: category shown above the title.
  final String? category;

  /// Product-only: dietary type retained for product card mode selection.
  final DietaryType? dietaryType;

  /// Product-only: price shown in red, larger type.
  final String? priceLabel;

  /// Product-only: item tags shown as chips under the title/price.
  final List<String> tags;

  const PromoStyleCard({
    super.key,
    required this.title,
    this.subtitle,
    this.badge,
    this.imageUrl,
    this.secondaryLine,
    this.tertiaryLine,
    this.showCopyButton = false,
    this.copyValue,
    this.onTap,
    this.borderRadius,
    this.category,
    this.dietaryType,
    this.priceLabel,
    this.tags = const [],
  });

  bool get _isProductMode =>
      category != null ||
      dietaryType != null ||
      priceLabel != null ||
      tags.isNotEmpty;

  Widget _buildPlaceholder(BuildContext context) {
    return Container(
      color: AppColors.surfaceLight,
      alignment: Alignment.center,
      child: Icon(
        Icons.local_offer_rounded,
        size: 40,
        color: AppColors.primaryRedDark.withValues(alpha: 0.55),
      ),
    );
  }

  /// Shared chip shell used by item tags.
  BoxDecoration get _chipDecoration => BoxDecoration(
        color: AppColors.textPrimary.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.textOnDarkMuted),
      );

  /// Chip text style aligned with promo card bodySmall meta lines.
  TextStyle _chipTextStyle(BuildContext context, {Color? color}) =>
      AppTextStyles.bodySmallSemi(context)
          .copyWith(color: color ?? AppColors.textPrimary, letterSpacing: 0.2);

  /// Compact single-line tag chip height used by popular product cards.
  static const double _tagsRowHeight = 20;

  List<String> get _displayTags {
    return tags
        .map((tag) => tag.trim())
        .where((tag) => tag.isNotEmpty)
        .take(4)
        .toList();
  }

  Widget _buildTagsRow(BuildContext context) {
    final displayTags = _displayTags;
    if (displayTags.isEmpty) {
      return const SizedBox(height: _tagsRowHeight);
    }
    return SizedBox(
      height: _tagsRowHeight,
      child: ListView(
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          for (final tag in displayTags) ...[
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: _chipDecoration,
                alignment: Alignment.center,
                child: Text(
                  tag.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: _chipTextStyle(context).copyWith(height: 1),
                ),
              ),
            ),
            const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasImage = imageUrl != null && imageUrl!.trim().isNotEmpty;
    final radius = borderRadius ?? BorderRadius.circular(16);
    final showBadge =
        badge != null && badge!.trim().isNotEmpty && !_isProductMode;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasImage)
              CachedNetworkImage(
                imageUrl: imageUrl!,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) => _buildPlaceholder(context),
                placeholder: (_, __) => _buildPlaceholder(context),
              )
            else
              _buildPlaceholder(context),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.black.withValues(alpha: 0.20),
                    Colors.black.withValues(alpha: 0.05),
                  ],
                ),
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.65),
                    ],
                    stops: const [0.3, 1],
                  ),
                ),
              ),
            ),
            // Promo badge (top-left) — hidden for product cards
            if (showBadge)
              Positioned(
                top: 12,
                left: 14,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.textOnDarkMuted),
                  ),
                  child: Text(
                    badge!,
                    style: AppTextStyles.bodySmallSemi(context).copyWith(
                        letterSpacing: 1, color: AppColors.textPrimary),
                  ),
                ),
              ),
            // Promo copy button
            if (showCopyButton && (copyValue?.isNotEmpty ?? false))
              Positioned(
                top: 10,
                right: 12,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () async {
                      final code = copyValue!;
                      await Clipboard.setData(ClipboardData(text: code));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('$code copied'),
                            duration: const Duration(seconds: 1),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.textOnDarkMuted),
                      ),
                      child: const Icon(
                        Icons.copy_rounded,
                        size: 16,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            // Bottom content
            Positioned(
              left: 14,
              right: 14,
              bottom: 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_isProductMode) ...[
                    if (category?.trim().isNotEmpty ?? false) ...[
                      Text(
                        category!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodySmallSemi(context)
                            .copyWith(color: AppColors.primaryRedDark),
                      ),
                      const SizedBox(height: 2),
                    ],
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.h3(context)
                          .copyWith(color: AppColors.textPrimary),
                    ),
                    if (priceLabel != null && priceLabel!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        priceLabel!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodyLargeSemi(context)
                            .copyWith(color: AppColors.primaryRedDark),
                      ),
                    ],
                    const SizedBox(height: 4),
                    _buildTagsRow(context),
                  ] else ...[
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.h3(context)
                          .copyWith(color: AppColors.textPrimary),
                    ),
                    if (priceLabel != null && priceLabel!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        priceLabel!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodySemi(context)
                            .copyWith(color: AppColors.primaryRedDark),
                      ),
                    ],
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodySmall(context)
                            .copyWith(color: AppColors.textOnDark),
                      ),
                    ],
                    if (secondaryLine != null && secondaryLine!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        secondaryLine!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodySmall(context)
                            .copyWith(color: AppColors.textOnDark),
                      ),
                    ],
                    if (tertiaryLine != null && tertiaryLine!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        tertiaryLine!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodySmall(context)
                            .copyWith(color: AppColors.textOnDark),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shared height used by both promo and popular product carousels so cards
/// stay visually identical in size.
double promoStyleCarouselHeight(BuildContext context) {
  final scaled = context.h(200);
  return scaled.clamp(150.0, 220.0);
}
