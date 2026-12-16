import 'package:flutter/material.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/error_utils.dart';
import '../../core/utils/responsive.dart';
import '../../models/reward_models.dart';
import '../../providers/auth_provider.dart';
import '../../providers/reward_provider.dart';
import '../../widgets/app_back_button.dart';

class RewardsScreen extends ConsumerWidget {
  const RewardsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);
    if (authState.isScreenError) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: screenErrorView(
          authState.error!,
          stackTrace: authState.stackTrace,
          onRetry: () => ref.invalidate(authStateProvider),
          onBack: () => context.go(AppRoutes.profile),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        centerTitle: true,
        leading: Padding(
          padding: EdgeInsets.only(left: context.screenGutter),
          child: AppBackButton(
            onTap: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go(AppRoutes.profile);
              }
            },
          ),
        ),
        title: Text('Rewards', style: AppTextStyles.h3(context)),
      ),
      body: authState.when(
        loading: () => _rewardsScreenShimmer(context),
        error: (_, __) => Center(
          child: Padding(
            padding: EdgeInsets.all(context.screenGutter),
            child: _errorCard(
              context,
              message: 'Could not verify your sign-in. Please try again.',
              onRetry: () => ref.invalidate(authStateProvider),
            ),
          ),
        ),
        data: (user) =>
            user == null ? _signInPrompt(context) : _rewardsBody(context, ref),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Data helpers
  // ---------------------------------------------------------------------------

  Widget _rewardsScreenShimmer(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: context.defaultScreenPadding(top: context.h(12)),
      children: [
        _PulseBox(
          height: context.h(210),
          radius: context.w(20),
        ),
        SizedBox(height: context.h(28)),
        Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: context.w(96),
            child: _PulseBox(
              height: context.h(24),
              radius: context.w(8),
            ),
          ),
        ),
        SizedBox(height: context.h(12)),
        ...List.generate(
          3,
          (_) => Padding(
            padding: EdgeInsets.only(bottom: context.h(8)),
            child: _PulseBox(
              height: context.h(66),
              radius: context.w(16),
            ),
          ),
        ),
      ],
    );
  }

  String _n(num value) => NumberFormat.decimalPattern('en_IN').format(value);

  String _signed(num points) {
    if (points == 0) return '0';
    final text = _n(points.abs());
    return points < 0 ? '−$text' : '+$text';
  }

  String _friendlyRewardsError(Object error) {
    if (error is FirebaseFunctionsException) {
      if (error.code == 'unauthenticated') {
        return 'The rewards service is not allowing app requests right now. Please try again later.';
      }
      if (error.code == 'permission-denied') {
        return 'Rewards are not available for this account right now.';
      }
    }

    return 'Could not load rewards right now. Check your connection and try again.';
  }

  // ---------------------------------------------------------------------------
  // Body
  // ---------------------------------------------------------------------------

  Widget _rewardsBody(BuildContext context, WidgetRef ref) {
    final wallet = ref.watch(rewardWalletProvider(0));
    final transactions = ref.watch(rewardTransactionsProvider);

    return Padding(
      padding: context.defaultScreenPadding(top: context.h(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          wallet.when(
            loading: () => _PulseBox(
              height: context.h(210),
              radius: context.w(20),
            ),
            error: (error, _) => _errorCard(
              context,
              message: _friendlyRewardsError(error),
              onRetry: () => ref.invalidate(rewardWalletProvider(0)),
            ),
            data: (value) => _walletCard(context, value),
          ),
          SizedBox(height: context.h(28)),
          Padding(
            padding: EdgeInsets.only(bottom: context.h(8)),
            child: Text('Activity', style: AppTextStyles.h3(context)),
          ),
          Expanded(
            child: transactions.when(
              loading: () => ListView(
                padding: EdgeInsets.only(
                  top: context.h(12),
                  bottom: context.h(32),
                ),
                children: List.generate(
                  3,
                  (_) => Padding(
                    padding: EdgeInsets.only(bottom: context.h(8)),
                    child: _PulseBox(
                      height: context.h(66),
                      radius: context.w(16),
                    ),
                  ),
                ),
              ),
              error: (error, _) => ListView(
                padding: EdgeInsets.only(
                  top: context.h(12),
                  bottom: context.h(32),
                ),
                children: [
                  _errorCard(
                    context,
                    message: _friendlyRewardsError(error),
                    onRetry: () => ref.invalidate(rewardTransactionsProvider),
                  ),
                ],
              ),
              data: (items) => items.isEmpty
                  ? ListView(
                      padding: EdgeInsets.only(
                        top: context.h(12),
                        bottom: context.h(32),
                      ),
                      children: [_emptyHistory(context)],
                    )
                  : _activity(context, items),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Wallet hero
  // ---------------------------------------------------------------------------

  Widget _walletCard(BuildContext context, RewardWallet wallet) {
    final muted = Colors.white.withAlpha(190);
    final line = Colors.white.withAlpha(46);

    return Column(
      children: [
        Container(
          width: double.infinity,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: AppColors.primaryRedDark,
            borderRadius: BorderRadius.circular(context.w(20)),
          ),
          child: Stack(
            children: [
              Positioned(
                right: -context.w(28),
                top: -context.w(28),
                child: Icon(
                  Icons.stars_rounded,
                  size: context.w(160),
                  color: Colors.white.withAlpha(26),
                ),
              ),
              Padding(
                padding: EdgeInsets.all(context.w(20)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Available points',
                            style: AppTextStyles.bodySmall(context)
                                .copyWith(color: muted),
                          ),
                          SizedBox(height: context.h(6)),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                _n(wallet.balance),
                                style: AppTextStyles.h1(context)
                                    .copyWith(color: Colors.white),
                              ),
                              SizedBox(width: context.w(8)),
                              Text(
                                'points',
                                style: AppTextStyles.body(context)
                                    .copyWith(color: muted),
                              ),
                            ],
                          ),
                          SizedBox(height: context.h(12)),
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: context.w(12),
                              vertical: context.h(6),
                            ),
                            decoration: BoxDecoration(
                              color: line,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Worth ₹${wallet.redemptionValue.toStringAsFixed(2)}',
                              style: AppTextStyles.bodySmall(context).copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: context.w(16)),
                    Container(
                      width: 1,
                      height: context.h(72),
                      color: line,
                    ),
                    SizedBox(width: context.w(16)),
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(
                            child: _walletStat(
                              context,
                              'Earned',
                              wallet.totalEarned,
                              muted,
                            ),
                          ),
                          SizedBox(width: context.w(8)),
                          Expanded(
                            child: _walletStat(
                              context,
                              'Redeemed',
                              wallet.totalRedeemed,
                              muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (!wallet.enabled)
          Padding(
            padding: EdgeInsets.only(top: context.h(12)),
            child: Container(
              width: double.infinity,
              padding: EdgeInsets.all(context.w(12)),
              decoration: BoxDecoration(
                color: AppColors.warning.withAlpha(31),
                borderRadius: BorderRadius.circular(context.w(12)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline,
                      size: 18, color: AppColors.warning),
                  SizedBox(width: context.w(8)),
                  Expanded(
                    child: Text(
                      'Rewards are temporarily unavailable.',
                      style: AppTextStyles.bodySmall(context)
                          .copyWith(color: AppColors.warning),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _walletStat(
    BuildContext context,
    String label,
    num value,
    Color labelColor,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyles.bodySmall(context).copyWith(color: labelColor),
        ),
        SizedBox(height: context.h(2)),
        Text(
          _n(value),
          style: AppTextStyles.bodyLargeSemi(context)
              .copyWith(color: Colors.white),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Activity (grouped by day)
  // ---------------------------------------------------------------------------

  Widget _activity(BuildContext context, List<RewardTransaction> items) {
    final sorted = [...items]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final groups = <DateTime, List<RewardTransaction>>{};
    for (final item in sorted) {
      final local = item.createdAt.toLocal();
      final day = DateTime(local.year, local.month, local.day);
      groups.putIfAbsent(day, () => []).add(item);
    }

    final children = <Widget>[];
    groups.forEach((day, entries) {
      children.add(
        Padding(
          padding: EdgeInsets.only(top: context.h(16), bottom: context.h(8)),
          child: Text(
            _dayLabel(day),
            style: AppTextStyles.bodySmall(context)
                .copyWith(color: AppColors.textSecondary),
          ),
        ),
      );
      children.add(
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(context.w(16)),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              for (var i = 0; i < entries.length; i++) ...[
                _transactionTile(context, entries[i]),
                if (i != entries.length - 1)
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: AppColors.border,
                    indent: context.w(66),
                  ),
              ],
            ],
          ),
        ),
      );
    });

    return ListView(
      padding: EdgeInsets.only(bottom: context.h(32)),
      children: children,
    );
  }

  String _dayLabel(DateTime day) {
    final now = DateTime.now();
    final diff = DateTime.utc(now.year, now.month, now.day)
        .difference(DateTime.utc(day.year, day.month, day.day))
        .inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return DateFormat.yMMMd().format(day);
  }

  _TxStyle _styleFor(String rawType) {
    switch (rawType.toLowerCase()) {
      case 'earn':
        return _TxStyle(
            'Points earned', Icons.stars_rounded, AppColors.success);
      case 'redeem':
        return _TxStyle('Points redeemed', Icons.redeem, AppColors.warning);
      case 'refund':
        return _TxStyle(
          'Points refunded',
          Icons.replay_rounded,
          AppColors.success,
        );
      case 'earn_reversal':
        return _TxStyle(
          'Points reversed',
          Icons.undo_rounded,
          AppColors.primaryRedDark,
        );
      case 'referral':
        return _TxStyle(
          'Referral bonus',
          Icons.group_add_outlined,
          AppColors.success,
        );
      default:
        final title = rawType.isEmpty
            ? 'Activity'
            : rawType[0].toUpperCase() + rawType.substring(1);
        return _TxStyle(
          title,
          Icons.receipt_long_outlined,
          AppColors.textSecondary,
        );
    }
  }

  Widget _transactionTile(BuildContext context, RewardTransaction item) {
    final type = item.type.toLowerCase();
    final style = _styleFor(item.type);
    final points = type == 'redeem' ? -item.points : item.points;
    final pointsColor = type == 'redeem'
        ? AppColors.warning
        : type == 'earn_reversal'
            ? AppColors.primaryRedDark
            : AppColors.success;
    final time = DateFormat.jm().format(item.createdAt.toLocal());

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: context.w(14),
        vertical: context.h(12),
      ),
      child: Row(
        children: [
          Container(
            width: context.w(40),
            height: context.w(40),
            decoration: BoxDecoration(
              color: style.color.withAlpha(31),
              shape: BoxShape.circle,
            ),
            child: Icon(style.icon, size: context.w(20), color: style.color),
          ),
          SizedBox(width: context.w(12)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(style.title, style: AppTextStyles.bodyLarge(context)),
                SizedBox(height: context.h(3)),
                Text(
                  item.orderId == null
                      ? time
                      : '$time  ·  Order ${item.orderId}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodySmall(context),
                ),
              ],
            ),
          ),
          SizedBox(width: context.w(8)),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _signed(points),
                style: AppTextStyles.bodyLargeSemi(context).copyWith(
                  color: pointsColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Empty / sign-in / error states
  // ---------------------------------------------------------------------------

  Widget _iconBadge(BuildContext context, IconData icon, Color color) {
    return Container(
      width: context.w(48),
      height: context.w(48),
      decoration: BoxDecoration(
        color: color.withAlpha(31),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: color, size: context.w(24)),
    );
  }

  Widget _emptyHistory(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(context.w(24)),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(context.w(16)),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          _iconBadge(context, Icons.history, AppColors.primaryRedDark),
          SizedBox(height: context.h(12)),
          Text('No activity yet', style: AppTextStyles.bodyLargeSemi(context)),
          SizedBox(height: context.h(4)),
          Text(
            'Points you earn or redeem will show up here.',
            style: AppTextStyles.bodySmall(context)
                .copyWith(color: AppColors.textSecondary),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _signInPrompt(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(context.w(24)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _iconBadge(context, Icons.lock_outline, AppColors.primaryRedDark),
            SizedBox(height: context.h(16)),
            Text(
              'Sign in to view your rewards',
              style: AppTextStyles.bodyLargeSemi(context),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: context.h(6)),
            Text(
              'Your points balance and activity are tied to your account.',
              style: AppTextStyles.bodySmall(context)
                  .copyWith(color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: context.h(20)),
            ElevatedButton(
              onPressed: () => context.go(AppRoutes.login),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryRedDark,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: EdgeInsets.symmetric(
                  horizontal: context.w(32),
                  vertical: context.h(12),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(context.w(12)),
                ),
              ),
              child: const Text('Sign in'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _errorCard(
    BuildContext context, {
    required String message,
    required VoidCallback onRetry,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(context.w(16)),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(context.w(16)),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Icon(Icons.cloud_off_outlined, color: AppColors.textSecondary),
          SizedBox(height: context.h(8)),
          Text(
            message,
            style: AppTextStyles.bodySmall(context),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: context.h(4)),
          TextButton.icon(
            onPressed: onRetry,
            style:
                TextButton.styleFrom(foregroundColor: AppColors.primaryRedDark),
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Try again'),
          ),
        ],
      ),
    );
  }
}

class _TxStyle {
  _TxStyle(this.title, this.icon, this.color);

  final String title;
  final IconData icon;
  final Color color;
}

/// Loading placeholder that gently pulses (static if animations are disabled).
class _PulseBox extends StatefulWidget {
  const _PulseBox({required this.height, required this.radius});

  final double height;
  final double radius;

  @override
  State<_PulseBox> createState() => _PulseBoxState();
}

class _PulseBoxState extends State<_PulseBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final box = Container(
      height: widget.height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(widget.radius),
        border: Border.all(color: AppColors.border),
      ),
    );

    if (MediaQuery.of(context).disableAnimations) return box;

    return FadeTransition(
      opacity: Tween<double>(begin: 0.45, end: 1).animate(_controller),
      child: box,
    );
  }
}
