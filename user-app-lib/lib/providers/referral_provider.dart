import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/referral_models.dart';
import '../services/referral_service.dart';
import 'auth_provider.dart';

final referralServiceProvider =
    Provider<ReferralService>((ref) => ReferralService());

class ReferralState {
  final ReferralOverview? overview;
  final bool isLoading;
  final bool isRefreshing;
  final bool isLoadingMore;
  final bool isApplying;
  final bool isCompletingOpportunity;
  final Object? error;
  final String? feedback;
  final bool feedbackIsSuccess;

  const ReferralState({
    this.overview,
    this.isLoading = false,
    this.isRefreshing = false,
    this.isLoadingMore = false,
    this.isApplying = false,
    this.isCompletingOpportunity = false,
    this.error,
    this.feedback,
    this.feedbackIsSuccess = false,
  });

  ReferralState copyWith({
    ReferralOverview? overview,
    bool? isLoading,
    bool? isRefreshing,
    bool? isLoadingMore,
    bool? isApplying,
    bool? isCompletingOpportunity,
    Object? error = _keepReferralValue,
    Object? feedback = _keepReferralValue,
    bool? feedbackIsSuccess,
  }) {
    return ReferralState(
      overview: overview ?? this.overview,
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isApplying: isApplying ?? this.isApplying,
      isCompletingOpportunity:
          isCompletingOpportunity ?? this.isCompletingOpportunity,
      error: identical(error, _keepReferralValue) ? this.error : error,
      feedback: identical(feedback, _keepReferralValue)
          ? this.feedback
          : feedback as String?,
      feedbackIsSuccess: feedbackIsSuccess ?? this.feedbackIsSuccess,
    );
  }
}

const _keepReferralValue = Object();

class ReferralController extends StateNotifier<ReferralState> {
  ReferralController(this._service) : super(const ReferralState());

  final ReferralService _service;
  String? _activeUserId;
  int _userGeneration = 0;

  void setActiveUser(String? userId) {
    if (_activeUserId == userId) return;
    _activeUserId = userId;
    _userGeneration++;
    state = const ReferralState();
  }

  /// Loads referral overview.
  ///
  /// - First visit / empty state → full-screen loading (shimmer).
  /// - Cached data available → show it immediately; network refresh is silent.
  /// - [forceRefresh] bypasses TTL (pull-to-refresh, after applying a code).
  Future<void> load({bool forceRefresh = false}) async {
    if (state.isLoading || state.isRefreshing) return;
    if (state.overview == null) {
      final cachedOverview = _service.cachedOverview;
      if (cachedOverview != null) {
        state = state.copyWith(overview: cachedOverview);
      }
    }
    if (state.overview != null &&
        !forceRefresh &&
        _service.hasFreshOverviewCache) {
      return;
    }

    final hasData = state.overview != null;
    final requestGeneration = _userGeneration;
    state = state.copyWith(
      isLoading: !hasData,
      isRefreshing: hasData,
      error: null,
    );

    try {
      final overview = await _service.getOverview(forceRefresh: forceRefresh);
      if (requestGeneration != _userGeneration) return;
      state = state.copyWith(
        overview: overview,
        isLoading: false,
        isRefreshing: false,
        error: null,
      );
    } catch (error, stackTrace) {
      if (requestGeneration != _userGeneration) return;
      debugPrint('[Referral] Failed to load overview: $error');
      debugPrintStack(stackTrace: stackTrace);
      // Keep any existing overview so a failed refresh does not blank the UI.
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        error: hasData ? null : error,
      );
    }
  }

  Future<void> loadMore() async {
    final overview = state.overview;
    final cursor = overview?.nextCursor;
    if (state.isLoadingMore || cursor == null) return;

    final requestGeneration = _userGeneration;
    state = state.copyWith(isLoadingMore: true, error: null);
    try {
      final nextPage = await _service.getOverview(cursor: cursor);
      if (requestGeneration != _userGeneration) return;
      final updatedOverview = overview!.append(nextPage);
      await _service.cacheOverview(updatedOverview);
      if (requestGeneration != _userGeneration) return;
      state = state.copyWith(
        overview: updatedOverview,
        isLoadingMore: false,
        error: null,
      );
    } catch (error, stackTrace) {
      if (requestGeneration != _userGeneration) return;
      debugPrint('[Referral] Failed to load history page: $error');
      debugPrintStack(stackTrace: stackTrace);
      state = state.copyWith(isLoadingMore: false, error: error);
    }
  }

  Future<bool> applyCode(String code) async {
    if (state.isApplying) return false;
    if (code.trim().isEmpty) {
      state = state.copyWith(
        feedback: 'Enter a referral code.',
        feedbackIsSuccess: false,
      );
      return false;
    }

    final requestGeneration = _userGeneration;
    state = state.copyWith(
      isApplying: true,
      feedback: null,
      error: null,
    );
    try {
      final result = await _service.applyCode(code);
      if (requestGeneration != _userGeneration) return false;
      state = state.copyWith(
        isApplying: false,
        feedback: result.alreadyApplied
            ? 'This referral code is already applied to your account.'
            : 'Referral code applied. Rewards are pending until your first eligible delivered and paid order.',
        feedbackIsSuccess: true,
      );
      await load(forceRefresh: true);
      return true;
    } catch (error, stackTrace) {
      if (requestGeneration != _userGeneration) return false;
      debugPrint('[Referral] Failed to apply code: $error');
      debugPrintStack(stackTrace: stackTrace);
      state = state.copyWith(
        isApplying: false,
        feedback: referralErrorMessage(error),
        feedbackIsSuccess: false,
      );
      return false;
    }
  }

  Future<bool> completeOpportunity() async {
    if (state.isCompletingOpportunity) return false;
    final requestGeneration = _userGeneration;
    state = state.copyWith(
      isCompletingOpportunity: true,
      feedback: null,
      error: null,
    );
    try {
      await _service.completeOpportunity();
      if (requestGeneration != _userGeneration) return false;
      state = state.copyWith(
        isCompletingOpportunity: false,
        feedback: 'Referral entry period closed.',
        feedbackIsSuccess: true,
      );
      await load(forceRefresh: true);
      return true;
    } catch (error, stackTrace) {
      if (requestGeneration != _userGeneration) return false;
      debugPrint('[Referral] Failed to close opportunity: $error');
      debugPrintStack(stackTrace: stackTrace);
      state = state.copyWith(
        isCompletingOpportunity: false,
        feedback: referralErrorMessage(error),
        feedbackIsSuccess: false,
      );
      return false;
    }
  }
}

