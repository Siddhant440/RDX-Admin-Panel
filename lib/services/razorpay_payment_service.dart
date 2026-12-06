import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/order_model.dart';
import '../providers/order_providers.dart';
import 'admin_success_notification_service.dart';
import 'order_service.dart';
import 'razorpay_checkout_result.dart';
import 'razorpay_checkout_stub.dart'
    if (dart.library.html) 'razorpay_checkout_web.dart'
    if (dart.library.io) 'razorpay_checkout_native.dart' as razorpay_checkout;

final razorpayPaymentServiceProvider = Provider<RazorpayPaymentService>((ref) {
  final auth = FirebaseAuth.instance;
  return RazorpayPaymentService(
    functions: FirebaseFunctions.instanceFor(
      app: auth.app,
      region: 'us-central1',
    ),
    auth: auth,
    orderService: ref.read(orderServiceProvider),
  );
});

class RazorpayPaymentService {
  RazorpayPaymentService({
    required FirebaseFunctions functions,
    required FirebaseAuth auth,
    required OrderService orderService,
  })  : _functions = functions,
        _auth = auth,
        _orderService = orderService;

  final FirebaseFunctions _functions;
  final FirebaseAuth _auth;
  final OrderService _orderService;
  bool _checkoutInProgress = false;

  Future<OrderModel> payForStaffOrder({
    required List<Map<String, dynamic>> items,
    required String orderType,
    String? tableNumber,
    String customerName = 'Walk-in',
    String customerPhone = '',
    String? deliveryAddress,
    String? couponCode,
    String? offerId,
    String? freebieOfferId,
    String? notes,
    bool applyLongDistanceFee = false,
  }) {
    return _runRazorpayCheckout(
      createPayment: (_) async {
        final details = await _orderService.createStaffRazorpayDraft(
          items: items,
          orderType: orderType,
          tableNumber: tableNumber,
          customerName: customerName,
          customerPhone: customerPhone,
          deliveryAddress: deliveryAddress,
          couponCode: couponCode,
          offerId: offerId,
          freebieOfferId: freebieOfferId,
          notes: notes,
          applyLongDistanceFee: applyLongDistanceFee,
        );
        final paymentDraftId = details['payment_draft_id'];
        if (paymentDraftId is! String || paymentDraftId.isEmpty) {
          throw StateError(
            'The Razorpay draft function is out of date. '
            'Deploy the latest Cloud Functions.',
          );
        }
        return details;
      },
      verificationCallable: 'verifyStaffRazorpayPayment',
      verificationPayload: (details, payment) => {
        'payment_draft_id': details['payment_draft_id'],
        'razorpay_order_id': payment.orderId ?? details['razorpay_order_id'],
        'razorpay_payment_id': payment.paymentId,
        'razorpay_signature': payment.signature,
      },
      description: 'Staff order payment',
      customerName: customerName,
      customerPhone: customerPhone,
    );
  }

  Future<OrderModel> payForExistingStaffOrder({
    required String orderId,
    String? customerName,
    String? customerPhone,
  }) {
    return _runRazorpayCheckout(
      createPayment: (uid) async {
        final response = await _callAuthenticated(
          'createStaffRazorpayOrderForExisting',
          {'order_id': orderId},
          expectedUid: uid,
        );
        if (response is! Map) {
          throw StateError(
            'The Razorpay order function returned an invalid response.',
          );
        }
        return Map<String, dynamic>.from(response);
      },
      verificationCallable: 'verifyStaffRazorpayPaymentForExisting',
      verificationPayload: (details, payment) => {
        'order_id': orderId,
        'razorpay_order_id': payment.orderId ?? details['razorpay_order_id'],
        'razorpay_payment_id': payment.paymentId,
        'razorpay_signature': payment.signature,
      },
      description: 'Order $orderId',
      expectedOrderId: orderId,
      customerName: customerName,
      customerPhone: customerPhone,
    );
  }

