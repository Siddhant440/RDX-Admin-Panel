import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/core/auth/role_permissions.dart';
import 'package:rdx_admin/models/managed_user_model.dart';
import 'package:rdx_admin/models/user_role.dart';
import 'package:rdx_admin/providers/auth_provider.dart';
import 'package:rdx_admin/providers/user_management_provider.dart';
import 'package:rdx_admin/screens/settings/user_management_screen.dart';
import 'package:rdx_admin/services/user_management_service.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_table.dart';

class _AdminAuthProvider extends AuthProvider {
  @override
  RolePermissions get permissions => const RolePermissions(UserRole.admin);
}

class _InMemoryUserManagementService implements UserManagementService {
  @override
  Future<List<ManagedUserModel>> listUsers({String? pageToken}) async =>
      const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _InMemoryUserManagementProvider extends UserManagementProvider {
  _InMemoryUserManagementProvider(this.initialUsers)
      : super(service: _InMemoryUserManagementService());

  final List<ManagedUserModel> initialUsers;

  @override
  Future<void> load() async {
    users = initialUsers;
    notifyListeners();
  }
}

void main() {
  testWidgets(
      'status action enables disabled accounts and disables active ones',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final provider = _InMemoryUserManagementProvider([
      const ManagedUserModel(
        uid: 'active-user',
        email: '',
        phoneNumber: '+911000000001',
        role: 'staff',
      ),
      const ManagedUserModel(
        uid: 'disabled-user',
        email: '',
        phoneNumber: '+911000000002',
        role: 'staff',
        disabled: true,
      ),
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith((ref) => _AdminAuthProvider()),
          userManagementProvider.overrideWith((ref) => provider),
        ],
        child: const MaterialApp(home: UserManagementScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final buttons = tester
        .widgetList<RdxTableActionButton>(find.byType(RdxTableActionButton));
    expect(
      buttons.map((button) => button.icon),
      [
        Icons.edit_outlined,
        Icons.person_outline,
        Icons.edit_outlined,
        Icons.person_off_outlined,
      ],
    );
    expect(find.byTooltip('Disable'), findsOneWidget);
    expect(find.byTooltip('Enable'), findsOneWidget);
  });
}
