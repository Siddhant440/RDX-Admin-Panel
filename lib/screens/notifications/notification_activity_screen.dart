import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rdx_admin/core/theme/text_styles.dart';
import 'package:rdx_admin/core/utils/responsive_size.dart';
import 'package:rdx_admin/providers/auth_provider.dart';
import 'package:rdx_admin/providers/notification_provider.dart';
import 'package:rdx_admin/widgets/dialogs/notification_details_dialog.dart';
import 'package:rdx_admin/widgets/dialogs/rdx_delete_dialog.dart';
import 'package:rdx_admin/widgets/reusable_widgets/loading_indicator.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_header.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_action_menu_dialog.dart';
import 'package:rdx_admin/widgets/reusable_widgets/stat_card.dart';
import 'package:rdx_admin/widgets/buttons/rdx_action_button.dart';

import '../../core/theme/app_colors.dart';
import '../../models/notification_model.dart';

class NotificationActivityScreen extends ConsumerStatefulWidget {
  const NotificationActivityScreen({super.key});

  @override
  ConsumerState<NotificationActivityScreen> createState() =>
      _NotificationActivityScreenState();
}

class _NotificationActivityScreenState
    extends ConsumerState<NotificationActivityScreen> {
  final ScrollController _boardScrollController = ScrollController();
  final Map<String, ScrollController> _sectionScrollControllers = {};
  final Map<String, ScrollController> _horizontalSectionScrollControllers = {};
  String? _hoveredSectionTitle;
  bool _boardHovered = false;

  @override
  void dispose() {
    _boardScrollController.dispose();
    for (final controller in _sectionScrollControllers.values) {
      controller.dispose();
    }
    for (final controller in _horizontalSectionScrollControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _setSectionHover(String sectionTitle, bool hovered) {
    if (hovered) {
      if (_hoveredSectionTitle != sectionTitle) {
        setState(() => _hoveredSectionTitle = sectionTitle);
      }
    } else if (_hoveredSectionTitle == sectionTitle) {
      setState(() => _hoveredSectionTitle = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = ref.read(notificationProvider);
    final uid = ref.watch(authProvider.select((auth) => auth.user?.uid));
    final state = ref.watch(
      notificationProvider.select(
        (state) => (
          activity: state.activity,
          unreadCount: state.unreadActivityCountFor(uid),
          isLoading: state.isActivityLoading,
          errorMessage: state.activityErrorMessage,
          newOrders: (
            notifications: state.activityForSection('New Orders'),
            hasMore: state.hasMoreActivitySection('New Orders'),
            isLoadingMore: state.isLoadingMoreActivitySection('New Orders'),
          ),
          orderStatus: (
            notifications: state.activityForSection('Order Status'),
            hasMore: state.hasMoreActivitySection('Order Status'),
            isLoadingMore: state.isLoadingMoreActivitySection('Order Status'),
          ),
          payments: (
            notifications: state.activityForSection('Payment'),
            hasMore: state.hasMoreActivitySection('Payment'),
            isLoadingMore: state.isLoadingMoreActivitySection('Payment'),
          ),
          support: (
            notifications: state.activityForSection('Support'),
            hasMore: state.hasMoreActivitySection('Support'),
            isLoadingMore: state.isLoadingMoreActivitySection('Support'),
          ),
        ),
      ),
    );
    final colors = AppColors.of(context);
    final unreadCount = state.unreadCount;
    final sections = [
      _ActivitySection(
        title: 'New Orders',
        color: AppColors.info,
        icon: Icons.fiber_new_rounded,
        emptyText: 'No new orders',
        notifications: state.newOrders.notifications,
      ),
      _ActivitySection(
        title: 'Order Status',
        color: AppColors.warning,
        icon: Icons.local_shipping_outlined,
        emptyText: 'No order status updates',
        notifications: state.orderStatus.notifications,
      ),
      _ActivitySection(
        title: 'Payment',
        color: AppColors.accent,
        icon: Icons.payments_outlined,
        emptyText: 'No payments or refunds',
        notifications: state.payments.notifications,
      ),
      _ActivitySection(
        title: 'Support',
        color: AppColors.success,
        icon: Icons.support_agent_rounded,
        emptyText: 'No support requests',
        notifications: state.support.notifications,
      ),
    ];
    return Scaffold(
      backgroundColor: colors.background,
      body: Column(
        children: [
          RdxHeader(
            title: 'Business activity',
            subtitle: 'A live timeline of customer orders and requests',
            showBackButton: true,
            actions: [
              IconButton(
                key: const ValueKey('activity-delete-all'),
                tooltip: 'Delete all notifications',
                onPressed: state.activity.isNotEmpty ? _confirmDeleteAll : null,
                style: ButtonStyle(
                  foregroundColor: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.disabled)
                        ? colors.textMuted
                        : colors.primary,
                  ),
                ),
                icon: const Icon(Icons.delete_sweep_outlined),
              ),
              IconButton(
                key: const ValueKey('activity-mark-all-read'),
                tooltip: 'Mark all notifications as read',
                onPressed: unreadCount > 0 && uid != null
                    ? () =>
                        ref.read(notificationProvider).markAllActivityRead(uid)
                    : null,
                style: ButtonStyle(
                  foregroundColor: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.disabled)
                        ? colors.textMuted
                        : colors.primary,
                  ),
                ),
                icon: const Icon(Icons.done_all),
              ),
            ],
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    Responsive.pageHorizontal(context),
                    context.h(8),
                    Responsive.pageHorizontal(context),
                    context.h(12),
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isNarrow = constraints.maxWidth < 600;
                      final spacing = isNarrow ? context.w(6) : context.w(16);
                      final minHeight =
                          isNarrow ? context.h(62) : context.h(72);
                      return Row(
                        children: [
                          Expanded(
                            child: StatCard(
                              label: 'Total Notifications',
                              value: '${state.activity.length}',
                              icon: Icons.notifications_active_outlined,
                              accentColor: AppColors.info,
                              minHeight: minHeight,
                            ),
                          ),
                          SizedBox(width: spacing),
                          Expanded(
                            child: StatCard(
                              label: 'Unread Notifications',
                              value: '$unreadCount',
                              icon: Icons.mark_email_unread_rounded,
                              minHeight: minHeight,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                if (state.errorMessage != null)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      Responsive.pageHorizontal(context),
                      context.h(10),
                      Responsive.pageHorizontal(context),
                      0,
                    ),
                    child: _ActivityError(
                      onRetry: () =>
                          ref.read(notificationProvider).refreshAdminActivity(),
                    ),
                  ),
                SizedBox(height: context.h(10)),
                Expanded(
                  child: state.isLoading && state.activity.isEmpty
                      ? const LoadingIndicator()
                      : _buildActivityBoard(context, sections, uid, provider),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openNotification(
    NotificationModel notification,
    String? uid,
    bool isRead,
  ) async {
    if (!isRead && uid != null) {
      await ref
          .read(notificationProvider)
          .markActivityRead(notification.id, uid);
    }
    if (!mounted) return;
    await openNotificationDestination(context, notification);
  }

  void _showNotificationActions(
    BuildContext buttonContext,
    NotificationModel notification,
  ) {
    final renderObject = buttonContext.findRenderObject();
    final position = renderObject is RenderBox
        ? renderObject.localToGlobal(Offset.zero)
        : null;

    showGeneralDialog<void>(
      context: buttonContext,
      barrierDismissible: true,
      barrierLabel: 'Notification actions',
      barrierColor: Colors.transparent,
      pageBuilder: (context, animation, secondaryAnimation) =>
          RdxActionMenuDialog(
        position: position,
        items: [
          RdxActionMenuItem(
            icon: Icons.delete_outline,
            title: 'Delete',
            iconColor: AppColors.of(context).danger,
            textColor: AppColors.of(context).danger,
            onTap: () => unawaited(
              ref.read(notificationProvider).deleteAdminActivity(
                notificationIds: [notification.id],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showSectionActions(
    BuildContext buttonContext,
    _ActivitySection section,
  ) {
    final renderObject = buttonContext.findRenderObject();
    final position = renderObject is RenderBox
        ? renderObject.localToGlobal(Offset.zero)
        : null;

    showGeneralDialog<void>(
      context: buttonContext,
      barrierDismissible: true,
      barrierLabel: 'Activity section actions',
      barrierColor: Colors.transparent,
      pageBuilder: (context, animation, secondaryAnimation) =>
          RdxActionMenuDialog(
        position: position,
        items: [
          RdxActionMenuItem(
            icon: Icons.delete_outline,
            title: 'Delete',
            iconColor: AppColors.of(context).danger,
            textColor: AppColors.of(context).danger,
            onTap: () => unawaited(_confirmDeleteSection(section)),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteSection(_ActivitySection section) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => RdxDeleteDialog(
        title: 'Clear ${section.title} notifications',
        itemName: '${section.title} notifications',
        warningMessage:
            'Do you want to clear all the notifications of "${section.title}"?',
        deleteButtonLabel: 'Clear all',
      ),
    );
    if (shouldDelete != true || !mounted) return;

    await ref.read(notificationProvider).deleteAdminActivity(
          notificationIds:
              section.notifications.map((notification) => notification.id),
          sectionTitle: section.title,
        );
  }

  Future<void> _confirmDeleteAll() async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => const RdxDeleteDialog(
        title: 'Delete all notifications',
        itemName: 'All business activity notifications',
        warningMessage: 'Do you want to delete all the notifications?',
        deleteButtonLabel: 'Delete all',
      ),
    );
    if (shouldDelete != true || !mounted) return;

    await ref.read(notificationProvider).deleteAdminActivity();
  }

  Widget _buildActivityBoard(
    BuildContext context,
    List<_ActivitySection> sections,
    String? uid,
    NotificationProvider provider,
  ) {
    Future<void> onRefresh() =>
        ref.read(notificationProvider).refreshAdminActivity();

    Future<void> onOpen(NotificationModel notification, bool isRead) =>
        _openNotification(notification, uid, isRead);

    void onNotificationMore(
      BuildContext buttonContext,
      NotificationModel notification,
    ) =>
        _showNotificationActions(buttonContext, notification);

    void onSectionMore(
      BuildContext buttonContext,
      _ActivitySection section,
    ) =>
        _showSectionActions(buttonContext, section);

    return LayoutBuilder(
      builder: (context, constraints) {
        final pagePad = Responsive.pageHorizontal(context);
        if (constraints.maxWidth < 900) {
          final sectionWidth = (constraints.maxWidth - pagePad * 2)
              .clamp(0.0, context.w(360))
              .toDouble();
          final cardWidth = (sectionWidth - context.w(18))
              .clamp(0.0, context.w(360))
              .toDouble();

          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: onRefresh,
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                pagePad,
                context.h(2),
                pagePad,
                context.h(24),
              ),
              itemCount: sections.length,
              separatorBuilder: (_, __) => SizedBox(height: context.h(12)),
              itemBuilder: (context, index) => SizedBox(
                width: sectionWidth,
                child: _ActivitySectionPanel(
                  section: sections[index],
                  uid: uid,
                  onOpen: onOpen,
                  onNotificationMore: onNotificationMore,
                  onMore: onSectionMore,
                  onRefresh: onRefresh,
                  cardWidth: cardWidth,
                  listController:
                      _horizontalSectionScrollControllers.putIfAbsent(
                    sections[index].title,
                    ScrollController.new,
                  ),
                  listHovered: _hoveredSectionTitle == sections[index].title,
                  onListHover: (hovered) => _setSectionHover(
                    sections[index].title,
                    hovered,
                  ),
                  horizontalCards: true,
                  scrollable: false,
                  hasMore:
                      provider.hasMoreActivitySection(sections[index].title),
                  isLoadingMore: provider.isLoadingMoreActivitySection(
                    sections[index].title,
                  ),
                  onLoadMore: () => provider.loadMoreActivitySection(
                    sections[index].title,
                  ),
                ),
              ),
            ),
          );
        }

        final gap = context.w(12).clamp(8.0, 16.0);
        final availableWidth = constraints.maxWidth - pagePad * 2;
        final minColumnWidth = context.w(200).clamp(180.0, 240.0);
        final equalColumnWidth =
            (availableWidth - gap * (sections.length - 1)) / sections.length;
        final columnWidth = equalColumnWidth >= minColumnWidth
            ? equalColumnWidth
            : minColumnWidth;

        final showBoardScrollbar =
            _boardHovered && _hoveredSectionTitle == null;
        final boardTheme = Theme.of(context).copyWith(
          scrollbarTheme: ScrollbarThemeData(
            thickness: WidgetStatePropertyAll(
              showBoardScrollbar ? 6.0 : 0.0,
            ),
            radius: const Radius.circular(8),
            thumbVisibility: WidgetStatePropertyAll(showBoardScrollbar),
            trackVisibility: const WidgetStatePropertyAll(false),
            thumbColor: WidgetStatePropertyAll(
              AppColors.of(context).textMuted.withValues(alpha: 0.35),
            ),
            trackColor: const WidgetStatePropertyAll(Colors.transparent),
          ),
        );

        return Theme(
          data: boardTheme,
          child: MouseRegion(
            onEnter: (_) {
              if (!_boardHovered) setState(() => _boardHovered = true);
            },
            onExit: (_) {
              if (_boardHovered || _hoveredSectionTitle != null) {
                setState(() {
                  _boardHovered = false;
                  _hoveredSectionTitle = null;
                });
              }
            },
            child: Listener(
              onPointerSignal: (signal) {
                if (signal is! PointerScrollEvent) return;
                if (_hoveredSectionTitle != null) return;
                if (!_boardScrollController.hasClients) return;

                final position = _boardScrollController.position;
                final delta = signal.scrollDelta.dy != 0
                    ? signal.scrollDelta.dy
                    : signal.scrollDelta.dx;
                final next = (position.pixels + delta)
                    .clamp(position.minScrollExtent, position.maxScrollExtent);
                if (next != position.pixels) {
                  _boardScrollController.jumpTo(next);
                }
              },
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: pagePad),
                child: Scrollbar(
                  controller: _boardScrollController,
                  thumbVisibility: showBoardScrollbar,
                  trackVisibility: false,
                  thickness: showBoardScrollbar ? 6 : 0,
                  child: SingleChildScrollView(
                    controller: _boardScrollController,
                    scrollDirection: Axis.horizontal,
                    primary: false,
                    child: SizedBox(
                      width: columnWidth * sections.length +
                          gap * (sections.length - 1),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (var index = 0;
                              index < sections.length;
                              index++) ...[
                            SizedBox(
                              width: columnWidth,
                              child: _ActivitySectionPanel(
                                section: sections[index],
                                uid: uid,
                                onOpen: onOpen,
                                onNotificationMore: onNotificationMore,
                                onMore: onSectionMore,
                                onRefresh: onRefresh,
                                maxHeight: constraints.maxHeight,
                                listController:
                                    _sectionScrollControllers.putIfAbsent(
                                  sections[index].title,
                                  ScrollController.new,
                                ),
                                listHovered: _hoveredSectionTitle ==
                                    sections[index].title,
                                onListHover: (hovered) => _setSectionHover(
                                  sections[index].title,
                                  hovered,
                                ),
                                scrollable: true,
                                hasMore: provider.hasMoreActivitySection(
                                  sections[index].title,
                                ),
                                isLoadingMore:
                                    provider.isLoadingMoreActivitySection(
                                  sections[index].title,
                                ),
                                onLoadMore: () =>
                                    provider.loadMoreActivitySection(
                                  sections[index].title,
                                ),
                              ),
                            ),
                            if (index < sections.length - 1)
                              SizedBox(width: gap),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ActivitySection {
  const _ActivitySection({
    required this.title,
    required this.color,
    required this.icon,
    required this.emptyText,
    required this.notifications,
  });

  final String title;
  final Color color;
  final IconData icon;
  final String emptyText;
  final List<NotificationModel> notifications;
}

class _ActivitySectionPanel extends StatelessWidget {
  const _ActivitySectionPanel({
    required this.section,
    required this.uid,
    required this.onOpen,
    required this.onNotificationMore,
    required this.onMore,
    required this.onRefresh,
    this.maxHeight,
    this.cardWidth,
    required this.listController,
    this.listHovered = false,
    this.onListHover,
    this.horizontalCards = false,
    required this.scrollable,
    this.hasMore = false,
    this.isLoadingMore = false,
    this.onLoadMore,
  });

  final _ActivitySection section;
  final String? uid;
  final Future<void> Function(NotificationModel, bool) onOpen;
  final void Function(BuildContext, NotificationModel) onNotificationMore;
  final void Function(BuildContext, _ActivitySection) onMore;
  final Future<void> Function() onRefresh;
  final double? maxHeight;
  final double? cardWidth;
  final ScrollController listController;
  final bool listHovered;
  final ValueChanged<bool>? onListHover;
  final bool horizontalCards;
  final bool scrollable;
  final bool hasMore;
  final bool isLoadingMore;
  final VoidCallback? onLoadMore;

  Widget _notificationCard(NotificationModel notification) {
    final isRead = uid == null || notification.isReadBy(uid!);
    return NotificationActivityCard(
      notification: notification,
      isRead: isRead,
      onTap: () => onOpen(notification, isRead),
      onMore: (buttonContext) =>
          onNotificationMore(buttonContext, notification),
    );
  }

  Widget _buildHorizontalCards(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: EdgeInsets.all(context.h(8)),
      child: section.notifications.isEmpty
          ? SizedBox(
              width: cardWidth,
              child: _ActivitySectionEmpty(section: section),
            )
          : MouseRegion(
              onEnter: (_) => onListHover?.call(true),
              onExit: (_) => onListHover?.call(false),
              child: Listener(
                onPointerSignal: (signal) {
                  if (signal is! PointerScrollEvent ||
                      !listController.hasClients) {
                    return;
                  }

                  final position = listController.position;
                  final delta = signal.scrollDelta.dx != 0
                      ? signal.scrollDelta.dx
                      : signal.scrollDelta.dy;
                  final next = (position.pixels + delta)
                      .clamp(position.minScrollExtent, position.maxScrollExtent)
                      .toDouble();
                  if (next != position.pixels) listController.jumpTo(next);
                },
                child: ScrollConfiguration(
                  behavior: const _ActivityHorizontalScrollBehavior(),
                  child: Theme(
                    data: Theme.of(context).copyWith(
                      scrollbarTheme: ScrollbarThemeData(
                        thickness: WidgetStatePropertyAll(
                          listHovered ? 6.0 : 0.0,
                        ),
                        radius: const Radius.circular(8),
                        thumbVisibility: WidgetStatePropertyAll(listHovered),
                        trackVisibility: const WidgetStatePropertyAll(false),
                        thumbColor: WidgetStatePropertyAll(
                          colors.textMuted.withValues(alpha: 0.65),
                        ),
                        trackColor:
                            const WidgetStatePropertyAll(Colors.transparent),
                      ),
                    ),
                    child: Scrollbar(
                      key: ValueKey(
                        'activity-horizontal-scrollbar-${section.title}',
                      ),
                      controller: listController,
                      thumbVisibility: listHovered,
                      trackVisibility: false,
                      thickness: listHovered ? 6 : 0,
                      radius: const Radius.circular(8),
                      child: NotificationListener<ScrollNotification>(
                        onNotification: (notification) {
                          if (notification.metrics.axis == Axis.horizontal &&
                              notification.metrics.extentAfter < 120 &&
                              hasMore &&
                              !isLoadingMore) {
                            onLoadMore?.call();
                          }
                          return false;
                        },
                        child: SingleChildScrollView(
                          key: ValueKey(
                            'activity-horizontal-list-${section.title}',
                          ),
                          controller: listController,
                          primary: false,
                          scrollDirection: Axis.horizontal,
                          child: Padding(
                            padding: EdgeInsets.only(bottom: context.h(14)),
                            child: IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  for (var index = 0;
                                      index < section.notifications.length;
                                      index++)
                                    Padding(
                                      padding: EdgeInsets.only(
                                        right: index ==
                                                section.notifications.length - 1
                                            ? 0
                                            : context.w(12),
                                      ),
                                      child: SizedBox(
                                        width: cardWidth,
                                        child: _notificationCard(
                                          section.notifications[index],
                                        ),
                                      ),
                                    ),
                                  if (hasMore || isLoadingMore)
                                    SizedBox(
                                      width: cardWidth,
                                      child: isLoadingMore
                                          ? const Center(
                                              child: SizedBox(
                                                width: 20,
                                                height: 20,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                ),
                                              ),
                                            )
                                          : const SizedBox.shrink(),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final panel = Container(
      key: ValueKey('activity-section-${section.title}'),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(context.h(12)),
        border: Border.all(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: context.w(12),
              vertical: context.h(10),
            ),
            color: section.color.withValues(alpha: 0.1),
            child: Row(
              children: [
                Icon(section.icon, color: section.color, size: context.h(18)),
                SizedBox(width: context.w(8)),
                Expanded(
                  child: Text(
                    section.title,
                    style: AppTextStyles.bodySemi(context)
                        .copyWith(color: section.color),
                  ),
                ),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: context.w(8),
                    vertical: context.h(3),
                  ),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(context.h(14)),
                  ),
                  child: Text(
                    '${section.notifications.length}',
                    style: AppTextStyles.bodySmallSemi(context)
                        .copyWith(color: section.color),
                  ),
                ),
                if (section.notifications.isNotEmpty)
                  Builder(
                    builder: (buttonContext) => IconButton(
                      key: ValueKey(
                        'activity-section-more-${section.title}',
                      ),
                      tooltip: 'More ${section.title} actions',
                      visualDensity: VisualDensity.compact,
                      style: IconButton.styleFrom(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      constraints: BoxConstraints.tightFor(
                        width: context.h(18),
                        height: context.h(18),
                      ),
                      padding: EdgeInsets.zero,
                      onPressed: () => onMore(buttonContext, section),
                      icon: Icon(
                        Icons.more_vert,
                        color: section.color,
                        size: context.h(14),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (scrollable && section.notifications.isEmpty)
            Padding(
              padding: EdgeInsets.all(context.h(8)),
              child: _ActivitySectionEmpty(section: section),
            )
          else if (scrollable)
            Flexible(
              fit: FlexFit.loose,
              child: MouseRegion(
                onEnter: (_) => onListHover?.call(true),
                onExit: (_) => onListHover?.call(false),
                child: Theme(
                  data: Theme.of(context).copyWith(
                    scrollbarTheme: ScrollbarThemeData(
                      thickness: WidgetStatePropertyAll(
                        listHovered ? 6.0 : 0.0,
                      ),
                      radius: const Radius.circular(8),
                      thumbVisibility: WidgetStatePropertyAll(listHovered),
                      trackVisibility: const WidgetStatePropertyAll(false),
                      thumbColor: WidgetStatePropertyAll(
                        colors.textMuted.withValues(alpha: 0.35),
                      ),
                      trackColor:
                          const WidgetStatePropertyAll(Colors.transparent),
                    ),
                  ),
                  child: Scrollbar(
                    controller: listController,
                    thumbVisibility: listHovered,
                    trackVisibility: false,
                    thickness: listHovered ? 6 : 0,
                    radius: const Radius.circular(8),
                    child: RefreshIndicator(
                      color: AppColors.primary,
                      onRefresh: onRefresh,
                      child: NotificationListener<ScrollNotification>(
                        onNotification: (notification) {
                          if (notification.metrics.axis == Axis.vertical &&
                              notification.metrics.extentAfter < 120 &&
                              hasMore &&
                              !isLoadingMore) {
                            onLoadMore?.call();
                          }
                          return false;
                        },
                        child: ListView.separated(
                          key: ValueKey('activity-list-${section.title}'),
                          controller: listController,
                          primary: false,
                          shrinkWrap: true,
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.all(context.h(8)),
                          itemCount: section.notifications.length +
                              (hasMore || isLoadingMore ? 1 : 0),
                          separatorBuilder: (_, __) =>
                              SizedBox(height: context.h(8)),
                          itemBuilder: (context, index) {
                            if (index >= section.notifications.length) {
                              return SizedBox(
                                height: context.h(36),
                                child: isLoadingMore
                                    ? const Center(
                                        child: SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        ),
                                      )
                                    : const SizedBox.shrink(),
                              );
                            }
                            return _notificationCard(
                              section.notifications[index],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            )
          else if (horizontalCards)
            _buildHorizontalCards(context)
          else
            const SizedBox.shrink(),
        ],
      ),
    );

    if (scrollable && maxHeight != null && maxHeight!.isFinite) {
      return ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight!),
        child: panel,
      );
    }
    return panel;
  }
}

class _ActivitySectionEmpty extends StatelessWidget {
  const _ActivitySectionEmpty({required this.section});

  final _ActivitySection section;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      constraints: BoxConstraints(
        minHeight:
            context.h(MediaQuery.sizeOf(context).width < 480 ? 156 : 133),
      ),
      padding: EdgeInsets.all(context.h(12)),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(section.icon, color: colors.textMuted, size: context.h(22)),
          SizedBox(height: context.h(6)),
          Text(
            section.emptyText,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySmall(context)
                .copyWith(color: colors.textMuted),
          ),
        ],
      ),
    );
  }
}

class _ActivityHorizontalScrollBehavior extends MaterialScrollBehavior {
  const _ActivityHorizontalScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        ...super.dragDevices,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
      };
}

class NotificationActivityCard extends StatelessWidget {
  const NotificationActivityCard({
    required this.notification,
    required this.isRead,
    required this.onTap,
    this.onMore,
    super.key,
  });

  final NotificationModel notification;
  final bool isRead;
  final VoidCallback onTap;
  final ValueChanged<BuildContext>? onMore;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isNarrow = MediaQuery.sizeOf(context).width < 480;
    final displayMessage = _messageWithoutEmbeddedTotal;

    return Material(
      color:
          isRead ? colors.surface : AppColors.primary.withValues(alpha: 0.035),
      borderRadius: BorderRadius.circular(context.h(14)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(context.h(14)),
        child: Container(
          padding: EdgeInsets.all(isNarrow ? context.h(13) : context.h(16)),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(context.h(14)),
            border: Border.all(
              color: isRead
                  ? colors.border
                  : AppColors.primary.withValues(alpha: 0.3),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: context.h(42),
                height: context.h(42),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(context.h(12)),
                ),
                alignment: Alignment.center,
                child: Icon(
                  notificationCategoryIcon(notification.category),
                  color: AppColors.primary,
                  size: context.h(20),
                ),
              ),
              SizedBox(width: context.w(12)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _formatDateTime(notification.createdAt),
                            style: AppTextStyles.bodySmallSemi(context)
                                .copyWith(color: colors.textMuted),
                          ),
                        ),
                        if (onMore != null)
                          Builder(
                            builder: (buttonContext) => IconButton(
                              key: ValueKey(
                                'activity-notification-more-${notification.id}',
                              ),
                              tooltip: 'More notification actions',
                              visualDensity: VisualDensity.compact,
                              style: IconButton.styleFrom(
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              constraints: BoxConstraints.tightFor(
                                width: context.h(18),
                                height: context.h(18),
                              ),
                              padding: EdgeInsets.zero,
                              onPressed: () => onMore!(buttonContext),
                              icon: Icon(
                                Icons.more_vert,
                                color: colors.textMuted,
                                size: context.h(14),
                              ),
                            ),
                          ),
                      ],
                    ),
                    SizedBox(height: context.h(5)),
                    Text(
                      notification.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyLargeSemi(context)
                          .copyWith(color: colors.textPrimary),
                    ),
                    SizedBox(height: context.h(5)),
                    Text(
                      displayMessage,
                      maxLines: isNarrow ? 3 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.body(context)
                          .copyWith(color: colors.textSecondary),
                    ),
                  ],
                ),
              ),
              if (!isRead) ...[
                SizedBox(width: context.w(8)),
                Tooltip(
                  message: 'Unread message',
                  child: Semantics(
                    label: 'Unread message',
                    child: SizedBox(
                      width: context.h(18),
                      height: context.h(18),
                      child: Center(
                        child: Container(
                          key: const ValueKey('unread-activity-indicator'),
                          width: context.h(8),
                          height: context.h(8),
                          decoration: const BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String get _messageWithoutEmbeddedTotal => notification.message
      .replaceFirst(_embeddedTotal, '')
      .replaceAll(RegExp(r'\s+\.'), '.')
      .trim();

  static final _embeddedTotal = RegExp(
    r'\s*Total:\s*Rs\.?\s*([\d,]+(?:\.\d{1,2})?)\.?',
    caseSensitive: false,
  );

  static String _formatDateTime(DateTime date) {
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour >= 12 ? 'PM' : 'AM';
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year} '
        '$hour:$minute $period';
  }
}

class _ActivityError extends StatelessWidget {
  const _ActivityError({
    required this.onRetry,
  });

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: context.w(12),
        vertical: context.h(8),
      ),
      decoration: BoxDecoration(
        color: colors.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(context.h(9)),
        border: Border.all(color: colors.danger.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          const Spacer(),
          RdxActionButton(
            label: 'Retry',
            onPressed: onRetry,
            isPrimary: true,
          ),
        ],
      ),
    );
  }
}
