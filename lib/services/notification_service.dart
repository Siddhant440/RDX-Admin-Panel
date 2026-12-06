import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import '../models/notification_model.dart';

class NotificationService {
  NotificationService({
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _functions =
            functions ?? FirebaseFunctions.instanceFor(region: 'us-central1');

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('notifications');

  Future<List<NotificationModel>> fetchHistory() async {
    final snap = await _col.where('source', isEqualTo: 'admin').get();
    final notifications = snap.docs
        .map((doc) => NotificationModel.fromFirestore(doc))
        .where((notification) => notification.shouldShowInAdminHistory)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return notifications;
  }

  Stream<List<NotificationModel>> watchAdminActivity() {
    return _adminActivityQuery().snapshots().map(_latestActivity);
  }

  Future<List<NotificationModel>> fetchAdminActivity() async {
    final snapshot = await _adminActivityQuery().get();
    return _latestActivity(snapshot);
  }

  List<NotificationModel> _latestActivity(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) {
    final notifications = snapshot.docs
        .map(NotificationModel.fromFirestore)
        .toList(growable: false);
    final sorted = notifications.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return sorted.take(50).toList(growable: false);
  }

  Query<Map<String, dynamic>> _adminActivityQuery() {
    return _col.where('audience', isEqualTo: 'admin');
  }

  Future<void> markActivityRead(String notificationId, String uid) async {
    await _col.doc(notificationId).update({
      'read_by': FieldValue.arrayUnion([uid]),
    });
  }

  Future<void> markAllActivityRead(
    Iterable<String> notificationIds,
    String uid,
  ) async {
    final batch = _db.batch();
    for (final notificationId in notificationIds) {
      batch.update(_col.doc(notificationId), {
        'read_by': FieldValue.arrayUnion([uid]),
      });
    }
    await batch.commit();
  }

  Future<void> deleteAdminActivity({
    Iterable<String>? notificationIds,
    String? sectionTitle,
  }) async {
    if (sectionTitle != null) {
      final snapshot = await _adminActivityQuery().get();
      final refs = snapshot.docs
          .where(
            (doc) => _matchesActivitySection(
              NotificationModel.fromFirestore(doc),
              sectionTitle,
            ),
          )
          .map((doc) => doc.reference)
          .toList(growable: false);
      for (var start = 0; start < refs.length; start += 450) {
        final batch = _db.batch();
        for (final ref in refs.skip(start).take(450)) {
          batch.delete(ref);
        }
        await batch.commit();
      }
      return;
    }

    if (notificationIds != null) {
      final refs = notificationIds.toSet().map(_col.doc).toList();
      for (var start = 0; start < refs.length; start += 450) {
        final batch = _db.batch();
        for (final ref in refs.skip(start).take(450)) {
          batch.delete(ref);
        }
        await batch.commit();
      }
      return;
    }

    while (true) {
      final snapshot = await _adminActivityQuery().limit(450).get();
      if (snapshot.docs.isEmpty) return;

      final batch = _db.batch();
      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }
  }

  bool _matchesActivitySection(
    NotificationModel notification,
    String sectionTitle,
  ) {
    switch (sectionTitle) {
      case 'New Orders':
        return notification.category == 'order' && _isNewOrder(notification);
      case 'Order Status':
        return notification.category == 'order' && !_isNewOrder(notification);
      case 'Payment':
        return notification.category == 'payment' ||
            notification.category == 'refund';
      case 'Support':
        return notification.category == 'support';
      default:
        return false;
    }
  }

  bool _isNewOrder(NotificationModel notification) {
    final title = notification.title.toLowerCase();
    final message = notification.message.toLowerCase();
    return title.contains('new app order') ||
        title.contains('new order') ||
        title.contains('order placed') ||
        title.contains('order received') ||
        message.contains('placed order');
  }

  Future<void> sendBroadcast(
    NotificationModel notification,
  ) async {
    await _functions.httpsCallable('sendBroadcastNotification').call({
      'title': notification.title,
      'message': notification.message,
    });
  }

  Future<void> scheduleBroadcast(
    NotificationModel notification,
    DateTime scheduledAt,
  ) async {
    final data = notification.toJson();

    data['scheduled_at'] = Timestamp.fromDate(scheduledAt);
    data['scheduled'] = true;
    data['sent_at'] = null;
    data['delivery_status'] = 'scheduled';
    data['delivery_attempts'] = 0;
    data['source'] = 'admin';

    await _col.add(data);
  }

  Future<void> updateScheduledBroadcast({
    required String notificationId,
    required String title,
    required String message,
    required DateTime scheduledAt,
  }) async {
    final ref = _col.doc(notificationId);
    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(ref);
      final data = snapshot.data();
      if (!snapshot.exists ||
          data == null ||
          !_isEditableScheduledBroadcast(data)) {
        throw StateError(
            'This scheduled notification can no longer be edited.');
      }

      transaction.update(ref, {
        'title': title.trim(),
        'message': message.trim(),
        'audience': NotificationAudience.allApp.name,
        'category': 'broadcast',
        'scheduled_at': Timestamp.fromDate(scheduledAt),
        'scheduled': true,
        'delivery_status': 'scheduled',
        'delivery_attempts': 0,
        'updated_at': FieldValue.serverTimestamp(),
        'delivery_started_at': FieldValue.delete(),
        'delivery_error': FieldValue.delete(),
      });
    });
  }

  Future<void> deleteScheduledBroadcast(String notificationId) async {
    final ref = _col.doc(notificationId);
    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(ref);
      final data = snapshot.data();
      if (!snapshot.exists ||
          data == null ||
          !_isEditableScheduledBroadcast(data)) {
        throw StateError(
          'This scheduled notification can no longer be deleted.',
        );
      }

      transaction.delete(ref);
    });
  }

  Future<void> sendScheduledBroadcastNow({
    required String notificationId,
    required String title,
    required String message,
  }) async {
    await _functions.httpsCallable('sendScheduledBroadcastNow').call({
      'notificationId': notificationId,
      'title': title.trim(),
      'message': message.trim(),
    });
  }

  bool _isEditableScheduledBroadcast(Map<String, dynamic> data) {
    return data['source'] == 'admin' &&
        (data['audience'] == null ||
            data['audience'] == NotificationAudience.allApp.name) &&
        (data['category'] == null || data['category'] == 'broadcast') &&
        data['scheduled'] == true &&
        data['sent_at'] == null &&
        data['delivery_status'] != 'sent' &&
        data['delivery_status'] != 'sending';
  }
}
