import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/cart_item_model.dart';

/// Persists a signed-in user's cart at users/{uid}/cart/{lineKey}.
class CartService {
  CartService({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  String? get _uid => _auth.currentUser?.uid;

  String? get currentUserId => _uid;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  Future<List<CartItemModel>> fetchCart({String? userId}) async {
    final uid = userId ?? _uid;
    if (uid == null) return [];
    if (_uid != uid) {
      throw StateError(
          'The signed-in user changed before the cart was loaded.');
    }

    final collection = _db.collection('users').doc(uid).collection('cart');
    final snapshot = await collection.get();
    return snapshot.docs
        .map((document) => CartItemModel.fromMap(document.data()))
        .where((item) => item.product.id.isNotEmpty)
        .toList();
  }

  Future<void> saveCart(
    List<CartItemModel> items, {
    required String userId,
  }) async {
    if (_uid != userId) {
      throw StateError('The signed-in user changed before the cart was saved.');
    }

    final collection = _db.collection('users').doc(userId).collection('cart');

    final existing = await collection.get();
    if (_uid != userId) {
      throw StateError('The signed-in user changed before the cart was saved.');
    }
    final batch = _db.batch();

    for (final document in existing.docs) {
      batch.delete(document.reference);
    }

    for (final item in items) {
      batch.set(
          collection.doc(Uri.encodeComponent(item.lineKey)), item.toMap());
    }

    await batch.commit();
  }
}
