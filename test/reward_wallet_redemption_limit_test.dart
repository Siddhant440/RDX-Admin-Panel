import 'package:flutter_test/flutter_test.dart';

import '../user-app-lib/models/reward_models.dart';

void main() {
  test('live wallet redemption respects the configured per-order cap', () {
    final wallet = RewardWallet.fromJson({
      'enabled': true,
      'balance': 1000,
      'total_earned': 1000,
      'total_redeemed': 0,
      'max_redeemable_for_order': 100,
      'max_points_per_order': 35,
      'points_to_rupee': 0.75,
    });

    final orderWallet = wallet.withLiveBalance(
      balance: wallet.balance,
      totalEarned: wallet.totalEarned,
      totalRedeemed: wallet.totalRedeemed,
      orderTotal: 500,
    );

    expect(orderWallet.maxPointsPerOrder, 35);
    expect(orderWallet.maxRedeemableForOrder, 35);
    expect(wallet.redemptionValue, 750);
  });
}
