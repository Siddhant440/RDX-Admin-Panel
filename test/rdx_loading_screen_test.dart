import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/screens/auth/rdx_loading_screen.dart';
import 'package:rdx_admin/widgets/reusable_widgets/loading_indicator.dart';

void main() {
  testWidgets('loading screen uses the shared loading indicator', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: RdxLoadingScreen(),
      ),
    );

    expect(find.byType(LoadingIndicator), findsOneWidget);
  });
}
