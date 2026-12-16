import 'package:cloud_firestore/cloud_firestore.dart';

// =============================================================================
// ORDER STATUS
// =============================================================================

enum OrderStatus {
  paymentPending,
  pending,
  preparing,
  ready,
  outForDelivery,
  cancelled,
  delivered,
}

extension OrderStatusX on OrderStatus {
  String get label {
    switch (this) {
      case OrderStatus.paymentPending:
        return 'Awaiting payment';

      case OrderStatus.pending:
        return 'Pending';

      case OrderStatus.preparing:
        return 'Preparing';

      case OrderStatus.ready:
        return 'Ready';

      case OrderStatus.outForDelivery:
        return 'Out for delivery';

      case OrderStatus.cancelled:
        return 'Cancelled';

      case OrderStatus.delivered:
        return 'Delivered';
    }
  }

  String? get advanceActionLabel {
    switch (this) {
      case OrderStatus.paymentPending:
        return null;

      case OrderStatus.pending:
        return 'Start Preparing';

      case OrderStatus.preparing:
        return 'Mark Ready';

      case OrderStatus.ready:
        return 'Mark Delivered';

      case OrderStatus.outForDelivery:
        return null;

      case OrderStatus.cancelled:
      case OrderStatus.delivered:
        return null;
    }
  }

  OrderStatus? get nextStatus {
    switch (this) {
      case OrderStatus.pending:
        return OrderStatus.preparing;

      case OrderStatus.preparing:
        return OrderStatus.ready;

      case OrderStatus.ready:
        return OrderStatus.delivered;

      case OrderStatus.outForDelivery:
      case OrderStatus.paymentPending:
      case OrderStatus.cancelled:
      case OrderStatus.delivered:
        return null;
    }
  }

  static OrderStatus fromString(String? value) {
    if (value == null || value.trim().isEmpty) {
      return OrderStatus.pending;
    }

    final normalized =
        value.trim().toLowerCase().replaceAll(' ', '_').replaceAll('-', '_');
    if (normalized == 'out_for_delivery') return OrderStatus.outForDelivery;
    if (normalized == 'payment_pending') return OrderStatus.paymentPending;
    return OrderStatus.values.firstWhere(
      (status) => status.name.toLowerCase() == normalized,
      orElse: () => OrderStatus.pending,
    );
  }
}

// =============================================================================
// ORDER TYPE
// =============================================================================

enum OrderType {
  dineIn,
  takeaway,
  delivery,
}

extension OrderTypeX on OrderType {
  String get label {
    switch (this) {
      case OrderType.dineIn:
        return 'Dine-in';

      case OrderType.takeaway:
        return 'Takeaway';

      case OrderType.delivery:
        return 'Delivery';
    }
  }

  static OrderType fromString(String? value) {
    if (value == null || value.trim().isEmpty) {
      return OrderType.dineIn;
    }

    return OrderType.values.firstWhere(
      (type) => type.name == value,
      orElse: () => OrderType.dineIn,
    );
  }
}

// =============================================================================
// ORDER SOURCE (staff POS / walk-in vs customer app)
// =============================================================================
//
// Shared with the admin panel. Customer app MUST write `order_source: app`
// so live board can separate App orders from Walk-in (staff) orders.
// Firestore field: `order_source` (`staff` | `app`).

enum OrderSource {
  staff,
  app,
}

extension OrderSourceX on OrderSource {
  String get label {
    switch (this) {
      case OrderSource.staff:
        return 'Walk-in';
      case OrderSource.app:
        return 'App';
    }
  }

  static OrderSource fromString(String? value) {
    if (value == null || value.trim().isEmpty) {
      // Customer-app documents should always set app; missing field on
      // legacy app rows is still treated as app when parsed here only if
      // we default to app in this client. Prefer explicit write on create.
      return OrderSource.app;
    }

    final normalized = value.trim().toLowerCase();

    for (final source in OrderSource.values) {
      if (source.name == normalized) {
        return source;
      }
    }

    if (normalized == 'pos' ||
        normalized == 'admin' ||
        normalized == 'local' ||
        normalized == 'restaurant' ||
        normalized == 'walk_in' ||
        normalized == 'walk-in') {
      return OrderSource.staff;
    }

    if (normalized == 'customer' ||
        normalized == 'customer_app' ||
        normalized == 'mobile') {
      return OrderSource.app;
    }

    return OrderSource.app;
  }
}

