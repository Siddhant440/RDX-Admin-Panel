import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:rdx_app/widgets/custom_button.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/error_utils.dart';
import '../../core/utils/responsive.dart';
import '../../core/router/app_router.dart';
import '../../models/order_history_item_model.dart';
import '../../models/order_model.dart';
import '../../providers/order_history_provider.dart';
import '../main/main_bottom_nav.dart';
import '../../widgets/priority_bottom_sheet.dart';
import '../../widgets/screen_loading_shimmers.dart';
import '../../widgets/pay_pending_order_button.dart';

Color _orderStatusColor(OrderStatus status) => switch (status) {
      OrderStatus.paymentPending ||
      OrderStatus.pending ||
      OrderStatus.preparing =>
        AppColors.warning,
      OrderStatus.ready || OrderStatus.delivered => AppColors.success,
      OrderStatus.outForDelivery => const Color(0xFF579DFF),
      OrderStatus.cancelled => AppColors.primaryRedDark,
    };

class OrderHistoryTab extends ConsumerWidget {
  const OrderHistoryTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pageState = ref.watch(ordersPaginationProvider);
    final ordersAsync = ref.watch(paginatedOrderHistoryProvider);
    final screenError = screenErrorForValues(
      values: <AsyncValue<dynamic>>[ordersAsync],
      onRetry: () => ref.read(ordersPaginationProvider.notifier).refresh(),
    );
    if (screenError != null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: screenError,
      );
    }

    return SafeArea(
      bottom: false,
      child: ordersAsync.when(
        loading: () => const OrderHistoryLoadingShimmer(),
        error: (error, stackTrace) {
          debugPrint('[OrderHistoryTab] Could not load orders: $error');
          debugPrintStack(stackTrace: stackTrace);
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Could not load orders',
                    style: AppTextStyles.body(context)),
                TextButton(
                  onPressed: () =>
                      ref.read(ordersPaginationProvider.notifier).refresh(),
                  child: const Text('Retry'),
                ),
              ],
            ),
          );
        },
        data: (orders) {
          final activeOrder = orders.where((o) => o.isActive).toList();
          final pastOrders = orders.where((o) => !o.isActive).toList();

          return ListView(
            padding: context.defaultScreenPadding(
              top: context.h(24),
              bottom: MainBottomNav.contentClearance(context),
            ),
            children: [
              Text('Orders', style: AppTextStyles.h1(context)),
              SizedBox(height: context.h(6)),
              Text(
                'Track and manage your culinary journey.',
                style: AppTextStyles.body(context).copyWith(
                  color: AppColors.textMuted,
                ),
              ),
              SizedBox(height: context.h(24)),
              _ordersSectionHeading(
                context,
                title: 'Active Orders',
                icon: Icons.local_fire_department_rounded,
              ),
              SizedBox(height: context.h(14)),
              if (activeOrder.isEmpty)
                _ordersEmptyState(
                  context,
                  icon: Icons.delivery_dining_rounded,
                  title: 'Nothing on the way',
                  message:
                      'Your active orders will appear here while they are being prepared.',
                )
              else ...[
                ...activeOrder.map(
                  (order) => Padding(
                    padding: EdgeInsets.only(bottom: context.h(12)),
                    child: _activeOrderCard(context, order),
                  ),
                ),
              ],
              SizedBox(height: context.h(30)),
              _ordersSectionHeading(
                context,
                title: 'Past Orders',
                icon: Icons.receipt_long_rounded,
              ),
              SizedBox(height: context.h(14)),
              if (pastOrders.isEmpty && !pageState.hasMore)
                _ordersEmptyState(
                  context,
                  icon: Icons.restaurant_menu_rounded,
                  title: 'Your order story starts here',
                  message:
                      'Once an order is delivered, you will find its details here.',
                ),
              ...pastOrders.map(
                (order) => Padding(
                  padding: EdgeInsets.only(bottom: context.h(12)),
                  child: order.order.status == OrderStatus.cancelled
                      ? _activeOrderCard(context, order, showActions: false)
                      : _pastOrderCard(context, order),
                ),
              ),
              if (pageState.hasMore)
                Center(
                  child: TextButton(
                    onPressed: pageState.isLoading || pageState.isLoadingMore
                        ? null
                        : () => ref
                            .read(ordersPaginationProvider.notifier)
                            .loadMore(),
                    child: pageState.isLoading || pageState.isLoadingMore
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            pageState.error == null
                                ? 'Load more orders'
                                : 'Retry loading orders',
                          ),
                  ),
                ),
              SizedBox(height: context.h(24)),
            ],
          );
        },
      ),
    );
  }

  Widget _ordersSectionHeading(
    BuildContext context, {
    required String title,
    required IconData icon,
  }) {
    return Row(
      children: [
        Container(
          height: context.h(38),
          width: context.h(38),
          decoration: BoxDecoration(
            color: AppColors.primaryRedDark.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(context.h(12)),
          ),
          child: Icon(
            icon,
            color: AppColors.primaryRedDark,
            size: context.h(21),
          ),
        ),
        SizedBox(width: context.w(12)),
        Text(
          title,
          style: AppTextStyles.h3(context).copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _ordersEmptyState(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String message,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: context.w(20),
        vertical: context.h(24),
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(context.h(16)),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Container(
            height: context.h(58),
            width: context.h(58),
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.primaryRedDark.withValues(alpha: 0.3),
              ),
            ),
            child: Icon(
              icon,
              size: context.h(28),
              color: AppColors.primaryRedDark,
            ),
          ),
          SizedBox(height: context.h(14)),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyLarge(context).copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: context.h(4)),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySmall(context).copyWith(
              color: AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _activeOrderCard(
    BuildContext context,
    OrderHistoryItemModel order, {
    bool showActions = true,
  }) {
    final statusColor = _orderStatusColor(order.order.status);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _showOrderDetails(context, order),
      child: Container(
        padding: EdgeInsets.all(context.h(14)),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(context.h(14)),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'ORDER ${order.id}',
                  style: AppTextStyles.bodySmall(context),
                ),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: context.w(10),
                    vertical: context.h(5),
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(
                      context.h(20),
                    ),
                  ),
                  child: Text(
                    order.order.status.label.toUpperCase(),
                    style: AppTextStyles.bodySmall(context)
                        .copyWith(color: statusColor),
                  ),
                ),
              ],
            ),
            SizedBox(height: context.h(6)),
            Text(order.date, style: AppTextStyles.bodySmall(context)),
            SizedBox(height: context.h(14)),
            Row(
              children: [
                _historyImage(context, order.imageUrl, size: context.h(56)),
                SizedBox(width: context.w(24)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (order.itemSize?.isNotEmpty ?? false) ...[
                        Text(
                          order.itemSize!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.bodySmall(context).copyWith(
                            color: AppColors.primaryRedDark,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: context.h(2)),
                      ],
                      Text(order.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.bodyLarge(context)),
                      SizedBox(height: context.h(4)),
                      Text(
                        '₹${order.price.toStringAsFixed(2)}',
                        style: AppTextStyles.bodySmall(context).copyWith(
                          color: AppColors.primaryRedDark,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (showActions) ...[
              SizedBox(height: context.h(16)),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: context.h(48),
                      child: OutlinedButton(
                        onPressed: () => context.push(
                          AppRoutes.cancelOrder,
                          extra: order.order,
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: AppColors.border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(context.h(24)),
                          ),
                        ),
                        child: Text(
                          'Cancel Order',
                          style: AppTextStyles.body(context).copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: context.w(20)),
                  Expanded(
                    child: SizedBox(
                      height: context.h(48),
                      child: CustomButton(
                        label: 'Track Order',
                        onPressed: () => context.push(
                          AppRoutes.trackOrder,
                          extra: order.order,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _pastOrderCard(BuildContext context, OrderHistoryItemModel order) {
    final statusColor = _orderStatusColor(order.order.status);
    final statusLabel = order.order.status.label.toUpperCase();

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _showOrderDetails(context, order),
      child: Container(
        padding: EdgeInsets.all(context.h(14)),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(context.h(14)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'ORDER ${order.id}',
                    style: AppTextStyles.bodySmall(context),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: context.w(20),
                    vertical: context.h(5),
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(context.h(20)),
                  ),
                  child: Text(
                    statusLabel,
                    style: AppTextStyles.bodySmall(context)
                        .copyWith(color: statusColor),
                  ),
                ),
              ],
            ),
            SizedBox(height: context.h(6)),
            Text(order.date, style: AppTextStyles.bodySmall(context)),
            SizedBox(height: context.h(12)),
            Row(
              children: [
                _historyImage(
                  context,
                  order.imageUrl,
                  size: context.h(64),
                ),
                SizedBox(width: context.w(12)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (order.itemSize?.isNotEmpty ?? false) ...[
                        Text(
                          order.itemSize!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.bodySmall(context).copyWith(
                            color: AppColors.primaryRedDark,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: context.h(2)),
                      ],
                      Text(
                        order.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodyLarge(context),
                      ),
                      SizedBox(height: context.h(4)),
                      Text(
                        '${order.itemCount} items',
                        style: AppTextStyles.bodySmall(context),
                      ),
                      Text(
                        '₹${order.price.toStringAsFixed(2)}',
                        style: AppTextStyles.bodySmall(context).copyWith(
                          color: AppColors.primaryRedDark,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: context.h(12)),
            // Row(
            //   children: [
            //     GestureDetector(
            //       onTap: () {},
            //       child: Text(
            //         'REORDER',
            //         style: AppTextStyles.bodySmall(context).copyWith(
            //           color: AppColors.primaryRedDark,
            //           fontWeight: FontWeight.w600,
            //         ),
            //       ),
            //     ),
            //   ],
            // ),
          ],
        ),
      ),
    );
  }

  Widget _historyImage(BuildContext context, String imageUrl,
      {double size = 64}) {
    final placeholder = Container(
      color: AppColors.surfaceLight,
      child: Icon(Icons.restaurant,
          color: AppColors.textMuted, size: context.h(24)),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(context.h(10)),
      child: SizedBox(
        height: size,
        width: size,
        child: imageUrl.trim().isEmpty
            ? placeholder
            : CachedNetworkImage(
                imageUrl: imageUrl,
                fit: BoxFit.cover,
                placeholder: (_, __) => placeholder,
                errorWidget: (_, __, ___) => placeholder,
              ),
      ),
    );
  }

  // void _showOrderDetails(
  //   BuildContext context,
  //   OrderHistoryItemModel historyItem,
  // ) {
  //   final order = historyItem.order;
  //   final gutter = context.screenGutter;
  //   showModalBottomSheet<void>(
  //     context: context,
  //     isScrollControlled: true,
  //     backgroundColor: AppColors.surface,
  //     shape: const RoundedRectangleBorder(
  //       borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
  //     ),
  //     builder: (sheetContext) => SafeArea(
  //       child: Padding(
  //         padding: EdgeInsets.fromLTRB(gutter, 12, gutter, 20),
  //         child: SingleChildScrollView(
  //           child: Column(
  //             crossAxisAlignment: CrossAxisAlignment.start,
  //             children: [
  //               Row(
  //                 mainAxisAlignment: MainAxisAlignment.spaceBetween,
  //                 children: [
  //                   Text('Order #${order.id}',
  //                       style: AppTextStyles.h2(context)),
  //                   IconButton(
  //                     onPressed: () => Navigator.of(sheetContext).pop(),
  //                     icon: const Icon(Icons.close),
  //                   ),
  //                 ],
  //               ),
  //               Text(
  //                 order.status.label,
  //                 style: AppTextStyles.body(context).copyWith(
  //                   color: AppColors.primaryRedDark,
  //                   fontWeight: FontWeight.w600,
  //                 ),
  //               ),
  //               const SizedBox(height: 16),
  //               _detailRow(context, 'Customer', order.customerName),
  //               _detailRow(context, 'Phone', order.customerPhone),
  //               _detailRow(context, 'Delivery address', order.deliveryAddress),
  //               if (order.deliverySubAddress.isNotEmpty)
  //                 _detailRow(
  //                     context, 'Address details', order.deliverySubAddress),
  //               _detailRow(context, 'Payment', order.paymentMethodLabel),
  //               const SizedBox(height: 12),
  //               Text('Items', style: AppTextStyles.h3(context)),
  //               const SizedBox(height: 8),
  //               ...order.items.map(
  //                 (item) => Padding(
  //                   padding: const EdgeInsets.only(bottom: 8),
  //                   child: Row(
  //                     children: [
  //                       Expanded(
  //                         child: Text(
  //                           '${item.quantity} x ${item.name}',
  //                           style: AppTextStyles.body(context),
  //                         ),
  //                       ),
  //                       Text(
  //                         '₹${(item.price * item.quantity).toStringAsFixed(2)}',
  //                         style: AppTextStyles.body(context),
  //                       ),
  //                     ],
  //                   ),
  //                 ),
  //               ),
  //               const Divider(color: AppColors.border),
  //               if (order.itemTotal > 0)
  //                 _detailRow(context, 'Items total', _money(order.itemTotal)),
  //               if (order.deliveryFee > 0)
  //                 _detailRow(
  //                     context, 'Delivery fee', _money(order.deliveryFee)),
  //               if (order.taxes > 0)
  //                 _detailRow(context, 'Taxes', _money(order.taxes)),
  //               _detailRow(context, 'Total', _money(order.total)),
  //             ],
  //           ),
  //         ),
  //       ),
  //     ),
  //   );
  // }

  // void _showOrderDetails(
  //   BuildContext context,
  //   OrderHistoryItemModel historyItem,
  // ) {
  //   final order = historyItem.order;
  //   final gutter = context.screenGutter;

  //   showModalBottomSheet<void>(
  //     context: context,
  //     isScrollControlled: true,
  //     backgroundColor: Colors.transparent,
  //     barrierColor: Colors.black54,
  //     builder: (sheetContext) {
  //       final mediaQuery = MediaQuery.of(sheetContext);

  //       // Leave a proper gap below the phone's status bar/notch.
  //       final maxSheetHeight =
  //           mediaQuery.size.height - mediaQuery.padding.top - 24;

  //       return Align(
  //         alignment: Alignment.bottomCenter,
  //         child: ConstrainedBox(
  //           constraints: BoxConstraints(
  //             maxHeight: maxSheetHeight,
  //           ),
  //           child: Material(
  //             color: AppColors.surface,
  //             clipBehavior: Clip.antiAlias,
  //             borderRadius: const BorderRadius.vertical(
  //               top: Radius.circular(20),
  //             ),
  //             child: SafeArea(
  //               top: false,
  //               child: SingleChildScrollView(
  //                 physics: const BouncingScrollPhysics(),
  //                 padding: EdgeInsets.fromLTRB(
  //                   gutter,
  //                   12,
  //                   gutter,
  //                   20,
  //                 ),
  //                 child: Column(
  //                   mainAxisSize: MainAxisSize.min,
  //                   crossAxisAlignment: CrossAxisAlignment.start,
  //                   children: [
  //                     // Drag handle
  //                     Center(
  //                       child: Container(
  //                         width: 42,
  //                         height: 4,
  //                         margin: const EdgeInsets.only(bottom: 8),
  //                         decoration: BoxDecoration(
  //                           color: AppColors.textMuted.withOpacity(0.35),
  //                           borderRadius: BorderRadius.circular(10),
  //                         ),
  //                       ),
  //                     ),

  //                     // Header
  //                     Row(
  //                       crossAxisAlignment: CrossAxisAlignment.center,
  //                       children: [
  //                         Expanded(
  //                           child: Text(
  //                             'Order #${order.id}',
  //                             style: AppTextStyles.h2(sheetContext),
  //                             overflow: TextOverflow.ellipsis,
  //                           ),
  //                         ),
  //                         IconButton(
  //                           onPressed: () {
  //                             Navigator.of(sheetContext).pop();
  //                           },
  //                           icon: const Icon(Icons.close),
  //                         ),
  //                       ],
  //                     ),

  //                     Text(
  //                       order.status.label,
  //                       style: AppTextStyles.body(sheetContext).copyWith(
  //                         color: AppColors.primaryRedDark,
  //                         fontWeight: FontWeight.w600,
  //                       ),
  //                     ),

  //                     const SizedBox(height: 16),

  //                     _detailRow(
  //                       sheetContext,
  //                       'Customer',
  //                       order.customerName,
  //                     ),

  //                     _detailRow(
  //                       sheetContext,
  //                       'Phone',
  //                       order.customerPhone,
  //                     ),

  //                     _detailRow(
  //                       sheetContext,
  //                       'Delivery address',
  //                       order.deliveryAddress,
  //                     ),

  //                     if (order.deliverySubAddress.isNotEmpty)
  //                       _detailRow(
  //                         sheetContext,
  //                         'Address details',
  //                         order.deliverySubAddress,
  //                       ),

  //                     _detailRow(
  //                       sheetContext,
  //                       'Payment',
  //                       order.paymentMethodLabel,
  //                     ),

  //                     const SizedBox(height: 12),

  //                     Text(
  //                       'Items',
  //                       style: AppTextStyles.h3(sheetContext),
  //                     ),

  //                     const SizedBox(height: 8),

  //                     ...order.items.map(
  //                       (item) => Padding(
  //                         padding: const EdgeInsets.only(bottom: 8),
  //                         child: Row(
  //                           crossAxisAlignment: CrossAxisAlignment.start,
  //                           children: [
  //                             Expanded(
  //                               child: Text(
  //                                 '${item.quantity} x ${item.name}',
  //                                 style: AppTextStyles.body(sheetContext),
  //                               ),
  //                             ),
  //                             const SizedBox(width: 12),
  //                             Text(
  //                               '₹${(item.price * item.quantity).toStringAsFixed(2)}',
  //                               style: AppTextStyles.body(sheetContext),
  //                             ),
  //                           ],
  //                         ),
  //                       ),
  //                     ),

  //                     const Divider(
  //                       color: AppColors.border,
  //                     ),

  //                     if (order.itemTotal > 0)
  //                       _detailRow(
  //                         sheetContext,
  //                         'Items total',
  //                         _money(order.itemTotal),
  //                       ),

  //                     if (order.deliveryFee > 0)
  //                       _detailRow(
  //                         sheetContext,
  //                         'Delivery fee',
  //                         _money(order.deliveryFee),
  //                       ),

  //                     if (order.taxes > 0)
  //                       _detailRow(
  //                         sheetContext,
  //                         'Taxes',
  //                         _money(order.taxes),
  //                       ),

  //                     _detailRow(
  //                       sheetContext,
  //                       'Total',
  //                       _money(order.total),
  //                     ),
  //                   ],
  //                 ),
  //               ),
  //             ),
  //           ),
  //         ),
  //       );
  //     },
  //   );
  // }

  void _showOrderDetails(
    BuildContext context,
    OrderHistoryItemModel historyItem,
  ) {
    final order = historyItem.order;
    final totalItemCount =
        order.items.fold<int>(0, (count, item) => count + item.quantity);
    final orderItemsHeading = order.items.isEmpty
        ? 'Order Details'
        : '${order.items.first.name}'
            '${order.items.length > 1 ? ' + ${order.items.length - 1} more' : ''}';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      showDragHandle: false,
      barrierColor: Colors.black54,
      isDismissible: true,
      enableDrag: true,
      builder: (sheetContext) {
        final mediaQuery = MediaQuery.of(sheetContext);

        final maxSheetHeight =
            mediaQuery.size.height - mediaQuery.padding.top - 24;

        return AppBottomSheetFrame(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(context.h(20)),
            ),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: maxSheetHeight,
            ),
            child: SafeArea(
              top: false,
              left: false,
              right: false,
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            orderItemsHeading,
                            maxLines: 2,
                            style: AppTextStyles.h2(sheetContext),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),

                    Text(
                      order.status.label,
                      style: AppTextStyles.body(sheetContext).copyWith(
                        color: _orderStatusColor(order.status),
                        fontWeight: FontWeight.w600,
                      ),
                    ),

                    const BottomSheetHeadingSpacing(),

                    _detailRow(
                      sheetContext,
                      'Order ID',
                      order.id,
                    ),

                    _detailRow(
                      sheetContext,
                      'Customer',
                      order.customerName,
                    ),

                    _detailRow(
                      sheetContext,
                      'Phone',
                      order.customerPhone,
                    ),

                    _detailRow(
                      sheetContext,
                      'Address',
                      [
                        order.deliveryAddress,
                        order.deliverySubAddress,
                      ].where((part) => part.trim().isNotEmpty).join(', '),
                    ),

                    _detailRow(
                      sheetContext,
                      'Payment',
                      order.paymentMethodLabel,
                    ),

                    SizedBox(height: context.h(12)),

                    Text(
                      'Items',
                      style: AppTextStyles.h3(sheetContext),
                    ),

                    SizedBox(height: context.h(5)),

                    ...order.items.map(
                      (item) => Padding(
                        padding: EdgeInsets.only(bottom: context.h(8)),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                '${item.quantity} x ${item.name}${item.size == null ? '' : ' (${item.size})'}${item.isExtra && item.extraFor != null ? ' (Extra for ${item.extraFor})' : ''}',
                                style: AppTextStyles.body(sheetContext)
                                    .copyWith(color: AppColors.primaryRedDark),
                              ),
                            ),
                            SizedBox(width: context.w(24)),
                            Text(
                              '₹${(item.price * item.quantity).toStringAsFixed(2)}',
                              style: AppTextStyles.body(sheetContext)
                                  .copyWith(color: AppColors.primaryRedDark),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const Divider(
                      color: AppColors.border,
                    ),

                    _detailRow(
                      sheetContext,
                      'Total items',
                      '$totalItemCount',
                    ),

                    ...order.billLines
                        .where((line) => line.label != 'Items total')
                        .map(
                          (line) => _detailRow(
                            sheetContext,
                            line.label,
                            line.formattedAmount,
                          ),
                        ),

                    _detailRow(
                      sheetContext,
                      'Total',
                      _money(order.total),
                      valueColor: AppColors.primaryRedDark,
                    ),

                    if (order.hasRewardRedemption)
                      _detailRow(
                        sheetContext,
                        'Rewards used',
                        '${order.rewardPointsUsed} pts '
                            '(${formatBillAmount(-order.rewardDiscount)})',
                      ),

                    if (order.rewardPointsEarned > 0)
                      _detailRow(
                        sheetContext,
                        'Rewards earned',
                        '${order.rewardPointsEarned} pts',
                      ),

                    if (order.paymentMethod == PaymentMethod.online &&
                        order.isUnpaid &&
                        order.status != OrderStatus.cancelled) ...[
                      SizedBox(height: context.h(12)),
                      PayPendingOrderButton(order: order),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _detailRow(
    BuildContext context,
    String label,
    String value, {
    Color? valueColor,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: context.h(8)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: context.h(120),
            child: Text(label, style: AppTextStyles.bodySmall(context)),
          ),
          Expanded(
            child: Text(
              value,
              style: AppTextStyles.body(context).copyWith(color: valueColor),
            ),
          ),
        ],
      ),
    );
  }

  String _money(double value) => '₹${value.toStringAsFixed(2)}';
}
