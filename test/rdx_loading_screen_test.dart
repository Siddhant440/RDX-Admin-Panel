import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/screens/auth/rdx_loading_screen.dart';

void main() {
  testWidgets('loading screen builds with multiple animation controllers', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: RdxLoadingScreen(),
      ),
    );

    expect(find.text('Restaurant Admin'), findsOneWidget);
  });
}