// =============================================================================
// PAYMENT METHOD
// =============================================================================

enum PaymentMethod {
  cash,
  card,
  upi,
  online,
  split,
}

extension PaymentMethodX on PaymentMethod {
  String get label {
    switch (this) {
      case PaymentMethod.cash:
        return 'Cash';

      case PaymentMethod.card:
        return 'Card';

      case PaymentMethod.upi:
        return 'UPI';

      case PaymentMethod.online:
        return 'Online';

      case PaymentMethod.split:
        return 'Split';
    }
  }

  // static PaymentMethod? fromString(String? value) {
  //   if (value == null || value.trim().isEmpty) {
  //     return null;
  //   }

  //   return PaymentMethod.values.cast<PaymentMethod?>().firstWhere(
  //         (method) => method?.name == value,
  //         orElse: () => null,
  //       );
  // }
  static PaymentMethod? fromString(String? value) {
    final normalized = value?.trim().toLowerCase();

    if (normalized == null || normalized.isEmpty) {
      return null;
    }

    for (final method in PaymentMethod.values) {
      if (method.name == normalized) {
        return method;
      }
    }

    if (normalized == 'cash on delivery' ||
        normalized == 'cash on deli' ||
        normalized == 'cash_delivery' ||
        normalized == 'cod') {
      return PaymentMethod.cash;
    }
    if (normalized == 'online payment' || normalized == 'razorpay') {
      return PaymentMethod.online;
    }

    // UI labels / aliases from checkout screens
    if (normalized == 'credit' ||
        normalized == 'debit' ||
        normalized == 'credit / debit' ||
        normalized == 'credit/debit') {
      return PaymentMethod.card;
    }
    if (normalized == 'upi / qr' ||
        normalized == 'upi/qr' ||
        normalized == 'qr') {
      return PaymentMethod.upi;
    }

    return null;
  }
}

// =============================================================================
// PAYMENT STATUS
// =============================================================================

enum PaymentStatus {
  unpaid,
  paid,
}

extension PaymentStatusX on PaymentStatus {
  String get label {
    switch (this) {
      case PaymentStatus.unpaid:
        return 'Unpaid';

      case PaymentStatus.paid:
        return 'Paid';
    }
  }

  static PaymentStatus fromString(String? value) {
    if (value == null || value.trim().isEmpty) {
      return PaymentStatus.unpaid;
    }

    return PaymentStatus.values.firstWhere(
      (status) => status.name == value.trim().toLowerCase(),
      orElse: () => PaymentStatus.unpaid,
    );
  }
}

// =============================================================================
// ORDER ITEM
// =============================================================================

class OrderItemModel {
  final String name;
  final int quantity;
  final double price;
  final String imageUrl;
  final String? spiceLevel;
  final List<String> addOns;
  final String? notes;
  final String? size;
  final bool isExtra;
  final String? extraFor;

  const OrderItemModel({
    required this.name,
    required this.quantity,
    required this.price,
    this.imageUrl = '',
    this.spiceLevel,
    this.addOns = const [],
    this.notes,
    this.size,
    this.isExtra = false,
    this.extraFor,
  });

