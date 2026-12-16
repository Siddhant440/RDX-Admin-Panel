import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/responsive.dart';
import '../../widgets/app_back_button.dart';
import '../../widgets/custom_button.dart';

class SupportTopicDetailScreen extends StatelessWidget {
  final String topicId;

  const SupportTopicDetailScreen({
    super.key,
    required this.topicId,
  });

  @override
  Widget build(BuildContext context) {
    final topic = _SupportTopicData.byId(topicId);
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
        title: Text(
          topic?.title ?? 'Help',
          style: AppTextStyles.h3(context),
        ),
      ),
      body: topic == null
          ? Center(
              child: Text(
                'This help topic could not be found.',
                style: AppTextStyles.body(context),
              ),
            )
          : ListView(
              padding: context.defaultScreenPadding(
                top: context.h(8),
                bottom: context.h(28),
              ),
              children: [
                _TopicHeader(topic: topic),
                SizedBox(height: context.h(20)),
                for (final section in topic.sections) ...[
                  _TopicSection(section: section),
                  SizedBox(height: context.h(16)),
                ],
                SizedBox(height: context.h(8)),
                CustomButton(
                  label: 'Contact Support',
                  onPressed: () => context.push(AppRoutes.contactSupport),
                ),
              ],
            ),
    );
  }
}

class _TopicHeader extends StatelessWidget {
  final _SupportTopicData topic;

