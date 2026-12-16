import 'package:cloud_firestore/cloud_firestore.dart';

class RewardWallet {
  final bool enabled;
  final int balance;
  final int totalEarned;
  final int totalRedeemed;
  final int maxRedeemableForOrder;
  final int minimumRedeemPoints;
  final int maxPointsPerOrder;
  final double pointsToRupee;

  const RewardWallet({
    required this.enabled,
    required this.balance,
    required this.totalEarned,
    required this.totalRedeemed,
    required this.maxRedeemableForOrder,
    this.minimumRedeemPoints = 1,
    this.maxPointsPerOrder = 100,
    required this.pointsToRupee,
  });

  double get redemptionValue => balance * pointsToRupee;

  Map<String, Object?> toJson() => {
        'enabled': enabled,
        'balance': balance,
        'total_earned': totalEarned,
        'total_redeemed': totalRedeemed,
        'max_redeemable_for_order': maxRedeemableForOrder,
        'minimum_redeem_points': minimumRedeemPoints,
        'max_points_per_order': maxPointsPerOrder,
        'points_to_rupee': pointsToRupee,
      };

  RewardWallet withLiveBalance({
    required int balance,
    required int totalEarned,
    required int totalRedeemed,
    required double orderTotal,
  }) {
    final availableBalance = balance < 0 ? 0 : balance;
    var maxRedeemable = 0;
    if (enabled &&
        availableBalance > 0 &&
        orderTotal > 0 &&
        pointsToRupee > 0) {
      final subtotalLimit = (orderTotal / pointsToRupee).floor();
      maxRedeemable = availableBalance;
      if (maxRedeemable > maxPointsPerOrder) {
        maxRedeemable = maxPointsPerOrder;
      }
      if (maxRedeemable > subtotalLimit) {
        maxRedeemable = subtotalLimit;
      }
      if (maxRedeemable < minimumRedeemPoints) {
        maxRedeemable = 0;
      }
    }

    return RewardWallet(
      enabled: enabled,
      balance: availableBalance,
      totalEarned: totalEarned,
      totalRedeemed: totalRedeemed,
      maxRedeemableForOrder: maxRedeemable,
      minimumRedeemPoints: minimumRedeemPoints,
      maxPointsPerOrder: maxPointsPerOrder,
      pointsToRupee: pointsToRupee,
    );
  }

  factory RewardWallet.fromJson(Map<String, dynamic> json) {
    return RewardWallet(
      enabled: json['enabled'] == true,
      balance: _readInt(json['balance']),
      totalEarned: _readInt(json['total_earned']),
      totalRedeemed: _readInt(json['total_redeemed']),
      maxRedeemableForOrder: _readInt(json['max_redeemable_for_order']),
      minimumRedeemPoints: json['minimum_redeem_points'] == null
          ? 1
          : _readInt(json['minimum_redeem_points']),
      maxPointsPerOrder: json['max_points_per_order'] == null
          ? 100
          : _readInt(json['max_points_per_order']),
      pointsToRupee: _readDouble(json['points_to_rupee'], fallback: 1),
    );
  }
}

class RewardTransaction {
  final String id;
  final String type;
  final int points;
  final String? orderId;
  final int? balanceAfter;
  final double? discountInr;
  final DateTime createdAt;

  const RewardTransaction({
    required this.id,
    required this.type,
    required this.points,
    required this.orderId,
    required this.balanceAfter,
    required this.discountInr,
    required this.createdAt,
  });

  factory RewardTransaction.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data() ?? const <String, dynamic>{};
    return RewardTransaction.fromJson({
      ...data,
      'id': document.id,
    });
  }

  factory RewardTransaction.fromJson(Map<String, dynamic> json) {
    return RewardTransaction(
      id: json['id']?.toString() ?? '',
      type: json['type']?.toString() ?? 'activity',
      points: _readInt(json['points']),
      orderId: _readString(json['order_id']),
      balanceAfter: json['balance_after'] == null
          ? null
          : _readInt(json['balance_after']),
      discountInr: json['discount_inr'] == null
          ? null
          : _readDouble(json['discount_inr']),
      createdAt: _readDateTime(json['created_at']),
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'type': type,
        'points': points,
        'order_id': orderId,
        'balance_after': balanceAfter,
        'discount_inr': discountInr,
        'created_at': createdAt.toIso8601String(),
      };
}

int _readInt(Object? value) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

double _readDouble(Object? value, {double fallback = 0}) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? fallback;
}

String? _readString(Object? value) {
  final result = value?.toString().trim();
  return result == null || result.isEmpty ? null : result;
}

DateTime _readDateTime(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) {
    return DateTime.tryParse(value) ?? DateTime.fromMillisecondsSinceEpoch(0);
  }
  return DateTime.fromMillisecondsSinceEpoch(0);
}