  factory OrderItemModel.fromJson(Map<String, dynamic> json) {
    return OrderItemModel(
      name: json['name']?.toString().trim() ?? '',
      quantity: _parseInt(
        json['quantity'],
        fallback: 1,
      ),
      price: _parseDouble(
        json['price'],
      ),
      imageUrl: json['image']?.toString().trim() ??
          json['image_url']?.toString().trim() ??
          json['imageUrl']?.toString().trim() ??
          '',
      spiceLevel: _parseNullableString(
        json['spice_level'],
      ),
      addOns: _parseStringList(
        json['add_ons'],
      ),
      notes: _parseNullableString(
        json['notes'],
      ),
      size: _parseNullableString(json['size'] ?? json['selected_size']),
      isExtra: json['is_extra'] == true,
      extraFor: _parseNullableString(json['extra_for_product_name']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'quantity': quantity,
      'price': price,
      'image': imageUrl,
      'spice_level': spiceLevel,
      'add_ons': addOns,
      'notes': notes,
      'size': size,
      'is_extra': isExtra,
      'extra_for_product_name': extraFor,
    };
  }
}

/// Safely parses an integer from Firestore/API data.
int _parseInt(
  dynamic value, {
  int fallback = 0,
}) {
  if (value == null) {
    return fallback;
  }

  if (value is int) {
    return value;
  }

  if (value is num) {
    return value.toInt();
  }

  if (value is String) {
    final parsed = int.tryParse(value.trim());

    if (parsed != null) {
      return parsed;
    }

    final doubleValue = double.tryParse(value.trim());

    if (doubleValue != null) {
      return doubleValue.toInt();
    }
  }

  return fallback;
}

/// Safely parses a double from Firestore/API data.
double _parseDouble(
  dynamic value, {
  double fallback = 0.0,
}) {
  if (value == null) {
    return fallback;
  }

  if (value is double) {
    return value;
  }

  if (value is num) {
    return value.toDouble();
  }

  if (value is String) {
    return double.tryParse(value.trim()) ?? fallback;
  }

  return fallback;
}

/// Safely converts a nullable value to String.
///
/// Empty strings are treated as null.
String? _parseNullableString(
  dynamic value,
) {
  if (value == null) {
    return null;
  }

  final result = value.toString().trim();

  if (result.isEmpty) {
    return null;
  }

  return result;
}

/// Safely converts Firestore/API list data into List<String>.
List<String> _parseStringList(
  dynamic value,
) {
  if (value == null) {
    return const [];
  }

  if (value is List) {
    return value
        .map((item) => item.toString().trim())
        .where((item) => item.isNotEmpty)
        .toList();
  }

  // Handles cases where an API/database accidentally stores
  // a single add-on as a string instead of a list.
  if (value is String) {
    final result = value.trim();

    if (result.isEmpty) {
      return const [];
    }

    return [result];
  }

  return const [];
}

// =============================================================================
// ORDER MODEL
// =============================================================================

class OrderModel {
  final String id;

  final String customerName;
  final String customerPhone;
  final String deliveryAddress;
  final String deliverySubAddress;

  final OrderStatus status;

  final double total;
  final double itemTotal;
  final double couponDiscount;
  final String? couponCode;
  final double deliveryFee;
  final double lateNightFee;
  final double longDistanceFee;
  final double taxes;

  /// GST rate applied by the server (e.g. 5.0 for 5%).
  final double gstPercent;

  /// Points deducted at checkout (server).
  final int rewardPointsUsed;

  /// INR discount from reward points (server).
  final double rewardDiscount;

  /// Points credited when the order is placed (reversed if the order is cancelled).
  final int rewardPointsEarned;
  final int rewardPointsRefunded;
  final int rewardPointsReversed;

  final DateTime createdAt;

  final List<OrderItemModel> items;

  final double? deliveryLat;
  final double? deliveryLng;

  final String? customerId;
  final String? notes;

  final OrderType orderType;
  final String? tableNumber;

  final PaymentMethod? paymentMethod;
  final PaymentStatus paymentStatus;

  /// Customer app vs restaurant POS. App-side creates always use [OrderSource.app].
  final OrderSource orderSource;

  const OrderModel({
    required this.id,
    required this.customerName,
    required this.customerPhone,
    required this.deliveryAddress,
    this.deliverySubAddress = '',
    required this.status,
    required this.total,
    this.itemTotal = 0,
    this.couponDiscount = 0,
    this.couponCode,
    this.deliveryFee = 0,
    this.lateNightFee = 0,
    this.longDistanceFee = 0,
    this.taxes = 0,
    this.gstPercent = 0,
    this.rewardPointsUsed = 0,
    this.rewardDiscount = 0,
    this.rewardPointsEarned = 0,
    this.rewardPointsRefunded = 0,
    this.rewardPointsReversed = 0,
    required this.createdAt,
    required this.items,
    this.deliveryLat,
    this.deliveryLng,
    this.customerId,
    this.notes,
    this.orderType = OrderType.dineIn,
    this.tableNumber,
    this.paymentMethod,
    this.paymentStatus = PaymentStatus.unpaid,
    this.orderSource = OrderSource.app,
  });

