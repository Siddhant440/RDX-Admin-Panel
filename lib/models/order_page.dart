import 'package:cloud_firestore/cloud_firestore.dart';

import 'order_model.dart';

class OrderPageCursor {
  const OrderPageCursor({
    required this.createdAt,
    required this.id,
  });

  final DateTime createdAt;
  final String id;

  Map<String, dynamic> toMap() => {
        'created_at': createdAt.toIso8601String(),
        'id': id,
      };

  factory OrderPageCursor.fromMap(Map<String, dynamic> map) {
    final createdAt = DateTime.tryParse('${map['created_at'] ?? ''}');
    final id = map['id']?.toString() ?? '';
    if (createdAt == null || id.isEmpty) {
      throw const FormatException('Invalid order page cursor.');
    }
    return OrderPageCursor(createdAt: createdAt, id: id);
  }
}

class OrderPage {
  const OrderPage({
    required this.orders,
    required this.hasMore,
    this.cursor,
  });

  final List<OrderModel> orders;
  final bool hasMore;
  final OrderPageCursor? cursor;

  factory OrderPage.fromSnapshot(
    QuerySnapshot<Map<String, dynamic>> snapshot, {
    required int pageSize,
  }) {
    final hasMore = snapshot.docs.length == pageSize;
    final documents = snapshot.docs;
    final orders = documents.map(OrderModel.fromFirestore).toList();
    final lastDocument = documents.isEmpty ? null : documents.last;
    final cursor = lastDocument == null || orders.isEmpty
        ? null
        : OrderPageCursor(
            createdAt: orders.last.createdAt,
            id: lastDocument.id,
          );
    return OrderPage(orders: orders, hasMore: hasMore, cursor: cursor);
  }
}
