import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/checkout_fees_model.dart';

/// Loads order fee settings for checkout bill preview.
/// Source of truth for final charges is still createUserOrder (Cloud Function).
class FeeService {
  FeeService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  static const _feesPath = 'settings/fees';

  /// One-shot read of `settings/fees`.
  Future<CheckoutFees> fetchFees() async {
    final snap = await _firestore.doc(_feesPath).get();
    if (!snap.exists || snap.data() == null) {
      return CheckoutFees.empty;
    }
    return CheckoutFees.fromJson(Map<String, dynamic>.from(snap.data()!));
  }

  /// Live updates when admin changes fees / toggles.
  Stream<CheckoutFees> watchFees() {
    return _firestore.doc(_feesPath).snapshots().map((snap) {
      if (!snap.exists || snap.data() == null) return CheckoutFees.empty;
      return CheckoutFees.fromJson(Map<String, dynamic>.from(snap.data()!));
    }).handleError((Object error, StackTrace stack) {
      debugPrint('[Fees] watchFees failed: $error');
      debugPrintStack(stackTrace: stack);
    });
  }
}
