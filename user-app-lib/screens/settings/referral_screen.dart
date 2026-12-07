import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/error_utils.dart';
import '../../core/utils/responsive.dart';
import '../../models/referral_models.dart';
import '../../providers/auth_provider.dart';
import '../../providers/referral_provider.dart';
import '../../services/first_login_setup_service.dart';
import '../../widgets/app_back_button.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/shimmer_skeleton.dart';

class ReferralScreen extends ConsumerStatefulWidget {
  const ReferralScreen({super.key, this.isFirstLogin = false});

  final bool isFirstLogin;

  @override
  ConsumerState<ReferralScreen> createState() => _ReferralScreenState();
}

class _ReferralScreenState extends ConsumerState<ReferralScreen> {
  final _codeController = TextEditingController();
  bool _finishingFirstLogin = false;
  bool _isSkippingReferral = false;
  bool _isSubmittingReferralCode = false;
  bool? _referralCodeIsValid;
  String? _inlineFeedbackMessage;
  bool _inlineFeedbackIsSuccess = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final controller = ref.read(referralControllerProvider.notifier);
      controller.load().then((_) {
        if (!mounted || widget.isFirstLogin) return;
        if (ref.read(referralControllerProvider).overview?.opportunityOpen ==
            true) {
          unawaited(controller.completeOpportunity());
        }
      });
    });
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authStateProvider);
    final state = ref.watch(referralControllerProvider);

    if (auth.isScreenError) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: screenErrorView(
          auth.error!,
          stackTrace: auth.stackTrace,
          onRetry: () => ref.invalidate(authStateProvider),
          onBack:
              widget.isFirstLogin ? null : () => context.go(AppRoutes.profile),
        ),
      );
    }

    if (auth.valueOrNull != null && state.error != null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: screenErrorView(
          state.error!,
          onRetry: () {
            final controller = ref.read(referralControllerProvider.notifier);
            if (ref.read(referralControllerProvider).overview == null) {
              unawaited(controller.load(forceRefresh: true));
            } else {
              unawaited(controller.loadMore());
            }
          },
          onBack:
              widget.isFirstLogin ? null : () => context.go(AppRoutes.profile),
        ),
      );
    }

    return PopScope(
      canPop: !widget.isFirstLogin,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && widget.isFirstLogin) {
          unawaited(_completeFirstLoginOpportunity());
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor: AppColors.background,
          elevation: 0,
          centerTitle: true,
          leading: widget.isFirstLogin
              ? null
              : Padding(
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
          title: Text(
            widget.isFirstLogin ? 'Apply a referral code' : 'Refer & Earn',
            style: AppTextStyles.h3(context),
          ),
        ),
        body: auth.when(
          loading: () => const _ReferralLoadingShimmer(),
          error: (_, __) => _message(
            context,
            'Could not verify your sign-in. Please try again.',
            onRetry: () => ref.invalidate(authStateProvider),
          ),
          data: (user) => user == null
              ? _message(
                  context,
                  'Sign in to view your referral code and earnings.',
                  actionLabel: 'Sign in',
                  onRetry: () => context.go(AppRoutes.login),
                )
              : _buildContent(context, state),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, ReferralState state) {
    final overview = state.overview;
    if (overview == null && state.isLoading) {
      return const _ReferralLoadingShimmer();
    }
    if (overview == null && state.error != null) {
      return _message(
        context,
        'Could not load referrals. Check your connection and try again.',
        onRetry: () => ref.read(referralControllerProvider.notifier).load(),
      );
    }
    if (overview == null) {
      return _message(
        context,
        'Referral information is not available.',
        onRetry: () => ref.read(referralControllerProvider.notifier).load(),
      );
    }

    if (widget.isFirstLogin) {
      if (!overview.opportunityOpen) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _continueAfterFirstLoginDecision();
        });
        return const _ReferralLoadingShimmer();
      }
      return _buildFirstLoginContent(context, state, overview);
    }

    return RefreshIndicator(
      onRefresh: () => ref
          .read(referralControllerProvider.notifier)
          .load(forceRefresh: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: context.defaultScreenPadding(top: context.h(12)),
        children: [
          _introCard(context, overview),
          SizedBox(height: context.h(16)),
          _codeCard(context, overview),
          if (_inlineFeedbackMessage != null) ...[
            SizedBox(height: context.h(8)),
            _inlineFeedback(context),
          ],
          if (overview.appliedReferral == null) ...[
            SizedBox(height: context.h(16)),
            if (overview.canApply && overview.enabled)
              _applyCard(context, state)
            else
              _eligibilityCard(context, overview),
          ],
          SizedBox(height: context.h(16)),
          _howItWorksCard(context),
          if (overview.appliedReferral != null) ...[
            SizedBox(height: context.h(16)),
            _appliedCard(context, overview.appliedReferral!),
          ],
          SizedBox(height: context.h(24)),
          Text('YOUR INVITES', style: AppTextStyles.bodySmall(context)),
          SizedBox(height: context.h(10)),
          if (overview.history.isEmpty)
            _emptyHistory(context)
          else
            ...overview.history.map((entry) => _historyTile(context, entry)),
          if (overview.nextCursor != null) ...[
            SizedBox(height: context.h(12)),
            if (state.isLoadingMore)
              Padding(
                padding: EdgeInsets.only(bottom: context.h(8)),
                child: Shimmer(
                  child: ShimmerBox(
                    height: context.h(72),
                    radius: context.w(12),
                  ),
                ),
              )
            else
              OutlinedButton(
                onPressed: () =>
                    ref.read(referralControllerProvider.notifier).loadMore(),
                child: const Text('Load more'),
              ),
          ],
          if (state.error != null && overview.history.isNotEmpty) ...[
            SizedBox(height: context.h(8)),
            Text(
              'Could not load more referral activity. Pull down to retry.',
              style: AppTextStyles.bodySmall(context)
                  .copyWith(color: AppColors.warning),
            ),
          ],
          SizedBox(height: context.h(24)),
        ],
      ),
    );
  }

  Widget _buildFirstLoginContent(
    BuildContext context,
    ReferralState state,
    ReferralOverview overview,
  ) {
    return ListView(
      padding: context.defaultScreenPadding(top: context.h(16)),
      children: [
        _introCard(context, overview),
        SizedBox(height: context.h(16)),
        if (overview.canApply && overview.enabled)
          _applyCard(context, state)
        else
          _eligibilityCard(context, overview),
        SizedBox(height: context.h(12)),
        TextButton(
          onPressed: state.isCompletingOpportunity ||
                  state.isApplying ||
                  _isSkippingReferral ||
                  _finishingFirstLogin
              ? null
              : _completeFirstLoginOpportunity,
          style: TextButton.styleFrom(
            foregroundColor: AppColors.textPrimary,
            padding: EdgeInsets.symmetric(vertical: context.h(14)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (state.isCompletingOpportunity ||
                  _isSkippingReferral ||
                  _finishingFirstLogin) ...[
                SizedBox(
                  height: context.h(18),
                  width: context.h(18),
                  child: const CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primaryRed,
                  ),
                ),
                SizedBox(width: context.w(8)),
              ],
              Text(
                'Continue without it',
                style: AppTextStyles.bodyLarge(context),
              ),
            ],
          ),
        ),
        if (_inlineFeedbackMessage != null) ...[
          SizedBox(height: context.h(4)),
          _inlineFeedback(context),
        ],
        SizedBox(height: context.h(24)),
      ],
    );
  }

  Widget _introCard(BuildContext context, ReferralOverview overview) {
    final benefits = overview.benefits;
    final muted = Colors.white.withAlpha(190);
    final line = Colors.white.withAlpha(46);
    final detail = overview.enabled
        ? ''
        : 'Invite friends to try RDX. Referral rewards are currently paused.';
    return Container(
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
              Icons.card_giftcard_rounded,
              size: context.w(160),
              color: Colors.white.withAlpha(26),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(context.w(20)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Refer & earn',
                  style:
                      AppTextStyles.bodySmall(context).copyWith(color: muted),
                ),
                SizedBox(height: context.h(6)),
                Text(
                  'A great meal is better shared.',
                  style:
                      AppTextStyles.h2(context).copyWith(color: Colors.white),
                ),
                SizedBox(height: context.h(10)),
                Text(
                  detail,
                  style: AppTextStyles.body(context).copyWith(color: muted),
                ),
                if (overview.enabled) ...[
                  SizedBox(height: context.h(20)),
                  Container(height: 1, color: line),
                  SizedBox(height: context.h(16)),
                  Row(
                    children: [
                      Expanded(
                        child: _benefitChip(
                          context,
                          icon: Icons.local_dining,
                          label: 'YOU EARN',
                          points: benefits.referrerPoints,
                        ),
                      ),
                      SizedBox(width: context.w(10)),
                      Expanded(
                        child: _benefitChip(
                          context,
                          icon: Icons.ramen_dining,
                          label: 'FRIEND GETS',
                          points: benefits.referredPoints,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _benefitChip(
    BuildContext context, {
    required IconData icon,
    required String label,
    required int points,
  }) {
    return Container(
      padding: EdgeInsets.all(context.w(12)),
      decoration: BoxDecoration(
        color: AppColors.textPrimary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(context.w(14)),
        border: Border.all(color: AppColors.textPrimary.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.textPrimary, size: context.w(16)),
              SizedBox(width: context.w(6)),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodySmallSemi(context).copyWith(
                    color: AppColors.textPrimary.withValues(alpha: 0.86),
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: context.h(6)),
          Text(
            '$points pts',
            style: AppTextStyles.bodyLargeSemi(context)
                .copyWith(color: AppColors.textPrimary),
          ),
        ],
      ),
    );
  }

  Widget _howItWorksCard(BuildContext context) {
    final steps = [
      ('Share your code', 'Send your invite to a friend who loves good food.'),
      (
        'Friend logs in & applies code',
        'Your friend logs in for the first time, enters your code on this screen, and applies it.',
      ),
      (
        'You both get points',
        'Rewards are credited right away when they apply your code',
      ),
    ];

    return _card(
      context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.local_mall_outlined,
                color: AppColors.primaryRed,
                size: context.w(20),
              ),
              SizedBox(width: context.w(8)),
              Text('How it works', style: AppTextStyles.h3(context)),
            ],
          ),
          SizedBox(height: context.h(16)),
          for (var index = 0; index < steps.length; index++) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${index + 1}.',
                  style: AppTextStyles.bodyLargeSemi(context)
                      .copyWith(color: AppColors.primaryRed),
                ),
                SizedBox(width: context.w(10)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(steps[index].$1,
                          style: AppTextStyles.bodyLarge(context)),
                      SizedBox(height: context.h(2)),
                      Text(steps[index].$2, style: AppTextStyles.body(context)),
                    ],
                  ),
                ),
              ],
            ),
            if (index != steps.length - 1) SizedBox(height: context.h(14)),
          ],
        ],
      ),
    );
  }

  Widget _codeCard(BuildContext context, ReferralOverview overview) {
    final code = overview.referralCode;
    return _card(
      context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('YOUR INVITE CODE', style: AppTextStyles.bodySmall(context)),
          SizedBox(height: context.h(8)),
          Text(
            'Ready when you are',
            style: AppTextStyles.bodyLargeSemi(context),
          ),
          SizedBox(height: context.h(12)),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: context.w(14),
                    vertical: context.h(12),
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLight,
                    borderRadius: BorderRadius.circular(context.w(12)),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: SelectableText(
                    code ?? 'Unavailable',
                    style: AppTextStyles.h2(context).copyWith(
                      color: AppColors.primaryRed,
                      letterSpacing: 2,
                    ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: context.h(12)),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: code == null ? null : () => _copyCode(code),
                  icon: const Icon(Icons.copy_outlined),
                  label: const Text('Copy code'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    side: const BorderSide(color: AppColors.border),
                    padding: EdgeInsets.symmetric(vertical: context.h(12)),
                  ),
                ),
              ),
              SizedBox(width: context.w(10)),
              Expanded(
                child: FilledButton.icon(
                  onPressed: code == null ? null : () => _shareCode(overview),
                  icon: const Icon(Icons.ios_share),
                  label: const Text('Share invite'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primaryRed,
                    foregroundColor: AppColors.textPrimary,
                    padding: EdgeInsets.symmetric(vertical: context.h(12)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _applyCard(BuildContext context, ReferralState state) {
    return _card(
      context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.redeem_outlined,
                color: AppColors.primaryRed,
                size: context.w(22),
              ),
              SizedBox(width: context.w(8)),
              Expanded(
                child: Text(
                  'Have a friend’s code?',
                  style: AppTextStyles.h3(context),
                ),
              ),
            ],
          ),
          SizedBox(height: context.h(6)),
          Text(
            'Enter it now, before continuing with your account.',
            style: AppTextStyles.body(context),
          ),
          SizedBox(height: context.h(8)),
          Container(
            height: context.h(70),
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(context.w(20)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: context.w(20)),
                    child: TextField(
                      controller: _codeController,
                      textCapitalization: TextCapitalization.characters,
                      autocorrect: false,
                      enableSuggestions: false,
                      maxLength: 12,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _submitReferralCode(state),
                      onChanged: (_) {
                        if (_referralCodeIsValid != null) {
                          setState(() => _referralCodeIsValid = null);
                        }
                      },
                      style: AppTextStyles.body(context),
                      decoration: const InputDecoration(
                        counterText: '',
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                ),
                if (_referralCodeIsValid != null)
                  Padding(
                    padding: EdgeInsets.only(right: context.w(20)),
                    child: Container(
                      width: context.w(24),
                      height: context.w(24),
                      decoration: BoxDecoration(
                        color: _referralCodeIsValid!
                            ? AppColors.success
                            : AppColors.primaryRedDark,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        _referralCodeIsValid!
                            ? Icons.check_rounded
                            : Icons.close_rounded,
                        color: AppColors.textPrimary,
                        size: context.w(20),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(height: context.h(8)),
          CustomButton(
            label: 'Apply code',
            isLoading: state.isApplying,
            isEnabled: !state.isApplying,
            disabledBackgroundColor: AppColors.surfaceElevated,
            disabledTextColor: AppColors.textSecondary,
            onPressed: () => _submitReferralCode(state),
          ),
        ],
      ),
    );
  }

  Widget _eligibilityCard(
    BuildContext context,
    ReferralOverview overview,
  ) {
    final campaignClosed = !overview.enabled ||
        overview.eligibilityReason == 'campaign_unavailable';
    final expired = overview.eligibilityReason == 'attribution_expired';
    final message = campaignClosed
        ? 'Referral codes are temporarily unavailable because the campaign is closed.'
        : expired
            ? 'The time window to apply a referral code for this account has passed.'
            : 'This account is not eligible to apply a referral code.';

    return _card(
      context,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            campaignClosed ? Icons.lock_outline : Icons.info_outline,
            color: AppColors.warning,
          ),
          SizedBox(width: context.w(12)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  campaignClosed
                      ? 'Referral codes are paused'
                      : 'Referral code unavailable',
                  style: AppTextStyles.bodyLargeSemi(context),
                ),
                SizedBox(height: context.h(4)),
                Text(message, style: AppTextStyles.body(context)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _submitReferralCode(ReferralState state) async {
    if (state.isApplying || _isSubmittingReferralCode) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _isSubmittingReferralCode = true;
      _referralCodeIsValid = null;
      _inlineFeedbackMessage = null;
    });
    try {
      final applied = await ref
          .read(referralControllerProvider.notifier)
          .applyCode(_codeController.text);
      if (!mounted) return;
      setState(() => _referralCodeIsValid = applied);
      if (applied && widget.isFirstLogin) {
        await _continueAfterFirstLoginDecision();
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmittingReferralCode = false);
      }
    }
  }

  Future<void> _completeFirstLoginOpportunity() async {
    if (_isSkippingReferral || _finishingFirstLogin) return;
    setState(() {
      _isSkippingReferral = true;
      _inlineFeedbackMessage = null;
    });
    try {
      final completed = await ref
          .read(referralControllerProvider.notifier)
          .completeOpportunity();
      if (!mounted) return;
      if (completed && widget.isFirstLogin) {
        await _continueAfterFirstLoginDecision();
      } else if (!completed) {
        final message = ref.read(referralControllerProvider).feedback ??
            'Could not continue. Please try again.';
        setState(() {
          _inlineFeedbackMessage = message;
          _inlineFeedbackIsSuccess = false;
          _isSkippingReferral = false;
        });
      }
    } catch (error, stackTrace) {
      debugPrint('[Referral] Could not continue without a code: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) {
        setState(() {
          _inlineFeedbackMessage = 'Could not continue. Please try again.';
          _inlineFeedbackIsSuccess = false;
          _isSkippingReferral = false;
        });
      }
    }
  }

  Future<void> _continueAfterFirstLoginDecision() async {
    if (_finishingFirstLogin || !widget.isFirstLogin) return;
    setState(() => _finishingFirstLogin = true);
    try {
      final showProfileSetup =
          await FirstLoginSetupService.shouldShowProfileSetup;
      if (!mounted) return;
      context.go(
        showProfileSetup ? AppRoutes.firstLoginSetup : AppRoutes.home,
      );
    } catch (error) {
      debugPrint(
        '[Referral] Could not continue after first-login decision: $error',
      );
      if (!mounted) return;
      setState(() {
        _finishingFirstLogin = false;
        _isSkippingReferral = false;
        _inlineFeedbackMessage = 'Could not continue. Please try again.';
        _inlineFeedbackIsSuccess = false;
      });
    }
  }

  Widget _inlineFeedback(BuildContext context) {
    return Text(
      _inlineFeedbackMessage!,
      textAlign: TextAlign.center,
      style: AppTextStyles.bodySmall(context).copyWith(
        color: _inlineFeedbackIsSuccess ? AppColors.success : AppColors.warning,
      ),
    );
  }

  Widget _appliedCard(BuildContext context, AppliedReferral referral) {
    final rewarded = referral.status == 'rewarded';
    return _card(
      context,
      child: Row(
        children: [
          Icon(
            rewarded ? Icons.verified_outlined : Icons.hourglass_bottom,
            color: rewarded ? AppColors.success : AppColors.warning,
          ),
          SizedBox(width: context.w(12)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  rewarded
                      ? 'Referral reward received'
                      : 'Referral code applied',
                  style: AppTextStyles.bodyLarge(context),
                ),
                SizedBox(height: context.h(4)),
                Text(
                  rewarded
                      ? '${referral.rewardPoints} points were added to your wallet.'
                      : 'Your points are pending until an eligible delivered and paid order.',
                  style: AppTextStyles.bodySmall(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _historyTile(BuildContext context, ReferralHistoryEntry entry) {
    final rewarded = entry.rewardStatus == 'rewarded';
    return Container(
      margin: EdgeInsets.only(bottom: context.h(8)),
      padding: EdgeInsets.all(context.w(14)),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(context.w(12)),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Icon(
            rewarded ? Icons.check_circle_outline : Icons.hourglass_bottom,
            color: rewarded ? AppColors.success : AppColors.textSecondary,
          ),
          SizedBox(width: context.w(12)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(entry.label, style: AppTextStyles.bodyLarge(context)),
                SizedBox(height: context.h(4)),
                Text(
                  _statusLabel(entry.status, entry.rewardStatus),
                  style: AppTextStyles.bodySmall(context),
                ),
                if (entry.createdAt != null)
                  Text(
                    DateFormat.yMMMd().format(entry.createdAt!.toLocal()),
                    style: AppTextStyles.bodySmall(context)
                        .copyWith(color: AppColors.textMuted),
                  ),
              ],
            ),
          ),
          if (entry.rewardPoints > 0)
            Text(
              rewarded ? '+${entry.rewardPoints}' : '${entry.rewardPoints}',
              style: AppTextStyles.bodyLargeSemi(context).copyWith(
                color: rewarded ? AppColors.success : AppColors.textSecondary,
              ),
            ),
        ],
      ),
    );
  }

  String _statusLabel(String status, String rewardStatus) {
    if (rewardStatus == 'rewarded' || status == 'rewarded') return 'Rewarded';
    if (status == 'cancelled' || status == 'reversed') return 'Not eligible';
    return 'Pending first eligible order';
  }

  Widget _emptyHistory(BuildContext context) {
    return _card(
      context,
      child: Column(
        children: [
          Container(
            width: context.w(52),
            height: context.w(52),
            decoration: BoxDecoration(
              color: AppColors.primaryRed.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.group_add_outlined,
              color: AppColors.primaryRed,
              size: context.w(26),
            ),
          ),
          SizedBox(height: context.h(12)),
          Text(
            'Your table is waiting for friends',
            style: AppTextStyles.bodyLargeSemi(context),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: context.h(4)),
          Text(
            'Share your invite and your referral activity will show up here.',
            style: AppTextStyles.body(context),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _message(
    BuildContext context,
    String message, {
    required VoidCallback onRetry,
    String actionLabel = 'Try again',
  }) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(context.w(24)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: context.w(72),
              height: context.w(72),
              decoration: BoxDecoration(
                color: AppColors.primaryRed.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                actionLabel == 'Sign in'
                    ? Icons.restaurant_menu
                    : Icons.delivery_dining,
                color: AppColors.primaryRed,
                size: context.w(34),
              ),
            ),
            SizedBox(height: context.h(18)),
            Text(
              message,
              style: AppTextStyles.bodyLarge(context),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: context.h(16)),
            FilledButton.icon(
              onPressed: onRetry,
              icon:
                  Icon(actionLabel == 'Sign in' ? Icons.login : Icons.refresh),
              label: Text(actionLabel),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryRed,
                foregroundColor: AppColors.textPrimary,
                padding: EdgeInsets.symmetric(
                  horizontal: context.w(20),
                  vertical: context.h(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(BuildContext context, {required Widget child}) {
    return Container(
      padding: EdgeInsets.all(context.w(18)),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(context.w(14)),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }

  Future<void> _copyCode(String code) async {
    try {
      await Clipboard.setData(ClipboardData(text: code));
    } catch (error, stackTrace) {
      debugPrint('[Referral] Failed to copy referral code: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) {
        setState(() {
          _inlineFeedbackMessage = 'Could not copy the referral code.';
          _inlineFeedbackIsSuccess = false;
        });
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _inlineFeedbackMessage = 'Referral code copied.';
      _inlineFeedbackIsSuccess = true;
    });
  }

  Future<void> _shareCode(ReferralOverview overview) async {
    final code = overview.referralCode;
    if (code == null) return;
    final link = overview.appLink;
    final message = StringBuffer(
      'Good food is better shared! Join me on RDX and use my invite code $code. '
      'In the app, open Profile > Refer & Earn and apply the code before your '
      'first eligible delivered and paid order.',
    );
    if (link != null) message.write(' Get started here: $link');
    try {
      await Share.share(message.toString());
    } catch (error, stackTrace) {
      debugPrint('[Referral] Failed to open share sheet: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) {
        setState(() {
          _inlineFeedbackMessage = 'Could not share the referral code.';
          _inlineFeedbackIsSuccess = false;
        });
      }
    }
  }
}

class _ReferralLoadingShimmer extends StatelessWidget {
  const _ReferralLoadingShimmer();

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: context.defaultScreenPadding(top: context.h(12)),
        children: [
          ShimmerBox(
            height: context.h(210),
            radius: context.w(20),
          ),
          SizedBox(height: context.h(16)),
          ShimmerBox(
            height: context.h(120),
            radius: context.w(14),
          ),
          SizedBox(height: context.h(16)),
          ShimmerBox(
            height: context.h(160),
            radius: context.w(14),
          ),
          SizedBox(height: context.h(16)),
          ShimmerBox(
            height: context.h(140),
            radius: context.w(14),
          ),
          SizedBox(height: context.h(24)),
          Align(
            alignment: Alignment.centerLeft,
            child: ShimmerBox(
              width: context.w(96),
              height: context.h(12),
              radius: context.w(6),
            ),
          ),
          SizedBox(height: context.h(10)),
          ...List.generate(
            3,
            (_) => Padding(
              padding: EdgeInsets.only(bottom: context.h(8)),
              child: ShimmerBox(
                height: context.h(72),
                radius: context.w(12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
