import 'package:cloud_firestore/cloud_firestore.dart';

enum NotificationTargetSection {
  order('order', 'Order'),
  couponsOffers('coupons_offers', 'Coupons/Offers'),
  menuItems('menu_items', 'Menu Items'),
  others('others', 'Others');

  const NotificationTargetSection(this.value, this.label);

  final String value;
  final String label;

  static NotificationTargetSection fromValue(String? value) {
    return values.firstWhere(
      (section) => section.value == value,
      orElse: () => NotificationTargetSection.others,
    );
  }
}

enum NotificationAudience {
  allApp,
  restaurantSpecific,
  newCustomers,
  admin,
}

class NotificationModel {
  final String id;
  final String title;
  final String message;
  final NotificationAudience audience;

  /// When the notification document was created.
  final DateTime createdAt;

  /// When the notification was last edited or rescheduled.
  final DateTime? updatedAt;

  /// When the notification should be sent.
  /// Only applicable for scheduled notifications.
  final DateTime? scheduledAt;

  /// When the notification was actually sent.
  /// Null while a notification is only scheduled.
  final DateTime? sentAt;

  final int recipientCount;

  /// True when this notification was created as a scheduled notification.
  final bool scheduled;
  final String category;
  final NotificationTargetSection targetSection;
  final String? sourceId;
  final double? orderTotal;
  final String? deliveryStatus;
  final String? source;
  final List<String> readBy;
  final DateTime? orderDecisionExpiresAt;

  const NotificationModel({
    required this.id,
    required this.title,
    required this.message,
    required this.audience,
    required this.createdAt,
    this.updatedAt,
    this.scheduledAt,
    this.sentAt,
    this.recipientCount = 0,
    this.scheduled = false,
    this.category = 'broadcast',
    this.targetSection = NotificationTargetSection.others,
    this.sourceId,
    this.orderTotal,
    this.deliveryStatus,
    this.source,
    this.readBy = const [],
    this.orderDecisionExpiresAt,
  });

  static const orderDecisionWindow = Duration(minutes: 5);

  DateTime get orderDecisionDeadline =>
      orderDecisionExpiresAt ?? createdAt.add(orderDecisionWindow);

  factory NotificationModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data();

    final json = data is Map<String, dynamic>
        ? Map<String, dynamic>.from(data)
        : <String, dynamic>{};

    json['id'] = doc.id;

    return NotificationModel.fromJson(json);
  }

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      message: json['message'] as String? ?? '',
      audience: NotificationAudience.values.firstWhere(
        (e) => e.name == json['audience'],
        orElse: () => NotificationAudience.allApp,
      ),
      createdAt: _parseTimestamp(json['created_at']) ??
          _parseTimestamp(json['createdAt']) ??
          DateTime.now(),
      updatedAt: _parseTimestamp(json['updated_at']) ??
          _parseTimestamp(json['updatedAt']),
      scheduledAt: _parseTimestamp(json['scheduled_at']) ??
          _parseTimestamp(json['scheduledAt']),
      sentAt:
          _parseTimestamp(json['sent_at']) ?? _parseTimestamp(json['sentAt']),
      recipientCount: _parseInt(json['recipient_count']),
      scheduled: json['scheduled'] as bool? ?? false,
      category: json['category'] as String? ?? 'broadcast',
      targetSection: NotificationTargetSection.fromValue(
        json['target_section'] as String?,
      ),
      sourceId: json['source_id'] as String?,
      orderTotal: _parseDouble(json['order_total'] ?? json['orderTotal']),
      deliveryStatus: json['delivery_status'] as String?,
      source: json['source'] as String?,
      readBy: _parseStringList(json['read_by']),
      orderDecisionExpiresAt:
          _parseTimestamp(json['order_decision_expires_at']),
    );
  }

  bool isReadBy(String uid) => readBy.contains(uid);

  bool get shouldShowInAdminHistory =>
      source == 'admin' &&
      audience == NotificationAudience.allApp &&
      category == 'broadcast';

  NotificationModel withReadBy(String uid) {
    if (isReadBy(uid)) return this;
    return NotificationModel(
      id: id,
      title: title,
      message: message,
      audience: audience,
      createdAt: createdAt,
      updatedAt: updatedAt,
      scheduledAt: scheduledAt,
      sentAt: sentAt,
      recipientCount: recipientCount,
      scheduled: scheduled,
      category: category,
      targetSection: targetSection,
      sourceId: sourceId,
      orderTotal: orderTotal,
      deliveryStatus: deliveryStatus,
      source: source,
      readBy: [...readBy, uid],
      orderDecisionExpiresAt: orderDecisionExpiresAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'message': message,
      'audience': audience.name,
      'created_at': Timestamp.fromDate(createdAt),
      if (updatedAt != null) 'updated_at': Timestamp.fromDate(updatedAt!),
      'scheduled_at':
          scheduledAt == null ? null : Timestamp.fromDate(scheduledAt!),
      'sent_at': sentAt == null ? null : Timestamp.fromDate(sentAt!),
      'recipient_count': recipientCount,
      'scheduled': scheduled,
      'category': category,
      'target_section': targetSection.value,
      'source_id': sourceId,
      if (orderTotal != null) 'order_total': orderTotal,
      'delivery_status': deliveryStatus,
      'source': source,
      'read_by': readBy,
      if (orderDecisionExpiresAt != null)
        'order_decision_expires_at':
            Timestamp.fromDate(orderDecisionExpiresAt!),
    };
  }

  Map<String, dynamic> toCacheJson() {
    String? dateToString(DateTime? date) => date?.toIso8601String();

    return {
      'id': id,
      'title': title,
      'message': message,
      'audience': audience.name,
      'created_at': createdAt.toIso8601String(),
      'updated_at': dateToString(updatedAt),
      'scheduled_at': dateToString(scheduledAt),
      'sent_at': dateToString(sentAt),
      'recipient_count': recipientCount,
      'scheduled': scheduled,
      'category': category,
      'target_section': targetSection.value,
      'source_id': sourceId,
      'order_total': orderTotal,
      'delivery_status': deliveryStatus,
      'source': source,
      'read_by': readBy,
      'order_decision_expires_at': dateToString(orderDecisionExpiresAt),
    };
  }

  static DateTime? _parseTimestamp(dynamic value) {
    if (value == null) {
      return null;
    }

    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    if (value is String) {
      return DateTime.tryParse(value);
    }

    return null;
  }

  static double? _parseDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim());
    return null;
  }

  static int _parseInt(dynamic value) {
    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    if (value is String) {
      return int.tryParse(value) ?? 0;
    }

    return 0;
  }

  static List<String> _parseStringList(dynamic value) {
    if (value is! Iterable) return const [];
    return value.whereType<String>().toList(growable: false);
  }
}
