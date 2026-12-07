import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/errors/error_handler.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/responsive.dart';
import '../../core/router/app_router.dart';
import '../../models/order_model.dart';
import '../../providers/order_provider.dart';
import '../../widgets/app_back_button.dart';
import '../../widgets/custom_button.dart';

final cancelReasonProvider = StateProvider<String?>((ref) => null);

class CancelOrderScreen extends ConsumerStatefulWidget {
  final OrderModel? order;

  const CancelOrderScreen({super.key, this.order});

  @override
  ConsumerState<CancelOrderScreen> createState() => _CancelOrderScreenState();
}

class _CancelOrderScreenState extends ConsumerState<CancelOrderScreen> {
  final _reasons = const [
    'Changed my mind',
    'Ordered by mistake',
    'Delivery time too long',
    'Found a better option',
  ];

  bool _isCancelling = false;

  Widget _orderDetails(BuildContext context, OrderModel order) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _detailRow(context, 'Order ID', order.id),
        _detailRow(context, 'Status', order.status.label),
        _detailRow(context, 'Customer', order.customerName),
        _detailRow(context, 'Phone', order.customerPhone),
        _detailRow(
          context,
          'Address',
          [
            order.deliveryAddress,
            order.deliverySubAddress,
          ].where((part) => part.trim().isNotEmpty).join(', '),
        ),
        _detailRow(context, 'Payment', order.paymentMethodLabel),
        SizedBox(height: context.h(12)),
        Text('Items', style: AppTextStyles.h3(context)),
        SizedBox(height: context.h(12)),
        ...order.items.map(
          (item) => Padding(
            padding: EdgeInsets.only(bottom: context.h(8)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    '${item.quantity} x ${item.name}'
                    '${item.size == null ? '' : ' (${item.size})'}',
                    style: AppTextStyles.body(context)
                        .copyWith(color: AppColors.primaryRed),
                  ),
                ),
                SizedBox(width: context.w(24)),
                Text(
                  _money(item.price * item.quantity),
                  style: AppTextStyles.body(context)
                      .copyWith(color: AppColors.primaryRed),
                ),
              ],
            ),
          ),
        ),
        const Divider(color: AppColors.border),
        ...order.billLines.map(
          (line) => _detailRow(context, line.label, line.formattedAmount),
        ),
        _detailRow(context, 'Total', _money(order.total)),
        if (order.hasRewardRedemption)
          _detailRow(
            context,
            'Rewards used',
            '${order.rewardPointsUsed} pts '
                '(${formatBillAmount(-order.rewardDiscount)})',
          ),
      ],
    );
  }

  Widget _detailRow(BuildContext context, String label, String value) {
    return Padding(
      padding: EdgeInsets.only(bottom: context.h(8)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: context.h(120),
            child: Text(
              label,
              style: AppTextStyles.bodySmall(context),
            ),
          ),
          Expanded(child: Text(value, style: AppTextStyles.body(context))),
        ],
      ),
    );
  }

  String _money(double value) => '₹${value.toStringAsFixed(2)}';

  @override
  Widget build(BuildContext context) {
    final selectedReason = ref.watch(cancelReasonProvider);
    final gutter = context.screenGutter;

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
        title: Text('Cancel Order', style: AppTextStyles.h3(context)),
      ),
      body: ListView(
        padding: context.defaultScreenPadding(
          top: context.h(12),
          bottom: context.h(12),
        ),
        children: [
          Text(
            'Are you sure you want to\ncancel?',
            style: AppTextStyles.h1(context),
          ),
          SizedBox(height: context.h(14)),
          if (widget.order case final order?) ...[
            _orderDetails(context, order),
            SizedBox(height: context.h(24)),
          ],
          Container(
            padding: EdgeInsets.all(context.h(14)),
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(context.h(12)),
              border:
                  Border.all(color: AppColors.warning.withValues(alpha: 0.4)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: AppColors.warning,
                  size: context.h(20),
                ),
                SizedBox(width: context.w(10)),
                Expanded(
                  child: Text(
                    'A cancellation fee may apply as the chef has already started preparing your order. This action cannot be undone.',
                    style: AppTextStyles.bodySmall(context),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: context.h(24)),
          Text('SELECT A REASON', style: AppTextStyles.bodySmall(context)),
          SizedBox(height: context.h(12)),
          ..._reasons.map(
            (reason) => Padding(
              padding: EdgeInsets.only(bottom: context.h(10)),
              child: GestureDetector(
                onTap: () =>
                    ref.read(cancelReasonProvider.notifier).state = reason,
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: context.w(28),
                    vertical: context.h(14),
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(context.h(12)),
                    border: Border.all(
                      color: selectedReason == reason
                          ? AppColors.primaryRed
                          : Colors.transparent,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          reason,
                          style: AppTextStyles.bodyLarge(context),
                        ),
                      ),
                      Container(
                        height: context.h(22),
                        width: context.w(44),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: selectedReason == reason
                              ? AppColors.primaryRed
                              : Colors.transparent,
                          border: Border.all(
                            color: selectedReason == reason
                                ? AppColors.primaryRed
                                : AppColors.border,
                          ),
                        ),
                        child: selectedReason == reason
                            ? Icon(
                                Icons.check,
                                color: Colors.white,
                                size: context.h(14),
                              )
                            : null,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SizedBox(height: context.h(16)),
          CustomButton(
            label: 'Confirm Cancellation',
            isLoading: _isCancelling,
            disabledBackgroundColor: AppColors.surfaceElevated,
            disabledTextColor: AppColors.textSecondary,
            onPressed: selectedReason == null || _isCancelling
                ? null
                : () async {
                    setState(() => _isCancelling = true);
                    try {
                      final cancelledOrder = await ref
                          .read(orderControllerProvider.notifier)
                          .cancelOrder(
                            order: widget.order,
                            reason: selectedReason,
                          );
                      if (!context.mounted) return;
                      if (cancelledOrder == null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Could not find this order.'),
                          ),
                        );
                        return;
                      }

                      ref.read(cancelReasonProvider.notifier).state = null;
                      context.go(
                        AppRoutes.orderCancelled,
                        extra: cancelledOrder,
                      );
                    } catch (error, stackTrace) {
                      if (!context.mounted) return;
                      final exception = ErrorHandler.handle(
                        error,
                        stackTrace: stackTrace,
                        context: 'Orders',
                        operation: 'cancel order',
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(exception.message),
                        ),
                      );
                    } finally {
                      if (mounted) {
                        setState(() => _isCancelling = false);
                      }
                    }
                  },
          ),
          SizedBox(height: context.h(12)),
          Center(
            child: TextButton(
              onPressed: () => context.pop(),
              child: Text(
                'Keep Order',
                style: AppTextStyles.bodyLarge(context),
              ),
            ),
          ),
          SizedBox(height: context.h(16)),
        ],
      ),
    );
  }
}
