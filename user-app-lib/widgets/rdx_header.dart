import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/text_styles.dart';
import '../core/utils/responsive.dart';
import '../models/address_model.dart';
import '../models/reward_models.dart';

class RdxHeader extends StatelessWidget {
  final AddressModel? address;
  final AsyncValue<RewardWallet> rewardWallet;
  final VoidCallback onAddressTap;
  final VoidCallback onRewardsTap;
  final VoidCallback onNotificationsTap;
  final bool transparent;

  const RdxHeader({
    super.key,
    required this.address,
    required this.rewardWallet,
    required this.onAddressTap,
    required this.onRewardsTap,
    required this.onNotificationsTap,
    this.transparent = false,
  });

  static String? accountInitial(String? fullName) {
    final trimmedName = fullName?.trim();
    return trimmedName == null || trimmedName.isEmpty
        ? null
        : String.fromCharCode(trimmedName.runes.first).toUpperCase();
  }

  Widget _addressButton(BuildContext context) {
    final selectedAddress = address;
    final addressLabel = selectedAddress?.label.trim();

    return Expanded(
      child: InkWell(
        onTap: onAddressTap,
        borderRadius: BorderRadius.circular(context.w(10)),
        child: Padding(
          padding: EdgeInsets.symmetric(
            vertical: context.h(5),
            horizontal: context.w(3),
          ),
          child: Row(
            children: [
              Icon(
                Icons.location_on_rounded,
                color: AppColors.primaryRed,
                size: context.w(21),
              ),
              SizedBox(width: context.w(7)),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          fit: FlexFit.loose,
                          child: Text(
                            selectedAddress == null
                                ? 'Select delivery address'
                                : 'Deliver to ${addressLabel == null || addressLabel.isEmpty ? 'you' : addressLabel}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.bodySmallSemi(context)
                                .copyWith(color: AppColors.textPrimary),
                          ),
                        ),
                        SizedBox(width: context.w(2)),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: AppColors.textOnDark,
                          size: context.w(20),
                        ),
                      ],
                    ),
                    if (selectedAddress != null)
                      Text(
                        selectedAddress.addressLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodySmall(context)
                            .copyWith(color: AppColors.textOnDark),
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

  Widget _rewardPointsButton(BuildContext context) {
    final statusLabel = rewardWallet.when(
      data: (wallet) => '${wallet.balance} reward points',
      loading: () => 'Loading reward points',
      error: (_, __) => 'Reward points unavailable. Open rewards to retry.',
    );

    return Semantics(
      button: true,
      label: statusLabel,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onRewardsTap,
          borderRadius: BorderRadius.circular(context.w(15)),
          child: SizedBox(
            width: context.w(100),
            height: context.h(32),
            child: Container(
              key: const ValueKey('reward-points-pill'),
              padding: EdgeInsets.symmetric(
                horizontal: context.w(2),
              ),
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(context.w(20)),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.stars_rounded,
                    color: AppColors.primaryRed,
                    size: context.w(20),
                  ),
                  SizedBox(width: context.w(4)),
                  rewardWallet.when(
                    data: (wallet) => Text(
                      wallet.balance.toString(),
                      style: AppTextStyles.bodySmallSemi(context).copyWith(
                        color: AppColors.textPrimary,
                        height: 1.1,
                      ),
                    ),
                    loading: () => SizedBox(
                      width: context.w(12),
                      height: context.w(12),
                      child: const CircularProgressIndicator(strokeWidth: 2),
                    ),
                    error: (_, __) => Icon(
                      Icons.refresh_rounded,
                      color: AppColors.textPrimary,
                      size: context.w(14),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _notificationsButton(BuildContext context) {
    return IconButton(
      onPressed: onNotificationsTap,
      tooltip: 'Notifications',
      padding: EdgeInsets.zero,
      constraints: BoxConstraints(
        minWidth: context.w(40),
        minHeight: context.h(40),
      ),
      icon: Icon(
        Icons.notifications_none_rounded,
        color: AppColors.textPrimary,
        size: context.h(24),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: context.w(6),
        vertical: context.h(4),
      ),
      decoration: BoxDecoration(
        color: transparent ? Colors.transparent : AppColors.backgroundDark,
        borderRadius: BorderRadius.circular(context.w(12)),
      ),
      child: Row(
        children: [
          _addressButton(context),
          SizedBox(width: context.w(8)),
          _rewardPointsButton(context),
          SizedBox(width: context.w(4)),
          _notificationsButton(context),
        ],
      ),
    );
  }
}
