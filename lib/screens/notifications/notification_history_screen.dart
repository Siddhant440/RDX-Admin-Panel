import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rdx_admin/core/theme/text_styles.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_header.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_table.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/responsive_size.dart';
import '../../models/notification_model.dart';
import '../../providers/notification_provider.dart';
import '../../widgets/reusable_widgets/loading_indicator.dart';
import '../../widgets/reusable_widgets/rdx_dropdown.dart';

enum _NotificationDateFilterOption {
  last7Days,
  last10Days,
  last30Days,
  last90Days,
  allTime,
  customRange,
}

class NotificationHistoryScreen extends ConsumerStatefulWidget {
  const NotificationHistoryScreen({
    super.key,
  });

  @override
  ConsumerState<NotificationHistoryScreen> createState() =>
      _NotificationHistoryScreenState();
}

class _NotificationHistoryScreenState
    extends ConsumerState<NotificationHistoryScreen> {
  String _statusFilter = 'All Statuses';
  _NotificationDateFilterOption _dateFilter =
      _NotificationDateFilterOption.last7Days;
  DateTimeRange? _customDateRange;

  @override
  void initState() {
    super.initState();

    Future.microtask(
      () => ref.read(notificationProvider).load(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = ref.watch(notificationProvider);
    final colors = AppColors.of(context);

    final dateFilteredNotifications =
        _dateFilteredNotifications(provider.history);
    final filteredNotifications = _filteredNotifications(
      dateFilteredNotifications,
    );

    return Scaffold(
      backgroundColor: colors.background,
      body: Column(
        children: [
          const RdxHeader(
            title: 'Notification History',
            showBackButton: true,
          ),
          Expanded(
            child: provider.isLoading && provider.history.isEmpty
                ? const LoadingIndicator()
                : Padding(
                    padding: Responsive.pagePadding(
                      context,
                      top: context.h(14),
                      bottom: context.h(0),
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final width = constraints.maxWidth;

                        final isMobile = width < 600;
                        final isTablet = width >= 600 && width < 1000;

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildFilters(
                              colors,
                              isMobile,
                              isTablet,
                            ),
                            SizedBox(
                              height: isMobile ? context.h(14) : context.h(18),
                            ),
                            Expanded(
                              child: _buildTable(
                                context,
                                colors,
                                filteredNotifications,
                              ),
                            ),
                            // ── Footer ─────────────────────────────────
                            Padding(
                              padding: EdgeInsets.only(
                                top: context.h(8),
                                bottom: context.h(16),
                              ),
                              child: Text(
                                'Showing ${filteredNotifications.length} of '
                                '${dateFilteredNotifications.length} notifications',
                                style: AppTextStyles.label(context)
                                    .copyWith(color: colors.textMuted),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // FILTERS
  // ============================================================

  Widget _buildFilters(
    AppColorScheme colors,
    bool isMobile,
    bool isTablet,
  ) {
    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: _dateFilterDropdown(),
              ),
              SizedBox(width: context.w(8)),
              Expanded(
                child: _statusDropdown(colors),
              ),
            ],
          ),
        ],
      );
    }

    if (isTablet) {
      return Wrap(
        spacing: context.w(8),
        runSpacing: context.h(8),
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _dateFilterDropdown(width: context.w(210)),
          _statusDropdown(colors),
        ],
      );
    }

    return Row(
      children: [
        _dateFilterDropdown(width: context.w(210)),
        SizedBox(width: context.w(8)),
        _statusDropdown(colors),
      ],
    );
  }

  // ============================================================
  // DATE FILTER
  // ============================================================

  Widget _dateFilterDropdown({double? width}) {
    return SizedBox(
      width: width,
      child: RdxDropdown<_NotificationDateFilterOption>(
        value: _dateFilter,
        items: _NotificationDateFilterOption.values,
        isDense: true,
        width: width == null ? null : double.infinity,
        maxMenuHeight: context.h(320),
        labelBuilder: _dateFilterOptionLabel,
        onChanged: (option) {
          if (option != null) _selectDateFilter(option);
        },
      ),
    );
  }

  String _dateFilterOptionLabel(_NotificationDateFilterOption option) {
    if (option == _NotificationDateFilterOption.customRange &&
        _customDateRange != null) {
      final range = _customDateRange!;
      final start = range.start;
      final end = range.end;
      if (start.year == end.year) {
        return '${_month(start.month)} ${start.day} - '
            '${_month(end.month)} ${end.day}, ${end.year}';
      }
      return '${_formatDate(start)} - ${_formatDate(end)}';
    }

    return switch (option) {
      _NotificationDateFilterOption.last7Days => 'Last 7 Days',
      _NotificationDateFilterOption.last10Days => 'Last 10 Days',
      _NotificationDateFilterOption.last30Days => 'Last 30 Days',
      _NotificationDateFilterOption.last90Days => 'Last 90 Days',
      _NotificationDateFilterOption.allTime => 'All Time',
      _NotificationDateFilterOption.customRange => 'Custom Date Range',
    };
  }

  Future<void> _selectDateFilter(
    _NotificationDateFilterOption option,
  ) async {
    if (option == _NotificationDateFilterOption.customRange) {
      final today = _startOfDay(DateTime.now());
      final colors = AppColors.of(context);
      final selectedRange = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),
        initialDateRange: _customDateRange ??
            DateTimeRange(
              start: _addCalendarDays(today, -6),
              end: today,
            ),
        helpText: 'Select notification date range',
        confirmText: 'Apply',
        builder: (context, child) {
          final theme = Theme.of(context);
          final media = MediaQuery.of(context);
          final dialogWidth =
              media.size.width > 784 ? 760.0 : media.size.width - 24;
          final dialogHeight =
              media.size.height > 584 ? 560.0 : media.size.height - 24;

          return Center(
            child: SizedBox(
              width: dialogWidth,
              height: dialogHeight,
              child: MediaQuery(
                data: media.copyWith(
                  size: Size(dialogWidth, dialogHeight),
                ),
                child: Theme(
                  data: theme.copyWith(
                    colorScheme: theme.colorScheme.copyWith(
                      primary: colors.primary,
                      onPrimary: AppColors.white,
                      surface: colors.surface,
                      onSurface: colors.textPrimary,
                    ),
                    datePickerTheme: DatePickerThemeData(
                      backgroundColor: colors.surface,
                      surfaceTintColor: Colors.transparent,
                      headerBackgroundColor: colors.primary,
                      headerForegroundColor: AppColors.white,
                      rangeSelectionBackgroundColor:
                          colors.primary.withValues(alpha: 0.12),
                      todayBackgroundColor: WidgetStatePropertyAll(
                        colors.primary.withValues(alpha: 0.12),
                      ),
                      todayForegroundColor:
                          WidgetStatePropertyAll(colors.primary),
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
                ),
              ),
            ),
          );
        },
      );
      if (!mounted || selectedRange == null) return;
      setState(() {
        _dateFilter = _NotificationDateFilterOption.customRange;
        _customDateRange = selectedRange;
      });
      return;
    }

    setState(() {
      _dateFilter = option;
      _customDateRange = null;
    });
  }

  List<NotificationModel> _dateFilteredNotifications(
    List<NotificationModel> notifications,
  ) {
    if (_dateFilter == _NotificationDateFilterOption.allTime) {
      return notifications;
    }

    final today = _startOfDay(DateTime.now());
    final customRange = _dateFilter == _NotificationDateFilterOption.customRange
        ? _customDateRange
        : null;
    final days = switch (_dateFilter) {
      _NotificationDateFilterOption.last7Days => 7,
      _NotificationDateFilterOption.last10Days => 10,
      _NotificationDateFilterOption.last30Days => 30,
      _NotificationDateFilterOption.last90Days => 90,
      _NotificationDateFilterOption.allTime => 0,
      _NotificationDateFilterOption.customRange => 0,
    };
    if (customRange == null &&
        _dateFilter == _NotificationDateFilterOption.customRange) {
      return notifications;
    }

    final start = customRange == null
        ? _addCalendarDays(today, -(days - 1))
        : _startOfDay(customRange.start);
    final endExclusive = customRange == null
        ? _addCalendarDays(today, 1)
        : _addCalendarDays(_startOfDay(customRange.end), 1);

    return notifications.where((notification) {
      final date = notification.scheduledAt ??
          notification.sentAt ??
          notification.createdAt;
      return !date.isBefore(start) && date.isBefore(endExclusive);
    }).toList(growable: false);
  }

  DateTime _startOfDay(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  DateTime _addCalendarDays(DateTime date, int days) =>
      DateTime(date.year, date.month, date.day + days);

  // ============================================================
  // STATUS DROPDOWN
  // ============================================================

  Widget _statusDropdown(
    AppColorScheme colors,
  ) {
    return SizedBox(
      width: context.w(160),
      child: RdxDropdown<String>(
        value: _statusFilter,
        isDense: true,
        items: const [
          'All Statuses',
          'Sent',
          'Scheduled',
        ],
        labelBuilder: (v) => v,
        onChanged: (value) {
          if (value == null) return;
          setState(() => _statusFilter = value);
        },
      ),
    );
  }

  // ============================================================
  // TABLE (RdxTable — same as Inventory screen)
  // ============================================================

  Widget _buildTable(
    BuildContext context,
    AppColorScheme colors,
    List<NotificationModel> notifications,
  ) {
    if (notifications.isEmpty) {
      return Center(
        child: Text(
          'No notifications found.',
          style: AppTextStyles.bodySecondary(context),
        ),
      );
    }

    return RdxTable(
      showFooter: false,
      columns: [
        RdxTableColumn(title: 'STATUS', minWidth: context.w(130), flex: 1),
        RdxTableColumn(
            title: 'NOTIFICATION TITLE', minWidth: context.w(300), flex: 4),
        RdxTableColumn(title: 'DATE / TIME', minWidth: context.w(150), flex: 2),
        RdxTableColumn(title: 'ACTIONS', minWidth: context.w(90), flex: 1),
      ],
      rows: notifications.map((item) {
        final status = item.scheduled ? 'Scheduled' : 'Sent';
        final statusColor =
            item.scheduled ? AppColors.warning : AppColors.success;
        final date = item.scheduledAt ?? item.sentAt ?? item.createdAt;

        return [
          // STATUS
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: context.w(7),
                height: context.h(7),
                decoration: BoxDecoration(
                  color: statusColor,
                  shape: BoxShape.circle,
                ),
              ),
              SizedBox(width: context.w(8)),
              Flexible(
                child: Text(
                  status,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodySecondary(context)
                      .copyWith(color: colors.textPrimary),
                ),
              ),
            ],
          ),

          // TITLE
          Text(
            item.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.bodySecondary(context)
                .copyWith(color: colors.textPrimary),
          ),

          // DATE / TIME
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _formatDate(date),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.bodySecondary(context)
                    .copyWith(color: colors.textPrimary),
              ),
              SizedBox(height: context.h(3)),
              Text(
                _formatTime(date),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.bodySecondary(context)
                    .copyWith(color: colors.textMuted),
              ),
            ],
          ),

          // ACTIONS
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              RdxTableActionButton(
                icon: Icons.visibility_outlined,
                tooltip: 'View notification',
                onPressed: () {},
              ),
              if (item.scheduled) ...[
                SizedBox(width: context.w(4)),
                RdxTableActionButton(
                  icon: Icons.edit_outlined,
                  tooltip: 'Edit notification',
                  onPressed: () {},
                ),
              ],
            ],
          ),
        ];
      }).toList(),
    );
  }

  // ============================================================
  // FILTERING
  // ============================================================

  List<NotificationModel> _filteredNotifications(
    List<NotificationModel> notifications,
  ) {
    switch (_statusFilter) {
      case 'Sent':
        return notifications
            .where(
              (item) => !item.scheduled,
            )
            .toList();

      case 'Scheduled':
        return notifications
            .where(
              (item) => item.scheduled,
            )
            .toList();

      default:
        return notifications;
    }
  }

  // ============================================================
  // DATE / TIME
  // ============================================================

  String _formatDate(DateTime date) {
    return '${_month(date.month)} '
        '${date.day}, '
        '${date.year}';
  }

  String _formatTime(DateTime date) {
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;

    final minute = date.minute.toString().padLeft(2, '0');

    final period = date.hour >= 12 ? 'PM' : 'AM';

    return '$hour:$minute $period';
  }

  String _month(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    return months[month - 1];
  }
}
