import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/checkout_fees_model.dart';
import '../services/fee_service.dart';

final feeServiceProvider = Provider<FeeService>((ref) => FeeService());

/// Checkout bill preview fees (GST %, delivery, free-delivery threshold,
/// late-night + long-distance when admin toggles are ON).
final checkoutFeesProvider = FutureProvider<CheckoutFees>((ref) {
  return ref.watch(feeServiceProvider).fetchFees();
});

/// Optional realtime stream so checkout updates when admin flips toggles.
final checkoutFeesStreamProvider = StreamProvider<CheckoutFees>((ref) {
  return ref.watch(feeServiceProvider).watchFees();
});
