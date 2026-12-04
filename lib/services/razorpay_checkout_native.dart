import 'dart:async';

import 'package:razorpay_flutter/razorpay_flutter.dart';

import 'razorpay_checkout_result.dart';

Future<RazorpayCheckoutResult> openRazorpayCheckout(
  Map<String, dynamic> options,
) async {
  final completer = Completer<RazorpayCheckoutResult>();
  final checkout = Razorpay();

  checkout.on(
    Razorpay.EVENT_PAYMENT_SUCCESS,
    (PaymentSuccessResponse response) {
      if (!completer.isCompleted) {
        completer.complete(
          RazorpayCheckoutResult(
            paymentId: response.paymentId,
            orderId: response.orderId,
            signature: response.signature,
          ),
        );
      }
    },
  );
  checkout.on(
    Razorpay.EVENT_PAYMENT_ERROR,
    (PaymentFailureResponse response) {
      if (completer.isCompleted) return;
      final message = response.message?.trim();
      if (response.code == Razorpay.PAYMENT_CANCELLED) {
        completer.completeError(const RazorpayPaymentCancelledException());
        return;
      }
      completer.completeError(
        StateError(
          message == null || message.isEmpty
              ? 'Razorpay could not complete the payment.'
              : message,
        ),
      );
    },
  );

  try {
    checkout.open(options);
    return await completer.future;
  } finally {
    checkout.clear();
  }
}
