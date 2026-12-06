import 'package:flutter/material.dart';
import 'package:rdx_admin/core/theme/text_styles.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/responsive_size.dart';
import '../../models/notification_model.dart';

class NotificationCardTile extends StatelessWidget {
  const NotificationCardTile({
    required this.notification,
    required this.onTap,
    this.showStatus = false,
    this.showScheduleAudit = false,
    this.keyPrefix = 'notification',
    super.key,
  });

  final NotificationModel notification;
  final VoidCallback onTap;
  final bool showStatus;
  final bool showScheduleAudit;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isSent = notification.sentAt != null ||
        notification.deliveryStatus == 'sent' ||
        !notification.scheduled;
    final date = isSent
        ? notification.sentAt ??
            notification.scheduledAt ??
            notification.createdAt
        : notification.scheduledAt ?? notification.createdAt;

    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(context.h(12)),
      child: InkWell(
        key: ValueKey('$keyPrefix-${notification.id}'),
        borderRadius: BorderRadius.circular(context.h(12)),
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.all(context.h(16)),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(context.h(12)),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      notification.title,
                      style: AppTextStyles.bodyLargeSemi(context)
                          .copyWith(color: colors.textPrimary),
                    ),
                  ),
                  if (showStatus) ...[
                    _statusLabel(context, isSent, colors),
                    SizedBox(width: context.w(8)),
                  ],
                  Icon(
                    Icons.chevron_right,
                    color: colors.textMuted,
                    size: context.h(22),
                  ),
                ],
              ),
              SizedBox(height: context.h(8)),
              Text(
                notification.message,
                style: AppTextStyles.body(context)
                    .copyWith(color: colors.textSecondary),
              ),
              SizedBox(height: context.h(14)),
              _timestampRow(
                context,
                key: '$keyPrefix-scheduled-at-${notification.id}',
                label: isSent ? 'Sent at' : 'Scheduled for',
                date: date,
                icon: isSent
                    ? Icons.check_circle_outline
                    : Icons.schedule_outlined,
                iconColor: isSent ? AppColors.success : AppColors.secondary,
                showLabel: showScheduleAudit,
              ),
              if (showScheduleAudit) ...[
                SizedBox(height: context.h(6)),
                _timestampRow(
                  context,
                  key: '$keyPrefix-created-at-${notification.id}',
                  label: 'Created at',
                  date: notification.createdAt,
                  icon: Icons.add_circle_outline,
                  iconColor: colors.textMuted,
                ),
                if (notification.updatedAt != null) ...[
                  SizedBox(height: context.h(6)),
                  _timestampRow(
                    context,
                    key: '$keyPrefix-updated-at-${notification.id}',
                    label: 'Last updated / rescheduled at',
                    date: notification.updatedAt!,
                    icon: Icons.update_outlined,
                    iconColor: colors.textMuted,
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _timestampRow(
    BuildContext context, {
    required String key,
    required String label,
    required DateTime date,
    required IconData icon,
    required Color iconColor,
    bool showLabel = true,
  }) {
    final localizations = MaterialLocalizations.of(context);
    final timestamp = '${localizations.formatFullDate(date)} · '
        '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(date))}';

    return Row(
      key: ValueKey(key),
      children: [
        Icon(icon, size: context.h(15), color: iconColor),
        SizedBox(width: context.w(6)),
        Expanded(
          child: Text(
            showLabel ? '$label: $timestamp' : timestamp,
            style: AppTextStyles.bodySmall(context)
                .copyWith(color: AppColors.of(context).textMuted),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _statusLabel(
    BuildContext context,
    bool isSent,
    AppColorScheme colors,
  ) {
    final isSending = notification.deliveryStatus == 'sending';
    final isFailed = notification.deliveryStatus == 'failed';
    final label = isSending
        ? 'Sending'
        : isFailed
            ? 'Failed'
            : isSent
                ? 'Sent'
                : 'Scheduled';
    final color = isSending || isFailed
        ? colors.danger
        : isSent
            ? AppColors.success
            : AppColors.warning;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: context.w(8),
        vertical: context.h(4),
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(context.h(20)),
      ),
      child: Text(
        label,
        style: AppTextStyles.caption(context).copyWith(color: color),
      ),
    );
  }
}
