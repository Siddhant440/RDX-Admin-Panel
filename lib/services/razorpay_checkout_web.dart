import 'dart:async';
import 'dart:js' as js;
import 'dart:js_util' as js_util;

import 'razorpay_checkout_result.dart';

Future<RazorpayCheckoutResult> openRazorpayCheckout(
  Map<String, dynamic> options,
) async {
  final razorpayConstructor = js.context['Razorpay'];
  if (razorpayConstructor is! js.JsFunction) {
    throw StateError(
      'Razorpay checkout did not load. Check your internet connection and retry.',
    );
  }

  final completer = Completer<RazorpayCheckoutResult>();
  final handler = js_util.allowInterop((dynamic response) {
    final paymentId =
        response is js.JsObject ? response['razorpay_payment_id'] : null;
    final orderId =
        response is js.JsObject ? response['razorpay_order_id'] : null;
    final signature =
        response is js.JsObject ? response['razorpay_signature'] : null;
    if (paymentId is! String || orderId is! String || signature is! String) {
      if (!completer.isCompleted) {
        completer.completeError(
          StateError('Razorpay returned incomplete payment details.'),
        );
      }
      return;
    }

    if (!completer.isCompleted) {
      completer.complete(
        RazorpayCheckoutResult(
          paymentId: paymentId,
          orderId: orderId,
          signature: signature,
        ),
      );
    }
  });
  final onDismiss = js_util.allowInterop(() {
    if (!completer.isCompleted) {
      completer.completeError(const RazorpayPaymentCancelledException());
    }
  });

  final checkoutOptions = js.JsObject.jsify({
    'key': options['key'],
    'amount': (options['amount'] as num).toInt(),
    'currency': options['currency'],
    'name': options['name'],
    'description': options['description'],
    'order_id': options['order_id'],
    'handler': handler,
    'modal': {'ondismiss': onDismiss},
    'prefill': options['prefill'],
  });
  final checkout = js.JsObject(razorpayConstructor, [checkoutOptions]);
  checkout.callMethod(
    'on',
    [
      'payment.failed',
      js_util.allowInterop((dynamic response) {
        final error = response is js.JsObject ? response['error'] : null;
        final description = error is js.JsObject ? error['description'] : null;
        if (!completer.isCompleted) {
          completer.completeError(
            StateError(
              description is String && description.trim().isNotEmpty
                  ? description
                  : 'Razorpay could not complete the payment.',
            ),
          );
        }
      }),
    ],
  );

  try {
    checkout.callMethod('open');
    return await completer.future;
  } catch (_) {
    checkout.callMethod('close');
    rethrow;
  }
}
