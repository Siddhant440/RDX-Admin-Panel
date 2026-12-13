import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/text_styles.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/responsive_size.dart';
import '../../../models/coupon_model.dart';
import '../../../models/offer_model.dart';
import '../../../widgets/buttons/rdx_toggle_button.dart';
import '../../../widgets/reusable_widgets/rdx_table.dart';
import '../../../widgets/reusable_widgets/promotion_image_selector.dart';

/// Single card used for both Coupons and Offers.
///
/// Layout is identical for both types. Only the data differs:
/// - Coupon → shows code + Copy button
/// - Offer  → shows title + optional Auto Apply / Home badges
/// - Freebie → shows the qualifying quantity and gift count
///
/// Usage limit / progress UI has been removed.
class PromotionCard extends StatelessWidget {
  final String title;
  final String? code;
  final DiscountType discountType;
  final double discountValue;
  final double? minOrderValue;
  final double? maxOrderValue;
  final double? maxDiscount;
  final DateTime? startDate;
  final DateTime? endDate;
  final CouponStatus status;
  final bool isActive;
  final PromotionAudience audience;
  final String? imageUrl;
  final ImageProvider<Object>? previewImageProvider;
  final bool autoApply;
  final bool showOnHome;
  final bool isFreebie;
  final int qualifyingItemQuantity;
  final List<String> qualifyingItemNames;
  final List<String> freeItemIds;
  final List<String> freeItemNames;
  final bool isCoupon;
  final ValueChanged<BuildContext>? onActions;
  final ValueChanged<bool>? onToggleActive;

  const PromotionCard({
    super.key,
    required this.title,
    this.code,
    required this.discountType,
    required this.discountValue,
    this.minOrderValue,
    this.maxOrderValue,
    this.maxDiscount,
    this.startDate,
    this.endDate,
    required this.status,
    this.isActive = true,
    this.audience = PromotionAudience.app,
    this.imageUrl,
    this.previewImageProvider,
    this.autoApply = false,
    this.showOnHome = false,
    this.isFreebie = false,
    this.qualifyingItemQuantity = 1,
    this.qualifyingItemNames = const [],
    this.freeItemIds = const [],
    this.freeItemNames = const [],
    this.isCoupon = false,
    this.onActions,
    this.onToggleActive,
  });

  factory PromotionCard.fromCoupon({
    Key? key,
    required CouponModel coupon,
    ImageProvider<Object>? previewImageProvider,
    ValueChanged<BuildContext>? onActions,
    ValueChanged<bool>? onToggleActive,
  }) {
    return PromotionCard(
      key: key,
      title: coupon.code,
      code: coupon.code,
      discountType: coupon.discountType,
      discountValue: coupon.discountValue,
      minOrderValue: coupon.minOrderValue,
      startDate: coupon.startDate,
      endDate: coupon.endDate,
      status: coupon.status,
      isActive: coupon.isActive,
      audience: coupon.audience,
      imageUrl: coupon.imageUrl,
      previewImageProvider: previewImageProvider,
      isCoupon: true,
      onActions: onActions,
      onToggleActive: onToggleActive,
    );
  }

  factory PromotionCard.fromOffer({
    Key? key,
    required OfferModel offer,
    Map<String, String> menuItemNames = const {},
    ImageProvider<Object>? previewImageProvider,
    ValueChanged<BuildContext>? onActions,
    ValueChanged<bool>? onToggleActive,
  }) {
    return PromotionCard(
      key: key,
      title: offer.title,
      discountType: offer.discountType,
      discountValue: offer.discountValue,
      minOrderValue: offer.minOrderValue,
      maxOrderValue: offer.maxOrderValue,
      maxDiscount: offer.maxDiscount,
      startDate: offer.startDate,
      endDate: offer.endDate,
      status: offer.status,
      isActive: offer.isActive,
      audience: offer.audience,
      imageUrl: offer.imageUrl,
      previewImageProvider: previewImageProvider,
      autoApply: offer.autoApply,
      showOnHome: offer.showOnHome,
      isFreebie: offer.isFreebie,
      qualifyingItemQuantity: offer.qualifyingItemQuantity,
      qualifyingItemNames: [
        for (final entry in offer.effectiveQualifyingItemIds.asMap().entries)
          if (menuItemNames[entry.value] != null)
            entry.key < offer.qualifyingItemSizes.length &&
                    offer.qualifyingItemSizes[entry.key]?.trim().isNotEmpty ==
                        true
                ? '${menuItemNames[entry.value]} '
                    '(${offer.qualifyingItemSizes[entry.key]})'
                : menuItemNames[entry.value]!,
      ],
      freeItemIds: offer.freeItemIds,
      freeItemNames: [
        for (final entry in offer.freeItemIds.asMap().entries)
          if (menuItemNames[entry.value] != null)
            entry.key < offer.freeItemSizes.length &&
                    offer.freeItemSizes[entry.key]?.trim().isNotEmpty == true
                ? '${menuItemNames[entry.value]} '
                    '(${offer.freeItemSizes[entry.key]})'
                : menuItemNames[entry.value]!,
      ],
      isCoupon: false,
      onActions: onActions,
      onToggleActive: onToggleActive,
    );
  }

