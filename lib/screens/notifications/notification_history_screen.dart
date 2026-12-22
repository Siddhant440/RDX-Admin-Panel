import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rdx_admin/core/theme/text_styles.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_header.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/responsive_size.dart';
import '../../models/notification_model.dart';
import '../../providers/notification_provider.dart';
import '../../widgets/reusable_widgets/loading_indicator.dart';
import '../../widgets/reusable_widgets/rdx_dropdown.dart';
import '../../widgets/reusable_widgets/rdx_date_range_selector.dart';
import 'notification_card_tile.dart';
import 'notification_resend_screen.dart';

enum _NotificationDateFilterOption {
  allTime,
  last7Days,
  last30Days,
  last90Days,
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
  _NotificationDateFilterOption _dateFilter =
      _NotificationDateFilterOption.allTime;
  DateTime? _selectedStartDate;
  DateTime? _selectedEndDate;

  @override
  void initState() {
    super.initState();

    Future.microtask(
      () => ref.read(notificationProvider).loadHistory(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = ref.read(notificationProvider);
    final state = ref.watch(
      notificationProvider.select(
        (state) => (
          history: state.paginatedHistory,
          isLoading: state.isHistoryLoading,
          hasMore: state.historyHasMore,
          isLoadingMore: state.isHistoryLoadingMore,
        ),
      ),
    );
    final colors = AppColors.of(context);

    final sentNotifications =
        state.history.where(_isSent).toList(growable: false);
    final filteredNotifications = _dateFilteredNotifications(
      sentNotifications,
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
            child: state.isLoading && state.history.isEmpty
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
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildFilters(isMobile),
                            SizedBox(
                              height: isMobile ? context.h(14) : context.h(18),
                            ),
                            Expanded(
                              child: _buildCards(
                                context,
                                filteredNotifications,
                                provider,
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
                                '${sentNotifications.length} loaded notifications',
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

  Widget _buildFilters(bool isMobile) {
    if (!isMobile) {
      return Row(
        children: [
          _dateFilterDropdown(width: context.w(210)),
          SizedBox(width: context.w(8)),
          SizedBox(
            width: context.w(280),
            child: _dateRangeSelector(),
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(
          flex: 5,
          child: _dateFilterDropdown(),
        ),
        SizedBox(width: context.w(8)),
        Expanded(
          flex: 8,
          child: _dateRangeSelector(),
        ),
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
        items: const [
          _NotificationDateFilterOption.allTime,
          _NotificationDateFilterOption.last7Days,
          _NotificationDateFilterOption.last30Days,
          _NotificationDateFilterOption.last90Days,
        ],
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
    return switch (option) {
      _NotificationDateFilterOption.allTime => 'All Time',
      _NotificationDateFilterOption.last7Days => 'Last 7 Days',
      _NotificationDateFilterOption.last30Days => 'Last 30 Days',
      _NotificationDateFilterOption.last90Days => 'Last 90 Days',
    };
  }

  void _selectDateFilter(_NotificationDateFilterOption option) {
    setState(() {
      _dateFilter = option;
      _selectedStartDate = null;
      _selectedEndDate = null;
    });
  }

  Widget _dateRangeSelector() {
    return RdxDateRangeSelector(
      keyPrefix: 'notification-history',
      startDate: _selectedStartDate,
      endDate: _selectedEndDate,
      onStartDateChanged: (date) async {
        setState(() {
          _selectedStartDate = date;
          if (_selectedEndDate != null && _selectedEndDate!.isBefore(date)) {
            _selectedEndDate = null;
          }
          _dateFilter = _NotificationDateFilterOption.allTime;
        });
      },
      onEndDateChanged: (date) async {
        setState(() => _selectedEndDate = date);
      },
      onClearStartDate: () async {
        setState(() {
          _selectedStartDate = null;
          _selectedEndDate = null;
          _dateFilter = _NotificationDateFilterOption.allTime;
        });
      },
      onClearEndDate: () async {
        setState(() => _selectedEndDate = null);
      },
    );
  }

  List<NotificationModel> _dateFilteredNotifications(
    List<NotificationModel> notifications,
  ) {
    if (_selectedStartDate == null &&
        _dateFilter == _NotificationDateFilterOption.allTime) {
      return notifications;
    }

    final today = _startOfDay(DateTime.now());
    final days = switch (_dateFilter) {
      _NotificationDateFilterOption.last7Days => 7,
      _NotificationDateFilterOption.last30Days => 30,
      _NotificationDateFilterOption.last90Days => 90,
      _NotificationDateFilterOption.allTime => 0,
    };

    final start = _selectedStartDate == null
        ? _addCalendarDays(today, -(days - 1))
        : _startOfDay(_selectedStartDate!);
    final end = _selectedEndDate ??
        (_selectedStartDate == null ? today : _selectedStartDate!);
    final endExclusive = _addCalendarDays(end, 1);

    return notifications.where((notification) {
      final date = _notificationDate(notification);
      return !date.isBefore(start) && date.isBefore(endExclusive);
    }).toList(growable: false);
  }

  DateTime _notificationDate(NotificationModel notification) {
    if (_isSent(notification)) {
      return notification.sentAt ??
          notification.scheduledAt ??
          notification.createdAt;
    }
    return notification.scheduledAt ?? notification.createdAt;
  }

  bool _isSent(NotificationModel notification) =>
      notification.sentAt != null ||
      notification.deliveryStatus == 'sent' ||
      (!notification.scheduled &&
          notification.deliveryStatus != 'failed' &&
          notification.deliveryStatus != 'sending');

  DateTime _startOfDay(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  DateTime _addCalendarDays(DateTime date, int days) =>
      DateTime(date.year, date.month, date.day + days);

  // ============================================================
  // HISTORY CARDS
  // ============================================================

  Widget _buildCards(
    BuildContext context,
    List<NotificationModel> notifications,
    NotificationProvider provider,
  ) {
    if (notifications.isEmpty && !provider.historyHasMore) {
      return Center(
        child: Text(
          'No notifications found.',
          style: AppTextStyles.bodySecondary(context),
        ),
      );
    }

    final visibleCardCount = notifications.isEmpty ? 1 : notifications.length;
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.metrics.axis == Axis.vertical &&
            notification.metrics.extentAfter < 180 &&
            provider.historyHasMore &&
            !provider.isHistoryLoading &&
            !provider.isHistoryLoadingMore) {
          provider.loadMoreHistory();
        }
        return false;
      },
      child: ListView.separated(
        padding: EdgeInsets.only(bottom: context.h(8)),
        itemCount: visibleCardCount + (provider.isHistoryLoadingMore ? 1 : 0),
        separatorBuilder: (_, __) => SizedBox(height: context.h(12)),
        itemBuilder: (context, index) {
          if (provider.isHistoryLoadingMore && index == visibleCardCount) {
            return Padding(
              padding: EdgeInsets.symmetric(vertical: context.h(12)),
              child: const Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            );
          }

          if (notifications.isEmpty) {
            return Padding(
              padding: EdgeInsets.symmetric(vertical: context.h(48)),
              child: Center(
                child: Text(
                  'No notifications found.',
                  style: AppTextStyles.bodySecondary(context),
                ),
              ),
            );
          }

          final notification = notifications[index];
          return NotificationCardTile(
            notification: notification,
            keyPrefix: 'history-notification',
            showStatus: true,
            onTap: () => _openNotification(notification),
          );
        },
      ),
    );
  }

  void _openNotification(NotificationModel notification) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NotificationResendScreen(notification: notification),
      ),
    );
  }
}
