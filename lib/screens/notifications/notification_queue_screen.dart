import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rdx_admin/core/theme/text_styles.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_header.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/responsive_size.dart';
import '../../providers/notification_provider.dart';
import '../../widgets/reusable_widgets/loading_indicator.dart';
import 'notification_card_tile.dart';
import 'scheduled_notification_editor_screen.dart';

class NotificationQueueScreen extends ConsumerStatefulWidget {
  const NotificationQueueScreen({super.key});

  @override
  ConsumerState<NotificationQueueScreen> createState() =>
      _NotificationQueueScreenState();
}

class _NotificationQueueScreenState
    extends ConsumerState<NotificationQueueScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(notificationProvider).load());
  }

  @override
  Widget build(BuildContext context) {
    final provider = ref.watch(notificationProvider);
    final colors = AppColors.of(context);
    final notifications = provider.queuedScheduledBroadcasts;

    return Scaffold(
      backgroundColor: colors.background,
      body: Column(
        children: [
          const RdxHeader(
            title: 'Notification Queue',
            showBackButton: true,
          ),
          Expanded(
            child: provider.isLoading && provider.history.isEmpty
                ? const LoadingIndicator()
                : notifications.isEmpty
                    ? _buildEmptyState(colors, provider.errorMessage)
                    : RefreshIndicator(
                        color: AppColors.primary,
                        backgroundColor: colors.surface,
                        onRefresh: provider.load,
                        child: ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(
                            context.w(18),
                            context.h(16),
                            context.w(18),
                            context.h(24),
                          ),
                          itemCount: notifications.length,
                          separatorBuilder: (_, __) =>
                              SizedBox(height: context.h(12)),
                          itemBuilder: (context, index) => NotificationCardTile(
                            notification: notifications[index],
                            keyPrefix: 'queued-notification',
                            showScheduleAudit: true,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    ScheduledNotificationEditorScreen(
                                  notification: notifications[index],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(AppColorScheme colors, String? errorMessage) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(context.h(24)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              errorMessage == null
                  ? Icons.outbox_outlined
                  : Icons.error_outline,
              size: context.h(42),
              color: errorMessage == null ? colors.textMuted : colors.danger,
            ),
            SizedBox(height: context.h(12)),
            Text(
              errorMessage == null
                  ? 'No scheduled notifications'
                  : 'Could not load the notification queue',
              style: AppTextStyles.bodyLargeSemi(context)
                  .copyWith(color: colors.textPrimary),
              textAlign: TextAlign.center,
            ),
            if (errorMessage != null) ...[
              SizedBox(height: context.h(6)),
              Text(
                errorMessage,
                style: AppTextStyles.body(context)
                    .copyWith(color: colors.textMuted),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: context.h(12)),
              TextButton(
                onPressed: () => ref.read(notificationProvider).load(),
                child: const Text('Try again'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