  // ===========================================================================
  // PAYMENT HELPERS
  // ===========================================================================

  // ---- User-app UI helpers (do not affect Firestore schema) ----
  double get totalPaid => total;
  DateTime get placedAt => createdAt;
  String get userId => customerId ?? '';
  String get paymentMethodLabel {
    if (paymentMethod == PaymentMethod.cash && orderSource == OrderSource.app) {
      return 'Cash on Delivery';
    }
    return paymentMethod?.label ?? 'Not specified';
  }

  int get etaMinutes => 30;

  bool get isPaid {
    return paymentStatus == PaymentStatus.paid;
  }

  bool get isUnpaid {
    return paymentStatus == PaymentStatus.unpaid;
  }

  /// Human-readable tax line for receipts (never a generic "Taxes").
  String get taxLabel {
    if (gstPercent > 0) {
      final pct = gstPercent % 1 == 0
          ? gstPercent.toStringAsFixed(0)
          : gstPercent.toStringAsFixed(1);
      return 'GST ($pct%)';
    }
    return taxes > 0 ? 'GST' : 'Tax';
  }

  bool get hasRewardRedemption => rewardPointsUsed > 0 || rewardDiscount > 0;

  // ===========================================================================
  // COPY WITH
  // ===========================================================================

  OrderModel copyWith({
    OrderStatus? status,
    double? total,
    List<OrderItemModel>? items,
    PaymentMethod? paymentMethod,
    PaymentStatus? paymentStatus,
    OrderSource? orderSource,
    int? rewardPointsEarned,
    int? rewardPointsRefunded,
    int? rewardPointsReversed,

    // Allows paymentMethod to actually be cleared.
    bool clearPaymentMethod = false,
  }) {
    return OrderModel(
      id: id,
      customerName: customerName,
      customerPhone: customerPhone,
      deliveryAddress: deliveryAddress,
      deliverySubAddress: deliverySubAddress,
      itemTotal: itemTotal,
      couponDiscount: couponDiscount,
      couponCode: couponCode,
      deliveryFee: deliveryFee,
      lateNightFee: lateNightFee,
      longDistanceFee: longDistanceFee,
      taxes: taxes,
      gstPercent: gstPercent,
      rewardPointsUsed: rewardPointsUsed,
      rewardDiscount: rewardDiscount,
      rewardPointsEarned: rewardPointsEarned ?? this.rewardPointsEarned,
      rewardPointsRefunded: rewardPointsRefunded ?? this.rewardPointsRefunded,
      rewardPointsReversed: rewardPointsReversed ?? this.rewardPointsReversed,
      status: status ?? this.status,
      total: total ?? this.total,
      createdAt: createdAt,
      items: items ?? this.items,
      deliveryLat: deliveryLat,
      deliveryLng: deliveryLng,
      customerId: customerId,
      notes: notes,
      orderType: orderType,
      tableNumber: tableNumber,
      paymentMethod:
          clearPaymentMethod ? null : paymentMethod ?? this.paymentMethod,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      orderSource: orderSource ?? this.orderSource,
    );
  }

  // ===========================================================================
  // FIRESTORE
  // ===========================================================================

  factory OrderModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final json = doc.data() ?? {};

    return OrderModel.fromJson({
      ...json,
      'id': doc.id,
    });
  }

  // ===========================================================================
  // JSON -> MODEL
  // ===========================================================================

