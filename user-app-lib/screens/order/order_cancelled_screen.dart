import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/responsive.dart';
import '../../core/router/app_router.dart';
import '../../models/order_model.dart';
import '../../providers/order_provider.dart';
import '../../providers/order_history_provider.dart';
import '../../widgets/app_back_button.dart';
import '../../widgets/custom_button.dart';

class OrderCancelledScreen extends ConsumerWidget {
  final OrderModel? order;

  const OrderCancelledScreen({super.key, this.order});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final latestOrders = ref.watch(userOrdersProvider).valueOrNull ?? const [];
    final latestOrder = order == null
        ? null
        : latestOrders.where((item) => item.id == order!.id).firstOrNull;
    final cancelledOrder =
        latestOrder ?? order ?? ref.watch(orderControllerProvider);
    final gutter = context.screenGutter;
    // Refund = what was actually charged (paid orders only).
    final refundAmount =
        cancelledOrder?.isPaid == true ? cancelledOrder!.total : null;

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
        title: Text('Order Status', style: AppTextStyles.h3(context)),
      ),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: gutter),
          child: Column(
            children: [
              const SizedBox(height: 32),
              Container(
                height: 96,
                width: 96,
                decoration: const BoxDecoration(
                  color: AppColors.primaryRed,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check, color: Colors.white, size: 48),
              ),
              const SizedBox(height: 24),
              Text('Order Cancelled', style: AppTextStyles.h1(context)),
              const SizedBox(height: 12),
              Text(
                'Your order ${cancelledOrder?.id ?? '-'} has been\nsuccessfully cancelled.',
                style: AppTextStyles.body(context).copyWith(
                  color: AppColors.textMuted,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 28),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('STATUS', style: AppTextStyles.bodySmall(context)),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.success.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            refundAmount != null
                                ? 'Refund Initiated'
                                : 'No payment to refund',
                            style: AppTextStyles.bodySmall(context)
                                .copyWith(color: AppColors.success),
                          ),
                        ),
                      ],
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Divider(color: AppColors.border, height: 1),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Amount',
                                  style: AppTextStyles.body(context)),
                              const SizedBox(height: 6),
                              Text(
                                refundAmount == null
                                    ? '₹0.00'
                                    : formatBillAmount(refundAmount),
                                style: AppTextStyles.h2(context),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Estimated Time',
                                  style: AppTextStyles.body(context)),
                              const SizedBox(height: 6),
                              Text('3-5 Business Days',
                                  style: AppTextStyles.bodyLarge(context)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Divider(color: AppColors.border, height: 1),
                    ),
                    Row(
                      children: [
                        Text('Method', style: AppTextStyles.body(context)),
                        const SizedBox(width: 8),
                        const Icon(Icons.credit_card,
                            color: Colors.white, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Original Payment Method',
                            style: AppTextStyles.bodyLarge(context),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              GestureDetector(
                onTap: () => context.push(AppRoutes.contactSupport),
                child: Text(
                  'Need help? Contact Support →',
                  style: AppTextStyles.body(context).copyWith(
                    color: AppColors.primaryRed,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Spacer(),
              CustomButton(
                label: 'Return Home',
                onPressed: () => context.go(AppRoutes.home),
              ),
              const SizedBox(height: 12),
              CustomButton(
                label: 'Browse Menu',
                type: CustomButtonType.secondary,
                onPressed: () => context.go(AppRoutes.home),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
