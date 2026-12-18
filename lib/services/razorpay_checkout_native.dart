import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import 'razorpay_checkout_result.dart';

class _CheckoutLifecycleObserver extends WidgetsBindingObserver {
  _CheckoutLifecycleObserver(this._result);

  final Completer<RazorpayCheckoutResult> _result;
  Timer? _resumeCancellation;
  bool _checkoutPausedApp = false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _checkoutPausedApp = true;
      _resumeCancellation?.cancel();
      return;
    }

    if (state == AppLifecycleState.resumed &&
        _checkoutPausedApp &&
        !_result.isCompleted) {
      _resumeCancellation?.cancel();
      _resumeCancellation = Timer(
        const Duration(seconds: 1),
        () {
          if (!_result.isCompleted) {
            _result.completeError(const RazorpayPaymentCancelledException());
          }
        },
      );
    }
  }

  void dispose() {
    _resumeCancellation?.cancel();
  }
}

Future<RazorpayCheckoutResult> openRazorpayCheckout(
  Map<String, dynamic> options,
) async {
  final completer = Completer<RazorpayCheckoutResult>();
  final checkout = Razorpay();
  final lifecycleObserver = defaultTargetPlatform == TargetPlatform.android
      ? _CheckoutLifecycleObserver(completer)
      : null;
  if (lifecycleObserver != null) {
    WidgetsBinding.instance.addObserver(lifecycleObserver);
  }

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
    if (lifecycleObserver != null) {
      WidgetsBinding.instance.removeObserver(lifecycleObserver);
      lifecycleObserver.dispose();
    }
    checkout.clear();
  }
}
