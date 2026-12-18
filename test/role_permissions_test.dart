import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/core/auth/role_permissions.dart';
import 'package:rdx_admin/models/user_role.dart';

void main() {
  test('staff can manage inventory and promotions without extra modules', () {
    final staff = RolePermissions(UserRole.staff);

    expect(staff.canViewCoupons, isTrue);
    expect(staff.canEditCoupons, isTrue);
    expect(staff.canViewInventory, isTrue);
    expect(staff.canEditInventory, isTrue);
    expect(staff.allowedRoutes, contains('/coupons'));
    expect(staff.allowedRoutes, contains('/inventory'));

    expect(staff.canViewDashboard, isTrue);
    expect(staff.canViewOrders, isTrue);
    expect(staff.canViewSettings, isTrue);
    expect(staff.canEditSettings, isFalse);
    expect(staff.canViewMenu, isFalse);
    expect(staff.canViewRewards, isFalse);
    expect(staff.canViewNotifications, isFalse);
  });

  test('admins retain coupon and inventory management access', () {
    final admin = RolePermissions(UserRole.admin);

    expect(admin.canViewCoupons, isTrue);
    expect(admin.canEditCoupons, isTrue);
    expect(admin.canViewInventory, isTrue);
    expect(admin.canEditInventory, isTrue);
  });
}
