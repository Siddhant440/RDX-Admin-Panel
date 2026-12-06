import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/core/theme/app_colors.dart';
import 'package:rdx_admin/providers/auth_provider.dart';
import 'package:rdx_admin/services/admin_success_notification_service.dart';
import 'package:rdx_admin/widgets/dialogs/admin_success_notification_overlay.dart';

void main() {
  setUp(AdminSuccessNotificationService.clear);
  tearDown(AdminSuccessNotificationService.clear);

  test('queues success messages and ignores stale dismissals', () {
    AdminSuccessNotificationService.show('First success.');
    final first = AdminSuccessNotificationService.current.value!;

    AdminSuccessNotificationService.show('Second success.');
    expect(
      AdminSuccessNotificationService.current.value?.message,
      'First success.',
    );

    AdminSuccessNotificationService.dismiss(first.id);
    final second = AdminSuccessNotificationService.current.value!;
    expect(second.message, 'Second success.');

    AdminSuccessNotificationService.dismiss(first.id);
    expect(AdminSuccessNotificationService.current.value?.id, second.id);
  });

  testWidgets('shows a success toast and dismisses it after four seconds',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith((ref) => AuthProvider()),
        ],
        child: MaterialApp(
          theme: ThemeData(
            extensions: const [AppColorScheme.light],
          ),
          home: const Scaffold(body: SizedBox.expand()),
          builder: (context, child) => Stack(
            fit: StackFit.expand,
            children: [
              if (child != null) child,
              const AdminSuccessNotificationOverlay(bottomInset: 24),
            ],
          ),
        ),
      ),
    );

    AdminSuccessNotificationService.show('Coupon created successfully.');
    await tester.pump();

    expect(find.text('Success'), findsOneWidget);
    expect(find.text('Coupon created successfully.'), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('Coupon created successfully.'), findsNothing);
  });
}
