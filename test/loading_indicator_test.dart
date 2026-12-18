import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/core/theme/app_colors.dart';
import 'package:rdx_admin/widgets/reusable_widgets/loading_indicator.dart';

void main() {
  testWidgets('supports a compact size while using the shared indicator', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: LoadingIndicator(
            size: 16,
          ),
        ),
      ),
    );

    final indicator = tester.widget<CircularProgressIndicator>(
      find.byType(CircularProgressIndicator),
    );

    expect(tester.getSize(find.byType(CircularProgressIndicator)),
        const Size(16, 16));
    expect(indicator.strokeWidth, closeTo(16 / 9, 0.001));
    expect(indicator.color, AppColors.primary);
  });
}
