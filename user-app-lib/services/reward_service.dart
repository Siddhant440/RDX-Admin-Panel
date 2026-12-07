import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/reward_models.dart';

class RewardService {
  RewardService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    FirebaseFunctions? functions,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance,
        _functions = functions ??
            FirebaseFunctions.instanceFor(
              app: (auth ?? FirebaseAuth.instance).app,
              region: 'us-central1',
            );

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final FirebaseFunctions _functions;

  Future<RewardWallet> getWallet({double orderTotal = 0}) async {
    final user = _auth.currentUser;
    debugPrint(
      '[Rewards] getRewardWallet start: '
      'project=${_auth.app.options.projectId}, '
      'region=us-central1, signedIn=${user != null}',
    );
    if (user == null) {
      throw StateError('Sign in to view your rewards.');
    }

    try {
      debugPrint(
        '[Rewards] Calling getRewardWallet with Firebase Auth enabled '
        'for app=${_auth.app.name}.',
      );
      final result = await _functions.httpsCallable('getRewardWallet').call({
        'order_total': orderTotal,
      });
      final data = result.data;
      if (data is! Map) {
        throw StateError(
          'Rewards service returned an invalid wallet response.',
        );
      }
      debugPrint('[Rewards] getRewardWallet completed successfully.');
      return RewardWallet.fromJson(Map<String, dynamic>.from(data));
    } on FirebaseFunctionsException catch (error, stackTrace) {
      debugPrint(
        '[Rewards] getRewardWallet callable failed: '
        'code=${error.code}, message=${error.message}, '
        'details=${error.details}',
      );
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    } catch (error, stackTrace) {
      debugPrint('[Rewards] getRewardWallet failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }

  Stream<RewardWallet> watchWallet({double orderTotal = 0}) async* {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Sign in to view your rewards.');
    }

    final walletConfiguration = await getWallet(orderTotal: orderTotal);
    yield* _firestore
        .collection('reward_wallets')
        .doc(user.uid)
        .snapshots()
        .map((snapshot) {
      final data = snapshot.data() ?? const <String, dynamic>{};
      return walletConfiguration.withLiveBalance(
        balance: _readInt(data['balance']),
        totalEarned: _readInt(data['total_earned']),
        totalRedeemed: _readInt(data['total_redeemed']),
        orderTotal: orderTotal,
      );
    });
  }

  Stream<List<RewardTransaction>> watchTransactions() {
    final userId = _auth.currentUser?.uid;
    if (userId == null) {
      return Stream.error(StateError('Sign in to view reward history.'));
    }

    return _firestore
        .collection('reward_ledger')
        .where('user_id', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
      final transactions = snapshot.docs
          .map(RewardTransaction.fromFirestore)
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return transactions;
    });
  }
}

int _readInt(Object? value) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}
