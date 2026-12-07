import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_colors.dart';
import '../models/order_model.dart';
import '../providers/order_provider.dart';
import '../services/razorpay_payment_service.dart';
import 'custom_button.dart';

class PayPendingOrderButton extends ConsumerStatefulWidget {
  const PayPendingOrderButton({
    super.key,
    required this.order,
    this.onPaymentComplete,
  });

  final OrderModel order;
  final ValueChanged<OrderModel>? onPaymentComplete;

  @override
  ConsumerState<PayPendingOrderButton> createState() =>
      _PayPendingOrderButtonState();
}

class _PayPendingOrderButtonState extends ConsumerState<PayPendingOrderButton> {
  bool _isPaying = false;

  Future<void> _pay() async {
    if (_isPaying) return;
    setState(() => _isPaying = true);
    try {
      final paidOrder =
          await ref.read(razorpayPaymentServiceProvider).payForOrder(
                orderId: widget.order.id,
                customerName: widget.order.customerName,
                customerPhone: widget.order.customerPhone,
              );
      if (!mounted) return;
      ref.read(orderControllerProvider.notifier).setCurrentOrder(paidOrder);
      widget.onPaymentComplete?.call(paidOrder);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Payment verified successfully.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error.toString().replaceFirst('Exception: ', ''),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isPaying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPendingOnlinePayment =
        widget.order.paymentMethod == PaymentMethod.online &&
            widget.order.isUnpaid &&
            widget.order.status != OrderStatus.cancelled;
    if (!isPendingOnlinePayment) return const SizedBox.shrink();

    return CustomButton(
      label: 'Retry Payment · ₹${widget.order.total.toStringAsFixed(2)}',
      onPressed: _pay,
      isLoading: _isPaying,
      color: AppColors.primaryRedDark,
    );
  }
}
