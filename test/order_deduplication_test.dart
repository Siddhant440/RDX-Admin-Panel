import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/core/order_deduplication.dart';

class _OrderDocument {
  const _OrderDocument({
    required this.id,
    required this.path,
    required this.status,
    this.orderId,
  });

  final String id;
  final String path;
  final String status;
  final String? orderId;
}

void main() {
  List<_OrderDocument> uniqueOrders(List<_OrderDocument> documents) {
    return deduplicateOrderDocuments(
      documents,
      documentId: (document) => document.id,
      orderId: (document) => document.orderId,
      documentPath: (document) => document.path,
    );
  }

  test('prefers migrated customer order over stale root source', () {
    const legacy = _OrderDocument(
      id: 'order-1',
      orderId: 'order-1',
      path: 'orders/order-1',
      status: 'delivered',
    );
    const migrated = _OrderDocument(
      id: 'order-1',
      orderId: 'order-1',
      path: 'users/customer-1/orders/order-1',
      status: 'cancelled',
    );

    final orders = uniqueOrders([legacy, migrated]);

    expect(orders, hasLength(1));
    expect(orders.single.path, migrated.path);
    expect(orders.single.status, 'cancelled');
  });

  test(
      'prefers migrated POS order and preserves distinct customer and POS orders',
      () {
    const legacyPos = _OrderDocument(
      id: 'pos-1',
      path: 'orders/pos-1',
      status: 'pending',
    );
    const migratedPos = _OrderDocument(
      id: 'pos-1',
      path: 'admin/operations/orders/pos-1',
      status: 'preparing',
    );
    const customer = _OrderDocument(
      id: 'customer-2',
      orderId: 'customer-2',
      path: 'users/customer-1/orders/customer-2',
      status: 'delivered',
    );
    const pos = _OrderDocument(
      id: 'pos-2',
      path: 'admin/operations/orders/pos-2',
      status: 'ready',
    );

    final orders = uniqueOrders([legacyPos, customer, migratedPos, pos]);

    expect(orders, hasLength(3));
    expect(orders.map((order) => order.path), contains(migratedPos.path));
    expect(orders.map((order) => order.path), contains(customer.path));
    expect(orders.map((order) => order.path), contains(pos.path));
    expect(orders.map((order) => order.path), isNot(contains(legacyPos.path)));
  });

  test('falls back to Firestore document ID when order_id is missing', () {
    const legacy = _OrderDocument(
      id: 'order-3',
      path: 'orders/order-3',
      status: 'pending',
    );
    const migrated = _OrderDocument(
      id: 'order-3',
      path: 'users/customer-1/orders/order-3',
      status: 'ready',
    );

    final orders = uniqueOrders([migrated, legacy]);

    expect(orders, hasLength(1));
    expect(orders.single.path, migrated.path);
  });
}
