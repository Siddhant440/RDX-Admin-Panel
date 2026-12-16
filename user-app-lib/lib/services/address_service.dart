import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../core/cache/cache_keys.dart';
import '../core/cache/cache_service.dart';
import '../models/address_model.dart';

/// Addresses at users/{uid}/addresses/{id} — offline-first via Hive.
class AddressService {
  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  final FirebaseFunctions _functions;
  final CacheService _cache;

  AddressService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    FirebaseFunctions? functions,
    CacheService? cache,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance,
        _functions = functions ??
            FirebaseFunctions.instanceFor(
              app: (auth ?? FirebaseAuth.instance).app,
              region: 'us-central1',
            ),
        _cache = cache ?? CacheService.instance;

  String? get _uid => _auth.currentUser?.uid;

  List<AddressModel>? readCachedAddresses() {
    final uid = _uid;
    if (uid == null) return null;
    final payload = _cache.getPayload(CacheKeys.addresses(uid));
    if (payload is! List) return null;
    try {
      return payload.whereType<Map>().map((entry) {
        final map = Map<String, dynamic>.from(entry);
        return AddressModel.fromMap(map, map['id']?.toString() ?? '');
      }).toList();
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  CollectionReference<Map<String, dynamic>>? get _col {
    final uid = _uid;
    if (uid == null) return null;
    return _db.collection('users').doc(uid).collection('addresses');
  }

  Future<List<AddressModel>> fetchAddresses({bool forceRefresh = false}) async {
    final uid = _uid;
    if (uid == null) return [];

    final key = CacheKeys.addresses(uid);
    if (forceRefresh) await _cache.remove(key);

    return _cache.getOrFetch<List<AddressModel>>(
      key: key,
      ttl: CacheTtl.addresses,
      fetch: () async {
        final col = _col;
        if (col == null) return [];
        final userDoc = _db.collection('users').doc(uid);
        final results = await Future.wait([
          col.get(),
          userDoc.get(),
        ]);
        final addresses = results[0] as QuerySnapshot<Map<String, dynamic>>;
        final user = results[1] as DocumentSnapshot<Map<String, dynamic>>;
        final defaultAddressId = user.data()?['default_address_id']?.toString();
        return addresses.docs
            .map((d) => AddressModel.fromMap(d.data(), d.id).copyWith(
                  isDefault: d.id == defaultAddressId ||
                      (defaultAddressId == null &&
                          d.data()['is_default'] == true),
                ))
            .toList();
      },
      encode: (list) => list
          .map((a) => {
                'id': a.id,
                ...a.toMap(),
              })
          .toList(),
      decode: (payload) {
        final raw = payload as List<dynamic>? ?? const [];
        return raw.whereType<Map>().map((m) {
          final map = Map<String, dynamic>.from(m);
          return AddressModel.fromMap(map, map['id']?.toString() ?? '');
        }).toList();
      },
    );
  }

  Future<void> _refreshCache() async {
    final uid = _uid;
    if (uid == null) return;
    try {
      final list = await fetchAddresses(forceRefresh: true);
      await _cache.put(
        CacheKeys.addresses(uid),
        list
            .map((a) => {
                  'id': a.id,
                  ...a.toMap(),
                })
            .toList(),
      );
    } catch (_) {}
  }

  Future<void> updateAddress(String id, String newAddressLine) async {
    _requireSignedIn();
    await _manageAddress({
      'action': 'updateAddressLine',
      'address_id': id,
      'address_line': newAddressLine.trim(),
    });
    await _refreshCache();
  }

  Future<void> updateAddressDetails(AddressModel address) async {
    _requireSignedIn();
    await _manageAddress({
      'action': 'update',
      'address_id': address.id,
      'label_type': address.labelType,
      'label': address.label,
      'tag': address.tag,
      'address_line': address.addressLine,
    });
    await _refreshCache();
  }

  Future<void> setDefaultAddress(String id) async {
    _requireSignedIn();
    await _manageAddress({
      'action': 'setDefault',
      'address_id': id,
    });
    await _refreshCache();
  }

  Future<AddressModel> addAddress(AddressModel address) async {
    _requireSignedIn();
    final result = await _manageAddress({
      'action': 'add',
      'label_type': address.labelType,
      'label': address.label,
      'tag': address.tag,
      'address_line': address.addressLine,
    });
    final id = result['id']?.toString();
    if (id == null || id.isEmpty) {
      throw StateError('The server did not return the saved address ID.');
    }
    final saved = address.copyWith(id: id);
    await _refreshCache();
    return saved;
  }

  Future<void> deleteAddress(String id) async {
    _requireSignedIn();
    await _manageAddress({
      'action': 'delete',
      'address_id': id,
    });
    await _refreshCache();
  }

  void _requireSignedIn() {
    if (_uid == null) throw StateError('Not signed in.');
  }

  Future<Map<dynamic, dynamic>> _manageAddress(
    Map<String, Object?> data,
  ) async {
    final result = await _functions
        .httpsCallable('manageUserAddress')
        .call<Map<dynamic, dynamic>>(data);
    return result.data;
  }
}
