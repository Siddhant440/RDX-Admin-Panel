import 'package:flutter/material.dart';

import '../../../models/coupon_model.dart';
import 'promotion_card.dart';

/// Thin wrapper so existing call-sites that import CouponCard continue to work.
/// All visual logic lives in [PromotionCard].
class CouponCard extends StatelessWidget {
  final CouponModel coupon;
  final ImageProvider<Object>? previewImageProvider;
  final ValueChanged<BuildContext>? onActions;
  final ValueChanged<bool>? onToggleActive;

  const CouponCard({
    super.key,
    required this.coupon,
    this.previewImageProvider,
    this.onActions,
    this.onToggleActive,
  });

  @override
  Widget build(BuildContext context) {
    return PromotionCard.fromCoupon(
      coupon: coupon,
      previewImageProvider: previewImageProvider,
      onActions: onActions,
      onToggleActive: onToggleActive,
    );
  }
}
