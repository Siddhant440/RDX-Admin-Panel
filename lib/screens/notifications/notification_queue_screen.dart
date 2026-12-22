import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rdx_admin/core/theme/text_styles.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_header.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/responsive_size.dart';
import '../../providers/notification_provider.dart';
import '../../widgets/reusable_widgets/loading_indicator.dart';
import '../../widgets/buttons/rdx_action_button.dart';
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
    final provider = ref.read(notificationProvider);
    final state = ref.watch(
      notificationProvider.select(
        (state) => (
          isLoading: state.isLoading,
          history: state.history,
          errorMessage: state.errorMessage,
        ),
      ),
    );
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
            child: state.isLoading && state.history.isEmpty
                ? const LoadingIndicator()
                : notifications.isEmpty
                    ? _buildEmptyState(colors, state.errorMessage != null)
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

  Widget _buildEmptyState(AppColorScheme colors, bool hasLoadError) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(context.h(24)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.outbox_outlined,
              size: context.h(42),
              color: colors.textMuted,
            ),
            if (hasLoadError) SizedBox(height: context.h(12)),
            if (hasLoadError)
              RdxActionButton(
                label: 'Retry',
                onPressed: () => ref.read(notificationProvider).load(),
                isPrimary: true,
              ),
            if (!hasLoadError) ...[
              SizedBox(height: context.h(12)),
              Text(
                'No scheduled notifications',
                style: AppTextStyles.bodyLargeSemi(context)
                    .copyWith(color: colors.textPrimary),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
