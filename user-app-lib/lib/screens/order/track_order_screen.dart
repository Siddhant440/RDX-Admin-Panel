import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/responsive.dart';
import '../../models/order_model.dart';
import '../../providers/order_provider.dart';
import '../../widgets/app_back_button.dart';
import '../../widgets/contact_support_button.dart';
import '../../widgets/pay_pending_order_button.dart';

class TrackOrderScreen extends ConsumerStatefulWidget {
  final OrderModel? order;

  const TrackOrderScreen({super.key, this.order});

  @override
  ConsumerState<TrackOrderScreen> createState() => _TrackOrderScreenState();
}

class _TrackOrderScreenState extends ConsumerState<TrackOrderScreen>
    with WidgetsBindingObserver {
  OrderModel? _refreshedOrder;
  bool _isRefreshing = false;
  bool _isForeground = true;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshOrder());
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_isForeground) _refreshOrder();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isForeground = state == AppLifecycleState.resumed;
    if (_isForeground) _refreshOrder();
  }

  Future<void> _refreshOrder() async {
    if (_isRefreshing) return;

    final currentOrder =
        _refreshedOrder ?? widget.order ?? ref.read(orderControllerProvider);
    if (currentOrder == null) return;

    setState(() => _isRefreshing = true);
    try {
      final latestOrder =
          await ref.read(orderServiceProvider).fetchOrderById(currentOrder.id);
      if (!mounted) return;

      if (latestOrder == null) return;

      setState(() => _refreshedOrder = latestOrder);
    } catch (_) {
      // Keep the last known order visible when the network is unavailable.
    } finally {
      if (mounted) setState(() => _isRefreshing = false);
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final trackedOrder =
        _refreshedOrder ?? widget.order ?? ref.watch(orderControllerProvider);
    final gutter = context.screenGutter;
    final status = trackedOrder?.status;
    final isPreparing = status == OrderStatus.preparing;
    final isReady = status == OrderStatus.ready;
    final isDelivered = status == OrderStatus.delivered;
    final isCancelled = status == OrderStatus.cancelled;
    final isPaymentPending =
        trackedOrder?.paymentMethod == PaymentMethod.online &&
            trackedOrder?.isUnpaid == true &&
            !isCancelled;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        centerTitle: true,
        leading: Padding(
          padding: EdgeInsets.only(left: gutter),
          child: const AppBackButton(),
        ),
        title: Column(
          children: [
            Text('Track Order', style: AppTextStyles.h3(context)),
            if (trackedOrder != null)
              Text(
                trackedOrder.id,
                style: AppTextStyles.bodySmall(context).copyWith(
                  color: AppColors.textMuted,
                ),
              ),
          ],
        ),
      ),
      body: trackedOrder == null
          ? Center(
              child:
                  Text('No active order', style: AppTextStyles.body(context)),
            )
          : ListView(
              padding: EdgeInsets.fromLTRB(gutter, 12, gutter, 24),
              children: [
                // ETA header
                // Center(
                //   child: Column(
                //     children: [
                //       Text(
                //         isCancelled ? 'ORDER STATUS' : 'ESTIMATED ARRIVAL',
                //         style: AppTextStyles.bodySmall(context).copyWith(
                //           color: AppColors.primaryRedDark,
                //           letterSpacing: 0.8,
                //           fontWeight: FontWeight.w600,
                //         ),
                //       ),
                //       const SizedBox(height: 8),
                //       Text(
                //         isCancelled
                //             ? 'Order Cancelled'
                //             : DateFormat('h:mm a').format(eta),
                //         style: AppTextStyles.h1(context),
                //       ),
                //       if (!isCancelled) ...[
                //         const SizedBox(height: 8),
                //         Row(
                //           mainAxisSize: MainAxisSize.min,
                //           children: [
                //             Container(
                //               height: 8,
                //               width: 8,
                //               decoration: const BoxDecoration(
                //                 color: AppColors.primaryRedDark,
                //                 shape: BoxShape.circle,
                //               ),
                //             ),
                //             const SizedBox(width: 8),
                //             Text(
                //               'Arriving in approx. 12 mins',
                //               style: AppTextStyles.body(context),
                //             ),
                //           ],
                //         ),
                //       ],
                //     ],
                //   ),
                // ),
                // const SizedBox(height: 28),

                // Status timeline card
                Container(
                  padding: EdgeInsets.fromLTRB(
                    context.w(20),
                    context.h(24),
                    context.w(20),
                    context.h(20),
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(context.h(14)),
                  ),
                  child: isCancelled
                      ? Padding(
                          padding:
                              EdgeInsets.symmetric(vertical: context.w(24)),
                          child: Row(
                            children: [
                              Icon(Icons.cancel_outlined,
                                  color: AppColors.primaryRedDark,
                                  size: context.h(28)),
                              SizedBox(width: context.w(24)),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Order Cancelled',
                                        style: AppTextStyles.bodyLarge(context)
                                            .copyWith(
                                                fontWeight: FontWeight.w600)),
                                    SizedBox(height: context.h(2)),
                                    Text('This order has been cancelled.',
                                        style: AppTextStyles.bodySmall(context)
                                            .copyWith(
                                                color: AppColors.textMuted)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        )
                      : Column(
                          children: [
                            _statusStep(
                              context,
                              title: isPaymentPending
                                  ? 'Payment Pending'
                                  : 'Order Placed',
                              subtitle: isPaymentPending
                                  ? 'Complete payment to confirm your order'
                                  : 'Your order has been received',
                              time: DateFormat('h:mm a')
                                  .format(trackedOrder.placedAt),
                              isDone: true,
                              isActive: status == OrderStatus.pending,
                              icon: Icons.check,
                            ),
                            _statusStep(
                              context,
                              title: 'Preparing Order',
                              subtitle: 'Chef is handcrafting your selection',
                              time: null,
                              isDone: isPreparing || isReady || isDelivered,
                              isActive: isPreparing,
                              icon: Icons.restaurant,
                            ),
                            _statusStep(
                              context,
                              title: 'Out for Delivery',
                              subtitle: isReady
                                  ? 'Your order is ready and will be dispatched soon'
                                  : 'Courier will be assigned soon',
                              time: null,
                              isDone: isReady || isDelivered,
                              isActive: isReady,
                              icon: Icons.local_shipping_outlined,
                            ),
                            _statusStep(
                              context,
                              title: 'Delivered',
                              subtitle: 'Enjoy your meal',
                              time: null,
                              isDone: isDelivered,
                              isActive: false,
                              icon: Icons.home_outlined,
                              isLast: true,
                            ),
                          ],
                        ),
                ),
                SizedBox(height: context.h(16)),

                if (trackedOrder.paymentMethod == PaymentMethod.online &&
                    trackedOrder.isUnpaid &&
                    trackedOrder.status != OrderStatus.cancelled) ...[
                  PayPendingOrderButton(
                    order: trackedOrder,
                    onPaymentComplete: (order) {
                      if (mounted) setState(() => _refreshedOrder = order);
                    },
                  ),
                  SizedBox(height: context.h(12)),
                ],

                const ContactSupportButton(),
              ],
            ),
    );
  }

  Widget _statusStep(
    BuildContext context, {
    required String title,
    required String subtitle,
    required String? time,
    required bool isDone,
    required bool isActive,
    required IconData icon,
    bool isLast = false,
  }) {
    final color = isDone ? AppColors.primaryRedDark : AppColors.textMuted;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                height: context.h(48),
                width: context.w(48),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDone ? AppColors.primaryRedDark : Colors.transparent,
                  border: Border.all(color: color, width: context.w(2)),
                ),
                child: Icon(
                  icon,
                  color: isDone ? Colors.white : color,
                  size: context.h(18),
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: context.w(4),
                    margin: EdgeInsets.symmetric(vertical: context.h(4)),
                    color: isDone ? AppColors.primaryRedDark : AppColors.border,
                  ),
                ),
            ],
          ),
          SizedBox(width: context.w(16)),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(
                  bottom: isLast ? context.h(16) : context.h(36)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: AppTextStyles.bodyLarge(context).copyWith(
                            color: isDone || isActive
                                ? Colors.white
                                : AppColors.textMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(height: context.h(2)),
                        Text(
                          subtitle,
                          style: AppTextStyles.bodySmall(context).copyWith(
                            color: isActive
                                ? AppColors.primaryRedDark
                                : AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (time != null) ...[
                    SizedBox(width: context.w(16)),
                    Text(
                      time,
                      style: AppTextStyles.bodySmall(context).copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
