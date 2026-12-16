import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/order_model.dart';
import '../services/order_service.dart';
import 'auth_provider.dart';

final orderServiceProvider = Provider<OrderService>((ref) => OrderService());

final orderByIdProvider =
    StreamProvider.autoDispose.family<OrderModel?, String>((ref, orderId) {
  return ref.watch(orderServiceProvider).watchOrderById(orderId);
});

class OrderController extends StateNotifier<OrderModel?> {
  final OrderService _service;
  OrderController(this._service) : super(null);

  bool _placing = false;
  String? _pendingRequestSignature;
  String? _pendingIdempotencyKey;
  bool get isPlacing => _placing;

  void setCurrentOrder(OrderModel order) {
    state = order;
    _pendingRequestSignature = null;
    _pendingIdempotencyKey = null;
  }

  /// Creates a checkout order; online orders remain drafts until paid.
  /// [OrderService.placeOrder] returns after the callable commits the order.
  Future<OrderModel> placeOrder({
    required List<Map<String, dynamic>> items,
    String? couponCode,
    String? offerId,
    required String deliveryAddress,
    required String deliverySubAddress,
    required String paymentMethod,
    String? customerName,
    String? customerPhone,
    int rewardPointsToUse = 0,
  }) async {
    if (_placing) {
      throw Exception('Order is already being placed.');
    }

    final requestSignature = jsonEncode({
      'items': items,
      'couponCode': couponCode,
      'offerId': offerId,
      'deliveryAddress': deliveryAddress,
      'deliverySubAddress': deliverySubAddress,
      'paymentMethod': paymentMethod,
      'customerName': customerName,
      'customerPhone': customerPhone,
      'rewardPointsToUse': rewardPointsToUse,
    });
    if (_pendingRequestSignature != requestSignature ||
        _pendingIdempotencyKey == null) {
      _pendingRequestSignature = requestSignature;
      final random = Random.secure();
      _pendingIdempotencyKey = List.generate(
        32,
        (_) => random.nextInt(16).toRadixString(16),
      ).join();
    }

    _placing = true;
    try {
      final order = await _service.placeOrder(
        items: items,
        couponCode: couponCode,
        offerId: offerId,
        deliveryAddress: deliveryAddress,
        deliverySubAddress: deliverySubAddress,
        paymentMethod: paymentMethod,
        customerName: customerName,
        customerPhone: customerPhone,
        rewardPointsToUse: rewardPointsToUse,
        idempotencyKey: _pendingIdempotencyKey!,
      );

      // Store the real server order
      state = order;
      if (paymentMethod != 'online') {
        _pendingRequestSignature = null;
        _pendingIdempotencyKey = null;
      }
      return order;
    } finally {
      _placing = false;
    }
  }

  Future<OrderModel?> cancelOrder({OrderModel? order, String? reason}) async {
    final orderToCancel = order ?? state;
    if (orderToCancel == null) return null;

    final cancelled = await _service.cancelOrder(
      orderToCancel.id,
      reason: reason,
    );
    if (state?.id == orderToCancel.id) state = cancelled;
    return cancelled;
  }

  void clear() {
    state = null;
    _pendingRequestSignature = null;
    _pendingIdempotencyKey = null;
  }
}

/// Keep alive across navigation to Order Success / Track so the placed order
/// is not wiped by autoDispose right after a successful placeOrder.
final orderControllerProvider =
    StateNotifierProvider<OrderController, OrderModel?>((ref) {
  ref.watch(authStateProvider);
  // Retain instance while the app session is active so success/track screens
  // can still read the just-placed order.
  ref.keepAlive();
  return OrderController(ref.watch(orderServiceProvider));
});
