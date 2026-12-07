import 'package:cloud_firestore/cloud_firestore.dart';

/// A custom tag (e.g. "Chef's Special") a menu item can be tagged with.
///
/// Mirrors the admin panel's `TagModel`. Read-only on this side — tags
/// are created/edited/deleted from the admin/web app only; this app just
/// reads `menu_tags` to power the tag filter.
class TagModel {
  final String id;
  final String name;

  const TagModel({
    required this.id,
    required this.name,
  });

  factory TagModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return TagModel(
      id: doc.id,
      name: data['name'] as String? ?? '',
    );
  }

  @override
  bool operator ==(Object other) => other is TagModel && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
