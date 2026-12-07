/// Server fee settings from Firestore `settings/fees`.
/// Used only for checkout *preview*; final totals come from createUserOrder.
class CheckoutFees {
  final bool enabled;
  final double gstPercent;
  final double deliveryFee;
  final double freeDeliveryAbove;
  final double lateNightFee;
  final String lateNightStart;
  final String lateNightEnd;
  final double longDistanceFee;

  /// When false, late-night fee is never shown or charged (user app + server).
  final bool lateNightDeliveryEnabled;

  /// When false, long-distance fee is never shown or charged (user app + server).
  final bool longDistanceDeliveryEnabled;

  const CheckoutFees({
    this.enabled = true,
    this.gstPercent = 0,
    this.deliveryFee = 0,
    this.freeDeliveryAbove = 0,
    this.lateNightFee = 0,
    this.lateNightStart = '22:00',
    this.lateNightEnd = '06:00',
    this.longDistanceFee = 0,
    this.lateNightDeliveryEnabled = false,
    this.longDistanceDeliveryEnabled = false,
  });

  static const empty = CheckoutFees();

  factory CheckoutFees.fromJson(Map<String, dynamic> json) {
    return CheckoutFees(
      enabled: json['fees_enabled'] != false,
      gstPercent: _num(json['gst_percent']),
      deliveryFee: _num(json['delivery_fee']),
      freeDeliveryAbove: _num(json['free_delivery_above']),
      lateNightFee: _num(json['late_night_fee']),
      lateNightStart: (json['late_night_start'] ?? '22:00').toString(),
      lateNightEnd: (json['late_night_end'] ?? '06:00').toString(),
      longDistanceFee: _num(json['long_distance_fee']),
      // Explicit true only — missing toggle means OFF
      lateNightDeliveryEnabled: json['late_night_delivery'] == true,
      longDistanceDeliveryEnabled: json['long_distance_delivery'] == true,
    );
  }

  /// Delivery fee after free-delivery threshold (estimate for delivery orders).
  double deliveryFeeForSubtotal(double subtotal) {
    if (!enabled || deliveryFee <= 0) return 0;
    if (freeDeliveryAbove > 0 && subtotal >= freeDeliveryAbove) return 0;
    return deliveryFee;
  }

  /// GST on [taxableBase] (item total − discounts).
  double gstOn(double taxableBase) {
    if (gstPercent <= 0 || taxableBase <= 0) return 0;
    return taxableBase * gstPercent / 100;
  }

  String gstLabel() {
    if (gstPercent <= 0) return 'GST';
    final pct = gstPercent % 1 == 0
        ? gstPercent.toStringAsFixed(0)
        : gstPercent.toStringAsFixed(1);
    return 'GST ($pct%)';
  }

  /// Customer app never shows or estimates late-night fee.
  /// Admin toggles still live in settings/fees for staff / POS only.
  double lateNightFeeNow([DateTime? now]) => 0;

  /// Customer app never shows or estimates long-distance fee.
  double longDistanceFeeIfEnabled() => 0;

  static double _num(Object? value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }
}