  Color _statusColor(BuildContext context) {
    if (!isActive) return AppColors.of(context).textMuted;
    switch (status) {
      case CouponStatus.active:
        return AppColors.success;
      case CouponStatus.scheduled:
        return AppColors.info;
      case CouponStatus.expired:
      case CouponStatus.inactive:
        return AppColors.of(context).textMuted;
    }
  }

  int? get _daysRemaining => endDate?.difference(DateTime.now()).inDays;

  bool get _isExpiringSoon {
    final remaining = _daysRemaining;
    return !isCoupon &&
        status == CouponStatus.active &&
        remaining != null &&
        remaining >= 0 &&
        remaining <= 3;
  }

  String get _discountLabel {
    if (isFreebie) return 'FREE ITEMS';
    if (discountType == DiscountType.percentage) {
      return '${discountValue.toStringAsFixed(0)}% OFF';
    }
    return '${Formatters.currency(discountValue)} OFF';
  }

  String _formatCardDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final day = date.day.toString().padLeft(2, '0');
    final year = (date.year % 100).toString().padLeft(2, '0');
    return '$day ${months[date.month - 1]} $year';
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final statusColor = _statusColor(context);
    final isExpired = status == CouponStatus.expired;
    final imagePath = imageUrl != null && imageUrl!.trim().isNotEmpty
        ? imageUrl!
        : promotionImageTemplates.first;
    final dateSummary = [
      if (startDate != null) 'Starts ${_formatCardDate(startDate!)}',
      if (endDate != null) 'Ends ${_formatCardDate(endDate!)}',
    ].join(' · ');
    final orderRuleSummary = isFreebie
        ? _freebieSummary()
        : [
            if (minOrderValue != null)
              'Min. order ${Formatters.currency(minOrderValue!)}',
            if (maxOrderValue != null)
              'Discount calculated up to ${Formatters.currency(maxOrderValue!)}',
            if (maxDiscount != null)
              'Max discount ${Formatters.currency(maxDiscount!)}',
          ].join(' · ');

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(context.h(14)),
        border: Border.all(
          color:
              isExpired ? colors.border.withValues(alpha: 0.6) : colors.border,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withValues(alpha: 0.05),
            blurRadius: context.h(12),
            offset: Offset(0, context.h(4)),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Left ticket accent
            Container(
              width: context.w(6),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: isExpired
                      ? [
                          colors.textMuted.withValues(alpha: 0.4),
                          colors.textMuted.withValues(alpha: 0.2),
                        ]
                      : [
                          AppColors.primary,
                          AppColors.primary.withValues(alpha: 0.7),
                        ],
                ),
              ),
            ),

            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Image area (always present for consistent height) ──
                  AspectRatio(
                    aspectRatio: 2.4,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        context.w(10),
                        context.w(10),
                        context.w(10),
                        context.w(4),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(context.h(10)),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image(
                              image: previewImageProvider ??
                                  promotionImageProviderFor(imagePath),
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  _imagePlaceholder(context, colors),
                            ),
                            // Bottom gradient
                            Positioned.fill(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      AppColors.black.withValues(alpha: 0.0),
                                      AppColors.black.withValues(alpha: 0.22),
                                    ],
                                    stops: const [0.55, 1.0],
                                  ),
                                ),
                              ),
                            ),
                            // Status + urgency
                            Positioned(
                              left: context.w(8),
                              top: context.h(8),
                              right: context.w(8),
                              child: Row(
                                children: [
                                  _statusPill(context, statusColor),
                                  const Spacer(),
                                  if (_isExpiringSoon)
                                    _urgencyPill(
                                      context,
                                      _daysRemaining == 0
                                          ? 'Ends today'
                                          : '$_daysRemaining d left',
                                      AppColors.warning,
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // ── Content body (identical structure for both) ──
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      context.w(14),
                      context.h(8),
                      context.w(14),
                      context.h(14),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Discount
                        Text(
                          _discountLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.h3(context).copyWith(
                              color: isExpired
                                  ? colors.textMuted
                                  : AppColors.primary,
                              letterSpacing: -0.3),
                        ),
                        SizedBox(height: context.h(4)),

                        // Title / Code + optional Copy
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Text(
                                title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.bodyLargeSemi(context)
                                    .copyWith(
                                        color: isExpired
                                            ? colors.textMuted
                                            : colors.textPrimary),
                              ),
                            ),
                            if (isCoupon && code != null) ...[
                              SizedBox(width: context.w(4)),
                              _copyButton(context, colors, code!),
                            ],
                          ],
                        ),

                        if (orderRuleSummary.isNotEmpty) ...[
                          SizedBox(height: context.h(8)),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  orderRuleSummary,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  // Match menu card secondary text (ingredients / meta)
                                  style:
                                      AppTextStyles.bodySmall(context).copyWith(
                                    color: colors.textMuted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],

                        // Auto Apply / Home (offers only)
                        if (autoApply || showOnHome) ...[
                          SizedBox(height: context.h(8)),
                          Wrap(
                            spacing: context.w(6),
                            runSpacing: context.h(6),
                            children: [
                              if (autoApply)
                                _infoChip(context, 'Auto Apply', colors),
                              if (showOnHome)
                                _infoChip(context, 'Home', colors),
                            ],
                          ),
                        ],

                        SizedBox(height: context.h(10)),
                        Divider(
                          color: colors.divider,
                          height: context.h(1),
                        ),
                        SizedBox(height: context.h(8)),

                        // Start date, audience, and manual activation
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                dateSummary.isEmpty
                                    ? 'No date restrictions'
                                    : dateSummary,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                // Match menu card secondary text
                                style:
                                    AppTextStyles.bodySmall(context).copyWith(
                                  color: colors.textMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: context.h(8)),
                        Row(
                          children: [
                            if (onToggleActive != null) ...[
                              RdxToggleButton(
                                value: isActive,
                                activeColor: AppColors.primary,
                                onChanged: onToggleActive!,
                              ),
                              SizedBox(width: context.w(6)),
                              Text(
                                isActive ? 'Active' : 'Inactive',
                                style:
                                    AppTextStyles.bodySmall(context).copyWith(
                                  color: isActive
                                      ? AppColors.success
                                      : colors.textMuted,
                                ),
                              ),
                            ],
                            const Spacer(),
                            _infoChip(context, audience.label, colors),
                            if (onActions != null) ...[
                              SizedBox(width: context.w(4)),
                              Builder(
                                builder: (buttonContext) {
                                  return RdxTableMoreButton(
                                    tooltip: 'More actions',
                                    onPressed: () => onActions!(buttonContext),
                                  );
                                },
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _freebieSummary() {
    final qualifyingNames = qualifyingItemNames
        .map((name) => name.trim())
        .where((name) => name.isNotEmpty)
        .toList();
    final qualifyingItem =
        qualifyingNames.isEmpty ? 'menu item' : qualifyingNames.join(' or ');
    final freeNames = freeItemNames
        .map((name) => name.trim())
        .where((name) => name.isNotEmpty)
        .toList();
    final freeItems = freeNames.isEmpty
        ? '${freeItemIds.length} free item${freeItemIds.length == 1 ? '' : 's'}'
        : freeNames.map((name) => '1 $name').join(', ');
    return 'Buy $qualifyingItemQuantity $qualifyingItem · '
        'Get $freeItems${freeNames.isEmpty ? '' : ' free'}';
  }

  Widget _imagePlaceholder(BuildContext context, AppColorScheme colors) {
    return Container(
      color: colors.surfaceVariant,
      child: Center(
        child: Icon(
          Icons.local_offer_outlined,
          color: colors.textMuted.withValues(alpha: 0.55),
          size: context.h(32),
        ),
      ),
    );
  }

  Widget _statusPill(BuildContext context, Color color) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: context.w(5),
        vertical: context.h(2),
      ),
      decoration: BoxDecoration(
        color: AppColors.white.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(context.h(5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, size: context.h(8), color: color),
          SizedBox(width: context.w(5)),
          Text(
            status.name[0].toUpperCase() + status.name.substring(1),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.bodySmallSemi(context).copyWith(color: color),
          ),
        ],
      ),
    );
  }

  Widget _urgencyPill(BuildContext context, String label, Color color) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: context.w(7),
        vertical: context.h(3),
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(context.h(6)),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.timer_outlined, size: context.h(11), color: color),
          SizedBox(width: context.w(3)),
          Text(
            label,
            style: AppTextStyles.overline(context).copyWith(color: color),
          ),
        ],
      ),
    );
  }

  Widget _copyButton(
    BuildContext context,
    AppColorScheme colors,
    String codeValue,
  ) {
    return Material(
      color: colors.surfaceVariant,
      borderRadius: BorderRadius.circular(context.h(7)),
      child: InkWell(
        borderRadius: BorderRadius.circular(context.h(7)),
        onTap: () async {
          await Clipboard.setData(ClipboardData(text: codeValue));
        },
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: context.w(8),
            vertical: context.h(5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.copy_rounded,
                size: context.h(13),
                color: colors.textSecondary,
              ),
              SizedBox(width: context.w(4)),
              Text(
                'Copy',
                // Match menu card meta text
                style: AppTextStyles.bodySmallSemi(context)
                    .copyWith(color: colors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoChip(
    BuildContext context,
    String label,
    AppColorScheme colors,
  ) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: context.w(8),
        vertical: context.h(3),
      ),
      decoration: BoxDecoration(
        color: colors.surfaceVariant,
        borderRadius: BorderRadius.circular(context.h(6)),
      ),
      child: Text(
        label,
        // Match menu card detail chips (bodySmallSemi)
        style: AppTextStyles.bodySmallSemi(context)
            .copyWith(color: colors.textSecondary),
      ),
    );
  }
}
