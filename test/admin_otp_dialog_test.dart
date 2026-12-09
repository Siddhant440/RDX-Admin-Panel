import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/core/auth/role_permissions.dart';
import 'package:rdx_admin/models/user_role.dart';
import 'package:rdx_admin/providers/auth_provider.dart';
import 'package:rdx_admin/widgets/dialogs/admin_otp_dialog.dart';

class _AdminAuthProvider extends AuthProvider {
  bool otpSent = false;
  int sendCount = 0;
  String? verifiedCode;

  @override
  RolePermissions get permissions => const RolePermissions(UserRole.admin);

  @override
  String? get reauthenticationPhoneNumber => '+919876543210';

  @override
  bool get reauthenticationOtpSent => otpSent;

  @override
  Future<void> sendReauthenticationOtp() async {
    sendCount++;
    otpSent = true;
    notifyListeners();
  }

  @override
  Future<void> reauthenticateCurrentUserWithOtp(String smsCode) async {
    verifiedCode = smsCode;
  }
}

void main() {
  testWidgets('omits an empty instruction but retains OTP delivery details',
      (tester) async {
    final auth = _AdminAuthProvider();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [authProvider.overrideWith((ref) => auth)],
        child: const MaterialApp(
          home: Scaffold(
            body: AdminOtpDialog(
              title: 'Confirm account deletion',
              message: '',
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(
      find.textContaining('A verification code will be sent to'),
      findsOneWidget,
    );
    expect(find.textContaining('Verify your admin'), findsNothing);
  });

  testWidgets('sends an OTP and confirms with the entered code',
      (tester) async {
    final auth = _AdminAuthProvider();
    bool? confirmed;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [authProvider.overrideWith((ref) => auth)],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  confirmed = await AdminOtpDialog.show(
                    context,
                    title: 'Confirm user change',
                    message: 'Verify your admin mobile number.',
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump();
    expect(auth.otpSent, isTrue);
    expect(find.textContaining('****'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), '123456');
    await tester.pump();
    await tester.tap(find.widgetWithText(TextButton, 'Confirm'));
    await tester.pumpAndSettle();

    expect(auth.verifiedCode, '123456');
    expect(confirmed, isTrue);

    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump();
    expect(auth.sendCount, 2);

    await tester.enterText(find.byType(TextFormField), '654321');
    await tester.pump();
    await tester.tap(find.widgetWithText(TextButton, 'Confirm'));
    await tester.pumpAndSettle();
    expect(auth.verifiedCode, '654321');
    expect(confirmed, isTrue);
  });
}
