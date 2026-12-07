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
                child: CircularProgressIndicator(color: AppColors.primaryRed),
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

    return ListView.separated(
      padding: context.defaultScreenPadding(
        top: context.h(12),
        bottom: context.h(24),
      ),
      itemCount: notifications.length,
      separatorBuilder: (_, __) => SizedBox(height: context.h(10)),
      itemBuilder: (context, index) =>
          _NotificationCard(notification: notifications[index]),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.notification});

  final CustomerNotification notification;

  @override
  Widget build(BuildContext context) {
    final createdAt = notification.createdAt;

    return Container(
      padding: EdgeInsets.all(context.w(16)),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(context.w(14)),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: context.w(42),
            width: context.w(42),
            decoration: BoxDecoration(
              color: AppColors.primaryRed.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.notifications_active_outlined,
              color: AppColors.primaryRed,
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
                        DateFormat('d MMM, h:mm a').format(createdAt),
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
