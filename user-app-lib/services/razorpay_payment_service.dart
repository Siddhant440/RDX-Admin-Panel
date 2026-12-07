import 'dart:async';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../models/order_model.dart';

final razorpayPaymentServiceProvider = Provider<RazorpayPaymentService>(
  (ref) {
    final auth = FirebaseAuth.instance;
    return RazorpayPaymentService(
      functions: FirebaseFunctions.instanceFor(
        app: auth.app,
        region: 'us-central1',
      ),
      auth: auth,
    );
  },
);

class RazorpayPaymentCancelledException implements Exception {
  const RazorpayPaymentCancelledException();

  @override
  String toString() => 'Payment was cancelled.';
}

class RazorpayPaymentService {
  RazorpayPaymentService({
    required FirebaseFunctions functions,
    required FirebaseAuth auth,
  })  : _functions = functions,
        _auth = auth;

  final FirebaseFunctions _functions;
  final FirebaseAuth _auth;
  bool _checkoutInProgress = false;

  void _log(String message) {
    if (kDebugMode) debugPrint('[RazorpayPayment] $message');
  }

  void _logFunctionsFailure(
    String callableName,
    FirebaseFunctionsException error,
  ) {
    _log(
      '$callableName request failed '
      '(code=${error.code}): ${error.message ?? 'no message'}',
    );
    final details = error.details;
    if (details is Map && details['provider'] == 'razorpay') {
      final status = details['status'];
      final razorpayCode = details['code'];
      _log(
        'Razorpay API response: '
        'HTTP ${status is int ? status : 'unknown'}, '
        'code=${razorpayCode is String ? razorpayCode : 'unknown'}.',
      );
    }
  }

