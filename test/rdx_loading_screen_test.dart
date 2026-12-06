import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/screens/auth/rdx_loading_screen.dart';
import 'package:rdx_admin/widgets/reusable_widgets/loading_indicator.dart';

void main() {
  testWidgets('loading screen has a fixed logo and one loader below it', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: RdxLoadingScreen(),
      ),
    );

    expect(find.byType(LoadingIndicator), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(
      find.ancestor(
        of: find.byType(Image),
        matching: find.byType(ScaleTransition),
      ),
      findsNothing,
    );
    expect(
      tester.getBottomLeft(find.byType(Image)).dy,
      lessThan(tester.getTopLeft(find.byType(LoadingIndicator)).dy),
    );
  });
}
