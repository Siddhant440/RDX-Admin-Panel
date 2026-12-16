import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/reward_models.dart';
import '../services/reward_service.dart';
import 'auth_provider.dart';

final rewardServiceProvider = Provider<RewardService>((ref) => RewardService());

final rewardWalletProvider = StreamProvider.autoDispose
    .family<RewardWallet, double>((ref, orderTotal) async* {
  if (orderTotal == 0) {
    ref.keepAlive();
  }

  final user = await ref.watch(authStateProvider.future);
  if (user == null) {
    throw StateError('Sign in to view your rewards.');
  }

  yield* ref.watch(rewardServiceProvider).watchWallet(orderTotal: orderTotal);
});

final rewardTransactionsProvider =
    StreamProvider<List<RewardTransaction>>((ref) async* {
  final user = await ref.watch(authStateProvider.future);
  if (user == null) {
    yield const [];
    return;
  }

  yield* ref.watch(rewardServiceProvider).watchTransactions();
});
