import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rdx_admin/core/theme/text_styles.dart';
import 'package:rdx_admin/widgets/buttons/rdx_action_button.dart';
import 'package:rdx_admin/widgets/dialogs/rdx_delete_dialog.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_header.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_text_field.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/responsive_size.dart';
import '../../models/notification_model.dart';
import '../../providers/notification_provider.dart';

class ScheduledNotificationEditorScreen extends ConsumerStatefulWidget {
  const ScheduledNotificationEditorScreen({
    required this.notification,
    super.key,
  });

  final NotificationModel notification;

  @override
  ConsumerState<ScheduledNotificationEditorScreen> createState() =>
      _ScheduledNotificationEditorScreenState();
}

class _ScheduledNotificationEditorScreenState
    extends ConsumerState<ScheduledNotificationEditorScreen> {
  late final TextEditingController _titleController;
  late final TextEditingController _messageController;
  String? _workingAction;

  bool get _canSubmit =>
      _titleController.text.trim().isNotEmpty &&
      _messageController.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.notification.title)
      ..addListener(_onInputChanged);
    _messageController =
        TextEditingController(text: widget.notification.message)
          ..addListener(_onInputChanged);
  }

  void _onInputChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _titleController
      ..removeListener(_onInputChanged)
      ..dispose();
    _messageController
      ..removeListener(_onInputChanged)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final scheduledAt = widget.notification.scheduledAt!;

    return Scaffold(
      backgroundColor: colors.background,
      body: Column(
        children: [
          const RdxHeader(
            title: 'Edit Notification',
            showBackButton: true,
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                context.w(18),
                context.h(16),
                context.w(18),
                context.h(28),
              ),
              children: [
                Container(
                  key: const ValueKey('scheduled-notification-editor'),
                  padding: EdgeInsets.all(context.h(18)),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(context.h(14)),
                    border: Border.all(color: colors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.edit_outlined,
                            color: AppColors.primary,
                            size: context.h(18),
                          ),
                          SizedBox(width: context.w(8)),
                          Expanded(
                            child: Text(
                              'Edit Notification',
                              style: AppTextStyles.bodyLargeSemi(context)
                                  .copyWith(color: colors.textPrimary),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: context.h(20)),
                      RdxTextField(
                        controller: _titleController,
                        label: 'Notification Title',
                        hint: 'Write a title for your notification',
                        maxLines: 1,
                      ),
                      SizedBox(height: context.h(18)),
                      Text(
                        'Message Content',
                        style: AppTextStyles.body(context)
                            .copyWith(color: colors.textMuted),
                      ),
                      SizedBox(height: context.h(8)),
                      RdxTextField(
                        controller: _messageController,
                        hint: 'Type your message here',
                        maxLines: 7,
                        maxLength: 500,
                        counterText: '${_messageController.text.length}/500',
                      ),
                      SizedBox(height: context.h(18)),
                      _scheduledTimeCard(scheduledAt, colors),
                      SizedBox(height: context.h(20)),
                      _buildActions(colors),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _scheduledTimeCard(DateTime scheduledAt, AppColorScheme colors) {
    final localizations = MaterialLocalizations.of(context);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: context.w(12),
        vertical: context.h(11),
      ),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(context.h(8)),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Icon(
            Icons.schedule_outlined,
            color: AppColors.secondary,
            size: context.h(18),
          ),
          SizedBox(width: context.w(9)),
          Expanded(
            child: Text(
              'Scheduled for ${localizations.formatFullDate(scheduledAt)} at '
              '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(scheduledAt))}',
              style: AppTextStyles.body(context)
                  .copyWith(color: colors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActions(AppColorScheme colors) {
    final isNarrow = MediaQuery.sizeOf(context).width < 620;
    final deleteButton = RdxActionButton(
      key: const ValueKey('delete-scheduled-notification'),
      label: 'Delete',
      onPressed: _workingAction == null ? _delete : null,
      isPrimary: false,
      leadingIcon: Icons.delete_outline,
      iconSize: context.h(17),
      compact: isNarrow,
    );
    final rescheduleButton = RdxActionButton(
      key: const ValueKey('reschedule-notification'),
      label: 'Reschedule',
      onPressed: _workingAction == null && _canSubmit ? _reschedule : null,
      isPrimary: false,
      isLoading: _workingAction == 'reschedule',
      leadingIcon: Icons.calendar_month_outlined,
      iconSize: context.h(17),
      compact: isNarrow,
    );
    final sendNowButton = RdxActionButton(
      key: const ValueKey('send-scheduled-notification-now'),
      label: 'Send Now',
      onPressed: _workingAction == null && _canSubmit ? _sendNow : null,
      isPrimary: true,
      isLoading: _workingAction == 'send',
      leadingIcon: Icons.send_outlined,
      iconSize: context.h(17),
      preserveWidthWhenLoading: true,
      compact: isNarrow,
    );

    final buttons = [deleteButton, rescheduleButton, sendNowButton];
    return LayoutBuilder(
      builder: (context, constraints) {
        final spacing = context.w(8).clamp(6.0, 10.0);
        final preferredWidth = context.w(140).clamp(120.0, 160.0);
        final rowWidth = (constraints.maxWidth - spacing * 2) / buttons.length;
        final buttonWidth = rowWidth.clamp(80.0, preferredWidth).toDouble();

        return Align(
          alignment: Alignment.centerRight,
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: spacing,
            runSpacing: context.h(8),
            children: [
              for (final button in buttons)
                SizedBox(width: buttonWidth, child: button),
            ],
          ),
        );
      },
    );
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => RdxDeleteDialog(
        title: 'Delete Scheduled Notification',
        itemName: _titleController.text.trim().isEmpty
            ? 'Scheduled notification'
            : _titleController.text.trim(),
        warningMessage:
            'Are you sure you want to delete this notification? This action cannot be undone.',
        deleteButtonLabel: 'Delete Notification',
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _workingAction = 'delete');
    final provider = ref.read(notificationProvider);
    final success = await provider.deleteScheduledBroadcast(
      widget.notification.id,
    );
    if (!mounted) return;
    if (success) {
      _returnToQueue('Notification deleted.');
    } else {
      setState(() => _workingAction = null);
      _showError(provider.errorMessage ?? 'Failed to delete notification.');
    }
  }

  Future<void> _reschedule() async {
    final scheduledAt = await _pickScheduledDateTime();
    if (scheduledAt == null || !mounted) return;

    setState(() => _workingAction = 'reschedule');
    final provider = ref.read(notificationProvider);
    final success = await provider.updateScheduledBroadcast(
      notificationId: widget.notification.id,
      title: _titleController.text,
      message: _messageController.text,
      scheduledAt: scheduledAt,
    );
    if (!mounted) return;
    if (success) {
      _returnToQueue('Notification rescheduled.');
    } else {
      setState(() => _workingAction = null);
      _showError(provider.errorMessage ?? 'Failed to reschedule notification.');
    }
  }

  Future<void> _sendNow() async {
    setState(() => _workingAction = 'send');
    final provider = ref.read(notificationProvider);
    final success = await provider.sendScheduledBroadcastNow(
      notificationId: widget.notification.id,
      title: _titleController.text,
      message: _messageController.text,
    );
    if (!mounted) return;
    if (success) {
      _returnToQueue('Notification sent.');
    } else {
      setState(() => _workingAction = null);
      _showError(provider.errorMessage ?? 'Failed to send notification.');
    }
  }

  Future<DateTime?> _pickScheduledDateTime() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final original = widget.notification.scheduledAt!;
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: original.isBefore(today) ? today : original,
      firstDate: today,
      lastDate: DateTime(now.year + 5),
      builder: (context, child) {
        final theme = Theme.of(context);
        final colors = AppColors.of(context);
        return Theme(
          data: theme.copyWith(
            colorScheme: theme.colorScheme.copyWith(
              primary: colors.secondary,
              onPrimary: AppColors.white,
              surface: colors.surface,
              onSurface: colors.textPrimary,
            ),
            datePickerTheme: DatePickerThemeData(
              backgroundColor: colors.surface,
              surfaceTintColor: Colors.transparent,
              headerBackgroundColor: colors.secondary,
              headerForegroundColor: AppColors.white,
              todayBackgroundColor: WidgetStatePropertyAll(
                colors.secondary.withValues(alpha: 0.12),
              ),
              todayForegroundColor: WidgetStatePropertyAll(colors.secondary),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(context.h(16)),
              ),
            ),
            dialogTheme: DialogThemeData(
              backgroundColor: colors.surface,
              surfaceTintColor: Colors.transparent,
              elevation: 10,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(context.h(16)),
              ),
            ),
          ),
          child: child!,
        );
      },
    );
    if (pickedDate == null || !mounted) return null;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(original),
      builder: (context, child) {
        final theme = Theme.of(context);
        final colors = AppColors.of(context);
        return Theme(
          data: theme.copyWith(
            colorScheme: theme.colorScheme.copyWith(
              primary: colors.secondary,
              onPrimary: AppColors.white,
              surface: colors.surface,
              onSurface: colors.textPrimary,
            ),
            dialogTheme: DialogThemeData(
              backgroundColor: colors.surface,
              surfaceTintColor: Colors.transparent,
              elevation: 10,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(context.h(16)),
              ),
            ),
          ),
          child: child!,
        );
      },
    );
    if (pickedTime == null || !mounted) return null;

    final scheduledAt = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    );
    if (!scheduledAt.isAfter(DateTime.now())) {
      _showError('Please choose a future date and time.');
      return null;
    }
    return scheduledAt;
  }

  void _returnToQueue(String message) {
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
