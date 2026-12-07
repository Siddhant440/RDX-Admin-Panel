import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/responsive.dart';
import '../../models/order_model.dart';
import '../../providers/order_provider.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/pay_pending_order_button.dart';
import '../../widgets/order_reward_dialog.dart';

class OrderConfirmationScreen extends ConsumerWidget {
  const OrderConfirmationScreen({
    super.key,
    required this.isCancelled,
    this.order,
  });

  final bool isCancelled;
  final OrderModel? order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final confirmedOrder = order ?? ref.watch(orderControllerProvider);
    final paymentPending = !isCancelled &&
        confirmedOrder != null &&
        confirmedOrder.paymentMethod == PaymentMethod.online &&
        confirmedOrder.isUnpaid;
    final statusColor = isCancelled
        ? AppColors.primaryRed
        : paymentPending
            ? AppColors.warning
            : AppColors.success;
    final gutter = context.screenGutter;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        automaticallyImplyLeading: false,
        leading: isCancelled
            ? IconButton(
                tooltip: 'Close',
                onPressed: () => context.go(AppRoutes.home),
                icon: const Icon(Icons.close, color: AppColors.textPrimary),
              )
            : null,
      ),
      body: SafeArea(
        child: confirmedOrder == null
            ? Center(
                child: Text(
                  'Order details are unavailable.',
                  style: AppTextStyles.body(context),
                ),
              )
            : Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: EdgeInsets.fromLTRB(
                        gutter,
                        context.h(16),
                        gutter,
                        context.h(20),
                      ),
                      children: [
                        Center(
                          child: Container(
                            width: context.w(104),
                            height: context.w(104),
                            decoration: BoxDecoration(
                              color: statusColor,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              paymentPending
                                  ? Icons.hourglass_top_rounded
                                  : Icons.check_rounded,
                              color: Colors.white,
                              size: context.w(58),
                            ),
                          ),
                        ),
                        SizedBox(height: context.h(20)),
                        Text(
                          isCancelled
                              ? 'Order Cancelled'
                              : paymentPending
                                  ? 'Payment Pending'
                                  : 'Order Placed Successfully!',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.h1(context).copyWith(
                            color: statusColor,
                          ),
                        ),
                        SizedBox(height: context.h(8)),
                        Text(
                          isCancelled
                              ? 'Your order has been cancelled.'
                              : paymentPending
                                  ? 'Your order will not be prepared until '
                                      'payment is confirmed. Retry payment now '
                                      'or later from Track Order.'
                                  : 'Your order is being prepared.',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.body(context).copyWith(
                            color: AppColors.textMuted,
                          ),
                        ),
                        SizedBox(height: context.h(24)),
                        _orderSummary(context, confirmedOrder),
                      ],
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      gutter,
                      context.h(12),
                      gutter,
                      context.h(16),
                    ),
                    child: isCancelled
                        ? CustomButton(
                            label: 'Close',
                            onPressed: () => context.go(AppRoutes.home),
                          )
                        : Column(
                            children: [
                              if (paymentPending) ...[
                                PayPendingOrderButton(order: confirmedOrder),
                                SizedBox(height: context.h(10)),
                              ],
                              CustomButton(
                                label: paymentPending
                                    ? 'Track Order / Retry Later'
                                    : 'Track Order',
                                trailingIcon: Icons.arrow_forward,
                                onPressed: () => context.push(
                                  AppRoutes.trackOrder,
                                  extra: confirmedOrder,
                                ),
                              ),
                              SizedBox(height: context.h(10)),
                              CustomButton(
                                label: 'Return to Home',
                                type: CustomButtonType.secondary,
                                onPressed: () =>
                                    _returnToHome(context, confirmedOrder),
                              ),
                            ],
                          ),
                  ),
                ],
              ),
      ),
    );
  }

  void _returnToHome(BuildContext context, OrderModel order) {
    context.go(AppRoutes.home);

    final points = order.rewardPointsEarned;
    if (points <= 0) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final dialogContext = rootNavigatorKey.currentContext;
      if (dialogContext == null) {
        debugPrint('Could not show the order rewards dialog: no navigator.');
        return;
      }
      unawaited(showOrderRewardDialog(dialogContext, points: points));
    });
  }

  Widget _orderSummary(BuildContext context, OrderModel order) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(context.w(16)),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(context.w(14)),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('ORDER SUMMARY', style: AppTextStyles.bodySmallSemi(context)),
          SizedBox(height: context.h(12)),
          _detailRow(context, 'Order ID', order.id),
          _detailRow(
            context,
            'Placed',
            DateFormat('d MMM yyyy, h:mm a').format(order.createdAt),
          ),
          if (order.items.isNotEmpty) ...[
            SizedBox(height: context.h(8)),
            const Divider(color: AppColors.border),
            ...order.items.map(
              (item) => Padding(
                padding: EdgeInsets.symmetric(vertical: context.h(8)),
                child: Row(
                  children: [
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: context.w(14),
                        vertical: context.h(5),
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceLight,
                        borderRadius: BorderRadius.circular(context.h(8)),
                      ),
                      child: Text(
                        '${item.quantity}x',
                        style: AppTextStyles.bodySmall(context),
                      ),
                    ),
                    SizedBox(width: context.w(14)),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (item.size?.isNotEmpty == true) ...[
                            Text(
                              item.size!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.bodySmallSemi(context)
                                  .copyWith(color: AppColors.primaryRed),
                            ),
                            SizedBox(height: context.h(2)),
                          ],
                          Text(
                            item.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.bodyLarge(context),
                          ),
                          if (item.isExtra && item.extraFor != null) ...[
                            SizedBox(height: context.h(2)),
                            Text(
                              'Extra for ${item.extraFor}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.bodySmall(context).copyWith(
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    SizedBox(width: context.w(12)),
                    Text(
                      _money(item.price),
                      style: AppTextStyles.bodyLarge(context),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const Divider(color: AppColors.border),
          _detailRow(context, 'Payment', order.paymentMethodLabel),
          _detailRow(context, 'Payment status', order.paymentStatus.label),
          ...order.billLines.map(
            (line) => _detailRow(
              context,
              line.label,
              line.formattedAmount,
              valueColor: line.isDeduction ? AppColors.success : null,
            ),
          ),
          SizedBox(height: context.h(4)),
          _detailRow(
            context,
            'Total',
            _money(order.total),
            emphasized: true,
          ),
          if (order.hasRewardRedemption ||
              order.rewardPointsReversed > 0 ||
              order.rewardPointsRefunded > 0) ...[
            SizedBox(height: context.h(8)),
            _rewardNote(context, order, isCancelled: isCancelled),
          ],
        ],
      ),
    );
  }

  Widget _detailRow(
    BuildContext context,
    String label,
    String value, {
    bool emphasized = false,
    Color? valueColor,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: context.h(4)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTextStyles.bodySmall(context)),
          SizedBox(width: context.w(12)),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: (emphasized
                      ? AppTextStyles.bodyLargeSemi(context)
                      : AppTextStyles.bodySmallSemi(context))
                  .copyWith(color: valueColor),
            ),
          ),
        ],
      ),
    );
  }

  Widget _rewardNote(
    BuildContext context,
    OrderModel order, {
    required bool isCancelled,
  }) {
    final message = isCancelled
        ? [
            if (order.rewardPointsRefunded > 0)
              'Refunded ${order.rewardPointsRefunded} reward points',
            if (order.rewardPointsReversed > 0)
              'Reversed ${order.rewardPointsReversed} earned points',
          ].join(' · ')
        : 'Paid with ${order.rewardPointsUsed} reward points '
            '(${formatBillAmount(-order.rewardDiscount)})'
            '${order.rewardPointsEarned > 0 ? ' · Earned ${order.rewardPointsEarned} pts' : ''}';
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(context.w(12)),
      decoration: BoxDecoration(
        color: (isCancelled ? AppColors.primaryRed : AppColors.success)
            .withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(context.w(10)),
      ),
      child: Row(
        children: [
          Icon(Icons.stars_rounded,
              color: isCancelled ? AppColors.primaryRed : AppColors.success,
              size: context.w(18)),
          SizedBox(width: context.w(8)),
          Expanded(
            child: Text(
              message,
              style: AppTextStyles.bodySmall(context).copyWith(
                color: isCancelled ? AppColors.primaryRed : AppColors.success,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _money(double value) => '₹${value.toStringAsFixed(2)}';
}
