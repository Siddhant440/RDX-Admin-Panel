import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/cache/cache_keys.dart';
import '../core/cache/cache_service.dart';
import '../models/user_profile_model.dart';

/// User profile at: users/{uid}
/// Offline-first via [CacheService].
class UserService {
  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  final CacheService _cache;

  UserService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    CacheService? cache,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance,
        _cache = cache ?? CacheService.instance;

  String? get _uid => _auth.currentUser?.uid;

  UserProfileModel? readCachedProfile() {
    final uid = _uid;
    if (uid == null) return null;
    final payload = _cache.getPayload(CacheKeys.profile(uid));
    if (payload is! Map) return null;
    try {
      final map = Map<String, dynamic>.from(payload);
      return UserProfileModel.fromMap(map, map['uid']?.toString() ?? uid);
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  Future<UserProfileModel> fetchProfile({bool forceRefresh = false}) async {
    final uid = _uid;
    final user = _auth.currentUser;
    if (uid == null) {
      return const UserProfileModel(fullName: '', email: '', phone: '');
    }

    final key = CacheKeys.profile(uid);
    if (forceRefresh) await _cache.remove(key);

    return _cache.getOrFetch<UserProfileModel>(
      key: key,
      ttl: CacheTtl.profile,
      fetch: () async {
        final doc = await _db.collection('users').doc(uid).get();
        if (doc.exists && doc.data() != null) {
          return UserProfileModel.fromMap(doc.data()!, uid);
        }
        return UserProfileModel(
          uid: uid,
          fullName: user?.displayName ?? '',
          email: user?.email ?? '',
          phone: user?.phoneNumber ?? '',
        );
      },
      encode: (profile) => profile.toMap()..['uid'] = profile.uid,
      decode: (payload) {
        final map = Map<String, dynamic>.from(payload as Map);
        return UserProfileModel.fromMap(map, map['uid']?.toString() ?? uid);
      },
    );
  }

  Future<void> updateProfile(UserProfileModel profile) async {
    final uid = _uid;
    if (uid == null) throw Exception('Not signed in');
    await _db.collection('users').doc(uid).set(
          profile.toMap(),
          SetOptions(merge: true),
        );
    if (profile.fullName.isNotEmpty) {
      await _auth.currentUser?.updateDisplayName(profile.fullName);
    }
    try {
      await _cache.put(
        CacheKeys.profile(uid),
        profile.toMap()..['uid'] = uid,
      );
    } catch (_) {}
  }

  Future<void> ensureUserDoc() async {
    final user = _auth.currentUser;
    if (user == null) return;
    final ref = _db.collection('users').doc(user.uid);
    final doc = await ref.get();
    if (!doc.exists) {
      await ref.set({
        'full_name': user.displayName ?? '',
        'email': user.email ?? '',
        'phone': user.phoneNumber ?? '',
        'created_at': FieldValue.serverTimestamp(),
      });
    }
  }
}