  factory OrderModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return OrderModel(
      id: json['id']?.toString() ?? '',
      customerName: json['customer_name']?.toString() ?? '',
      customerPhone: json['customer_phone']?.toString() ?? '',
      deliveryAddress: json['delivery_address']?.toString() ?? '',
      deliverySubAddress: json['delivery_sub_address']?.toString() ?? '',
      status: OrderStatusX.fromString(
        json['status']?.toString(),
      ),
      total: _parseDouble(
        json['total'],
      ),
      itemTotal: _parseDouble(json['item_total']),
      couponDiscount: _parseDouble(json['coupon_discount']),
      couponCode: _parseNullableString(json['coupon_code']),
      deliveryFee: _parseDouble(json['delivery_fee']),
      lateNightFee: _parseDouble(json['late_night_fee']),
      longDistanceFee: _parseDouble(json['long_distance_fee']),
      taxes: _parseDouble(json['taxes']),
      gstPercent: _parseDouble(json['gst_percent']),
      rewardPointsUsed: _parseInt(json['reward_points_used']),
      rewardDiscount: _parseDouble(json['reward_discount']),
      rewardPointsEarned: _parseInt(json['reward_points_earned']),
      rewardPointsRefunded: _parseInt(json['reward_points_refunded']),
      rewardPointsReversed: _parseInt(json['reward_points_reversed']),
      createdAt: _parseTimestamp(json['created_at']) ?? DateTime.now(),
      items: _parseItems(
        json['items'],
      ),
      deliveryLat: _parseNullableDouble(
        json['delivery_lat'],
      ),
      deliveryLng: _parseNullableDouble(
        json['delivery_lng'],
      ),
      customerId: _parseNullableString(
        json['customer_id'],
      ),
      notes: _parseNullableString(
        json['notes'],
      ),
      orderType: OrderTypeX.fromString(
        json['order_type']?.toString(),
      ),
      tableNumber: _parseNullableString(
        json['table_number'],
      ),
      paymentMethod: PaymentMethodX.fromString(
        json['payment_method']?.toString(),
      ),
      paymentStatus: PaymentStatusX.fromString(
        json['payment_status']?.toString(),
      ),
      orderSource: OrderSourceX.fromString(
        json['order_source']?.toString(),
      ),
    );
  }

  // ===========================================================================
  // MODEL -> JSON
  // ===========================================================================

  Map<String, dynamic> toJson() {
    return {
      'customer_name': customerName,
      'customer_phone': customerPhone,
      'delivery_address': deliveryAddress,
      'delivery_sub_address': deliverySubAddress,
      'status': status.name,
      'total': total,
      'item_total': itemTotal,
      'coupon_discount': couponDiscount,
      'coupon_code': couponCode,
      'delivery_fee': deliveryFee,
      'late_night_fee': lateNightFee,
      'long_distance_fee': longDistanceFee,
      'taxes': taxes,
      'gst_percent': gstPercent,
      'reward_points_used': rewardPointsUsed,
      'reward_discount': rewardDiscount,
      'reward_points_earned': rewardPointsEarned,
      'reward_points_refunded': rewardPointsRefunded,
      'reward_points_reversed': rewardPointsReversed,
      'created_at': Timestamp.fromDate(
        createdAt,
      ),
      'items': items
          .map(
            (item) => item.toJson(),
          )
          .toList(),
      'delivery_lat': deliveryLat,
      'delivery_lng': deliveryLng,
      'customer_id': customerId,
      'notes': notes,
      'order_type': orderType.name,
      'table_number': tableNumber,
      'payment_method': paymentMethod?.name,
      'payment_status': paymentStatus.name,
      'order_source': orderSource.name,
      'updated_at': FieldValue.serverTimestamp(),
    };
  }

  // ===========================================================================
  // PARSERS
  // ===========================================================================

  static DateTime? _parseTimestamp(
    dynamic value,
  ) {
    if (value == null) {
      return null;
    }

    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    if (value is String) {
      return DateTime.tryParse(value);
    }

    return null;
  }

  static double _parseDouble(
    dynamic value, {
    double fallback = 0,
  }) {
    if (value == null) {
      return fallback;
    }

    if (value is num) {
      return value.toDouble();
    }

    if (value is String) {
      return double.tryParse(value) ?? fallback;
    }

    return fallback;
  }

  static double? _parseNullableDouble(
    dynamic value,
  ) {
    if (value == null) {
      return null;
    }

    if (value is num) {
      return value.toDouble();
    }

    if (value is String) {
      return double.tryParse(value);
    }

    return null;
  }

  static String? _parseNullableString(
    dynamic value,
  ) {
    if (value == null) {
      return null;
    }

    final result = value.toString().trim();

    if (result.isEmpty) {
      return null;
    }

    return result;
  }

  static List<OrderItemModel> _parseItems(
    dynamic value,
  ) {
    if (value is! List) {
      return const [];
    }

    return value
        .whereType<Map>()
        .map(
          (item) => OrderItemModel.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();
  }
}

