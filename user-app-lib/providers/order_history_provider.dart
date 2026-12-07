import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/order_history_item_model.dart';
import '../models/order_model.dart';
import 'auth_provider.dart';
import 'order_provider.dart';

final userOrdersProvider = StreamProvider<List<OrderModel>>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(orderServiceProvider).watchUserOrders();
});

final orderHistoryProvider =
    Provider<AsyncValue<List<OrderHistoryItemModel>>>((ref) {
  final ordersAsync = ref.watch(userOrdersProvider);
  return ordersAsync.whenData(
    (orders) => orders.map(OrderHistoryItemModel.fromOrder).toList(),
  );
});

final totalOrdersCountProvider = Provider<AsyncValue<int>>((ref) {
  final ordersAsync = ref.watch(userOrdersProvider);
  return ordersAsync.whenData((orders) => orders.length);
});
