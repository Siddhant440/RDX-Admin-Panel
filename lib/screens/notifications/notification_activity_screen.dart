import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rdx_admin/core/theme/text_styles.dart';
import 'package:rdx_admin/core/utils/responsive_size.dart';
import 'package:rdx_admin/providers/auth_provider.dart';
import 'package:rdx_admin/providers/notification_provider.dart';
import 'package:rdx_admin/widgets/dialogs/notification_details_dialog.dart';
import 'package:rdx_admin/widgets/reusable_widgets/loading_indicator.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_header.dart';
import 'package:rdx_admin/widgets/reusable_widgets/stat_card.dart';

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
    final provider = ref.watch(notificationProvider);
    final uid = ref.watch(authProvider).user?.uid;
    final colors = AppColors.of(context);
    final unreadCount = provider.unreadActivityCountFor(uid);
    final sections = [
      _ActivitySection(
        title: 'New Orders',
        color: AppColors.info,
        icon: Icons.fiber_new_rounded,
        emptyText: 'No new orders',
        notifications: provider.activity.where(_isNewOrder).toList(),
      ),
      _ActivitySection(
        title: 'Order Status',
        color: AppColors.warning,
        icon: Icons.local_shipping_outlined,
        emptyText: 'No order status updates',
        notifications: provider.activity
            .where((item) => item.category == 'order' && !_isNewOrder(item))
            .toList(),
      ),
      _ActivitySection(
        title: 'Payment',
        color: AppColors.accent,
        icon: Icons.payments_outlined,
        emptyText: 'No payments or refunds',
        notifications: provider.activity
            .where(
              (item) => item.category == 'payment' || item.category == 'refund',
            )
            .toList(),
      ),
      _ActivitySection(
        title: 'Support',
        color: AppColors.success,
        icon: Icons.support_agent_rounded,
        emptyText: 'No support requests',
        notifications: provider.activity
            .where((item) => item.category == 'support')
            .toList(),
      ),
    ];
    final width = MediaQuery.sizeOf(context).width;

    return Scaffold(
      backgroundColor: colors.background,
      body: Column(
        children: [
          RdxHeader(
            title: 'Business activity',
            subtitle: 'A live timeline of customer orders and requests',
            showBackButton: true,
            actions: [
              if (unreadCount > 0 && uid != null)
                TextButton.icon(
                  onPressed: () =>
                      ref.read(notificationProvider).markAllActivityRead(uid),
                  icon: const Icon(Icons.done_all),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    textStyle: AppTextStyles.bodySemi(context),
                  ),
                  label: Text(width < 420 ? 'Read all' : 'Mark all read'),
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
                              value: '${provider.activity.length}',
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
                if (provider.activityErrorMessage != null)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      Responsive.pageHorizontal(context),
                      context.h(10),
                      Responsive.pageHorizontal(context),
                      0,
                    ),
                    child: _ActivityError(
                      message: provider.activityErrorMessage!,
                      onRetry: () =>
                          ref.read(notificationProvider).refreshAdminActivity(),
                    ),
                  ),
                SizedBox(height: context.h(10)),
                Expanded(
                  child: provider.isActivityLoading && provider.activity.isEmpty
                      ? const LoadingIndicator()
                      : _buildActivityBoard(context, sections, uid),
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

  bool _isNewOrder(NotificationModel notification) {
    if (notification.category != 'order') return false;
    final title = notification.title.toLowerCase();
    final message = notification.message.toLowerCase();
    return title.contains('new app order') ||
        title.contains('new order') ||
        title.contains('order placed') ||
        title.contains('order received') ||
        message.contains('placed order');
  }

  Widget _buildActivityBoard(
    BuildContext context,
    List<_ActivitySection> sections,
    String? uid,
  ) {
    Future<void> onRefresh() =>
        ref.read(notificationProvider).refreshAdminActivity();

    Future<void> onOpen(NotificationModel notification, bool isRead) =>
        _openNotification(notification, uid, isRead);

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
                  onRefresh: onRefresh,
                  cardWidth: cardWidth,
                  listController:
                      _horizontalSectionScrollControllers.putIfAbsent(
                    sections[index].title,
                    ScrollController.new,
                  ),
                  listHovered:
                      _hoveredSectionTitle == sections[index].title,
                  onListHover: (hovered) => _setSectionHover(
                    sections[index].title,
                    hovered,
                  ),
                  horizontalCards: true,
                  scrollable: false,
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
    required this.onRefresh,
    this.maxHeight,
    this.cardWidth,
    required this.listController,
    this.listHovered = false,
    this.onListHover,
    this.horizontalCards = false,
    required this.scrollable,
  });

  final _ActivitySection section;
  final String? uid;
  final Future<void> Function(NotificationModel, bool) onOpen;
  final Future<void> Function() onRefresh;
  final double? maxHeight;
  final double? cardWidth;
  final ScrollController listController;
  final bool listHovered;
  final ValueChanged<bool>? onListHover;
  final bool horizontalCards;
  final bool scrollable;

  Widget _notificationCard(NotificationModel notification) {
    final isRead = uid == null || notification.isReadBy(uid!);
    return NotificationActivityCard(
      notification: notification,
      isRead: isRead,
      onTap: () => onOpen(notification, isRead),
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
                      child: ListView.separated(
                        key: ValueKey('activity-list-${section.title}'),
                        controller: listController,
                        primary: false,
                        shrinkWrap: true,
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.all(context.h(8)),
                        itemCount: section.notifications.length,
                        separatorBuilder: (_, __) =>
                            SizedBox(height: context.h(8)),
                        itemBuilder: (context, index) =>
                            _notificationCard(section.notifications[index]),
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
    super.key,
  });

  final NotificationModel notification;
  final bool isRead;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isNarrow = MediaQuery.sizeOf(context).width < 480;
    final orderTotal = _orderTotal;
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
                    Text(
                      _formatDateTime(notification.createdAt),
                      style: AppTextStyles.caption(context)
                          .copyWith(color: colors.textMuted),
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
                    if (orderTotal != null) ...[
                      SizedBox(height: context.h(8)),
                      Wrap(
                        spacing: context.w(14),
                        runSpacing: context.h(4),
                        children: [
                          _Metadata(
                            icon: Icons.payments_outlined,
                            text: 'Total: Rs. ${orderTotal.toStringAsFixed(2)}',
                          ),
                        ],
                      ),
                    ],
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

  double? get _orderTotal {
    if (notification.orderTotal != null) return notification.orderTotal;
    if (notification.category != 'order' &&
        notification.category != 'payment' &&
        notification.category != 'refund') {
      return null;
    }

    final match = _embeddedTotal.firstMatch(notification.message);
    if (match == null) return null;
    final amount = match.group(1)!.replaceAll(',', '');
    return double.tryParse(amount);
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

class _Metadata extends StatelessWidget {
  const _Metadata({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: context.h(13), color: colors.textMuted),
        SizedBox(width: context.w(4)),
        Flexible(
          child: Text(
            text,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.caption(context)
                .copyWith(color: colors.textMuted),
          ),
        ),
      ],
    );
  }
}

class _ActivityError extends StatelessWidget {
  const _ActivityError({
    required this.message,
    required this.onRetry,
  });

  final String message;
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
          Icon(Icons.error_outline, color: colors.danger, size: context.h(17)),
          SizedBox(width: context.w(8)),
          Expanded(
            child: Text(
              message,
              style: AppTextStyles.body(context).copyWith(color: colors.danger),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}
