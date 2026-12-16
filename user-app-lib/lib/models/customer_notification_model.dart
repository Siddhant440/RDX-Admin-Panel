import 'package:cloud_firestore/cloud_firestore.dart';

class CustomerNotification {
  const CustomerNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.createdAt,
    this.targetSection = 'others',
  });

  final String id;
  final String title;
  final String message;
  final DateTime? createdAt;
  final String targetSection;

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
      targetSection: _resolveTargetSection(
        data['target_section'],
        data['category'],
      ),
    );
  }

  static String _resolveTargetSection(
    dynamic targetSection,
    dynamic category,
  ) {
    const supportedSections = {
      'order',
      'coupons_offers',
      'menu_items',
      'others',
    };
    final target =
        targetSection is String ? targetSection.trim().toLowerCase() : '';
    if (supportedSections.contains(target)) return target;

    switch (category is String ? category.trim().toLowerCase() : '') {
      case 'order':
        return 'order';
      case 'coupon':
      case 'coupons':
      case 'coupons_offers':
      case 'offer':
        return 'coupons_offers';
      case 'menu':
      case 'menu_item':
      case 'menu_items':
        return 'menu_items';
      case 'payment':
      case 'refund':
        return 'order';
      default:
        return 'others';
    }
  }
}
