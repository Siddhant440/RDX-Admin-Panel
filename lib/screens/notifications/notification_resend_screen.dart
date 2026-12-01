import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rdx_admin/core/theme/text_styles.dart';
import 'package:rdx_admin/widgets/buttons/rdx_action_button.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_header.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_text_field.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/responsive_size.dart';
import '../../models/notification_model.dart';
import '../../providers/notification_provider.dart';

class NotificationResendScreen extends ConsumerStatefulWidget {
  const NotificationResendScreen({
    required this.notification,
    super.key,
  });

  final NotificationModel notification;

  @override
  ConsumerState<NotificationResendScreen> createState() =>
      _NotificationResendScreenState();
}

class _NotificationResendScreenState
    extends ConsumerState<NotificationResendScreen> {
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
    final originalSentAt = widget.notification.sentAt ??
        widget.notification.scheduledAt ??
        widget.notification.createdAt;

    return Scaffold(
      backgroundColor: colors.background,
      body: Column(
        children: [
          const RdxHeader(
            title: 'Reuse Notification',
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
                  key: const ValueKey('notification-resend-compose-card'),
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
                              'Compose Notification',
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
                      SizedBox(height: context.h(16)),
                      Text(
                        'Originally sent ${MaterialLocalizations.of(context).formatFullDate(originalSentAt)} at '
                        '${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(originalSentAt))}. '
                        'Resending creates a new notification.',
                        style: AppTextStyles.bodySmall(context)
                            .copyWith(color: colors.textMuted),
                      ),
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

  Widget _buildActions(AppColorScheme colors) {
    final scheduleButton = RdxActionButton(
      key: const ValueKey('schedule-history-notification'),
      label: 'Schedule Again',
      onPressed: _workingAction == null && _canSubmit ? _scheduleAgain : null,
      isPrimary: false,
      isLoading: _workingAction == 'schedule',
      leadingIcon: Icons.calendar_month_outlined,
      iconSize: context.h(17),
    );
    final resendButton = RdxActionButton(
      key: const ValueKey('resend-history-notification'),
      label: 'Resend Now',
      onPressed: _workingAction == null && _canSubmit ? _resendNow : null,
      isPrimary: true,
      isLoading: _workingAction == 'send',
      leadingIcon: Icons.send_outlined,
      iconSize: context.h(17),
      preserveWidthWhenLoading: true,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final spacing = context.w(8).clamp(6.0, 10.0);
        final preferredWidth = context.w(160).clamp(120.0, 180.0);
        final availableWidth = (constraints.maxWidth - spacing) / 2;
        final buttonWidth =
            preferredWidth < availableWidth ? preferredWidth : availableWidth;
        return Align(
          alignment: Alignment.centerRight,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(width: buttonWidth, child: scheduleButton),
              SizedBox(width: spacing),
              SizedBox(width: buttonWidth, child: resendButton),
            ],
          ),
        );
      },
    );
  }

  Future<void> _resendNow() async {
    setState(() => _workingAction = 'send');
    final provider = ref.read(notificationProvider);
    final success = await provider.sendBroadcast(
      title: _titleController.text,
      message: _messageController.text,
    );
    if (!mounted) return;
    if (success) {
      _returnToHistory('A new notification was sent.');
    } else {
      setState(() => _workingAction = null);
      _showError(provider.errorMessage ?? 'Failed to resend notification.');
    }
  }

  Future<void> _scheduleAgain() async {
    final scheduledAt = await _pickScheduledDateTime();
    if (scheduledAt == null || !mounted) return;

    setState(() => _workingAction = 'schedule');
    final provider = ref.read(notificationProvider);
    final success = await provider.scheduleBroadcast(
      title: _titleController.text,
      message: _messageController.text,
      scheduledAt: scheduledAt,
    );
    if (!mounted) return;
    if (success) {
      _returnToHistory('A new scheduled notification was created.');
    } else {
      setState(() => _workingAction = null);
      _showError(provider.errorMessage ?? 'Failed to schedule notification.');
    }
  }

  Future<DateTime?> _pickScheduledDateTime() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final original = widget.notification.sentAt ??
        widget.notification.scheduledAt ??
        widget.notification.createdAt;
    final initialDate = DateTime(
      now.year,
      now.month,
      now.day + 1,
      original.hour,
      original.minute,
    );
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: initialDate,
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

  void _returnToHistory(String message) {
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
