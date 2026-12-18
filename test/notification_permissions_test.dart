import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/core/auth/role_permissions.dart';
import 'package:rdx_admin/models/notification_model.dart';
import 'package:rdx_admin/models/user_role.dart';

void main() {
  test('notifications are available only to admins', () {
    final adminPermissions = RolePermissions(UserRole.admin);
    final staffPermissions = RolePermissions(UserRole.staff);

    expect(adminPermissions.canViewNotifications, isTrue);
    expect(adminPermissions.allowedRoutes, contains('/notifications'));
    expect(staffPermissions.canViewNotifications, isFalse);
    expect(staffPermissions.allowedRoutes, isNot(contains('/notifications')));
  });

  test('admin activity read state is tracked per admin', () {
    final notification = NotificationModel.fromJson({
      'id': 'event-1',
      'title': 'Payment completed',
      'message': 'Payment received for order 123.',
      'audience': 'admin',
      'category': 'payment',
      'source_id': '123',
      'read_by': ['admin-1'],
      'created_at': DateTime.utc(2026, 11, 20),
    });

    expect(notification.audience, NotificationAudience.admin);
    expect(notification.category, 'payment');
    expect(notification.sourceId, '123');
    expect(notification.isReadBy('admin-1'), isTrue);
    expect(notification.isReadBy('admin-2'), isFalse);
    expect(notification.withReadBy('admin-2').isReadBy('admin-2'), isTrue);
  });

  test('order totals are retained when activity is marked read', () {
    final notification = NotificationModel.fromJson({
      'id': 'order-total-1',
      'title': 'Order placed successfully',
      'message': 'A customer placed an order.',
      'audience': 'admin',
      'category': 'order',
      'source_id': 'ORD-123',
      'order_total': 134.5,
      'created_at': DateTime.utc(2026, 11, 20),
    });

    expect(notification.orderTotal, 134.5);
    expect(notification.withReadBy('admin-1').orderTotal, 134.5);
    expect(notification.toJson()['order_total'], 134.5);
  });

  test('admin history includes only broadcasts sent to app users', () {
    final customerStatus = NotificationModel.fromJson({
      'id': 'customer-status-1',
      'title': 'Order Preparing',
      'message': 'Order 123 is now preparing.',
      'audience': 'allApp',
      'source': 'automatic',
      'created_at': DateTime.utc(2026, 11, 20),
    });
    final adminOrder = NotificationModel.fromJson({
      'id': 'admin-order-1',
      'title': 'Order placed successfully',
      'message': 'A customer placed order 123.',
      'audience': 'admin',
      'category': 'order',
      'source': 'automatic',
      'created_at': DateTime.utc(2026, 11, 20),
    });
    final adminBroadcast = NotificationModel.fromJson({
      'id': 'broadcast-1',
      'title': 'Announcement',
      'message': 'A restaurant update.',
      'audience': 'allApp',
      'source': 'admin',
      'created_at': DateTime.utc(2026, 11, 20),
    });
    final adminTargetedNotification = NotificationModel.fromJson({
      'id': 'admin-targeted-1',
      'title': 'Admin update',
      'message': 'An admin-only notification.',
      'audience': 'admin',
      'category': 'broadcast',
      'source': 'admin',
      'created_at': DateTime.utc(2026, 11, 20),
    });

    expect(customerStatus.shouldShowInAdminHistory, isFalse);
    expect(adminOrder.shouldShowInAdminHistory, isFalse);
    expect(adminBroadcast.shouldShowInAdminHistory, isTrue);
    expect(adminTargetedNotification.shouldShowInAdminHistory, isFalse);
  });
}
