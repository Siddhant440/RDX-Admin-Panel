import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rdx_admin/core/theme/text_styles.dart';
import 'package:rdx_admin/screens/order/bill_settlement_screen.dart';
import 'package:rdx_admin/screens/order/widgets/live_order_card.dart';
import 'package:rdx_admin/widgets/buttons/stats_collapse_button.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_category_tabs.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_search_bar.dart';
import '../../core/router/app_router.dart';
import '../../core/errors/error_handler.dart';
import '../../core/errors/network_exception_handler.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/responsive_size.dart';
import '../../models/order_model.dart';
import '../../providers/live_orders_provider.dart';
import '../../providers/notification_provider.dart';
import '../../widgets/dialogs/rdx_delete_dialog.dart';
import '../../widgets/dialogs/rdx_notice_dialog.dart';
import '../../widgets/buttons/rdx_header_action_button.dart';
import '../../widgets/reusable_widgets/rdx_action_menu_dialog.dart';
import '../../widgets/reusable_widgets/loading_indicator.dart';
import '../../widgets/reusable_widgets/rdx_error_banner.dart';
import '../../widgets/reusable_widgets/stat_card.dart';
import '../../widgets/reusable_widgets/rdx_two_option_toggle.dart';
import 'create_order_screen.dart';

/// Board source selected via the Live / App switch.
enum _BoardSource { live, app }

class LiveOrdersScreen extends ConsumerStatefulWidget {
  const LiveOrdersScreen({super.key});

  @override
  ConsumerState<LiveOrdersScreen> createState() => _LiveOrdersScreenState();
}

class _LiveOrdersScreenState extends ConsumerState<LiveOrdersScreen> {
  void _log(String message) {
    if (kDebugMode) debugPrint('[LiveOrdersScreen] $message');
  }

  Future<void> _showActionError(
    Object error,
    StackTrace stackTrace,
    String operation,
  ) async {
    final mappedError = ErrorHandler.handle(
      error,
      stackTrace: stackTrace,
      context: 'LiveOrdersScreen',
      operation: operation,
    );
    if (!mounted) return;
    await RdxNoticeDialog.show(
      context,
      title: 'Unable to update order',
      message: mappedError.message,
    );
  }

  /// Live (walk-in / staff POS) or App (customer app). Default: Live.
  _BoardSource _boardSource = _BoardSource.live;

  /// Status filter within the selected source. 'All' shows the full board.
  String _selectedStatus = 'All';
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  /// Horizontal scroll for the kanban board (All view).
  final ScrollController _boardScrollController = ScrollController();

  /// Vertical scroll controllers for the order lists inside each board column.
  final Map<String, ScrollController> _columnScrollControllers = {};
  final Map<String, ScrollController> _rowSectionScrollControllers = {};

  /// Column index whose order list is under the cursor, or null.
  /// When non-null, mouse wheel scrolls that list vertically and only that
  /// column's scrollbar is visible.
  /// When null, mouse wheel scrolls the board horizontally.
  int? _hoveredListColumnIndex;
  String? _hoveredRowSectionTitle;

  /// True while the pointer is over the horizontal kanban board area.
  bool _boardHovered = false;

  /// Whether the overview stat card row is hidden.
  bool _statsCollapsed = false;

  @override
  void initState() {
    super.initState();

    Future.microtask(() {
      if (!mounted) return;
      ref.read(liveOrdersProvider).load();
    });
  }

  @override
  void dispose() {
    _boardScrollController.dispose();
    for (final controller in _columnScrollControllers.values) {
      controller.dispose();
    }
    for (final controller in _rowSectionScrollControllers.values) {
      controller.dispose();
    }
    _searchController.dispose();
    super.dispose();
  }

  void _setRowSectionHover(String sectionTitle, bool hovered) {
    if (hovered) {
      if (_hoveredRowSectionTitle != sectionTitle) {
        setState(() => _hoveredRowSectionTitle = sectionTitle);
      }
    } else if (_hoveredRowSectionTitle == sectionTitle) {
      setState(() => _hoveredRowSectionTitle = null);
    }
  }

  void _handleHorizontalOrderScroll(
    ScrollController controller,
    PointerSignalEvent signal,
  ) {
    if (signal is! PointerScrollEvent || !controller.hasClients) return;

    final position = controller.position;
    final delta = signal.scrollDelta.dx != 0
        ? signal.scrollDelta.dx
        : signal.scrollDelta.dy;
    final next = (position.pixels + delta)
        .clamp(position.minScrollExtent, position.maxScrollExtent)
        .toDouble();
    if (next != position.pixels) controller.jumpTo(next);
  }

  // CREATE ORDER

