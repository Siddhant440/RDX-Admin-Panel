import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_category_tabs.dart';

void main() {
  testWidgets('keeps the selected dynamic filter chip in view', (tester) async {
    const viewportWidth = 280.0;
    await tester.binding.setSurfaceSize(const Size(400, 200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: viewportWidth,
              child: RdxCategoryTabs(
                labels: List.generate(24, (index) => 'Category $index'),
                selectedLabel: 'Category 23',
                allLabel: 'All',
                onSelected: (_) {},
                expand: false,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final viewport = tester.getRect(find.byType(SingleChildScrollView));
    final selectedChip = tester.getRect(find.text('Category 23'));
    expect(selectedChip.left, greaterThanOrEqualTo(viewport.left));
    expect(selectedChip.right, lessThanOrEqualTo(viewport.right));
  });
}