// =============================================================================
// BILL BREAKDOWN (shared by checkout / success / history / cancel screens)
// =============================================================================

/// How a bill line affects the payable amount.
enum OrderBillLineKind {
  /// Starting amount (e.g. item total). Shown as `₹120.00`.
  base,

  /// Reduces the total (coupon, reward points). Shown as `-₹20.00`.
  deduction,

  /// Increases the total (delivery fee, GST). Shown as `+₹6.00`.
  addition,
}

class OrderBillLine {
  const OrderBillLine({
    required this.label,
    required this.amount,
    required this.kind,
  });

  final String label;

  /// Always a positive magnitude; [kind] decides the sign that is displayed.
  final double amount;
  final OrderBillLineKind kind;

  bool get isDeduction => kind == OrderBillLineKind.deduction;

  /// `-₹20.00` / `+₹6.00` / `₹120.00` — the sign always goes BEFORE the
  /// rupee symbol.
  String get formattedAmount => formatBillAmount(
        kind == OrderBillLineKind.deduction ? -amount : amount,
        showPlus: kind == OrderBillLineKind.addition,
      );
}

/// Formats an amount with the sign placed before the rupee symbol.
String formatBillAmount(double amount, {bool showPlus = false}) {
  final abs = amount.abs().toStringAsFixed(2);
  if (amount < 0) return '-₹$abs';
  if (showPlus && amount > 0) return '+₹$abs';
  return '₹$abs';
}

extension OrderBillX on OrderModel {
  /// Item total as stored by the server, falling back to the sum of items for
  /// older orders that never stored `item_total`.
  double get displayItemTotal {
    if (itemTotal > 0) return itemTotal;
    return items.fold<double>(0, (sum, i) => sum + i.price * i.quantity);
  }

  /// Coupon / offer discount label, e.g. `Coupon (SAVE20)`.
  String get couponDiscountLabel => couponCode?.isNotEmpty == true
      ? 'Coupon discount ($couponCode)'
      : 'Discount';

  /// Reward line label, e.g. `Reward points (120 pts)`.
  String get rewardDiscountLabel => rewardPointsUsed > 0
      ? 'Reward points ($rewardPointsUsed pts)'
      : 'Reward points';

  /// Total money saved through coupons and reward points.
  double get totalSavings => couponDiscount + rewardDiscount;

  /// Ordered bill lines (item total → deductions → fees → tax).
  /// The tax line is named explicitly (e.g. `GST (5%)`), never just "Taxes".
  List<OrderBillLine> get billLines {
    return [
      OrderBillLine(
        label: 'Items total',
        amount: displayItemTotal,
        kind: OrderBillLineKind.base,
      ),
      if (couponDiscount > 0)
        OrderBillLine(
          label: couponDiscountLabel,
          amount: couponDiscount,
          kind: OrderBillLineKind.deduction,
        ),
      if (rewardDiscount > 0)
        OrderBillLine(
          label: rewardDiscountLabel,
          amount: rewardDiscount,
          kind: OrderBillLineKind.deduction,
        ),
      if (deliveryFee > 0)
        OrderBillLine(
          label: 'Delivery fee',
          amount: deliveryFee,
          kind: OrderBillLineKind.addition,
        ),
      // Late-night + long-distance fees are admin/POS only — never listed
      // on customer bill lines (checkout, success, history, track, cancel).
      if (taxes > 0)
        OrderBillLine(
          label: taxLabel,
          amount: taxes,
          kind: OrderBillLineKind.addition,
        ),
    ];
  }
}
