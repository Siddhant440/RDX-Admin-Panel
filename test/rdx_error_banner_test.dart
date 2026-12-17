import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/widgets/buttons/rdx_action_button.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_error_banner.dart';

void main() {
  testWidgets('shows the error message and invokes retry', (tester) async {
    var retried = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RdxErrorBanner(
            message: 'Could not refresh menu items.',
            onRetry: () => retried = true,
          ),
        ),
      ),
    );

    expect(find.text('Could not refresh menu items.'), findsOneWidget);
    expect(find.byType(RdxActionButton), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(retried, isTrue);
    expect(tester.takeException(), isNull);
  });
}
