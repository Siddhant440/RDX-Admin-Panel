import 'order_model.dart';

enum OrderHistoryStatus { preparing, delivered, cancelled }

class OrderHistoryItemModel {
  final OrderModel order;
  final String id;
  final String date;
  final String title;
  final String? itemSize;
  final String subtitle;
  final double price;
  final int itemCount;
  final String imageUrl;
  final OrderHistoryStatus status;
  final bool isActive;
  final String? etaTime;

  const OrderHistoryItemModel({
    required this.order,
    required this.id,
    required this.date,
    required this.title,
    this.itemSize,
    required this.subtitle,
    required this.price,
    required this.itemCount,
    required this.imageUrl,
    required this.status,
    this.isActive = false,
    this.etaTime,
  });

  factory OrderHistoryItemModel.fromOrder(OrderModel order) {
    final active = order.status == OrderStatus.pending ||
        order.status == OrderStatus.preparing ||
        order.status == OrderStatus.ready ||
        order.status == OrderStatus.outForDelivery;

    final OrderHistoryStatus histStatus = switch (order.status) {
      OrderStatus.cancelled => OrderHistoryStatus.cancelled,
      OrderStatus.delivered => OrderHistoryStatus.delivered,
      _ => OrderHistoryStatus.preparing,
    };

    final firstItem = order.items.isNotEmpty ? order.items.first : null;
    final firstName = firstItem?.name ?? 'Order';
    final extra =
        order.items.length > 1 ? ' + ${order.items.length - 1} items' : '';

    final placed = order.createdAt;
    final now = DateTime.now();
    final isToday = placed.year == now.year &&
        placed.month == now.month &&
        placed.day == now.day;
    final dateStr = isToday
        ? 'Today, ${_fmtTime(placed)}'
        : '${_month(placed.month)} ${placed.day}, ${placed.year}';

    return OrderHistoryItemModel(
      order: order,
      id: order.id,
      date: dateStr,
      title: '$firstName$extra',
      itemSize: firstItem?.size,
      subtitle: '',
      price: order.total,
      itemCount: order.items.fold<int>(0, (s, i) => s + i.quantity),
      imageUrl: order.items.isNotEmpty ? order.items.first.imageUrl : '',
      status: histStatus,
      isActive: active,
      etaTime: active ? '30 mins' : null,
    );
  }

  static String _fmtTime(DateTime d) {
    final h = d.hour > 12 ? d.hour - 12 : (d.hour == 0 ? 12 : d.hour);
    final m = d.minute.toString().padLeft(2, '0');
    final ampm = d.hour >= 12 ? 'PM' : 'AM';
    return '$h:$m $ampm';
  }

  static String _month(int m) {
    const names = [
      '',
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return names[m.clamp(1, 12)];
  }
}