  Future<OrderModel> _runRazorpayCheckout({
    required Future<Map<String, dynamic>> Function(String uid) createPayment,
    required String verificationCallable,
    required Map<String, dynamic> Function(
      Map<String, dynamic> details,
      RazorpayCheckoutResult payment,
    ) verificationPayload,
    required String description,
    String? expectedOrderId,
    String? customerName,
    String? customerPhone,
  }) async {
    if (!kIsWeb &&
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      throw UnsupportedError(
        'Razorpay checkout is available on web, Android, and iOS.',
      );
    }
    if (_checkoutInProgress) {
      throw StateError('A Razorpay checkout is already in progress.');
    }

    _checkoutInProgress = true;
    try {
      final user = await _refreshAuthToken();
      final paymentData = await createPayment(user.uid);
      if (_auth.currentUser?.uid != user.uid) {
        throw StateError('Your sign-in session changed. Sign in again.');
      }
      if (paymentData['is_paid'] == true) {
        final orderData = paymentData['order'];
        if (orderData is! Map) {
          throw StateError('The paid order response is invalid.');
        }
        final order = OrderModel.fromJson(Map<String, dynamic>.from(orderData));
        if (!order.isPaid ||
            order.id.isEmpty ||
            (expectedOrderId != null && order.id != expectedOrderId)) {
          throw StateError('The server could not confirm the paid order.');
        }
        AdminSuccessNotificationService.show(
          expectedOrderId == null
              ? 'Order created successfully.'
              : 'Payment recorded successfully.',
        );
        return order;
      }

      final keyId = paymentData['key_id'];
      final razorpayOrderId = paymentData['razorpay_order_id'];
      final amount = paymentData['amount'];
      if (keyId is! String ||
          keyId.isEmpty ||
          razorpayOrderId is! String ||
          razorpayOrderId.isEmpty ||
          amount is! num ||
          amount <= 0 ||
          paymentData['currency'] != 'INR') {
        throw StateError(
          'The payment server returned incomplete Razorpay checkout details. '
          'Deploy the latest Cloud Functions and verify the Razorpay settings.',
        );
      }

      final payment = await razorpay_checkout.openRazorpayCheckout({
        'key': keyId,
        'amount': amount,
        'currency': 'INR',
        'name': 'RDX',
        'description': description,
        'order_id': razorpayOrderId,
        'prefill': {
          if (customerName != null && customerName.trim().isNotEmpty)
            'name': customerName.trim(),
          if (customerPhone != null && customerPhone.trim().isNotEmpty)
            'contact': customerPhone.trim(),
        },
      });
      if (payment.paymentId == null ||
          payment.paymentId!.isEmpty ||
          payment.signature == null ||
          payment.signature!.isEmpty) {
        throw StateError('Razorpay returned incomplete payment details.');
      }

      final verification = await _callAuthenticated(
        verificationCallable,
        verificationPayload(paymentData, payment),
        expectedUid: user.uid,
      );
      if (verification is! Map) {
        throw StateError('Payment verification returned an invalid order.');
      }
      final order =
          OrderModel.fromJson(Map<String, dynamic>.from(verification));
      if (order.id.isEmpty ||
          (expectedOrderId != null && order.id != expectedOrderId) ||
          !order.isPaid ||
          order.paymentMethod != PaymentMethod.online) {
        throw StateError(
          'Razorpay could not confirm payment. '
          'Check the order status before trying again.',
        );
      }
      AdminSuccessNotificationService.show(
        expectedOrderId == null
            ? 'Order created successfully.'
            : 'Payment recorded successfully.',
      );
      return order;
    } finally {
      _checkoutInProgress = false;
    }
  }

  Future<Object?> _callAuthenticated(
      String callableName, Map<String, dynamic> data,
      {required String expectedUid}) async {
    final user = await _refreshAuthToken(expectedUid: expectedUid);
    final callable = _functions.httpsCallable(callableName);
    try {
      final response = await callable.call(data);
      return response.data;
    } on FirebaseFunctionsException catch (error) {
      if (error.code != 'unauthenticated') rethrow;
      await _refreshAuthToken(expectedUid: user.uid);
      final response = await callable.call(data);
      return response.data;
    }
  }

  Future<User> _refreshAuthToken({String? expectedUid}) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Sign in again to complete payment.');
    }
    if (expectedUid != null && user.uid != expectedUid) {
      throw StateError('Your sign-in session changed. Sign in again.');
    }

    final token = await user.getIdToken(true);
    if (token == null || token.isEmpty || _auth.currentUser?.uid != user.uid) {
      throw StateError('Sign in again to complete payment.');
    }
    return user;
  }
}