/// User-facing message for apply-code failures.
String referralErrorMessage(Object error) {
  if (error is FirebaseFunctionsException) {
    final details = error.details;
    final reason = details is Map ? details['reason']?.toString() : null;
    switch (reason) {
      case 'empty_code':
        return 'Enter a referral code.';
      case 'invalid_code':
        return 'We could not find that referral code. Check it and try again.';
      case 'self_referral':
        return 'You cannot use your own referral code.';
      case 'already_referred':
        return 'A referral code has already been applied to your account.';
      case 'account_ineligible':
        return 'This account is not eligible to apply a referral code.';
      case 'attribution_expired':
        return 'The referral code entry period for this account has expired.';
      case 'campaign_unavailable':
        return 'The referral campaign is not currently accepting codes.';
      case 'referrer_inactive':
        return 'This referral code is not available.';
      case 'referral_cycle':
        return 'This referral would create a circular referral relationship.';
    }

    if (error.code == 'unauthenticated') {
      return 'Sign in again to use referrals.';
    }
    if (error.code == 'unavailable' || error.code == 'deadline-exceeded') {
      return 'Referral service is temporarily unavailable. Try again.';
    }
  }
  return 'Could not process the referral code. Please try again.';
}

/// User-facing message for overview / history load failures.
String referralLoadErrorMessage(Object error) {
  if (error is FirebaseFunctionsException) {
    switch (error.code) {
      case 'unauthenticated':
        return 'Sign in again to view referrals.';
      case 'permission-denied':
        return 'Referrals are not available for this account right now.';
      case 'not-found':
        return 'Referral service is not available. Please try again later.';
      case 'failed-precondition':
        final message = error.message?.trim();
        if (message != null && message.isNotEmpty) {
          return message;
        }
        return 'Referrals could not be loaded. Please try again.';
      case 'unavailable':
      case 'deadline-exceeded':
        return 'Referral service is temporarily unavailable. Check your connection and try again.';
      case 'resource-exhausted':
        return 'Too many referral requests. Please wait a moment and try again.';
      case 'internal':
        final message = error.message?.trim();
        if (message != null &&
            message.isNotEmpty &&
            !message.toLowerCase().contains('internal')) {
          return message;
        }
        return 'Could not load referrals right now. Please try again.';
    }
    final message = error.message?.trim();
    if (message != null && message.isNotEmpty) {
      return message;
    }
  }
  if (error is StateError) {
    final message = error.message.trim();
    if (message.isNotEmpty) return message;
  }
  return 'Could not load referrals. Check your connection and try again.';
}

final referralControllerProvider =
    StateNotifierProvider<ReferralController, ReferralState>((ref) {
  final controller = ReferralController(ref.watch(referralServiceProvider));

  ref.listen(authStateProvider, (previous, next) {
    next.whenData((user) {
      controller.setActiveUser(user?.uid);
      if (user != null) {
        controller.load();
      }
    });
  });

  final auth = ref.watch(authStateProvider);
  auth.whenData((user) {
    controller.setActiveUser(user?.uid);
    if (user != null) {
      Future.microtask(controller.load);
    }
  });

  return controller;
});
