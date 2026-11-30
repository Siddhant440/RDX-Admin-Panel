import 'package:cloud_firestore/cloud_firestore.dart';

/// Canonical Firestore paths shared by the admin client.
abstract final class FirestorePaths {
  static CollectionReference<Map<String, dynamic>> adminCollection(
    FirebaseFirestore db,
    String namespace,
    String collection,
  ) =>
      db.collection('admin').doc(namespace).collection(collection);

  static CollectionReference<Map<String, dynamic>> menuItems(
    FirebaseFirestore db,
  ) =>
      adminCollection(db, 'catalog', 'menu_items');

  static CollectionReference<Map<String, dynamic>> menuCategories(
    FirebaseFirestore db,
  ) =>
      adminCollection(db, 'catalog', 'categories');

  static CollectionReference<Map<String, dynamic>> menuTags(
    FirebaseFirestore db,
  ) =>
      adminCollection(db, 'catalog', 'tags');

  static CollectionReference<Map<String, dynamic>> preparations(
    FirebaseFirestore db,
  ) =>
      adminCollection(db, 'catalog', 'preparations');

  static CollectionReference<Map<String, dynamic>> regionalities(
    FirebaseFirestore db,
  ) =>
      adminCollection(db, 'catalog', 'regionalities');

  static CollectionReference<Map<String, dynamic>> coupons(
    FirebaseFirestore db,
  ) =>
      adminCollection(db, 'promotions', 'coupons');

  static CollectionReference<Map<String, dynamic>> offers(
    FirebaseFirestore db,
  ) =>
      adminCollection(db, 'promotions', 'offers');

  static CollectionReference<Map<String, dynamic>> inventory(
    FirebaseFirestore db,
    String collection,
  ) =>
      adminCollection(db, 'inventory', collection);

  static DocumentReference<Map<String, dynamic>> setting(
    FirebaseFirestore db,
    String id,
  ) =>
      adminCollection(db, 'config', 'settings').doc(id);

  static CollectionReference<Map<String, dynamic>> operations(
    FirebaseFirestore db,
    String collection,
  ) =>
      adminCollection(db, 'operations', collection);
}
