import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rdx_admin/core/theme/app_colors.dart';
import 'package:rdx_admin/models/order_model.dart';
import 'package:rdx_admin/providers/live_orders_provider.dart';
import 'package:rdx_admin/screens/order/bill_settlement_screen.dart';
import 'package:rdx_admin/screens/order/create_order_screen.dart';
import 'package:rdx_admin/screens/order/live_orders_screen.dart';
import 'package:rdx_admin/services/order_service.dart';
import 'package:rdx_admin/widgets/dialogs/rdx_notice_dialog.dart';
import 'package:rdx_admin/widgets/reusable_widgets/empty_state.dart';
import 'package:rdx_admin/widgets/reusable_widgets/loading_indicator.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_header.dart';

final orderDetailProvider =
    StreamProvider.family<OrderModel?, String>((ref, orderId) {
  if (orderId.trim().isEmpty) return Stream<OrderModel?>.value(null);
  return OrderService().watchOrderById(orderId);
});

class OrderDetailsScreen extends ConsumerWidget {
  final String orderId;
  final bool readOnly;

  const OrderDetailsScreen({
    super.key,
    required this.orderId,
    this.readOnly = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orderState = ref.watch(orderDetailProvider(orderId));
    final colors = AppColors.of(context);

    return orderState.when(
      loading: () => Scaffold(
        backgroundColor: colors.background,
        body: const Column(
          children: [
            RdxHeader(title: 'Order and Billing Details', showBackButton: true),
            Expanded(child: LoadingIndicator()),
          ],
        ),
      ),
      error: (error, _) => Scaffold(
        backgroundColor: colors.background,
        body: Column(
          children: [
            const RdxHeader(
              title: 'Order and Billing Details',
              showBackButton: true,
            ),
            Expanded(
                child: EmptyState(message: 'Failed to load order.\n$error')),
          ],
        ),
      ),
      data: (order) {
        if (order == null) {
          return Scaffold(
            backgroundColor: colors.background,
            body: const Column(
              children: [
                RdxHeader(
                  title: 'Order and Billing Details',
                  showBackButton: true,
                ),
                Expanded(child: EmptyState(message: 'Order not found.')),
              ],
            ),
          );
        }

        return BillSettlementScreen(
          key: ValueKey(order.id),
          bill: BillSettlementData.fromOrder(order),
          order: order,
          readOnly: readOnly,
          onClose: () => Navigator.of(context).pop(),
          onReadOnlyAction: readOnly
              ? () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const LiveOrdersScreen(),
                    ),
                  );
                }
              : null,
          onEditOrder: readOnly ? null : () => _editOrder(context, ref, order),
          onTerminateOrder:
              readOnly ? null : () => _terminateOrder(context, ref, order),
          onOrderUpdated: () => _refreshOrder(ref, order.id),
          onSettled: (settledOrder) {
            ref.invalidate(orderDetailProvider(order.id));
            ref.read(liveOrdersProvider).applyOrderUpdate(settledOrder);
          },
        );
      },
    );
  }

  Future<void> _editOrder(
    BuildContext context,
    WidgetRef ref,
    OrderModel order,
  ) async {
    if (order.orderSource == OrderSource.app ||
        order.status != OrderStatus.pending ||
        order.isPaid) {
      return;
    }

    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PlaceOrderScreen(editOrder: order),
      ),
    );
    if (!context.mounted || updated != true) return;
    await _refreshOrder(ref, order.id);
  }

  Future<void> _terminateOrder(
    BuildContext context,
    WidgetRef ref,
    OrderModel order,
  ) async {
    if (order.status == OrderStatus.cancelled ||
        order.status == OrderStatus.delivered) {
      return;
    }

    final confirmed = await RdxNoticeDialog.showConfirmation(
      context,
      title: 'Terminate order?',
      message: 'This will cancel the order. It will be kept in history and '
          'shown under the Cancelled tab. This cannot be undone.',
      cancelButtonLabel: 'Keep order',
      confirmButtonLabel: 'Terminate',
    );
    if (confirmed != true) return;

    try {
      await OrderService().updateOrderStatus(
        orderId: order.id,
        newStatus: OrderStatus.cancelled,
      );
      if (!context.mounted) return;
      await _refreshOrder(ref, order.id);
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to terminate order. $error')),
      );
    }
  }

  Future<void> _refreshOrder(WidgetRef ref, String id) async {
    ref.invalidate(orderDetailProvider(id));
    await ref.read(liveOrdersProvider).load();
  }
}
