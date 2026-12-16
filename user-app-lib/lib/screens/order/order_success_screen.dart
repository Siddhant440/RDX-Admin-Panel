import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/responsive.dart';
import '../../core/router/app_router.dart';
import '../../models/order_model.dart';
import '../../providers/order_provider.dart';
import '../../widgets/custom_button.dart';

class OrderSuccessScreen extends ConsumerStatefulWidget {
  const OrderSuccessScreen({super.key});

  @override
  ConsumerState<OrderSuccessScreen> createState() => _OrderSuccessScreenState();
}

class _OrderSuccessScreenState extends ConsumerState<OrderSuccessScreen> {
  bool _isAddressExpanded = false;

  @override
  Widget build(BuildContext context) {
    final OrderModel? order = ref.watch(orderControllerProvider);
    final gutter = context.screenGutter;

    final deliveryAddress = order?.deliveryAddress.trim() ?? '';
    final deliverySubAddress = order?.deliverySubAddress.trim() ?? '';

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: _isAddressExpanded
            ? SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: _buildScrollableContent(
                  context,
                  order,
                  deliveryAddress,
                  deliverySubAddress,
                  gutter,
                ),
              )
            : LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: ConstrainedBox(
                    constraints:
                        BoxConstraints(minHeight: constraints.maxHeight),
                    child: IntrinsicHeight(
                      child: _buildFixedContent(
                        context,
                        order,
                        deliveryAddress,
                        deliverySubAddress,
                        gutter,
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // COLLAPSED STATE
  // ---------------------------------------------------------------------------

  Widget _buildFixedContent(
    BuildContext context,
    OrderModel? order,
    String deliveryAddress,
    String deliverySubAddress,
    double gutter,
  ) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: gutter),
      child: Column(
        children: [
          const SizedBox(height: 8),

          // Top header address
          _buildHeader(context, deliveryAddress),

          const Spacer(),

          _buildHeroImage(order),

          const SizedBox(height: 28),

          _buildOrderPlacedTitle(context),

          const SizedBox(height: 28),

          _buildSummaryCard(
            context,
            order,
            deliveryAddress,
            deliverySubAddress,
          ),

          if (order != null) ...[
            const SizedBox(height: 16),
            _buildBillCard(context, order),
          ],

          const Spacer(),

          _buildButtons(context, order),

          const SizedBox(height: 16),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // EXPANDED / SCROLLABLE STATE
  // ---------------------------------------------------------------------------

  Widget _buildScrollableContent(
    BuildContext context,
    OrderModel? order,
    String deliveryAddress,
    String deliverySubAddress,
    double gutter,
  ) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: gutter),
      child: Column(
        children: [
          const SizedBox(height: 8),

          // Top header remains unchanged.
          _buildHeader(context, deliveryAddress),

          const SizedBox(height: 40),

          _buildHeroImage(order),

          const SizedBox(height: 28),

          _buildOrderPlacedTitle(context),

          const SizedBox(height: 28),

          // Only the address inside this card is expanded.
          _buildSummaryCard(
            context,
            order,
            deliveryAddress,
            deliverySubAddress,
          ),

          if (order != null) ...[
            const SizedBox(height: 16),
            _buildBillCard(context, order),
          ],

          const SizedBox(height: 32),

          _buildButtons(context, order),

          const SizedBox(height: 16),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // HEADER
  // ---------------------------------------------------------------------------

  Widget _buildHeader(
    BuildContext context,
    String deliveryAddress,
  ) {
    return Row(
      children: [
        const Icon(
          Icons.location_on_outlined,
          color: AppColors.primaryRedDark,
          size: 18,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            deliveryAddress.isEmpty ? 'Delivery address' : deliveryAddress,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.bodyLarge(context),
          ),
        ),
        IconButton(
          onPressed: () => context.go(AppRoutes.home),
          icon: const Icon(
            Icons.close,
            color: AppColors.textMuted,
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // HERO
  // ---------------------------------------------------------------------------

  // Widget _buildHeroImage(OrderModel? order) {
  //   return SizedBox(
  //     height: 140,
  //     width: 140,
  //     child: Stack(
  //       clipBehavior: Clip.none,
  //       children: [
  //         Container(
  //           decoration: BoxDecoration(
  //             shape: BoxShape.circle,
  //             border: Border.all(
  //               color: AppColors.primaryRedDark,
  //               width: 2,
  //             ),
  //           ),
  //           child: ClipOval(
  //             child: _orderedItemImage(
  //               order?.items.isNotEmpty == true
  //                   ? order!.items.first.imageUrl
  //                   : '',
  //             ),
  //           ),
  //         ),
  //         Positioned(
  //           right: 0,
  //           bottom: 0,
  //           child: Container(
  //             height: 36,
  //             width: 36,
  //             decoration: const BoxDecoration(
  //               color: AppColors.primaryRedDark,
  //               shape: BoxShape.circle,
  //             ),
  //             child: const Icon(
  //               Icons.check,
  //               color: Colors.white,
  //               size: 20,
  //             ),
  //           ),
  //         ),
  //       ],
  //     ),
  //   );
  // }

  Widget _buildHeroImage(OrderModel? order) {
    return SizedBox(
      height: 140,
      width: 140,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.primaryRedDark,
                  width: 2,
                ),
              ),
              child: ClipOval(
                child: SizedBox.expand(
                  child: _orderedItemImage(
                    order?.items.isNotEmpty == true
                        ? order!.items.first.imageUrl
                        : '',
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              height: 36,
              width: 36,
              decoration: const BoxDecoration(
                color: AppColors.primaryRedDark,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TITLE
  // ---------------------------------------------------------------------------

  Widget _buildOrderPlacedTitle(BuildContext context) {
    return Column(
      children: [
        Text(
          'Order Placed',
          style: AppTextStyles.h1(context),
          textAlign: TextAlign.center,
        ),
        Text(
          'Successfully!',
          style: AppTextStyles.h1(context),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 10),
        Text(
          'Your gourmet experience is being prepared.',
          style: AppTextStyles.body(context).copyWith(
            color: AppColors.textMuted,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // SUMMARY CARD
  // ---------------------------------------------------------------------------

  Widget _buildSummaryCard(
    BuildContext context,
    OrderModel? order,
    String deliveryAddress,
    String deliverySubAddress,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ORDER ID',
                      style: AppTextStyles.bodySmall(context),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${order?.id ?? '-'}',
                      style: AppTextStyles.bodyLarge(context).copyWith(
                        color: AppColors.primaryRedDark,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Divider(
              color: AppColors.border,
              height: 1,
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 40,
                width: 40,
                decoration: BoxDecoration(
                  color: AppColors.primaryRedDark.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.delivery_dining,
                  color: AppColors.primaryRedDark,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildDeliveryAddress(
                  context,
                  deliveryAddress,
                  deliverySubAddress,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // DELIVERY ADDRESS
  // ---------------------------------------------------------------------------

  Widget _buildBillCard(BuildContext context, OrderModel order) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('BILL DETAILS', style: AppTextStyles.bodySmall(context)),
          const SizedBox(height: 12),
          ...order.billLines.map((line) => _billRow(context, line)),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Divider(color: AppColors.border, height: 1),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Total', style: AppTextStyles.bodyLarge(context)),
              Text(
                formatBillAmount(order.total),
                style: AppTextStyles.h3(context)
                    .copyWith(color: AppColors.primaryRedDark),
              ),
            ],
          ),
          if (order.hasRewardRedemption) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.success.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.stars_rounded,
                      color: AppColors.success, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Paid with ${order.rewardPointsUsed} reward points '
                      '(${formatBillAmount(-order.rewardDiscount)})',
                      style: AppTextStyles.bodySmall(context)
                          .copyWith(color: AppColors.success),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (order.rewardPointsEarned > 0) ...[
            const SizedBox(height: 8),
            Text(
              'You earned ${order.rewardPointsEarned} reward points on this order.',
              style: AppTextStyles.bodySmall(context)
                  .copyWith(color: AppColors.textMuted),
            ),
          ],
        ],
      ),
    );
  }

  Widget _billRow(BuildContext context, OrderBillLine line) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(line.label, style: AppTextStyles.body(context)),
          ),
          const SizedBox(width: 12),
          Text(
            line.formattedAmount,
            style: AppTextStyles.bodyLarge(context).copyWith(
              color: line.isDeduction ? AppColors.success : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDeliveryAddress(
    BuildContext context,
    String address,
    String subAddress,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'DELIVERY TO',
          style: AppTextStyles.bodySmall(context),
        ),
        const SizedBox(height: 3),
        LayoutBuilder(
          builder: (context, constraints) {
            final addressStyle = AppTextStyles.bodyLarge(context);

            final textPainter = TextPainter(
              text: TextSpan(
                text: address.isEmpty ? 'Delivery address' : address,
                style: addressStyle,
              ),
              maxLines: 2,
              textDirection: Directionality.of(context),
            );

            textPainter.layout(
              maxWidth: constraints.maxWidth,
            );

            final isLongAddress = textPainter.didExceedMaxLines;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedSize(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeInOut,
                  alignment: Alignment.topLeft,
                  child: Text(
                    address.isEmpty ? 'Delivery address' : address,
                    maxLines: _isAddressExpanded ? null : 2,
                    overflow: _isAddressExpanded
                        ? TextOverflow.visible
                        : TextOverflow.ellipsis,
                    style: addressStyle,
                  ),
                ),
                if (subAddress.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    subAddress,
                    style: AppTextStyles.bodySmall(context).copyWith(
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
                if (isLongAddress) ...[
                  SizedBox(height: context.h(5)),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      setState(() {
                        _isAddressExpanded = !_isAddressExpanded;
                      });
                    },
                    child: Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _isAddressExpanded ? 'Show less' : 'Show more',
                            style: AppTextStyles.bodySmall(context).copyWith(
                              color: AppColors.primaryRedDark,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            _isAddressExpanded
                                ? Icons.keyboard_arrow_up
                                : Icons.keyboard_arrow_down,
                            color: AppColors.primaryRedDark,
                            size: 18,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // BUTTONS
  // ---------------------------------------------------------------------------

  Widget _buildButtons(
    BuildContext context,
    OrderModel? order,
  ) {
    return Column(
      children: [
        CustomButton(
          label: 'Track Order',
          trailingIcon: Icons.arrow_forward,
          onPressed: () => context.push(
            AppRoutes.trackOrder,
            extra: order,
          ),
        ),
        const SizedBox(height: 12),
        CustomButton(
          label: 'Back to Home',
          type: CustomButtonType.secondary,
          onPressed: () => context.go(AppRoutes.home),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // IMAGE
  // ---------------------------------------------------------------------------

  Widget _orderedItemImage(String imageUrl) {
    if (imageUrl.trim().isEmpty) {
      return Container(
        color: AppColors.surfaceLight,
        child: const Icon(
          Icons.restaurant,
          color: AppColors.textMuted,
          size: 48,
        ),
      );
    }

    return CachedNetworkImage(
      imageUrl: imageUrl,
      fit: BoxFit.cover,
      placeholder: (_, __) => Container(
        color: AppColors.surfaceLight,
      ),
      errorWidget: (_, __, ___) => Container(
        color: AppColors.surfaceLight,
        child: const Icon(
          Icons.restaurant,
          color: AppColors.textMuted,
          size: 48,
        ),
      ),
    );
  }
}
