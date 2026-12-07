import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import 'package:rdx_app/core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/responsive.dart';
import '../../models/order_model.dart';
import '../../providers/order_provider.dart';
import '../../widgets/app_back_button.dart';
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
                //           color: AppColors.primaryRed,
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
                //                 color: AppColors.primaryRed,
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
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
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
                                  color: AppColors.primaryRed,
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
                              subtitle: 'Courier will be assigned soon',
                              time: null,
                              isDone: isDelivered,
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

                // Order summary card
                Container(
                  padding: EdgeInsets.all(context.h(16)),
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
                          Text(
                            'ORDER SUMMARY',
                            style: AppTextStyles.bodySmall(context).copyWith(
                              letterSpacing: 0.6,
                            ),
                          ),
                          // Text(
                          //   'View Receipt ›',
                          //   style: AppTextStyles.body(context).copyWith(
                          //     color: AppColors.primaryRed,
                          //     fontWeight: FontWeight.w600,
                          //   ),
                          // ),
                        ],
                      ),
                      SizedBox(height: context.h(14)),
                      ...trackedOrder.items.map(
                        (item) => Padding(
                          padding: EdgeInsets.only(bottom: context.h(12)),
                          child: Row(
                            children: [
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: context.w(16),
                                  vertical: context.h(4),
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceLight,
                                  borderRadius:
                                      BorderRadius.circular(context.h(8)),
                                ),
                                child: Text(
                                  '${item.quantity}x',
                                  style: AppTextStyles.bodySmall(context),
                                ),
                              ),
                              SizedBox(width: context.w(24)),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (item.size != null) ...[
                                      Text(
                                        item.size!,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyles.bodySmall(context)
                                            .copyWith(
                                          color: AppColors.primaryRed,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      SizedBox(height: context.h(2)),
                                    ],
                                    Text(
                                      item.name,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.bodyLarge(context),
                                    ),
                                    if (item.isExtra &&
                                        item.extraFor != null) ...[
                                      SizedBox(height: context.h(2)),
                                      Text(
                                        'Extra for ${item.extraFor}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyles.bodySmall(context)
                                            .copyWith(
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              SizedBox(width: context.w(16)),
                              Text(
                                '₹${item.price.toStringAsFixed(2)}',
                                style: AppTextStyles.bodyLarge(context),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Divider(color: AppColors.border, height: context.h(1)),
                      SizedBox(height: context.h(12)),
                      ...trackedOrder.billLines.map(
                        (line) => Padding(
                          padding: EdgeInsets.only(bottom: context.h(8)),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  line.label,
                                  style: AppTextStyles.bodySmall(context),
                                ),
                              ),
                              Text(
                                line.formattedAmount,
                                style: AppTextStyles.bodySmallSemi(context)
                                    .copyWith(
                                  color: line.isDeduction
                                      ? AppColors.success
                                      : null,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (trackedOrder.hasRewardRedemption)
                        Padding(
                          padding: EdgeInsets.only(bottom: context.h(8)),
                          child: Text(
                            'Paid with ${trackedOrder.rewardPointsUsed} reward points',
                            style: AppTextStyles.bodySmall(context)
                                .copyWith(color: AppColors.success),
                          ),
                        ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            isPaymentPending ? 'TOTAL' : 'TOTAL PAID',
                            style: AppTextStyles.bodySmall(context).copyWith(
                              letterSpacing: 0.6,
                            ),
                          ),
                          Text(
                            '₹${trackedOrder.totalPaid.toStringAsFixed(2)}',
                            style: AppTextStyles.h3(context).copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SizedBox(height: context.h(20)),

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

                SizedBox(
                  height: context.h(44),
                  child: OutlinedButton(
                    onPressed: () => context.push(AppRoutes.contactSupport),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(context.h(24)),
                      ),
                    ),
                    child: Text(
                      'Contact Support',
                      style: AppTextStyles.body(context).copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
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
    final color = isDone ? AppColors.primaryRed : AppColors.textMuted;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                height: context.h(36),
                width: context.w(72),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDone ? AppColors.primaryRed : Colors.transparent,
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
                    color: isDone ? AppColors.primaryRed : AppColors.border,
                  ),
                ),
            ],
          ),
          SizedBox(width: context.w(12)),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(
                  bottom: isLast ? context.h(9) : context.h(21)),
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
                                ? AppColors.primaryRed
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
