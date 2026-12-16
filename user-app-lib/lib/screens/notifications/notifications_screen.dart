import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/error_utils.dart';
import '../../core/utils/responsive.dart';
import '../../models/customer_notification_model.dart';
import '../../providers/notification_provider.dart';
import '../../widgets/app_back_button.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({
    super.key,
    this.initialNotification,
  });

  final CustomerNotification? initialNotification;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notificationsAsync = ref.watch(customerNotificationsProvider);
    final screenError =
        notificationsAsync.isScreenError && initialNotification == null
            ? screenErrorView(
                notificationsAsync.error!,
                stackTrace: notificationsAsync.stackTrace,
                onRetry: () => ref.invalidate(customerNotificationsProvider),
                fallbackMessage: 'Could not load notifications',
                supportTextOverride:
                    'We could not load notifications right now. Please try again.',
                onBack: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go(AppRoutes.home);
                  }
                },
              )
            : null;
    if (screenError != null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: screenError,
      );
    }
    final gutter = context.screenGutter;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        centerTitle: true,
        leading: Padding(
          padding: EdgeInsets.only(left: gutter),
          child: AppBackButton(
            onTap: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go(AppRoutes.home);
              }
            },
          ),
        ),
        title: Text('Notifications', style: AppTextStyles.h3(context)),
      ),
      body: notificationsAsync.when(
        loading: () => initialNotification == null
            ? const Center(
                child:
                    CircularProgressIndicator(color: AppColors.primaryRedDark),
              )
            : _NotificationContent(notifications: [initialNotification!]),
        error: (_, __) => initialNotification == null
            ? _LoadError(
                onRetry: () => ref.invalidate(customerNotificationsProvider),
              )
            : _NotificationContent(notifications: [initialNotification!]),
        data: (notifications) {
          final visibleNotifications = [...notifications];
          final initial = initialNotification;
          if (initial != null &&
              !visibleNotifications.any((item) => item.id == initial.id)) {
            visibleNotifications.insert(0, initial);
          }
          return _NotificationContent(notifications: visibleNotifications);
        },
      ),
    );
  }
}

class _NotificationContent extends StatelessWidget {
  const _NotificationContent({required this.notifications});

  final List<CustomerNotification> notifications;

  @override
  Widget build(BuildContext context) {
    if (notifications.isEmpty) return const _EmptyNotifications();

    final sorted = [...notifications]..sort((a, b) {
        final aDate = a.createdAt;
        final bDate = b.createdAt;
        if (aDate == null) return bDate == null ? 0 : 1;
        if (bDate == null) return -1;
        return bDate.compareTo(aDate);
      });

    final groups = <DateTime?, List<CustomerNotification>>{};
    for (final notification in sorted) {
      final createdAt = notification.createdAt?.toLocal();
      final day = createdAt == null
          ? null
          : DateTime(createdAt.year, createdAt.month, createdAt.day);
      groups.putIfAbsent(day, () => []).add(notification);
    }

    final children = <Widget>[];
    groups.forEach((day, entries) {
      children.add(
        Padding(
          padding: EdgeInsets.only(top: context.h(16), bottom: context.h(8)),
          child: Text(
            _dayLabel(day),
            style: AppTextStyles.bodySmall(context)
                .copyWith(color: AppColors.textSecondary),
          ),
        ),
      );
      children.add(
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(context.w(16)),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              for (var i = 0; i < entries.length; i++) ...[
                _notificationCard(context, entries[i]),
                if (i != entries.length - 1)
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: AppColors.border,
                    indent: context.w(66),
                  ),
              ],
            ],
          ),
        ),
      );
    });

    return ListView(
      padding: context.defaultScreenPadding(
        top: context.h(12),
        bottom: context.h(24),
      ),
      children: children,
    );
  }

  String _dayLabel(DateTime? day) {
    if (day == null) return 'Date unavailable';

    final now = DateTime.now();
    final diff = DateTime.utc(now.year, now.month, now.day)
        .difference(DateTime.utc(day.year, day.month, day.day))
        .inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return DateFormat.yMMMd().format(day);
  }

  String _notificationDestination(String targetSection) {
    switch (targetSection) {
      case 'order':
        return AppRoutes.orders;
      case 'coupons_offers':
        return AppRoutes.coupons;
      case 'menu_items':
        return AppRoutes.menu;
      default:
        return AppRoutes.home;
    }
  }

  Widget _notificationCard(
    BuildContext context,
    CustomerNotification notification,
  ) {
    return _NotificationCard(
      notification: notification,
      onTap: () => context.go(
        _notificationDestination(notification.targetSection),
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({
    required this.notification,
    required this.onTap,
  });

  final CustomerNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final createdAt = notification.createdAt;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: context.w(14),
            vertical: context.h(12),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: context.w(42),
                width: context.w(42),
                decoration: BoxDecoration(
                  color: AppColors.primaryRedDark.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.notifications_active_outlined,
                  color: AppColors.primaryRedDark,
                  size: context.w(22),
                ),
              ),
              SizedBox(width: context.w(12)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            notification.title,
                            style: AppTextStyles.bodyLargeSemi(context),
                          ),
                        ),
                        if (createdAt != null) ...[
                          SizedBox(width: context.w(8)),
                          Text(
                            DateFormat.jm().format(createdAt.toLocal()),
                            style: AppTextStyles.caption(context),
                          ),
                        ],
                      ],
                    ),
                    SizedBox(height: context.h(6)),
                    Text(
                      notification.message,
                      style: AppTextStyles.body(context),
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
}

class _EmptyNotifications extends StatelessWidget {
  const _EmptyNotifications();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(context.screenGutter * 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.notifications_none_rounded,
              color: AppColors.textMuted,
              size: context.w(56),
            ),
            SizedBox(height: context.h(16)),
            Text(
              "You're all caught up",
              style: AppTextStyles.h3(context),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: context.h(8)),
            Text(
              'New updates and messages will show up here.',
              style: AppTextStyles.body(context),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(context.screenGutter * 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              color: AppColors.warning,
              size: 44,
            ),
            SizedBox(height: context.h(12)),
            Text(
              'Could not load notifications',
              style: AppTextStyles.h3(context),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: context.h(8)),
            Text(
              'We could not load notifications right now. Please try again.',
              style: AppTextStyles.bodySmall(context),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: context.h(12)),
            TextButton(
              onPressed: onRetry,
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}