  Future<OrderModel> payForOrder({
    required String orderId,
    String? customerName,
    String? customerPhone,
  }) async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      _log('Checkout rejected on an unsupported platform.');
      throw UnsupportedError(
        'Razorpay checkout is available on Android and iOS. '
        'Choose Cash on Delivery instead.',
      );
    }
    if (_checkoutInProgress) {
      _log('Checkout rejected because another payment is in progress.');
      throw StateError('A Razorpay checkout is already in progress.');
    }

    _checkoutInProgress = true;
    Razorpay? checkout;
    try {
      _log('Requesting payment order from createRazorpayOrder.');
      final orderData = _asMap(
        await _callAuthenticated('createRazorpayOrder', {'order_id': orderId}),
        'createRazorpayOrder',
      );

      if (orderData['is_paid'] == true) {
        _log('Server reports the order is already paid.');
        final paidOrder = _requirePaidOnlineOrder(
          orderData['order'],
          orderId,
          'createRazorpayOrder order',
        );
        _log('Existing payment status validated successfully.');
        return paidOrder;
      }

      final keyId = orderData['key_id'];
      final razorpayOrderId = orderData['razorpay_order_id'];
      final amount = orderData['amount'];
      if (keyId is! String ||
          keyId.isEmpty ||
          razorpayOrderId is! String ||
          razorpayOrderId.isEmpty ||
          amount is! num ||
          amount <= 0 ||
          orderData['currency'] != 'INR') {
        _log(
          'Payment order validation failed: '
          'key ID present=${keyId is String && keyId.isNotEmpty}, '
          'gateway order ID present='
          '${razorpayOrderId is String && razorpayOrderId.isNotEmpty}, '
          'valid amount=${amount is num && amount > 0}, '
          'currency valid=${orderData['currency'] == 'INR'}.',
        );
        throw StateError('Razorpay returned invalid checkout details.');
      }
      _log('Payment order received and validated.');

      final completer = Completer<PaymentSuccessResponse>();
      checkout = Razorpay();
      checkout.on(
        Razorpay.EVENT_PAYMENT_SUCCESS,
        (PaymentSuccessResponse response) {
          _log('Payment SDK reported success.');
          if (!completer.isCompleted) completer.complete(response);
        },
      );
      checkout.on(
        Razorpay.EVENT_PAYMENT_ERROR,
        (PaymentFailureResponse response) {
          if (completer.isCompleted) return;
          final message = response.message?.trim();
          _log(
            'Payment SDK reported failure (code=${response.code}): '
            '${message == null || message.isEmpty ? 'no message' : message}',
          );
          if (response.code == Razorpay.PAYMENT_CANCELLED) {
            _log('Payment was cancelled by the user.');
            completer.completeError(
              const RazorpayPaymentCancelledException(),
            );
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

      _log('Opening Razorpay checkout sheet.');
      checkout.open({
        'key': keyId,
        'amount': amount,
        'currency': 'INR',
        'name': 'RDX',
        'description': 'Order $orderId',
        'order_id': razorpayOrderId,
        'prefill': {
          if (customerName != null && customerName.trim().isNotEmpty)
            'name': customerName.trim(),
          if (customerPhone != null && customerPhone.trim().isNotEmpty)
            'contact': customerPhone.trim(),
        },
      });

      final payment = await completer.future;
      final paymentId = payment.paymentId;
      final signature = payment.signature;
      _log('Validating payment response before server verification.');
      if (paymentId == null ||
          paymentId.isEmpty ||
          signature == null ||
          signature.isEmpty) {
        _log(
          'Payment response is incomplete: '
          'payment ID present=${paymentId != null && paymentId.isNotEmpty}, '
          'signature present=${signature != null && signature.isNotEmpty}.',
        );
        throw StateError('Razorpay returned incomplete payment details.');
      }

      _log('Verifying payment with verifyRazorpayPayment.');
      final verification = await _callAuthenticated(
        'verifyRazorpayPayment',
        {
          'order_id': orderId,
          'razorpay_order_id': payment.orderId ?? razorpayOrderId,
          'razorpay_payment_id': paymentId,
          'razorpay_signature': signature,
        },
      );
      final paidOrder = _requirePaidOnlineOrder(
        verification,
        orderId,
        'verifyRazorpayPayment',
      );
      _log('Server confirmed the payment successfully.');
      return paidOrder;
    } finally {
      _log('Cleaning up Razorpay checkout.');
      checkout?.clear();
      _checkoutInProgress = false;
    }
  }

  Future<Object?> _callAuthenticated(
    String callableName,
    Map<String, dynamic> data,
  ) async {
    final user = await _refreshAuthToken();
    final callable = _functions.httpsCallable(callableName);
    _log('$callableName request started.');
    try {
      final response = await callable.call(data);
      _log('$callableName request succeeded.');
      return response.data;
    } on FirebaseFunctionsException catch (error) {
      _logFunctionsFailure(callableName, error);
      if (error.code != 'unauthenticated') rethrow;

      _log('Refreshing authentication and retrying $callableName.');
      await _refreshAuthToken(expectedUid: user.uid);
      try {
        final response = await callable.call(data);
        _log('$callableName retry succeeded.');
        return response.data;
      } on FirebaseFunctionsException catch (retryError) {
        _logFunctionsFailure('$callableName retry', retryError);
        rethrow;
      }
    }
  }

  Future<User> _refreshAuthToken({String? expectedUid}) async {
    _log('Refreshing Firebase authentication token.');
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError(
        'Your sign-in session has expired. Sign in again to complete payment.',
      );
    }
    if (expectedUid != null && user.uid != expectedUid) {
      throw StateError(
        'Your sign-in session changed. Sign in again to complete payment.',
      );
    }

    final token = await user.getIdToken(true);
    if (token == null || token.isEmpty) {
      throw StateError(
        'Firebase could not refresh your sign-in session. '
        'Sign in again to complete payment.',
      );
    }
    if (_auth.currentUser?.uid != user.uid) {
      throw StateError(
        'Your sign-in session changed. Sign in again to complete payment.',
      );
    }
    _log('Firebase authentication token refreshed.');
    return user;
  }

  Map<String, dynamic> _asMap(Object? value, String operation) {
    if (value is! Map) {
      throw StateError('$operation returned an invalid response.');
    }
    return Map<String, dynamic>.from(value);
  }

  OrderModel _requirePaidOnlineOrder(
    Object? value,
    String orderId,
    String operation,
  ) {
    final order = OrderModel.fromJson(_asMap(value, operation));
    if (order.id != orderId ||
        !order.isPaid ||
        order.paymentMethod != PaymentMethod.online) {
      _log(
        '$operation response failed validation: '
        'paid=${order.isPaid}, '
        'online payment=${order.paymentMethod == PaymentMethod.online}.',
      );
      throw StateError(
        'Razorpay could not confirm payment for this order. '
        'Check the order status before trying again.',
      );
    }
    return order;
  }
}
