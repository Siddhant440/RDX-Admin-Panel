import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/order_model.dart';

/// Draft fields collected on Create Order → Checkout.
///
/// When [editingOrderId] is set, checkout calls [OrderService.updateStaffOrder]
/// instead of creating a new order.
class CheckoutDraft {
  final String customerName;
  final String customerPhone;
  final String deliveryAddress;
  final String orderNotes;
  final String tableNumber;
  final OrderType orderType;

  /// When non-null, the session is editing this existing order id.
  final String? editingOrderId;

  const CheckoutDraft({
    this.customerName = '',
    this.customerPhone = '',
    this.deliveryAddress = '',
    this.orderNotes = '',
    this.tableNumber = '',
    this.orderType = OrderType.dineIn,
    this.editingOrderId,
  });

  bool get isEditing =>
      editingOrderId != null && editingOrderId!.trim().isNotEmpty;

  CheckoutDraft copyWith({
    String? customerName,
    String? customerPhone,
    String? deliveryAddress,
    String? orderNotes,
    String? tableNumber,
    OrderType? orderType,
    String? editingOrderId,
    bool clearEditingOrderId = false,
  }) {
    return CheckoutDraft(
      customerName: customerName ?? this.customerName,
      customerPhone: customerPhone ?? this.customerPhone,
      deliveryAddress: deliveryAddress ?? this.deliveryAddress,
      orderNotes: orderNotes ?? this.orderNotes,
      tableNumber: tableNumber ?? this.tableNumber,
      orderType: orderType ?? this.orderType,
      editingOrderId: clearEditingOrderId
          ? null
          : (editingOrderId ?? this.editingOrderId),
    );
  }
}

class CheckoutDraftNotifier extends StateNotifier<CheckoutDraft> {
  CheckoutDraftNotifier() : super(const CheckoutDraft());

  void setCustomerName(String value) {
    state = state.copyWith(customerName: value);
  }

  void setCustomerPhone(String value) {
    state = state.copyWith(customerPhone: value);
  }

  void setDeliveryAddress(String value) {
    state = state.copyWith(deliveryAddress: value);
  }

  void setOrderNotes(String value) {
    state = state.copyWith(orderNotes: value);
  }

  void setTableNumber(String value) {
    state = state.copyWith(tableNumber: value);
  }

  void setOrderType(OrderType value) {
    state = state.copyWith(orderType: value);
  }

  void setEditingOrderId(String? orderId) {
    final id = orderId?.trim();
    state = state.copyWith(
      editingOrderId: (id == null || id.isEmpty) ? null : id,
      clearEditingOrderId: id == null || id.isEmpty,
    );
  }

  /// Prefill draft from an existing order and mark the session as editing.
  void loadFromOrder(OrderModel order) {
    state = CheckoutDraft(
      customerName: order.customerName.trim().toLowerCase() == 'walk-in customer'
          ? ''
          : order.customerName,
      customerPhone: order.customerPhone,
      deliveryAddress: order.deliveryAddress,
      orderNotes: order.notes ?? '',
      tableNumber: order.tableNumber ?? '',
      orderType: order.orderType,
      editingOrderId: order.id,
    );
  }

  void clear() {
    state = const CheckoutDraft();
  }
}

final checkoutDraftProvider =
    StateNotifierProvider<CheckoutDraftNotifier, CheckoutDraft>((ref) {
  return CheckoutDraftNotifier();
});