  const _TopicHeader({required this.topic});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(context.w(16)),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(context.w(14)),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: context.w(44),
            height: context.w(44),
            decoration: BoxDecoration(
              color: AppColors.primaryRedDark.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              topic.icon,
              color: AppColors.primaryRedDark,
              size: context.w(22),
            ),
          ),
          SizedBox(width: context.w(12)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(topic.title, style: AppTextStyles.h3(context)),
                SizedBox(height: context.h(6)),
                Text(
                  topic.summary,
                  style: AppTextStyles.body(context).copyWith(
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TopicSection extends StatelessWidget {
  final _SupportTopicSection section;

  const _TopicSection({required this.section});

  @override
  Widget build(BuildContext context) {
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
          Text(
            section.title,
            style: AppTextStyles.bodyLargeSemi(context),
          ),
          SizedBox(height: context.h(8)),
          Text(
            section.body,
            style: AppTextStyles.body(context).copyWith(
              color: AppColors.textSecondary,
              height: 1.5,
            ),
          ),
          if (section.bullets.isNotEmpty) ...[
            SizedBox(height: context.h(10)),
            for (final bullet in section.bullets)
              Padding(
                padding: EdgeInsets.only(bottom: context.h(8)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(top: context.h(7)),
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: AppColors.primaryRedDark,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    SizedBox(width: context.w(10)),
                    Expanded(
                      child: Text(
                        bullet,
                        style: AppTextStyles.body(context).copyWith(
                          color: AppColors.textSecondary,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _SupportTopicSection {
  final String title;
  final String body;
  final List<String> bullets;

  const _SupportTopicSection({
    required this.title,
    required this.body,
    this.bullets = const [],
  });
}

class _SupportTopicData {
  final String id;
  final String title;
  final String summary;
  final IconData icon;
  final List<_SupportTopicSection> sections;

  const _SupportTopicData({
    required this.id,
    required this.title,
    required this.summary,
    required this.icon,
    required this.sections,
  });

  static _SupportTopicData? byId(String id) {
    for (final topic in _topics) {
      if (topic.id == id) return topic;
    }
    return null;
  }

  static const _topics = [
    _SupportTopicData(
      id: 'orders',
      title: 'Orders',
      summary:
          'Everything about placing, tracking, and finding your orders in the app.',
      icon: Icons.receipt_long_outlined,
      sections: [
        _SupportTopicSection(
          title: 'Place an order',
          body:
              'Choose your menu items, review the cart, select a delivery address and payment method, then tap Place Order. The app calculates the item total, delivery fee, taxes, coupons, offers, and reward discounts before you confirm.',
          bullets: [
            'Check the item quantities and selected sizes before placing the order.',
            'A delivery address and payment choice are required before checkout can continue.',
            'The order is confirmed only after the checkout process succeeds.',
          ],
        ),
        _SupportTopicSection(
          title: 'Understand order status',
          body:
              'Your order moves through clear stages so you always know what is happening.',
          bullets: [
            'Payment Pending: online payment is still waiting for confirmation.',
            'Pending: your order has been received and is waiting to be prepared.',
            'Preparing: the kitchen has started preparing your order.',
            'Out for Delivery: your order is on its way.',
            'Delivered: the order has been completed.',
            'Cancelled: the order was stopped and is kept in your history.',
          ],
        ),
        _SupportTopicSection(
          title: 'Track and review',
          body:
              'Open Orders from the bottom navigation to see active and past orders. Tap an active order to view live status updates, payment details, item totals, and the delivery address.',
          bullets: [
            'Use Track Order to see the current progress.',
            'For an unpaid online order, retry payment from the order screen.',
            'Your order ID is the fastest reference when contacting support.',
          ],
        ),
        _SupportTopicSection(
          title: 'Change an address',
          body:
              'An address can only be changed before the order is out for delivery. Contact support immediately with your order ID if the address is incorrect.',
        ),
      ],
    ),
    _SupportTopicData(
      id: 'payments',
      title: 'Payments',
      summary:
          'Learn how checkout charges, payment status, and refunds are handled.',
      icon: Icons.payments_outlined,
      sections: [
        _SupportTopicSection(
          title: 'Payment methods',
          body:
              'Checkout supports the payment methods available for your order, including cash on delivery and online payment. The available options can change based on order and account settings.',
        ),
        _SupportTopicSection(
          title: 'Payment pending',
          body:
              'If an online payment is not confirmed, the order remains in Payment Pending. Preparation does not begin until payment is confirmed.',
          bullets: [
            'Retry payment from Track Order or the order confirmation screen.',
            'Do not place a second order unless the first payment is clearly unsuccessful.',
            'If a payment was debited but the status still says pending, contact support with the order ID and payment reference.',
          ],
        ),
        _SupportTopicSection(
          title: 'Charges and bill details',
          body:
              'The checkout bill shows the item total, delivery fee, taxes, coupon or offer discounts, and any reward points used. The final amount is calculated at checkout and shown before you place the order.',
        ),
        _SupportTopicSection(
          title: 'Refunds',
          body:
              'Approved refunds are returned to the original payment method where possible. Banks and UPI providers may take additional time to show the credit.',
          bullets: [
            'A cancelled unpaid order has no payment to refund.',
            'Cash on delivery orders do not receive a payment refund.',
            'Keep your order ID and payment reference ready when asking for help.',
          ],
        ),
      ],
    ),
    _SupportTopicData(
      id: 'rewards',
      title: 'Rewards',
      summary: 'How reward points are earned, shown, redeemed, and adjusted.',
      icon: Icons.stars_outlined,
      sections: [
        _SupportTopicSection(
          title: 'Earn points',
          body:
              'Points are earned on eligible paid and delivered orders. The points shown for an order are calculated from the eligible order value and the current rewards rules.',
          bullets: [
            'Only completed eligible orders receive earned points.',
            'A cancelled order can reverse points that were earned on it.',
            'Reward rules and availability may change from time to time.',
          ],
        ),
        _SupportTopicSection(
          title: 'Redeem points',
          body:
              'Open Rewards to see your balance and the points available for the current order. At checkout, choose how many available points to use; the reward discount is applied to the bill.',
          bullets: [
            'Your balance and the points available for an order can be different.',
            'The app applies the configured points-to-rupee value.',
            'Redeemed points are deducted when the order is placed.',
          ],
        ),
        _SupportTopicSection(
          title: 'Reward history',
          body:
              'The Rewards screen shows your wallet balance and recent reward transactions. Each entry identifies whether points were earned, redeemed, refunded, reversed, or adjusted.',
        ),
        _SupportTopicSection(
          title: 'Cancelled orders',
          body:
              'If points were redeemed on a cancelled order, eligible points can be refunded to your wallet. If points were earned on an order that is later cancelled, those earned points may be reversed.',
        ),
      ],
    ),
    _SupportTopicData(
      id: 'cancellations',
      title: 'Cancellations',
      summary:
          'When an order can be cancelled and what happens to payment and rewards.',
      icon: Icons.cancel_outlined,
      sections: [
        _SupportTopicSection(
          title: 'Cancel an order',
          body:
              'Cancellation is available only while the order is in an eligible early stage. Once preparation has started or the order is already out for delivery, cancellation may no longer be possible.',
          bullets: [
            'Open Orders and choose the active order you want to cancel.',
            'Select a cancellation reason and confirm the action.',
            'A cancellation request cannot be undone after it is accepted.',
          ],
        ),
        _SupportTopicSection(
          title: 'Cancellation fee',
          body:
              'A cancellation fee may apply when preparation has already started. The app shows the cancellation warning before you confirm.',
        ),
        _SupportTopicSection(
          title: 'Payment and refunds',
          body:
              'For a paid order, an approved refund is initiated to the original payment method where possible. Unpaid orders have no payment to refund, and cash on delivery orders do not receive a payment refund.',
        ),
        _SupportTopicSection(
          title: 'Rewards after cancellation',
          body:
              'Reward points used on a cancelled order can be returned to your wallet when eligible. Points previously earned on that order may be reversed.',
        ),
        _SupportTopicSection(
          title: 'Need help?',
          body:
              'If the cancel option is unavailable or you need help after cancellation, contact support with your order ID.',
        ),
      ],
    ),
  ];
}
