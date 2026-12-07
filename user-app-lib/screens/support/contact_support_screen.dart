import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cloud_functions/cloud_functions.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/responsive.dart';
import '../../widgets/app_back_button.dart';

class ContactSupportScreen extends StatelessWidget {
  const ContactSupportScreen({super.key});

  // Verified contact channels from the existing project.
  static const _phoneNumber = '+919528714534';
  static const _emailAddress = 'kashyapshubhnesh@gmail.com';

  /// Support-themed hero image.
  static const _heroImageAsset = 'assets/images/support/support.png';

  @override
  Widget build(BuildContext context) {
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
        title: Text('Contact Support', style: AppTextStyles.h3(context)),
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
                          'We’re here to help',
                          style: AppTextStyles.h2(context)
                              .copyWith(color: Colors.white),
                        ),
                        SizedBox(height: context.h(4)),
                        Text(
                          'Questions about orders, payments, or your account ?',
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
          SizedBox(height: context.h(14)),

          // Response hint
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: context.w(14),
              vertical: context.h(12),
            ),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(context.w(12)),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Container(
                  width: context.w(8),
                  height: context.w(8),
                  decoration: const BoxDecoration(
                    color: AppColors.success,
                    shape: BoxShape.circle,
                  ),
                ),
                SizedBox(width: context.w(10)),
                Expanded(
                  child: Text(
                    'We aim to respond as quickly as possible.',
                    style: AppTextStyles.bodySmall(context)
                        .copyWith(color: AppColors.textSecondary),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: context.h(24)),

          Text(
            'CONTACT OPTIONS',
            style: AppTextStyles.bodySmallSemi(context).copyWith(
              letterSpacing: 0.8,
              color: AppColors.textMuted,
            ),
          ),
          SizedBox(height: context.h(12)),

          // Call
          _ContactTile(
            title: 'Call us',
            subtitle: 'Speak with the support team',
            trailingLabel: 'Phone',
            onTap: () => _launch(
              context,
              Uri(scheme: 'tel', path: _phoneNumber),
              'Could not open the phone app.',
            ),
            onLongPress: () => _copy(
              context,
              _phoneNumber,
              'Phone number copied',
            ),
          ),
          SizedBox(height: context.h(10)),

          // Email
          _ContactTile(
            title: 'Email support',
            subtitle: 'Best for detailed or complex issues',
            trailingLabel: 'Email',
            onTap: () => _launch(
              context,
              Uri(
                scheme: 'mailto',
                path: _emailAddress,
                queryParameters: {'subject': 'RDX Support Request'},
              ),
              'Could not open an email app.',
            ),
            onLongPress: () => _copy(
              context,
              _emailAddress,
              'Email address copied',
            ),
          ),
          SizedBox(height: context.h(24)),

          // Tips
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(context.w(14)),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    context.w(16),
                    context.h(16),
                    context.w(16),
                    0,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.lightbulb_outline_rounded,
                        color: AppColors.warning,
                        size: context.w(18),
                      ),
                      SizedBox(width: context.w(8)),
                      Text(
                        'Before you contact us',
                        style: AppTextStyles.bodySemi(context)
                            .copyWith(color: AppColors.textPrimary),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.all(context.w(16)),
                  child: Column(
                    children: [
                      const _TipLine(
                        text:
                            'Keep your order ID handy for order-related questions.',
                      ),
                      SizedBox(height: context.h(8)),
                      const _TipLine(
                        text:
                            'For policy details, check Legal & Policies in Settings.',
                      ),
                      SizedBox(height: context.h(8)),
                      const _TipLine(
                        text:
                            'Long-press Call or Email tiles to copy the number or address.',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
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

  static Future<void> _recordSupportRequest(String channel) async {
    final label = channel == 'tel' ? 'Phone call' : 'Email';
    try {
      await FirebaseFunctions.instanceFor(region: 'us-central1')
          .httpsCallable('submitSupportRequest')
          .call({
        'subject': '$label support request',
        'message':
            'The user opened the $label contact option in the RDX app.',
        'category': 'customer_support',
      });
    } catch (_) {
      // Opening the support channel is the primary action; logging failure
      // must not prevent the external app from opening.
    }
  }

  static Future<void> _launch(
    BuildContext context,
    Uri uri,
    String failureMessage,
  ) async {
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (launched) {
        await _recordSupportRequest(uri.scheme);
        return;
      }
      if (!context.mounted) return;
    } catch (_) {
      if (!context.mounted) return;
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(failureMessage)),
    );
  }

  static Future<void> _copy(
    BuildContext context,
    String value,
    String successMessage,
  ) async {
    try {
      await Clipboard.setData(ClipboardData(text: value));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(successMessage)),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not copy to clipboard.')),
      );
    }
  }
}

class _ContactTile extends StatelessWidget {
  const _ContactTile({
    required this.title,
    required this.subtitle,
    required this.trailingLabel,
    required this.onTap,
    this.onLongPress,
  });

  final String title;
  final String subtitle;
  final String trailingLabel;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(context.w(14)),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(context.w(14)),
        child: Container(
          padding: EdgeInsets.all(context.w(12)),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(context.w(14)),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.bodyLargeSemi(context)
                          .copyWith(color: AppColors.textPrimary),
                    ),
                    SizedBox(height: context.h(3)),
                    Text(
                      subtitle,
                      style: AppTextStyles.bodySmall(context)
                          .copyWith(color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
              SizedBox(width: context.w(8)),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: context.w(10),
                  vertical: context.h(5),
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(context.w(8)),
                ),
                child: Text(
                  trailingLabel,
                  style: AppTextStyles.caption(context)
                      .copyWith(color: AppColors.textSecondary),
                ),
              ),
              SizedBox(width: context.w(4)),
              Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textMuted,
                size: context.w(22),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TipLine extends StatelessWidget {
  const _TipLine({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: context.h(6)),
          child: Container(
            width: context.w(5),
            height: context.w(5),
            decoration: const BoxDecoration(
              color: AppColors.textMuted,
              shape: BoxShape.circle,
            ),
          ),
        ),
        SizedBox(width: context.w(10)),
        Expanded(
          child: Text(
            text,
            style: AppTextStyles.body(context)
                .copyWith(color: AppColors.textSecondary, height: 1.4),
          ),
        ),
      ],
    );
  }
}
