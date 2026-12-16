import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/text_styles.dart';
import '../../../core/utils/responsive.dart';
import '../../../models/cart_offer_progress.dart';
import '../../../models/offer_model.dart';

class CartOfferProgressBanner extends StatelessWidget {
  final OfferModel? offer;
  final CartOfferProgress? serverProgress;
  final double eligibleSubtotal;
  final VoidCallback? onTap;
  final bool isExpanded;
  final bool isCompact;
  final bool disableTapWhenUnlocked;

  const CartOfferProgressBanner({
    super.key,
    this.offer,
    this.serverProgress,
    this.eligibleSubtotal = 0,
    this.onTap,
    this.isExpanded = false,
    this.isCompact = false,
    this.disableTapWhenUnlocked = false,
  }) : assert(offer != null || serverProgress != null);

  static String headingForOffer(
    OfferModel offer,
    double eligibleSubtotal,
  ) {
    final remaining = offer.remainingForCart(eligibleSubtotal);
    if (remaining > 0) return 'Unlock ${offer.unlockedHeading()}';

    final discountValue = offer.calculateDiscount(eligibleSubtotal);
    return discountValue > 0
        ? 'You have unlocked ₹${discountValue.toStringAsFixed(0)} off'
        : 'You have unlocked ${offer.unlockedHeading()}';
  }

  @override
  Widget build(BuildContext context) {
    final offer = this.offer;
    final serverProgress = this.serverProgress;
    final threshold = offer?.minOrderValue ?? 0;
    final remaining = offer?.remainingForCart(eligibleSubtotal) ?? 0;
    final isUnlocked = serverProgress?.isUnlocked ??
        (offer?.isUnlockedForCart(eligibleSubtotal) ?? false);
    final isInteractionDisabled = disableTapWhenUnlocked && isUnlocked;

    final progress = serverProgress?.progress ??
        (threshold <= 0
            ? 1.0
            : (eligibleSubtotal / threshold).clamp(0.0, 1.0).toDouble());
    final heading =
        serverProgress?.heading ?? headingForOffer(offer!, eligibleSubtotal);
    final subtitle = serverProgress?.subtitle ??
        (isUnlocked
            ? 'Your offer is ready to use'
            : 'Add ₹${remaining.toStringAsFixed(0)} more to unlock');
    const unlockedColor = AppColors.successDark;
    const compactUnlockedColor = AppColors.successSoft;
    const lockedColor = AppColors.info;

    if (isCompact) {
      final statusColor = isUnlocked ? compactUnlockedColor : lockedColor;
      return SizedBox(
        height: context.h(48),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(context.w(40)),
          child: Ink(
            decoration: BoxDecoration(
              color: statusColor,
              borderRadius: BorderRadius.circular(context.w(40)),
              border: Border.all(
                color: statusColor,
                width: 1.4,
              ),
            ),
            child: InkWell(
              onTap: isInteractionDisabled ? null : onTap,
              borderRadius: BorderRadius.circular(context.w(40)),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: context.w(16)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Icon(
                      isUnlocked ? Icons.check_rounded : Icons.percent_rounded,
                      color: isUnlocked ? compactUnlockedColor : lockedColor,
                      size: context.w(20),
                    ),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            heading,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: AppTextStyles.bodySmallSemi(context).copyWith(color: AppColors.textPrimary),
                          ),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: AppTextStyles.bodySmall(context).copyWith(color: AppColors.textOnDark),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.expand_more_rounded,
                      color: isInteractionDisabled
                          ? Colors.transparent
                          : AppColors.textOnDark,
                      size: context.w(18),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final content = Row(
      children: [
        Container(
          width: context.w(42),
          height: context.w(42),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isUnlocked ? unlockedColor : null,
            border: Border.all(
              color: isUnlocked ? unlockedColor : AppColors.infoSoft,
              width: 2,
            ),
          ),
          alignment: Alignment.center,
          child: Icon(
            isUnlocked ? Icons.check_rounded : Icons.percent_rounded,
            color: isUnlocked ? AppColors.textPrimary : AppColors.infoSoft,
            size: context.w(23),
          ),
        ),
        SizedBox(width: context.w(12)),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                heading,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.body(context).copyWith(color: isUnlocked ? unlockedColor : isExpanded ? AppColors.textPrimary : AppColors.infoSoft),
              ),
              SizedBox(height: context.h(3)),
              Text(
                serverProgress != null
                    ? subtitle
                    : offer!.progressText(eligibleSubtotal),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.bodySmall(context).copyWith(color: AppColors.textPrimary),
              ),
              SizedBox(height: context.h(7)),
              ClipRRect(
                borderRadius: BorderRadius.circular(
                  context.h(3),
                ),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: context.h(4),
                  backgroundColor: AppColors.textPrimary.withValues(alpha: 0.16),
                  valueColor: AlwaysStoppedAnimation<Color>(
                    isUnlocked ? unlockedColor : AppColors.infoSoft,
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(width: context.w(8)),
        Icon(
          isExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
          color: AppColors.textOnDark,
          size: context.w(22),
        ),
      ],
    );

    // ---------------------------------------------------------------
    // EXPANDED SHEET
    //
    // No separate blue card/container.
    // It becomes part of the bottom sheet itself.
    // ---------------------------------------------------------------
    if (isExpanded) {
      return GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: EdgeInsets.symmetric(
            vertical: context.h(4),
          ),
          child: content,
        ),
      );
    }

    // ---------------------------------------------------------------
    // COLLAPSED STATE
    //
    // Keep the existing banner appearance.
    // ---------------------------------------------------------------
    return Material(
      color: const Color(0xFF202B40),
      borderRadius: BorderRadius.circular(
        context.w(16),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(
          context.w(16),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: context.w(14),
            vertical: context.h(10),
          ),
          child: content,
        ),
      ),
    );
  }
}
