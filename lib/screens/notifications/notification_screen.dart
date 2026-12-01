import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rdx_admin/core/theme/text_styles.dart';
import 'package:rdx_admin/widgets/buttons/rdx_action_button.dart';
import 'package:rdx_admin/widgets/dialogs/notification_details_dialog.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_text_field.dart';
import 'package:rdx_admin/widgets/reusable_widgets/stat_card.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/responsive_size.dart';
import '../../models/notification_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/notification_provider.dart';
import '../../widgets/reusable_widgets/loading_indicator.dart';
import 'notification_activity_screen.dart';
import 'notification_history_screen.dart';
import 'notification_queue_screen.dart';

class NotificationScreen extends ConsumerStatefulWidget {
  const NotificationScreen({super.key});

  @override
  ConsumerState<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends ConsumerState<NotificationScreen> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _messageController = TextEditingController();
  bool _initialHistoryLoadComplete = false;

  @override
  void initState() {
    super.initState();
    _titleController.addListener(_onComposeInputChanged);
    _messageController.addListener(_onComposeInputChanged);
    Future.microtask(() async {
      await ref.read(notificationProvider).load();
      if (mounted) setState(() => _initialHistoryLoadComplete = true);
    });
  }

  void _onComposeInputChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _titleController.removeListener(_onComposeInputChanged);
    _messageController.removeListener(_onComposeInputChanged);
    _titleController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = ref.watch(notificationProvider);
    final colors = AppColors.of(context);
    return Scaffold(
      backgroundColor: colors.background,
      body: provider.isLoading &&
              provider.history.isEmpty &&
              !_initialHistoryLoadComplete
          ? const LoadingIndicator()
          : LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final isMobile = width < 700;
                final isTablet = width >= 700 && width < 1050;
                return RefreshIndicator(
                  color: AppColors.primary,
                  backgroundColor: colors.surface,
                  onRefresh: provider.load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      isMobile ? context.w(16) : context.w(24),
                      isMobile ? context.h(18) : context.h(20),
                      isMobile ? context.w(16) : context.w(24),
                      context.h(32),
                    ),
                    children: [
                      _buildPageHeader(),
                      SizedBox(height: context.h(22)),
                      _buildStats(provider),
                      SizedBox(height: context.h(22)),
                      _buildActivityPreview(provider, colors),
                      SizedBox(height: context.h(22)),
                      _buildMainContent(
                        provider,
                        colors,
                        isMobile: isMobile,
                        isTablet: isTablet,
                      ),
                      SizedBox(height: context.h(20)),
                      _buildHistoryNavigation(colors, isMobile: isMobile),
                    ],
                  ),
                );
              },
            ),
    );
  }

  Widget _buildActivityPreview(
    NotificationProvider provider,
    AppColorScheme colors,
  ) {
    final uid = ref.watch(authProvider).user?.uid;

    return Container(
      key: const ValueKey('notification-recent-activity-preview'),
      padding: EdgeInsets.fromLTRB(
        context.h(18),
        context.h(10),
        context.h(18),
        context.h(18),
      ),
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
              Icon(Icons.notifications_active_outlined,
                  color: AppColors.primary, size: context.h(19)),
              SizedBox(width: context.w(8)),
              Expanded(
                child: Text(
                  'Recent business activity',
                  style: AppTextStyles.bodyLargeSemi(context),
                ),
              ),
              TextButton(
                onPressed: _openActivity,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  textStyle: AppTextStyles.bodySemi(context),
                ),
                child: const Text('View all'),
              ),
            ],
          ),
          if (provider.activityErrorMessage != null)
            Padding(
              padding: EdgeInsets.only(top: context.h(10)),
              child: Text(
                provider.activityErrorMessage!,
                style:
                    AppTextStyles.body(context).copyWith(color: colors.danger),
              ),
            )
          else if (provider.isActivityLoading && provider.activity.isEmpty)
            const LinearProgressIndicator()
          else if (provider.activity.isEmpty)
            Padding(
              padding: EdgeInsets.only(top: context.h(10)),
              child: Text(
                'New orders, payments, refunds, and support requests will appear here.',
                style: AppTextStyles.body(context)
                    .copyWith(color: colors.textMuted),
              ),
            )
          else
            ...provider.activity.take(5).map((notification) {
              final isRead = uid == null || notification.isReadBy(uid);
              return Padding(
                padding: EdgeInsets.only(top: context.h(8)),
                child: NotificationActivityCard(
                  notification: notification,
                  isRead: isRead,
                  onTap: () => _openActivityNotification(notification.id),
                ),
              );
            }),
        ],
      ),
    );
  }

  void _openActivity() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const NotificationActivityScreen(),
      ),
    );
  }

  Future<void> _openActivityNotification(String notificationId) async {
    final provider = ref.read(notificationProvider);
    final uid = ref.read(authProvider).user?.uid;
    NotificationModel? notification;
    for (final item in provider.activity) {
      if (item.id == notificationId) {
        notification = item;
        break;
      }
    }
    final selectedNotification = notification;
    if (selectedNotification == null) return;

    if (uid != null && !selectedNotification.isReadBy(uid)) {
      await provider.markActivityRead(selectedNotification.id, uid);
    }
    if (!mounted) return;

    await openNotificationDestination(context, selectedNotification);
  }

  // ============================================================
  // PAGE HEADER
  // ============================================================
  Widget _buildPageHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Broadcast System',
                style: AppTextStyles.h2(context),
              ),
              SizedBox(height: context.h(6)),
              Text(
                'Send important updates and announcements to your app users.',
                style: AppTextStyles.body(context),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ============================================================
  // STATS
  // ============================================================
  Widget _buildStats(NotificationProvider provider) {
    final totalRecipients = provider.history.fold<int>(
      0,
      (sum, item) => sum + item.recipientCount,
    );
    final totalBroadcasts = provider.history.length;
    final scheduled = provider.history.where((item) => item.scheduled).length;
    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 600;
        final spacing = isNarrow ? context.w(6) : context.w(16);
        final minHeight = isNarrow ? context.h(62) : context.h(72);
        final cards = [
          StatCard(
            label: 'TOTAL RECIPIENTS',
            value: _formatNumber(totalRecipients),
            subtitle: 'Across all broadcasts',
            icon: Icons.people_alt_outlined,
            accentColor: AppColors.primary,
            minHeight: minHeight,
            showBottomBorder: false,
          ),
          StatCard(
            label: 'TOTAL BROADCASTS',
            value: _formatNumber(totalBroadcasts),
            subtitle: 'Notifications created',
            icon: Icons.campaign_outlined,
            accentColor: AppColors.info,
            minHeight: minHeight,
            showBottomBorder: false,
          ),
          StatCard(
            label: 'SCHEDULED',
            value: _formatNumber(scheduled),
            subtitle: 'Upcoming notifications',
            icon: Icons.schedule_outlined,
            accentColor: AppColors.warning,
            minHeight: minHeight,
            showBottomBorder: false,
          ),
        ];

        return Row(
          children: [
            for (var index = 0; index < cards.length; index++) ...[
              Expanded(child: cards[index]),
              if (index < cards.length - 1) SizedBox(width: spacing),
            ],
          ],
        );
      },
    );
  }

  // Widget _buildStatCard(_NotificationStat stat, AppColorScheme colors) {
  //   return Container(
  //     constraints: BoxConstraints(minHeight: context.h(102)),
  //     padding: EdgeInsets.fromLTRB(
  //       context.w(18),
  //       context.h(16),
  //       context.w(16),
  //       context.h(15),
  //     ),
  //     decoration: BoxDecoration(
  //       color: colors.surface,
  //       borderRadius: BorderRadius.circular(context.h(14)),
  //       border: Border.all(color: colors.border),
  //     ),
  //     child: Row(
  //       children: [
  //         Expanded(
  //           child: Column(
  //             crossAxisAlignment: CrossAxisAlignment.start,
  //             mainAxisAlignment: MainAxisAlignment.center,
  //             children: [
  //               Text(
  //                 stat.label,
  //                 style: AppTextStyles.bodyLargeSemi(context)
  //                     .copyWith(color: colors.textMuted),
  //               ),
  //               SizedBox(height: context.h(6)),
  //               Text(stat.value, style: AppTextStyles.h2(context)),
  //               SizedBox(height: context.h(6)),
  //               Text(stat.subtitle,
  //                   style: AppTextStyles.body(context)),
  //             ],
  //           ),
  //         ),
  //         SizedBox(width: context.w(12)),
  //         Container(
  //           width: context.w(42),
  //           height: context.h(42),
  //           decoration: BoxDecoration(
  //             color: stat.color.withOpacity(0.12),
  //             borderRadius: BorderRadius.circular(context.h(10)),
  //           ),
  //           alignment: Alignment.center,
  //           child: Icon(stat.icon, size: context.h(20), color: stat.color),
  //         ),
  //       ],
  //     ),
  //   );
  // }
  // ============================================================
  // MAIN CONTENT
  // ============================================================
  Widget _buildMainContent(
    NotificationProvider provider,
    AppColorScheme colors, {
    required bool isMobile,
    required bool isTablet,
  }) {
    return _buildComposeCard(
      provider,
      colors,
      isMobile: isMobile,
      isTablet: isTablet,
    );
  }

  // ============================================================
  // COMPOSE
  // ============================================================
  Widget _buildComposeCard(
    NotificationProvider provider,
    AppColorScheme colors, {
    required bool isMobile,
    required bool isTablet,
  }) {
    return Container(
      key: const ValueKey('notification-compose-card'),
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        context.h(18),
        isMobile ? context.h(18) : context.h(21),
        context.h(18),
        isMobile ? context.h(20) : context.h(22),
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(context.h(14)),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Compose Notification header (inside _buildComposeCard) ──
          Row(
            children: [
              Icon(
                Icons.edit_outlined,
                size: context.h(18),
                color: AppColors.primary,
              ),
              SizedBox(width: context.w(8)),
              Expanded(
                child: Text(
                  'Compose Notification',
                  style: AppTextStyles.bodyLargeSemi(context),
                ),
              ),
              TextButton(
                key: const ValueKey('notification-queue-button'),
                onPressed: _openQueue,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  textStyle: AppTextStyles.bodySemi(context),
                  padding: EdgeInsets.symmetric(horizontal: context.w(8)),
                  minimumSize: Size(0, context.h(36)),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  'Queue (${provider.queuedScheduledBroadcasts.length})',
                ),
              ),
            ],
          ),
          SizedBox(height: context.h(23)),
          RdxTextField(
            controller: _titleController,
            label: 'Notification Title',
            hint: 'Write a title for your notification',
            maxLines: 1,
          ),
          SizedBox(height: context.h(19)),
          _fieldLabel(colors, 'Message Content'),
          SizedBox(height: context.h(8)),
          RdxTextField(
            controller: _messageController,
            hint: 'Type your message here',
            maxLines: isMobile ? 7 : 8,
            maxLength: 500,
            counterText: '${_messageController.text.length}/500',
          ),
          SizedBox(height: context.h(21)),
          _buildActionButtons(provider, colors, vertical: false),
          if (provider.errorMessage != null) ...[
            SizedBox(height: context.h(14)),
            _buildError(provider.errorMessage!, colors),
          ],
        ],
      ),
    );
  }

  // ============================================================
  // ACTION BUTTONS (right-aligned, not expanded)
  // ============================================================
  Widget _buildActionButtons(
    NotificationProvider provider,
    AppColorScheme colors, {
    required bool vertical,
  }) {
    final canSubmit = _titleController.text.trim().isNotEmpty &&
        _messageController.text.trim().isNotEmpty;
    final scheduleButton = RdxActionButton(
      label: 'Schedule',
      onPressed: provider.isLoading || !canSubmit
          ? null
          : () => _showScheduleDialog(provider, colors),
      isPrimary: false,
      leadingIcon: Icons.calendar_month_outlined,
      iconSize: context.h(17),
    );
    final sendButton = RdxActionButton(
      key: const ValueKey('broadcast-send-now-button'),
      label: 'Send Now',
      onPressed:
          provider.isLoading || !canSubmit ? null : () => _sendNow(provider),
      isPrimary: true,
      isLoading: provider.isLoading,
      preserveWidthWhenLoading: true,
      leadingIcon: Icons.send_outlined,
      iconSize: context.h(17),
    );
    // Always keep Schedule + Send Now on the same row (right-aligned).
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        scheduleButton,
        SizedBox(width: context.w(12)),
        sendButton,
      ],
    );
  }

  // ============================================================
  // SCHEDULE DIALOG
  // ============================================================
  Future<void> _showScheduleDialog(
    NotificationProvider provider,
    AppColorScheme colors,
  ) async {
    if (_titleController.text.trim().isEmpty ||
        _messageController.text.trim().isEmpty) {
      provider.setError(
        'Please fill in both notification title and message.',
      );
      return;
    }
    DateTime? selectedDate;
    TimeOfDay? selectedTime;
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final isReady = selectedDate != null && selectedTime != null;
            return Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: EdgeInsets.symmetric(
                horizontal: context.w(16),
                vertical: context.h(24),
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: (MediaQuery.sizeOf(context).width - context.w(32))
                      .clamp(0.0, 520.0)
                      .toDouble(),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(context.h(18)),
                    border: Border.all(color: colors.border),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.black.withValues(alpha: 0.16),
                        blurRadius: context.h(32),
                        offset: Offset(0, context.h(12)),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          context.w(20),
                          context.h(18),
                          context.w(12),
                          context.h(16),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: context.h(44),
                              height: context.h(44),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.1),
                                borderRadius:
                                    BorderRadius.circular(context.h(13)),
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                Icons.calendar_month_outlined,
                                size: context.h(22),
                                color: AppColors.primary,
                              ),
                            ),
                            SizedBox(width: context.w(12)),
                            Expanded(
                              child: Text(
                                'Schedule Notification',
                                style: AppTextStyles.h3(context)
                                    .copyWith(color: colors.textPrimary),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Close schedule dialog',
                              onPressed: () => Navigator.pop(dialogContext),
                              visualDensity: VisualDensity.compact,
                              icon: Icon(
                                Icons.close,
                                size: context.h(19),
                                color: colors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Divider(height: 1, color: colors.divider),
                      Padding(
                        padding: EdgeInsets.all(context.h(20)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _scheduleFieldLabel('Date', colors),
                            SizedBox(height: context.h(7)),
                            _scheduleInput(
                              colors: colors,
                              icon: Icons.calendar_today_outlined,
                              hint: 'MM/DD/YYYY',
                              value: selectedDate == null
                                  ? null
                                  : _formatScheduleDate(selectedDate!),
                              onTap: () async {
                                final now = DateTime.now();
                                final today =
                                    DateTime(now.year, now.month, now.day);
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: selectedDate ?? today,
                                  firstDate: today,
                                  lastDate: DateTime(now.year + 5),
                                  builder: (context, child) {
                                    final colors = AppColors.of(context);
                                    final theme = Theme.of(context);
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
                                          headerBackgroundColor:
                                              colors.secondary,
                                          headerForegroundColor:
                                              AppColors.white,
                                          todayBackgroundColor:
                                              WidgetStatePropertyAll(
                                            colors.secondary
                                                .withValues(alpha: 0.12),
                                          ),
                                          todayForegroundColor:
                                              WidgetStatePropertyAll(
                                            colors.secondary,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                                context.h(16)),
                                          ),
                                        ),
                                        dialogTheme: DialogThemeData(
                                          backgroundColor: colors.surface,
                                          surfaceTintColor: Colors.transparent,
                                          elevation: 10,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                                context.h(16)),
                                          ),
                                        ),
                                      ),
                                      child: child!,
                                    );
                                  },
                                );
                                if (picked != null) {
                                  setDialogState(() => selectedDate = picked);
                                }
                              },
                            ),
                            SizedBox(height: context.h(18)),
                            _scheduleFieldLabel('Time (Local)', colors),
                            SizedBox(height: context.h(7)),
                            _scheduleInput(
                              colors: colors,
                              icon: Icons.access_time_outlined,
                              hint: '02:30 PM',
                              value: selectedTime == null
                                  ? null
                                  : selectedTime!.format(context),
                              onTap: () async {
                                final picked = await showTimePicker(
                                  context: context,
                                  initialTime: selectedTime ?? TimeOfDay.now(),
                                  builder: (context, child) {
                                    final colors = AppColors.of(context);
                                    final theme = Theme.of(context);
                                    return Theme(
                                      data: theme.copyWith(
                                        colorScheme:
                                            theme.colorScheme.copyWith(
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
                                            borderRadius: BorderRadius.circular(
                                                context.h(16)),
                                          ),
                                        ),
                                      ),
                                      child: child!,
                                    );
                                  },
                                );
                                if (picked != null) {
                                  setDialogState(() => selectedTime = picked);
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          context.w(16),
                          context.h(4),
                          context.w(16),
                          context.h(14),
                        ),
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TextButton(
                                onPressed: () => Navigator.pop(dialogContext),
                                style: TextButton.styleFrom(
                                  foregroundColor: colors.textSecondary,
                                  textStyle: AppTextStyles.bodySemi(context),
                                ),
                                child: const Text('Cancel'),
                              ),
                              SizedBox(width: context.w(8)),
                              RdxActionButton(
                                label: 'Schedule Now',
                                onPressed: !isReady || provider.isLoading
                                    ? null
                                    : () async {
                                        final scheduledAt = DateTime(
                                          selectedDate!.year,
                                          selectedDate!.month,
                                          selectedDate!.day,
                                          selectedTime!.hour,
                                          selectedTime!.minute,
                                        );
                                        final screenContext = this.context;
                                        final success =
                                            await provider.scheduleBroadcast(
                                          title: _titleController.text,
                                          message: _messageController.text,
                                          scheduledAt: scheduledAt,
                                        );
                                        if (!screenContext.mounted) return;
                                        if (success) {
                                          Navigator.pop(dialogContext);
                                          _titleController.clear();
                                          _messageController.clear();
                                          ScaffoldMessenger.of(screenContext)
                                              .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'Notification scheduled successfully.',
                                                style: AppTextStyles.body(
                                                        screenContext)
                                                    .copyWith(
                                                        color: AppColors.white),
                                              ),
                                              behavior:
                                                  SnackBarBehavior.floating,
                                            ),
                                          );
                                        }
                                      },
                                isPrimary: true,
                                isLoading: provider.isLoading,
                                leadingIcon: Icons.send_outlined,
                                iconSize: context.h(15),
                                minWidth: context.w(128),
                                height: context.h(40),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ============================================================
  // SCHEDULE FIELD
  // ============================================================
  Widget _scheduleFieldLabel(String text, AppColorScheme colors) {
    return Text(
      text,
      style: AppTextStyles.body(context).copyWith(color: colors.textMuted),
    );
  }

  Widget _scheduleInput({
    required AppColorScheme colors,
    required IconData icon,
    required String hint,
    required VoidCallback onTap,
    String? value,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(context.h(7)),
      child: Container(
        height: context.h(44),
        width: double.infinity,
        padding: EdgeInsets.symmetric(horizontal: context.w(10)),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(context.h(7)),
          border: Border.all(color: const Color(0xFFD7D7D7)),
        ),
        child: Row(
          children: [
            Icon(icon, size: context.h(16), color: AppColors.primary),
            SizedBox(width: context.w(9)),
            Expanded(
              child: Text(
                value ?? hint,
                style: AppTextStyles.body(context).copyWith(
                  color: value == null
                      ? const Color(0xFFF1A6B0)
                      : const Color(0xFF333333),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // HISTORY NAVIGATION
  // ============================================================
  Widget _buildHistoryNavigation(
    AppColorScheme colors, {
    required bool isMobile,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(context.h(12)),
      onTap: _openHistory,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: context.w(16),
          vertical: context.h(15),
        ),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(context.h(12)),
          border: Border.all(color: colors.border),
        ),
        // ── Notification History header (inside _buildHistoryNavigation) ──
        child: Row(
          children: [
            Icon(
              Icons.history_outlined,
              size: context.h(18),
              color: AppColors.primary,
            ),
            SizedBox(width: context.w(8)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Notification History',
                    style: AppTextStyles.bodyLargeSemi(context)
                        .copyWith(color: colors.textPrimary),
                  ),
                  SizedBox(height: context.h(3)),
                  Text(
                    'View sent and scheduled notifications',
                    style: AppTextStyles.body(context),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios,
              size: context.h(13),
              color: AppColors.primary,
            ),
          ],
        ),
      ),
    );
  }

  void _openHistory() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const NotificationHistoryScreen()),
    );
  }

  void _openQueue() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const NotificationQueueScreen()),
    );
  }

  // ============================================================
  // TEXT FIELD
  // ============================================================
  Widget _fieldLabel(AppColorScheme colors, String text) {
    return Text(
      text,
      style: AppTextStyles.body(context).copyWith(color: colors.textMuted),
    );
  }

  // ============================================================
  // ERROR
  // ============================================================
  Widget _buildError(String message, AppColorScheme colors) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: context.w(12),
        vertical: context.h(10),
      ),
      decoration: BoxDecoration(
        color: AppColors.danger.withOpacity(0.08),
        borderRadius: BorderRadius.circular(context.h(8)),
        border: Border.all(color: AppColors.danger.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline,
              size: context.h(16), color: AppColors.danger),
          SizedBox(width: context.w(8)),
          Expanded(
            child: Text(
              message,
              style:
                  AppTextStyles.body(context).copyWith(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // SEND NOW
  // ============================================================
  Future<void> _sendNow(NotificationProvider provider) async {
    final success = await provider.sendBroadcast(
      title: _titleController.text,
      message: _messageController.text,
    );
    if (!mounted || !success) return;
    _titleController.clear();
    _messageController.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Notification sent successfully.',
          style: AppTextStyles.body(context).copyWith(color: AppColors.white),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ============================================================
  // HELPERS
  // ============================================================
  String _formatScheduleDate(DateTime date) {
    return '${date.month.toString().padLeft(2, '0')}/'
        '${date.day.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  String _formatNumber(int value) {
    if (value < 1000) return value.toString();
    final text = value.toString();
    final result = StringBuffer();
    for (int i = 0; i < text.length; i++) {
      if (i > 0 && (text.length - i) % 3 == 0) {
        result.write(',');
      }
      result.write(text[i]);
    }
    return result.toString();
  }
}
