import 'package:cloud_firestore/cloud_firestore.dart';

/// A regionality (e.g. "Punjabi", "Indo-Chinese") a menu item can be
/// tagged with. Mirrors the admin panel's `RegionalityModel`. Read-only
/// on this side — this app just reads `menu_regionalities` to power the
/// regionality filter.
class RegionalityModel {
  final String id;
  final String name;

  const RegionalityModel({
    required this.id,
    required this.name,
  });

  factory RegionalityModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return RegionalityModel(
      id: doc.id,
      name: data['name'] as String? ?? '',
    );
  }

  @override
  bool operator ==(Object other) =>
      other is RegionalityModel && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
