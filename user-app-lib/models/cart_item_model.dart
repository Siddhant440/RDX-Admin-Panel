import 'package:cloud_firestore/cloud_firestore.dart';
import 'product_model.dart';

class CartItemModel {
  final ProductModel product;
  final int quantity;
  final String notes;
  final String? selectedSize;
  final double unitPrice;
  final DateTime? selectedAt;
  final String? extraForProductId;

  CartItemModel({
    required this.product,
    this.quantity = 1,
    this.notes = '',
    String? selectedSize,
    double? unitPrice,
    this.selectedAt,
    String? extraForProductId,
  })  : selectedSize = selectedSize == null || selectedSize.trim().isEmpty
            ? null
            : selectedSize.trim(),
        unitPrice = unitPrice ?? product.price,
        extraForProductId =
            extraForProductId == null || extraForProductId.trim().isEmpty
                ? null
                : extraForProductId.trim();

  String get lineKey {
    final sizePart = selectedSize == null ? '' : '__$selectedSize';
    final extraPart = extraForProductId == null
        ? ''
        : '__extra__${Uri.encodeComponent(extraForProductId!)}';
    return '${product.id}$sizePart$extraPart';
  }

  double get total => unitPrice * quantity;

  factory CartItemModel.fromMap(Map<String, dynamic> map) {
    final productData = map['product'];
    final product = productData is Map
        ? ProductModel.fromJson(Map<String, dynamic>.from(productData))
        : ProductModel(
            id: map['product_id']?.toString() ?? '',
            name: map['name']?.toString() ?? '',
            description: map['description']?.toString() ?? '',
            image: map['image']?.toString() ?? '',
            price: (map['price'] as num?)?.toDouble() ?? 0,
          );

    final selectedAtValue = map['selected_at'];
    final selectedAt = selectedAtValue is Timestamp
        ? selectedAtValue.toDate()
        : selectedAtValue is DateTime
            ? selectedAtValue
            : selectedAtValue is String
                ? DateTime.tryParse(selectedAtValue)
                : null;

    return CartItemModel(
      product: product,
      quantity: (map['quantity'] as num?)?.toInt() ?? 1,
      notes: map['notes']?.toString() ?? '',
      selectedSize: map['selected_size']?.toString(),
      unitPrice: (map['unit_price'] as num?)?.toDouble() ?? product.price,
      selectedAt: selectedAt,
      extraForProductId: map['extra_for_product_id']?.toString(),
    );
  }

  Map<String, dynamic> toMap() => {
        'product': {
          ...product.toJson(),
          'id': product.id,
        },
        'product_id': product.id,
        'quantity': quantity,
        'notes': notes,
        'selected_size': selectedSize,
        'unit_price': unitPrice,
        'extra_for_product_id': extraForProductId,
        'updated_at': FieldValue.serverTimestamp(),
        if (selectedAt != null) 'selected_at': Timestamp.fromDate(selectedAt!),
      };

  CartItemModel copyWith({
    ProductModel? product,
    int? quantity,
    String? notes,
    String? selectedSize,
    double? unitPrice,
    DateTime? selectedAt,
    String? extraForProductId,
  }) {
    return CartItemModel(
      product: product ?? this.product,
      quantity: quantity ?? this.quantity,
      notes: notes ?? this.notes,
      selectedSize: selectedSize ?? this.selectedSize,
      unitPrice: unitPrice ?? this.unitPrice,
      selectedAt: selectedAt ?? this.selectedAt,
      extraForProductId: extraForProductId ?? this.extraForProductId,
    );
  }
}
