import 'package:cloud_firestore/cloud_firestore.dart';

/// A preparation style (e.g. "Tandoori", "Gravy") a menu item can be
/// tagged with. Mirrors the admin panel's `PreparationModel`. Read-only
/// on this side — this app just reads `menu_preparations` to power the
/// preparation filter.
class PreparationModel {
  final String id;
  final String name;

  const PreparationModel({
    required this.id,
    required this.name,
  });

  factory PreparationModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return PreparationModel(
      id: doc.id,
      name: data['name'] as String? ?? '',
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PreparationModel && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