  Future<void> _openPlaceOrder() async {
    await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => const PlaceOrderScreen()));

    if (!mounted) return;

    ref.read(liveOrdersProvider).load();
  }

  // ---------------------------------------------------------------------------
  // SOURCE + STATUS FILTERS
  // ---------------------------------------------------------------------------

  bool get _isLive => _boardSource == _BoardSource.live;

  /// Final-stage label for the selected source.
  String get _finalStageLabel => _isLive ? 'Served' : 'Delivered';

  /// Filters for the selected source's board states.
  List<String> get _statusLabels => [
        _isLive ? 'Preparing' : 'Payment Pending',
        _finalStageLabel,
        'Cancelled',
      ];

  void _onSourceChanged(_BoardSource source) {
    if (source == _boardSource) return;
    setState(() {
      _boardSource = source;
      // Reset filter when switching source so board shows full columns.
      _selectedStatus = 'All';
    });
  }

  void _onStatusSelected(String label) {
    if (_searchQuery.isNotEmpty) {
      _searchController.clear();
      _searchQuery = '';
    }
    if (_selectedStatus == label) {
      // Tapping the active chip again returns to the full board.
      setState(() => _selectedStatus = 'All');
      return;
    }
    setState(() => _selectedStatus = label);
  }

  void _onSearchChanged(String query) {
    setState(() {
      _searchQuery = query;
      if (query.trim().isNotEmpty) _selectedStatus = 'All';
    });
  }

  Future<void> _openPayment(OrderModel order) async {
    if (order.orderSource == OrderSource.app ||
        order.status == OrderStatus.cancelled) {
      return;
    }
    _log('Payment flow opened from live orders (order: ${order.id}).');
    final items = order.items.map((item) {
      final modifiers = <String>[
        if (item.size != null && item.size!.trim().isNotEmpty)
          'Size: ${item.size}',
        ...item.addOns,
        if (item.notes != null && item.notes!.trim().isNotEmpty)
          'Note: ${item.notes}',
      ];

      return BillItemData(
          name: item.name,
          quantity: item.quantity,
          amount: item.price * item.quantity,
          modifiers: modifiers);
    }).toList();

    _log('Opening bill settlement screen (order: ${order.id}).');
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => BillSettlementScreen(
            bill: BillSettlementData(
                orderNumber: order.id,
                restaurantName: 'RDX Fast Food',
                orderType: order.orderType.name,
                tableNumber: order.tableNumber,
                billingMode: order.orderType.name,
                cashier: 'Admin',
                server: 'Admin',
                kitchenName: 'Main Kitchen',
                sequence: null,
                covers: 1,
                items: items,
                paymentMethod: order.paymentMethod?.label,
                cardLastFour: null,
                subtotal: order.itemTotal > 0
                    ? order.itemTotal
                    : order.items.fold<double>(
                        0, (sum, item) => sum + (item.price * item.quantity)),
                discount: order.couponDiscount,
                discountLabel: 'Promotion',
                // Snapshot from the order only — never live settings.
                taxPercentage: order.gstPercent,
                deliveryFee: order.deliveryFee,
                totalAmount: order.total,
                paymentCompleted: order.isPaid,
                lateNightFee: order.lateNightFee,
                longDistanceFee: order.longDistanceFee,
                guestName: order.customerName.trim().isNotEmpty
                    ? order.customerName
                    : 'Walk-in Customer',
                phoneNumber: order.customerPhone,
                deliveryAddress: order.deliveryAddress,
                sendDigitalReceipt: false,
                invoiceReference: order.id,
                receiptDateTime: DateTime.now(),
                isAppOrder: order.orderSource == OrderSource.app),
            onClose: () => Navigator.of(context).pop(),
            onSettled: ref.read(liveOrdersProvider).applyOrderUpdate)));
  }

  Future<void> _advanceOrder(OrderModel order) async {
    _log('Status action handling started (order: ${order.id}, '
        '${order.status.name} -> ${order.status.nextStatus?.name ?? 'unchanged'}).');
    try {
      await NetworkExceptionHandler.ensureInternetAvailable();
      await ref.read(liveOrdersProvider).advanceStatus(order);
      _log('Status action handling completed (order: ${order.id}).');
    } catch (error, stackTrace) {
      _log('Status action handling failed '
          '(order: ${order.id}, ${error.runtimeType}): $error');
      await _showActionError(error, stackTrace, 'advance order status');
    }
  }

  Future<void> _advanceLiveOrder(OrderModel order) async {
    _log('Live status action handling started (order: ${order.id}).');
    try {
      await NetworkExceptionHandler.ensureInternetAvailable();
      await ref.read(liveOrdersProvider).advanceLiveStatus(order);
      _log('Live status action handling completed (order: ${order.id}).');
    } catch (error, stackTrace) {
      _log('Live status action failed '
          '(order: ${order.id}, ${error.runtimeType}): $error');
      await _showActionError(error, stackTrace, 'advance live order status');
    }
  }

  Future<void> _acceptAppOrder(OrderModel order) async {
    try {
      await NetworkExceptionHandler.ensureInternetAvailable();
      await ref.read(liveOrdersProvider).advanceStatus(order);
      ref.read(notificationProvider).resolveIncomingOrder(order.id);
    } catch (error, stackTrace) {
      _log('Could not accept order ${order.id}: $error');
      await _showActionError(error, stackTrace, 'accept app order');
    }
  }

  Future<void> _rejectAppOrder(OrderModel order) async {
    try {
      await NetworkExceptionHandler.ensureInternetAvailable();
      await ref
          .read(liveOrdersProvider)
          .cancelOrder(order, reason: 'Rejected by restaurant');
      ref.read(notificationProvider).resolveIncomingOrder(order.id);
    } catch (error, stackTrace) {
      _log('Could not reject order ${order.id}: $error');
      await _showActionError(error, stackTrace, 'reject app order');
    }
  }

  // BUILD

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isLoading =
        ref.watch(liveOrdersProvider.select((provider) => provider.isLoading));
    final loadError = ref
        .watch(liveOrdersProvider.select((provider) => provider.errorMessage));
    final searchMatches = _searchQuery.trim().isEmpty
        ? const <OrderModel>[]
        : ref.watch(liveOrdersProvider.select(
            (provider) => provider.searchOrders(
              query: _searchQuery,
              source: _isLive ? OrderSource.staff : OrderSource.app,
            ),
          ));

    final pagePad = context.defaultScreenPadding();

    return Scaffold(
        backgroundColor: colors.background,
        body: SafeArea(
            child: CustomScrollView(slivers: [
          // ── Title + New Order + stats (scrolls away) ───────────────────
          SliverToBoxAdapter(
              child: Padding(
                  padding: EdgeInsets.fromLTRB(
                      pagePad.left, pagePad.top, pagePad.right, 0),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                    Text('Live Orders',
                                        style: AppTextStyles.h2(context)),
                                    SizedBox(height: context.h(4)),
                                    Text(
                                        'Track orders and create orders for customers',
                                        style: AppTextStyles.body(context)
                                            .copyWith(
                                                color: colors.textSecondary)),
                                  ])),
                              SizedBox(width: context.w(12)),
                              RdxHeaderActionButton(
                                  label: 'New Order',
                                  onPressed: _openPlaceOrder),
                            ]),
                        SizedBox(height: context.h(20)),
                        Align(
                            alignment: Alignment.centerLeft,
                            child: StatsCollapseButton(
                                collapsed: _statsCollapsed,
                                onPressed: () => setState(
                                    () => _statsCollapsed = !_statsCollapsed))),
                        SizedBox(height: context.h(8)),
                        AnimatedSize(
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeInOut,
                            alignment: Alignment.topCenter,
                            child: _statsCollapsed
                                ? const SizedBox(width: double.infinity)
                                : Consumer(builder: (context, ref, _) {
                                    final stats = ref.watch(
                                        liveOrdersProvider.select((provider) =>
                                            provider.overviewStats));
                                    return _buildOverviewStats(stats);
                                  })),
                        SizedBox(height: context.h(12)),
                      ]))),

          // ── Pinned filters (always stay) ───────────────────────────────
          SliverPersistentHeader(
              pinned: true,
              delegate: _LiveOrdersFiltersHeader(
                background: colors.background,
                horizontalPad: pagePad.left,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isNarrow = constraints.maxWidth < 600;
                    final searchBarHeight =
                        RdxSearchBar.standardHeight(context);
                    final sourceWidth = (constraints.maxWidth * 0.25)
                        .clamp(88.0, 175.0)
                        .toDouble();
                    final desiredSearchWidth =
                        context.w(190).clamp(155.0, 200.0).toDouble();
                    final dropdownStatusWidth =
                        context.w(145).clamp(120.0, 145.0).toDouble();
                    final maxNarrowSearchWidth = constraints.maxWidth -
                        sourceWidth -
                        context.w(20) -
                        (isNarrow ? dropdownStatusWidth : 0);
                    final searchWidth = maxNarrowSearchWidth.clamp(
                      80.0,
                      desiredSearchWidth,
                    );
                    final searchBar = RdxSearchBar(
                      key: const ValueKey('live-orders-search'),
                      controller: _searchController,
                      hintText: 'Search ID, name or mobile',
                      height: searchBarHeight,
                      submitOnSearch: true,
                      onSubmitted: _onSearchChanged,
                      onClear: () => _onSearchChanged(''),
                    );
                    final sourceSwitch = RdxTwoOptionToggle(
                      key: const ValueKey('live-orders-source-switch'),
                      width: sourceWidth,
                      height: RdxCategoryTabs.compactControlHeight(context),
                      keyPrefix: 'live-orders-source',
                      firstLabel: 'Live',
                      secondLabel: 'App',
                      firstSelected: _boardSource == _BoardSource.live,
                      onChanged: (isLive) => _onSourceChanged(
                        isLive ? _BoardSource.live : _BoardSource.app,
                      ),
                    );
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Padding(
                          padding: EdgeInsets.only(bottom: context.h(1)),
                          child: sourceSwitch,
                        ),
                        SizedBox(width: context.w(10)),
                        isNarrow
                            ? SizedBox(width: searchWidth, child: searchBar)
                            : Expanded(child: searchBar),
                        SizedBox(width: context.w(10)),
                        isNarrow
                            ? Container(
                                key: const ValueKey(
                                  'live-orders-status-dropdown',
                                ),
                                width: dropdownStatusWidth,
                                height: RdxCategoryTabs.compactControlHeight(
                                  context,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.surfaceVariant,
                                  borderRadius: BorderRadius.circular(
                                    context.h(8).clamp(6.0, 8.0),
                                  ),
                                  border: Border.all(
                                    color: colors.border,
                                    width: 1,
                                  ),
                                ),
                                padding: EdgeInsets.symmetric(
                                  horizontal: context.w(10),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    isExpanded: true,
                                    value: _selectedStatus == 'All'
                                        ? null
                                        : _selectedStatus,
                                    hint: Text(
                                      'Status',
                                      style:
                                          AppTextStyles.body(context).copyWith(
                                        color: colors.textMuted,
                                      ),
                                    ),
                                    icon: Icon(
                                      Icons.keyboard_arrow_down_rounded,
                                      color: colors.textMuted,
                                      size: context.h(18).clamp(16.0, 20.0),
                                    ),
                                    items: [
                                      for (final label in _statusLabels)
                                        DropdownMenuItem<String>(
                                          value: label,
                                          child: Text(
                                            label,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTextStyles.body(context),
                                          ),
                                        ),
                                    ],
                                    onChanged: (label) {
                                      if (label != null) {
                                        _onStatusSelected(label);
                                      }
                                    },
                                  ),
                                ),
                              )
                            : RdxCategoryTabs(
                                labels: _statusLabels,
                                selectedLabel: _selectedStatus,
                                onSelected: _onStatusSelected,
                                expand: false,
                              ),
                      ],
                    );
                  },
                ),
              )),

          if (loadError != null)
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  pagePad.left,
                  context.h(8),
                  pagePad.right,
                  0,
                ),
                child: RdxErrorBanner(
                  message: loadError,
                  onRetry: () => ref.read(liveOrdersProvider).retry(),
                ),
              ),
            ),

          // ── Board ──────────────────────────────────────────────────────
          if (isLoading)
            const SliverFillRemaining(
                hasScrollBody: false, child: LoadingIndicator())
          else
            _buildBoardSliver(pagePad, searchMatches: searchMatches),
        ])));
  }

  Widget _buildBoardSliver(
    EdgeInsets pagePad, {
    required List<OrderModel> searchMatches,
  }) {
    final sections = _buildVisibleSectionsData(searchMatches: searchMatches);
    if (sections.isEmpty) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }

    return SliverLayoutBuilder(builder: (context, constraints) {
      final isNarrow = constraints.crossAxisExtent < _kColumnsBreakpoint;

      if (isNarrow) {
        final sectionWidth =
            (constraints.crossAxisExtent - pagePad.left - pagePad.right)
                .clamp(0.0, constraints.crossAxisExtent)
                .toDouble();
        return SliverToBoxAdapter(
            child: Padding(
                padding: EdgeInsets.fromLTRB(
                    pagePad.left, context.h(12), pagePad.right, pagePad.bottom),
                child: _buildRowsBoard(sections, sectionWidth: sectionWidth)));
      }

      final availableHeight =
          constraints.remainingPaintExtent - context.h(12) - pagePad.bottom;
      final boardMaxHeight = availableHeight > 0
          ? availableHeight.clamp(0.0, context.h(600)).toDouble()
          : context.h(520);
      return SliverToBoxAdapter(
          child: Padding(
              padding: EdgeInsets.fromLTRB(
                  pagePad.left, context.h(12), pagePad.right, pagePad.bottom),
              child: LayoutBuilder(builder: (context, c) {
                return _buildColumnsBoard(sections,
                    maxWidth: c.maxWidth, maxHeight: boardMaxHeight);
              })));
    });
  }

  /// Four overview cards only — Total / Live / App / Pending Payment.
  /// Per-column counts live on the board headings, not here.
  Widget _buildOverviewStats(
      ({
        int totalOrders,
        int liveCount,
        int appCount,
        int pendingPaymentCount,
      }) stats) {
    return SizedBox(
        width: double.infinity,
        child: LayoutBuilder(builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 600;
          final spacing = isNarrow ? context.w(6) : context.w(16);
          final minH = isNarrow ? context.h(62) : context.h(72);

          final cards = <Widget>[
            StatCard(
                label: 'Total Orders',
                value: '${stats.totalOrders}',
                icon: Icons.receipt_long_outlined,
                minHeight: minH),
            StatCard(
                label: 'Live Orders',
                value: '${stats.liveCount}',
                icon: Icons.star_outline_rounded,
                accentColor: AppColors.info,
                minHeight: minH),
            StatCard(
                label: 'App Orders',
                value: '${stats.appCount}',
                icon: Icons.phone_android_outlined,
                accentColor: AppColors.accent,
                minHeight: minH),
            StatCard(
                label: 'Pending Payment',
                value: '${stats.pendingPaymentCount}',
                icon: Icons.payments_outlined,
                accentColor: AppColors.warning,
                minHeight: minH),
          ];

          return Row(children: [
            for (int i = 0; i < cards.length; i++) ...[
              Expanded(child: cards[i]),
              if (i != cards.length - 1) SizedBox(width: spacing),
            ],
          ]);
        }));
  }

  // ---------------------------------------------------------------------------
  // ORDERS CONTENT
  // ---------------------------------------------------------------------------

  static const double _kColumnsBreakpoint = 900;

  Widget _buildColumnsBoard(
    List<_SectionData> sections, {
    required double maxWidth,
    required double maxHeight,
  }) {
    final gap = context.w(12).clamp(8.0, 16.0);
    final minColumnWidth = context.w(200).clamp(180.0, 240.0);
    final columnCountForSizing = sections.length < 4 ? 4 : sections.length;
    final equalColumnWidth =
        (maxWidth - gap * (columnCountForSizing - 1)) / columnCountForSizing;
    final columnWidth =
        equalColumnWidth >= minColumnWidth ? equalColumnWidth : minColumnWidth;

    final colors = AppColors.of(context);

    final showBoardScrollbar = _boardHovered && _hoveredListColumnIndex == null;

    final boardTheme = Theme.of(context).copyWith(
        scrollbarTheme: ScrollbarThemeData(
            thickness: WidgetStatePropertyAll(showBoardScrollbar ? 6.0 : 0.0),
            radius: const Radius.circular(8),
            thumbVisibility: WidgetStatePropertyAll(showBoardScrollbar),
            trackVisibility: const WidgetStatePropertyAll(false),
            thumbColor: WidgetStatePropertyAll(
                colors.textMuted.withValues(alpha: 0.35)),
            trackColor: const WidgetStatePropertyAll(Colors.transparent)));

    return Theme(
        data: boardTheme,
        child: MouseRegion(
            onEnter: (_) {
              if (!_boardHovered) setState(() => _boardHovered = true);
            },
            onExit: (_) {
              if (_boardHovered) {
                setState(() {
                  _boardHovered = false;
                  _hoveredListColumnIndex = null;
                });
              }
            },
            child: Listener(
                onPointerSignal: (signal) {
                  if (signal is! PointerScrollEvent) return;
                  if (_hoveredListColumnIndex != null) return;
                  if (!_boardScrollController.hasClients) return;

                  final pos = _boardScrollController.position;
                  final delta = signal.scrollDelta.dy != 0
                      ? signal.scrollDelta.dy
                      : signal.scrollDelta.dx;
                  final next = (pos.pixels + delta)
                      .clamp(pos.minScrollExtent, pos.maxScrollExtent);
                  if (next != pos.pixels) {
                    _boardScrollController.jumpTo(next);
                  }
                },
                child: Scrollbar(
                    controller: _boardScrollController,
                    thumbVisibility: showBoardScrollbar,
                    trackVisibility: false,
                    thickness: showBoardScrollbar ? 6 : 0,
                    child: SingleChildScrollView(
                        controller: _boardScrollController,
                        scrollDirection: Axis.horizontal,
                        primary: false,
                        padding: EdgeInsets.only(bottom: context.h(12)),
                        child: SizedBox(
                            width: columnWidth * sections.length +
                                gap * (sections.length - 1),
                            child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  for (int i = 0; i < sections.length; i++) ...[
                                    SizedBox(
                                        width: columnWidth,
                                        child: _buildColumnSection(sections[i],
                                            columnIndex: i,
                                            maxHeight: maxHeight)),
                                    if (i != sections.length - 1)
                                      SizedBox(width: gap),
                                  ],
                                ])))))));
  }

  Widget _watchSectionOrders(
      _SectionData data, Widget Function(OrderSectionView section) builder) {
    return Consumer(builder: (context, ref, _) {
      final section = ref.watch(liveOrdersProvider.select((provider) {
        return provider.sectionView(
          data.pageKey,
          statuses: data.statuses,
          source: data.source,
          paymentStatus: data.paymentStatus,
          searchQuery: _searchQuery,
        );
      }));
      return builder(section);
    });
  }

  Widget _buildOrderCard(_SectionData data, String orderId) {
    return Consumer(
        key: ValueKey(orderId),
        builder: (context, ref, _) {
          final order = ref.watch(liveOrdersProvider
              .select((provider) => provider.orderById(orderId)));
          if (order == null) return const SizedBox.shrink();

          return LiveOrderCard(
              order: order,
              actionText: data.actionTextFor(order),
              onAdvance: data.onAdvance,
              secondaryActionText: data.secondaryActionTextFor(order),
              onSecondaryAction: data.secondaryOnAdvanceFor(order),
              onTap: () => _openOrderDetail(order));
        });
  }

  Widget _buildColumnSection(
    _SectionData data, {
    required int columnIndex,
    required double maxHeight,
  }) {
    return _watchSectionOrders(
        data,
        (section) => _buildColumnSectionContent(data, section,
            columnIndex: columnIndex, maxHeight: maxHeight));
  }

  Widget _buildColumnSectionContent(
    _SectionData data,
    OrderSectionView section, {
    required int columnIndex,
    required double maxHeight,
  }) {
    final orderIds = section.orderIds;
    final isEmpty = orderIds.isEmpty;
    _maybeLoadNextPage(data, section);
    final colors = AppColors.of(context);
    final listController = _columnScrollControllers.putIfAbsent(
      data.pageKey,
      ScrollController.new,
    );
    final listHovered = _hoveredListColumnIndex == columnIndex;

    final panel = Container(
      key: ValueKey('live-orders-section-${data.title}'),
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
          _sectionHeader(data, orderIds.length),
          if (isEmpty)
            Padding(
              padding: EdgeInsets.all(context.h(8)),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildEmptySection(
                    emptyIcon: data.emptyIcon,
                    emptyText: data.emptyText,
                  ),
                  if (section.isLoadingMore || section.error != null)
                    _buildSectionPageFooter(data.pageKey, section),
                ],
              ),
            )
          else
            Flexible(
              fit: FlexFit.loose,
              child: MouseRegion(
                onEnter: (_) {
                  if (_hoveredListColumnIndex != columnIndex) {
                    setState(() => _hoveredListColumnIndex = columnIndex);
                  }
                },
                onExit: (_) {
                  if (_hoveredListColumnIndex == columnIndex) {
                    setState(() => _hoveredListColumnIndex = null);
                  }
                },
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
                    child: NotificationListener<ScrollNotification>(
                      onNotification: (notification) {
                        if (notification.metrics.axis == Axis.vertical &&
                            notification.metrics.extentAfter < 240 &&
                            section.hasMore &&
                            !section.isLoadingMore) {
                          unawaited(ref
                              .read(liveOrdersProvider)
                              .loadMoreSection(data.pageKey));
                        }
                        return false;
                      },
                      child: ListView.separated(
                        key: ValueKey(
                          'live-orders-column-list-${data.title}',
                        ),
                        controller: listController,
                        primary: false,
                        shrinkWrap: true,
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.all(context.h(8)),
                        itemCount: orderIds.length +
                            (section.isLoadingMore || section.error != null
                                ? 1
                                : 0),
                        separatorBuilder: (_, __) =>
                            SizedBox(height: context.h(8)),
                        itemBuilder: (context, index) {
                          if (index >= orderIds.length) {
                            return _buildSectionPageFooter(
                              data.pageKey,
                              section,
                            );
                          }
                          return _buildOrderCard(data, orderIds[index]);
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: panel,
    );
  }

  Widget _buildRowsBoard(
    List<_SectionData> sections, {
    required double sectionWidth,
  }) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (int i = 0; i < sections.length; i++) ...[
        _buildRowSection(sections[i], sectionWidth: sectionWidth),
        if (i < sections.length - 1) SizedBox(height: context.h(12)),
      ],
    ]);
  }

  Widget _buildRowSection(
    _SectionData data, {
    required double sectionWidth,
  }) {
    return _watchSectionOrders(
        data,
        (section) =>
            _buildRowSectionContent(data, section, sectionWidth: sectionWidth));
  }

  Widget _buildRowSectionContent(
    _SectionData data,
    OrderSectionView section, {
    required double sectionWidth,
  }) {
    final orderIds = section.orderIds;
    final isEmpty = orderIds.isEmpty;
    _maybeLoadNextPage(data, section);
    final panelWidth = sectionWidth;
    final cardWidth =
        context.w(400).clamp(0.0, panelWidth - context.h(16)).toDouble();
    final colors = AppColors.of(context);
    return SizedBox(
      width: panelWidth,
      child: Container(
        key: ValueKey('live-orders-section-${data.title}'),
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
            _sectionHeader(data, orderIds.length),
            if (isEmpty)
              Padding(
                padding: EdgeInsets.fromLTRB(
                  context.h(8),
                  context.h(8),
                  context.h(8),
                  context.h(14),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: Center(
                        child: SizedBox(
                          width: cardWidth,
                          child: _buildEmptySection(
                            key: ValueKey('live-orders-empty-${data.title}'),
                            emptyIcon: data.emptyIcon,
                            emptyText: data.emptyText,
                            minHeight: context.h(210),
                          ),
                        ),
                      ),
                    ),
                    if (section.isLoadingMore || section.error != null)
                      _buildSectionPageFooter(data.pageKey, section),
                  ],
                ),
              )
            else
              Padding(
                padding: EdgeInsets.only(top: context.h(8)),
                child: _buildHorizontalOrderList(
                  data,
                  orderIds,
                  cardWidth,
                  section,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildHorizontalOrderList(
    _SectionData data,
    List<String> orderIds,
    double cardWidth,
    OrderSectionView section,
  ) {
    final colors = AppColors.of(context);
    final controller = _rowSectionScrollControllers.putIfAbsent(
      data.title,
      ScrollController.new,
    );
    final hovered = _hoveredRowSectionTitle == data.title;
    final cards = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var index = 0; index < orderIds.length; index++)
          Padding(
            padding: EdgeInsets.only(
              right: index == orderIds.length - 1 ? 0 : context.w(12),
            ),
            child: SizedBox(
              width: cardWidth,
              child: _buildOrderCard(data, orderIds[index]),
            ),
          ),
      ],
    );

    return MouseRegion(
      onEnter: (_) => _setRowSectionHover(data.title, true),
      onExit: (_) => _setRowSectionHover(data.title, false),
      child: Listener(
        onPointerSignal: (signal) =>
            _handleHorizontalOrderScroll(controller, signal),
        child: ScrollConfiguration(
          behavior: const _LiveOrdersHorizontalScrollBehavior(),
          child: Theme(
            data: Theme.of(context).copyWith(
              scrollbarTheme: ScrollbarThemeData(
                thickness: WidgetStatePropertyAll(hovered ? 6.0 : 0.0),
                radius: const Radius.circular(8),
                thumbVisibility: WidgetStatePropertyAll(hovered),
                trackVisibility: const WidgetStatePropertyAll(false),
                thumbColor: WidgetStatePropertyAll(
                  colors.textMuted.withValues(alpha: 0.65),
                ),
                trackColor: const WidgetStatePropertyAll(Colors.transparent),
              ),
            ),
            child: Scrollbar(
              key: ValueKey('live-orders-row-scrollbar-${data.title}'),
              controller: controller,
              thumbVisibility: hovered,
              trackVisibility: false,
              thickness: hovered ? 6 : 0,
              radius: const Radius.circular(8),
              child: NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  if (notification.metrics.axis == Axis.horizontal &&
                      notification.metrics.extentAfter < 320 &&
                      section.hasMore &&
                      !section.isLoadingMore) {
                    unawaited(ref
                        .read(liveOrdersProvider)
                        .loadMoreSection(data.pageKey));
                  }
                  return false;
                },
                child: SingleChildScrollView(
                  key: ValueKey('live-orders-row-list-${data.title}'),
                  controller: controller,
                  primary: false,
                  scrollDirection: Axis.horizontal,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      context.h(8),
                      0,
                      context.h(8),
                      context.h(14),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ...cards.children,
                        if (section.isLoadingMore || section.error != null)
                          SizedBox(
                            width: cardWidth,
                            child: _buildSectionPageFooter(
                              data.pageKey,
                              section,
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
    );
  }

  Widget _buildSectionPageFooter(
    String pageKey,
    OrderSectionView section,
  ) {
    if (section.isLoadingMore) {
      return Padding(
        padding: EdgeInsets.all(context.h(16)),
        child: const Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    if (section.error != null) {
      return Center(
        child: TextButton(
          onPressed: () =>
              ref.read(liveOrdersProvider).loadMoreSection(pageKey),
          child: const Text('Retry'),
        ),
      );
    }
    return const SizedBox.shrink();
  }

  void _maybeLoadNextPage(_SectionData data, OrderSectionView section) {
    if (section.orderIds.isNotEmpty ||
        !section.hasMore ||
        section.isLoadingMore ||
        section.error != null ||
        (_searchQuery.trim().isEmpty && data.paymentStatus == null)) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(
          ref.read(liveOrdersProvider).loadMoreSection(data.pageKey),
        );
      }
    });
  }

  // ---------------------------------------------------------------------------
  // SHARED HELPERS
  // ---------------------------------------------------------------------------

  void _openOrderDetail(OrderModel order) {
    Navigator.of(context).pushNamed(AppRoutes.orderDetail, arguments: order.id);
  }

  void _showCancelledSectionActions(
    BuildContext buttonContext,
    _SectionData section,
    int count,
  ) {
    final renderObject = buttonContext.findRenderObject();
    final position = renderObject is RenderBox
        ? renderObject.localToGlobal(Offset.zero)
        : null;

    showGeneralDialog<void>(
      context: buttonContext,
      barrierDismissible: true,
      barrierLabel: 'Cancelled order actions',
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
            onTap: () => _confirmClearCancelledOrders(section.source, count),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmClearCancelledOrders(
    OrderSource source,
    int count,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => RdxDeleteDialog(
        title: 'Clear cancelled orders',
        itemName: '$count cancelled ${count == 1 ? 'order' : 'orders'}',
        warningMessage:
            'Do you want to delete all cancelled orders from this section?',
        deleteButtonLabel: 'Delete all',
      ),
    );
    if (confirmed != true || !mounted) return;

    await ref.read(liveOrdersProvider).deleteCancelledOrders(source: source);
  }

  Widget _sectionHeader(_SectionData data, int count) {
    final title = data.title
        .split(' ')
        .map((word) => '${word[0]}${word.substring(1).toLowerCase()}')
        .join(' ');
    final colors = AppColors.of(context);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: context.w(12),
        vertical: context.h(10),
      ),
      color: data.color.withValues(alpha: 0.1),
      child: Row(
        children: [
          Icon(data.emptyIcon, color: data.color, size: context.h(18)),
          SizedBox(width: context.w(8)),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style:
                  AppTextStyles.bodySemi(context).copyWith(color: data.color),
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
              '$count',
              style: AppTextStyles.bodySmallSemi(context)
                  .copyWith(color: data.color),
            ),
          ),
          if (data.title == 'CANCELLED' && count > 0)
            Builder(
              builder: (buttonContext) => IconButton(
                key: const ValueKey('cancelled-orders-section-more'),
                tooltip: 'More cancelled orders actions',
                visualDensity: VisualDensity.compact,
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                constraints: BoxConstraints.tightFor(
                  width: context.h(22),
                  height: context.h(22),
                ),
                padding: EdgeInsets.zero,
                onPressed: () => _showCancelledSectionActions(
                  buttonContext,
                  data,
                  count,
                ),
                icon: Icon(
                  Icons.more_vert,
                  color: data.color,
                  size: context.h(16),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // VISIBLE SECTIONS — scoped to Live or App via [_boardSource]
  // ---------------------------------------------------------------------------
  //
  // Live board (All):
  //   PREPARING | SERVED | CANCELLED
  //
  // App board (All):
  //   APP ORDERS | PREPARING | OUT FOR DELIVERY | DELIVERED | CANCELLED
  //
  // Pending Payment is filter-only (not a board column).
  //
  // Column accent colours come from AppColors tokens:
  //   accent = app, warning = preparing / pending payment,
  //   success = final stage, danger = cancelled.
  // ---------------------------------------------------------------------------

  List<_SectionData> _buildVisibleSectionsData({
    required List<OrderModel> searchMatches,
  }) {
    final sections = <_SectionData>[];
    final isSearching = _searchQuery.trim().isNotEmpty;
    final isAll = _selectedStatus == 'All' || isSearching;
    final source = _isLive ? OrderSource.staff : OrderSource.app;
    if (isSearching &&
        searchMatches.any((order) => order.status == OrderStatus.cancelled)) {
      return [
        _SectionData(
          title: 'CANCELLED',
          pageKey: '${source.name}:cancelled',
          color: AppColors.danger,
          statuses: const [OrderStatus.cancelled],
          source: source,
          actionText: null,
          onAdvance: null,
          emptyIcon: Icons.cancel_outlined,
          emptyText: 'No cancelled orders',
        ),
      ];
    }

    if (_isLive) {
      // ── LIVE (walk-in / staff POS) ────────────────────────────────────
      if (isAll || _selectedStatus == 'Preparing') {
        sections.add(_SectionData(
            title: 'PREPARING',
            pageKey: 'staff:preparing',
            color: AppColors.warning,
            statuses: const [
              OrderStatus.pending,
              OrderStatus.preparing,
              OrderStatus.ready,
            ],
            source: source,
            onAdvance: _advanceLiveOrder,
            showPayNow: true,
            onPayNow: _openPayment,
            useLiveActions: true,
            emptyIcon: Icons.access_time_rounded,
            emptyText: 'No orders preparing'));
      }

      // Final stage for Live = Served.
      if (isAll || _selectedStatus == 'Served') {
        sections.add(_SectionData(
            title: 'SERVED',
            pageKey: 'staff:served',
            color: AppColors.success,
            statuses: const [OrderStatus.delivered],
            source: source,
            actionText: null,
            onAdvance: null,
            showPayNow: true,
            onPayNow: _openPayment,
            emptyIcon: Icons.room_service_outlined,
            emptyText: 'No served orders'));
      }

      if (isAll || _selectedStatus == 'Cancelled') {
        sections.add(_SectionData(
            title: 'CANCELLED',
            pageKey: 'staff:cancelled',
            color: AppColors.danger,
            statuses: const [OrderStatus.cancelled],
            source: source,
            actionText: null,
            onAdvance: null,
            emptyIcon: Icons.cancel_outlined,
            emptyText: 'No cancelled orders'));
      }
    } else {
      // ── APP (customer app) ────────────────────────────────────────────
      if (isAll) {
        // Primary column: active app orders still in pending (new).
        sections.add(_SectionData(
            title: 'APP ORDERS',
            pageKey: 'app:orders',
            color: AppColors.accent,
            statuses: const [OrderStatus.pending],
            source: source,
            actionText: 'Accept',
            onAdvance: _acceptAppOrder,
            secondaryActionLabel: 'Reject',
            onSecondaryAction: _rejectAppOrder,
            emptyIcon: Icons.phone_android_outlined,
            emptyText: 'No orders'));
      }

      if (isAll || _selectedStatus == 'Preparing') {
        sections.add(_SectionData(
            title: 'PREPARING',
            pageKey: 'app:preparing',
            color: AppColors.warning,
            statuses: const [OrderStatus.preparing],
            source: source,
            actionText: 'Mark Ready',
            onAdvance: _advanceOrder,
            showPayNow: true,
            onPayNow: _openPayment,
            emptyIcon: Icons.access_time_rounded,
            emptyText: 'No orders preparing'));
      }

      if (isAll || _selectedStatus == 'Out for Delivery') {
        sections.add(_SectionData(
            title: 'OUT FOR DELIVERY',
            pageKey: 'app:ready',
            color: AppColors.success,
            statuses: const [OrderStatus.ready],
            source: source,
            actionText: null,
            onAdvance: _advanceOrder,
            usePerOrderAction: true,
            showPayNow: true,
            onPayNow: _openPayment,
            hideAdvanceUntilPaid: true,
            emptyIcon: Icons.delivery_dining_outlined,
            emptyText: 'No orders out for delivery'));
      }

      if (_selectedStatus == 'Payment Pending') {
        sections.add(_SectionData(
            title: 'PENDING PAYMENT',
            pageKey: 'app:pending-payment',
            color: AppColors.warning,
            statuses: const [OrderStatus.ready, OrderStatus.delivered],
            source: source,
            paymentStatus: PaymentStatus.unpaid,
            actionText: 'Pay Now',
            onAdvance: _openPayment,
            emptyIcon: Icons.payments_outlined,
            emptyText: 'No pending payments'));
      }

      // Final stage for App = Delivered (paid delivered app orders).
      if (isAll || _selectedStatus == 'Delivered') {
        sections.add(_SectionData(
            title: 'DELIVERED',
            pageKey: 'app:delivered',
            color: AppColors.success,
            statuses: const [OrderStatus.delivered],
            source: source,
            paymentStatus: isSearching ? null : PaymentStatus.paid,
            actionText: null,
            onAdvance: null,
            emptyIcon: Icons.check_circle_outline,
            emptyText: 'No delivered orders'));
      }

      if (isAll || _selectedStatus == 'Cancelled') {
        sections.add(_SectionData(
            title: 'CANCELLED',
            pageKey: 'app:cancelled',
            color: AppColors.danger,
            statuses: const [OrderStatus.cancelled],
            source: source,
            actionText: null,
            onAdvance: null,
            emptyIcon: Icons.cancel_outlined,
            emptyText: 'No cancelled orders'));
      }
    }

    return sections;
  }

  // ---------------------------------------------------------------------------
  // EMPTY SECTION
  // ---------------------------------------------------------------------------

  Widget _buildEmptySection({
    Key? key,
    IconData? emptyIcon,
    String? emptyText,
    double? minHeight,
  }) {
    final colors = AppColors.of(context);
    return Container(
      key: key,
      width: double.infinity,
      constraints: BoxConstraints(
        minHeight: minHeight ??
            context.h(MediaQuery.sizeOf(context).width < 480 ? 156 : 133),
      ),
      padding: EdgeInsets.all(context.h(12)),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(emptyIcon, color: colors.textMuted, size: context.h(22)),
          SizedBox(height: context.h(6)),
          Text(
            emptyText ?? 'No orders',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySmall(context)
                .copyWith(color: colors.textMuted),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// SECTION DATA
// =============================================================================

class _LiveOrdersHorizontalScrollBehavior extends MaterialScrollBehavior {
  const _LiveOrdersHorizontalScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        ...super.dragDevices,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
      };
}

class _SectionData {
  final String title;
  final String pageKey;
  final Color color;
  final List<OrderStatus> statuses;
  final OrderSource source;
  final PaymentStatus? paymentStatus;
  final String? actionText;
  final Future<void> Function(OrderModel)? onAdvance;
  final IconData? emptyIcon;
  final String? emptyText;

  final bool usePerOrderAction;
  final bool useLiveActions;
  final bool showPayNow;
  final ValueChanged<OrderModel>? onPayNow;
  final bool hideAdvanceUntilPaid;
  final String? secondaryActionLabel;
  final ValueChanged<OrderModel>? onSecondaryAction;

  const _SectionData({
    required this.title,
    required this.pageKey,
    required this.color,
    required this.statuses,
    required this.source,
    this.paymentStatus,
    this.actionText,
    this.onAdvance,
    this.emptyIcon,
    this.emptyText,
    this.usePerOrderAction = false,
    this.useLiveActions = false,
    this.showPayNow = false,
    this.onPayNow,
    this.hideAdvanceUntilPaid = false,
    this.secondaryActionLabel,
    this.onSecondaryAction,
  });

  String? actionTextFor(OrderModel order) {
    if (source == OrderSource.app && actionText == 'Pay Now') return null;
    if (hideAdvanceUntilPaid && order.isUnpaid) return null;
    if (useLiveActions) {
      switch (order.status) {
        case OrderStatus.pending:
          return 'Start Preparing';
        case OrderStatus.preparing:
        case OrderStatus.ready:
          return 'Mark Served';
        case OrderStatus.paymentPending:
        case OrderStatus.cancelled:
        case OrderStatus.delivered:
          return null;
      }
    }
    if (usePerOrderAction) {
      return order.boardAdvanceLabel;
    }
    return actionText;
  }

  String? secondaryActionTextFor(OrderModel order) {
    if (secondaryActionLabel != null) return secondaryActionLabel;
    if (source == OrderSource.app) return null;
    if (!showPayNow ||
        order.status == OrderStatus.cancelled ||
        !order.isUnpaid) {
      return null;
    }
    return 'Pay Now';
  }

  ValueChanged<OrderModel>? secondaryOnAdvanceFor(OrderModel order) {
    if (secondaryActionTextFor(order) == null) return null;
    return onSecondaryAction ?? onPayNow;
  }
}

/// Pinned filter strip: source switch + status chips.
/// Stays fixed at the top while title/stats scroll away.
class _LiveOrdersFiltersHeader extends SliverPersistentHeaderDelegate {
  final Widget child;
  final Color background;
  final double horizontalPad;

  _LiveOrdersFiltersHeader({
    required this.child,
    required this.background,
    required this.horizontalPad,
  });

  // Fixed strip height (filters only).
  static const double _height = 56;

  @override
  double get minExtent => _height;

  @override
  double get maxExtent => _height;

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Material(
        color: background,
        elevation: overlapsContent || shrinkOffset > 0 ? 1.5 : 0,
        shadowColor: AppColors.black.withValues(alpha: 0.15),
        child: Container(
            height: _height,
            alignment: Alignment.centerLeft,
            padding: EdgeInsets.symmetric(horizontal: horizontalPad),
            decoration: BoxDecoration(
                color: background,
                border: Border(
                    bottom: BorderSide(
                        color: overlapsContent || shrinkOffset > 0
                            ? AppColors.of(context).border
                            : Colors.transparent,
                        width: 1))),
            child: child));
  }

  @override
  bool shouldRebuild(covariant _LiveOrdersFiltersHeader oldDelegate) {
    return child != oldDelegate.child ||
        background != oldDelegate.background ||
        horizontalPad != oldDelegate.horizontalPad;
  }
}
