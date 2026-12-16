import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/cache/cache_keys.dart';
import '../core/cache/cache_service.dart';
import '../core/errors/error_handler.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/text_styles.dart';
import '../core/utils/responsive.dart';
import '../models/address_model.dart';
import '../models/customer_notification_model.dart';
import '../models/reward_models.dart';
import '../providers/notification_provider.dart';

class RdxHeader extends ConsumerWidget {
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

    return Flexible(
      fit: FlexFit.loose,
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
                color: AppColors.primaryRedDark,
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
            width: context.w(85),
            height: context.h(25),
            child: Container(
              key: const ValueKey('reward-points-pill'),
              padding: EdgeInsets.zero,
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated,
                borderRadius: BorderRadius.circular(context.w(20)),
              ),
              child: Stack(
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: EdgeInsets.only(left: context.w(8)),
                      child: Icon(
                        Icons.stars_rounded,
                        color: AppColors.primaryRedDark,
                        size: context.w(20),
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.center,
                    child: Padding(
                      padding: EdgeInsets.only(left: context.w(15)),
                      child: rewardWallet.when(
                        data: (wallet) => Text(
                          wallet.balance.toString(),
                          style: AppTextStyles.bodySmallSemi(context).copyWith(
                            color: AppColors.textPrimary,
                          ),
                        ),
                        loading: () => SizedBox(
                          width: context.w(12),
                          height: context.w(12),
                          child:
                              const CircularProgressIndicator(strokeWidth: 2),
                        ),
                        error: (_, __) => Icon(
                          Icons.refresh_rounded,
                          color: AppColors.textPrimary,
                          size: context.w(14),
                        ),
                      ),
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

  Widget _notificationsButton(
    BuildContext context, {
    required bool hasNewNotifications,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: 'Notifications',
      child: Semantics(
        button: true,
        label: 'Notifications',
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            child: Container(
              key: const ValueKey('notifications-icon-circle'),
              width: context.w(44),
              height: context.h(44),
              decoration: const BoxDecoration(
                color: AppColors.surfaceElevated,
                shape: BoxShape.circle,
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Center(
                    child: Icon(
                      Icons.notifications_rounded,
                      color: AppColors.textPrimary,
                      size: context.w(24),
                    ),
                  ),
                  if (hasNewNotifications)
                    Positioned(
                      top: context.h(11),
                      right: context.w(11),
                      child: Container(
                        key: const ValueKey('new-notification-dot'),
                        width: context.w(7),
                        height: context.w(7),
                        decoration: const BoxDecoration(
                          color: AppColors.primaryRedDark,
                          shape: BoxShape.circle,
                        ),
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userId = ref.watch(notificationCurrentUserIdProvider);
    final notificationsAsync = ref.watch(customerNotificationsProvider);
    final notifications = notificationsAsync.valueOrNull ?? const [];
    final latestNotificationAt = _latestNotificationAt(notifications);
    final lastSeenAt = userId == null
        ? null
        : ref.watch(notificationLastSeenAtProvider(userId));
    final hasNewNotifications = latestNotificationAt != null &&
        (lastSeenAt == null || latestNotificationAt > lastSeenAt);

    return Container(
      decoration: BoxDecoration(
        color: transparent ? Colors.transparent : AppColors.backgroundDark,
        borderRadius: transparent
            ? BorderRadius.zero
            : BorderRadius.only(
                bottomLeft: Radius.circular(context.w(12)),
                bottomRight: Radius.circular(context.w(12)),
              ),
        border: transparent
            ? null
            : const Border(
                bottom: BorderSide(color: AppColors.borderStrong),
              ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _addressButton(context),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _rewardPointsButton(context),
              SizedBox(width: context.w(50)),
              _notificationsButton(
                context,
                hasNewNotifications: hasNewNotifications,
                onTap: () {
                  if (userId != null && latestNotificationAt != null) {
                    ref
                        .read(notificationLastSeenAtProvider(userId).notifier)
                        .state = latestNotificationAt;
                    unawaited(
                      CacheService.instance
                          .put(
                        CacheKeys.notificationLastSeen(userId),
                        latestNotificationAt,
                      )
                          .catchError((Object error, StackTrace stackTrace) {
                        ErrorHandler.handle(
                          error,
                          stackTrace: stackTrace,
                          context: 'Notification inbox',
                          operation: 'save last-seen notification',
                        );
                      }),
                    );
                  }
                  onNotificationsTap();
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  static int? _latestNotificationAt(
    List<CustomerNotification> notifications,
  ) {
    int? latest;
    for (final notification in notifications) {
      final timestamp = notification.createdAt?.millisecondsSinceEpoch;
      if (timestamp != null && (latest == null || timestamp > latest)) {
        latest = timestamp;
      }
    }
    return latest;
  }
}
