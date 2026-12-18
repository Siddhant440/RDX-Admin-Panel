class RazorpayPaymentCancelledException implements Exception {
  const RazorpayPaymentCancelledException();

  @override
  String toString() => 'Payment was cancelled.';
}

class RazorpayCheckoutResult {
  const RazorpayCheckoutResult({
    required this.paymentId,
    required this.orderId,
    required this.signature,
  });

  final String? paymentId;
  final String? orderId;
  final String? signature;
}
