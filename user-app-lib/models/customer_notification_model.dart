import 'package:cloud_firestore/cloud_firestore.dart';

class CustomerNotification {
  const CustomerNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String message;
  final DateTime? createdAt;

  factory CustomerNotification.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data() ?? const <String, dynamic>{};
    final timestamp = data['created_at'];

    return CustomerNotification(
      id: snapshot.id,
      title: (data['title'] as String? ?? '').trim(),
      message: (data['message'] as String? ?? '').trim(),
      createdAt: timestamp is Timestamp ? timestamp.toDate() : null,
    );
  }
}
