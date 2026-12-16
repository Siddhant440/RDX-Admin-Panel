import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/responsive.dart';
import '../../widgets/app_back_button.dart';
import '../../widgets/contact_support_button.dart';

class HelpCenterScreen extends StatefulWidget {
  const HelpCenterScreen({super.key});

  @override
  State<HelpCenterScreen> createState() => _HelpCenterScreenState();
}

class _HelpCenterScreenState extends State<HelpCenterScreen> {
  /// Support-themed hero image.
  static const _heroImageAsset = 'assets/images/support/help.png';

  static const _faqs = [
    {
      'q': 'How do I earn rewards?',
      'a':
          'You earn points on eligible paid and delivered orders. Points can be redeemed for discounts on future orders, subject to the rewards rules shown in the Rewards section.',
    },
    {
      'q': 'What is the cancellation policy?',
      'a':
          'You can request cancellation while the order is still in an early status. Once preparation has started, cancellation may not be possible. See Legal → Cancellation & Refund Policy for full details.',
    },
    {
      'q': 'How do I track my order?',
      'a':
          'Open Orders from the bottom navigation and tap an active order to see its status and estimated time.',
    },
    {
      'q': 'How do refunds work?',
      'a':
          'Approved refunds are sent back to the original payment method where possible. Processing time depends on your bank or UPI provider. Contact Support with your order ID if you need help.',
    },
    {
      'q': 'Can I change my delivery address after ordering?',
      'a':
          'Address changes are only possible before the order is out for delivery. Contact Support as soon as possible with your order ID.',
    },
    {
      'q': 'How do referral rewards work?',
      'a':
          'Share your invite code from Profile → Refer & Earn. When a friend applies your code and meets the eligibility rules, both of you may receive points as described in that section.',
    },
  ];

  static const _topics = [
    _HelpTopic(
      label: 'Orders',
      subtitle: 'Status & history',
      assetPath: 'assets/images/support/support-orders.png',
      topicId: 'orders',
    ),
    _HelpTopic(
      label: 'Payments',
      subtitle: 'Charges & refunds',
      assetPath: 'assets/images/support/support-payments.png',
      topicId: 'payments',
    ),
    _HelpTopic(
      label: 'Rewards',
      subtitle: 'Points & redeem',
      assetPath: 'assets/images/support/support-rewards.png',
      topicId: 'rewards',
    ),
    _HelpTopic(
      label: 'Cancellations',
      subtitle: 'Cancel & refunds',
      assetPath: 'assets/images/support/support-cancellations.png',
      topicId: 'cancellations',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final gutter = context.screenGutter;
    const faqs = _faqs;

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
        title: Text('Help Center', style: AppTextStyles.h3(context)),
      ),
      body: ListView(
        padding: context.defaultScreenPadding(
          top: context.h(12),
          bottom: context.h(28),
        ),
        children: [
          // Image hero
          ClipRRect(
            borderRadius: BorderRadius.circular(context.w(18)),
            child: SizedBox(
              height: context.h(210),
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    _heroImageAsset,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _heroFallback(context),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.05),
                          Colors.black.withValues(alpha: 0.55),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: context.w(16),
                    right: context.w(16),
                    bottom: context.h(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Need help ?',
                          style: AppTextStyles.h2(context)
                              .copyWith(color: Colors.white),
                        ),
                        SizedBox(height: context.h(4)),
                        Text(
                          'Find answers about orders, payments, and rewards.',
                          style: AppTextStyles.bodySmall(context).copyWith(
                            color: Colors.white.withValues(alpha: 0.88),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: context.h(24)),

          // Quick topics with images
          Text(
            'QUICK TOPICS',
            style: AppTextStyles.bodySmallSemi(context).copyWith(
              letterSpacing: 0.8,
              color: AppColors.textMuted,
            ),
          ),
          SizedBox(height: context.h(12)),
          LayoutBuilder(
            builder: (context, constraints) {
              final gap = context.w(10);
              final tileWidth = (constraints.maxWidth - gap) / 2;
              return Wrap(
                spacing: gap,
                runSpacing: context.h(10),
                children: _topics.map((topic) {
                  return SizedBox(
                    width: tileWidth,
                    child: _TopicCard(topic: topic),
                  );
                }).toList(),
              );
            },
          ),
          SizedBox(height: context.h(28)),

          // FAQs
          Text(
            'Frequently asked',
            style: AppTextStyles.h3(context),
          ),
          SizedBox(height: context.h(12)),
          ...faqs.map(
            (faq) => _FaqTile(question: faq['q']!, answer: faq['a']!),
          ),
          SizedBox(height: context.h(24)),

          // Still need help
          Text(
            'Still need help?',
            style: AppTextStyles.h3(context),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: context.h(6)),
          Text(
            'Contact our team about orders or payments.',
            style: AppTextStyles.body(context)
                .copyWith(color: AppColors.textSecondary),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          SizedBox(height: context.h(16)),
          const ContactSupportButton(),
        ],
      ),
    );
  }

  Widget _heroFallback(BuildContext context) {
    return Container(
      color: AppColors.primaryRedDark,
      alignment: Alignment.center,
      child: Icon(
        Icons.support_agent_rounded,
        color: Colors.white.withValues(alpha: 0.35),
        size: context.w(72),
      ),
    );
  }
}

class _HelpTopic {
  final String label;
  final String subtitle;
  final String assetPath;
  final String topicId;

  const _HelpTopic({
    required this.label,
    required this.subtitle,
    required this.assetPath,
    required this.topicId,
  });
}

class _TopicCard extends StatelessWidget {
  const _TopicCard({required this.topic});

  final _HelpTopic topic;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(context.w(14)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(
          AppRoutes.supportTopicDetail,
          extra: topic.topicId,
        ),
        borderRadius: BorderRadius.circular(context.w(14)),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(context.w(14)),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: context.h(72),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      topic.assetPath,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        color: AppColors.surfaceLight,
                      ),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.45),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  context.w(12),
                  context.h(10),
                  context.w(12),
                  context.h(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      topic.label,
                      style: AppTextStyles.bodySemi(context)
                          .copyWith(color: AppColors.textPrimary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: context.h(2)),
                    Text(
                      topic.subtitle,
                      style: AppTextStyles.bodySmall(context)
                          .copyWith(color: AppColors.textMuted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FaqTile extends StatefulWidget {
  const _FaqTile({required this.question, required this.answer});

  final String question;
  final String answer;

  @override
  State<_FaqTile> createState() => _FaqTileState();
}

class _FaqTileState extends State<_FaqTile> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(bottom: context.h(10)),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(context.w(14)),
        border: Border.all(color: AppColors.border),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          onExpansionChanged: (expanded) {
            setState(() => _isExpanded = expanded);
          },
          trailing: Icon(
            _isExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
            color: _isExpanded ? AppColors.primaryRedDark : AppColors.textMuted,
          ),
          tilePadding: EdgeInsets.symmetric(
            horizontal: context.w(14),
            vertical: context.h(2),
          ),
          childrenPadding: EdgeInsets.fromLTRB(
            context.w(14),
            0,
            context.w(14),
            context.h(14),
          ),
          title: Text(
            widget.question,
            style: AppTextStyles.bodyLargeSemi(context)
                .copyWith(color: AppColors.textPrimary),
          ),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                widget.answer,
                style: AppTextStyles.body(context).copyWith(
                  color: AppColors.textSecondary,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
