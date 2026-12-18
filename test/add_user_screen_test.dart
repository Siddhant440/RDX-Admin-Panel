import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/core/auth/role_permissions.dart';
import 'package:rdx_admin/models/managed_user_model.dart';
import 'package:rdx_admin/models/user_role.dart';
import 'package:rdx_admin/providers/auth_provider.dart';
import 'package:rdx_admin/providers/user_management_provider.dart';
import 'package:rdx_admin/screens/settings/add_user_screen.dart';
import 'package:rdx_admin/services/user_management_service.dart';
import 'package:rdx_admin/widgets/buttons/rdx_action_button.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_text_field.dart';

class _AdminAuthProvider extends AuthProvider {
  bool otpSent = false;

  @override
  RolePermissions get permissions => const RolePermissions(UserRole.admin);

  @override
  String? get reauthenticationPhoneNumber => '+919876543210';

  @override
  bool get reauthenticationOtpSent => otpSent;

  @override
  Future<void> sendReauthenticationOtp() async {
    otpSent = true;
    notifyListeners();
  }

  @override
  Future<void> reauthenticateCurrentUserWithOtp(String smsCode) async {}
}

class _NoopUserManagementService implements UserManagementService {
  @override
  Future<List<ManagedUserModel>> listUsers({String? pageToken}) async =>
      const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PendingDeleteProvider extends UserManagementProvider {
  _PendingDeleteProvider(this.deleteCompleter)
      : super(service: _NoopUserManagementService());

  final Completer<void> deleteCompleter;

  @override
  Future<void> deleteUser({required String uid}) => deleteCompleter.future;
}

void main() {
  testWidgets('create and edit forms request a mobile number', (tester) async {
    Future<void> pumpForm({ManagedUserModel? existing}) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authProvider.overrideWith((ref) => _AdminAuthProvider()),
          ],
          child: MaterialApp(
            home: AddUserScreen(existing: existing),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Mobile number *'), findsOneWidget);
      expect(find.text('+91'), findsOneWidget);
      expect(
        tester.widget<RdxTextField>(find.byType(RdxTextField).first).hint,
        'Enter Mobile Number',
      );
      expect(find.text('Initial Firebase password *'), findsNothing);
    }

    await pumpForm();
    await pumpForm(
      existing: const ManagedUserModel(
        uid: 'user-1',
        email: 'staff@example.com',
        phoneNumber: '+919876543210',
        role: 'staff',
      ),
    );
  });

  testWidgets('shows the loading indicator on Delete while deleting',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final auth = _AdminAuthProvider();
    final deleteCompleter = Completer<void>();
    final userProvider = _PendingDeleteProvider(deleteCompleter);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith((ref) => auth),
          userManagementProvider.overrideWith((ref) => userProvider),
        ],
        child: const MaterialApp(
          home: AddUserScreen(
            existing: ManagedUserModel(
              uid: 'staff-1',
              email: '',
              phoneNumber: '+919876543210',
              role: 'staff',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(RdxActionButton, 'Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(RdxActionButton, 'Delete user'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.enterText(find.byType(TextFormField).last, '123456');
    await tester.pump();
    await tester.tap(find.widgetWithText(TextButton, 'Confirm'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final actionButtons = tester
        .widgetList<RdxActionButton>(find.byType(RdxActionButton))
        .toList();
    expect(actionButtons, hasLength(2));
    expect(actionButtons[0].isLoading, isFalse);
    expect(actionButtons[1].isLoading, isTrue);

    deleteCompleter.complete();
    await tester.pumpAndSettle();
  });
}
