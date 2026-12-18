import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_table.dart';

void main() {
  testWidgets('table columns remain horizontally scrollable on small screens',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(700, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: RdxTable(
            columns: [
              RdxTableColumn(title: 'Raw material', minWidth: 140),
              RdxTableColumn(title: 'Current stock', minWidth: 120),
              RdxTableColumn(title: 'Add stock', minWidth: 160),
              RdxTableColumn(title: 'Use stock', minWidth: 160),
              RdxTableColumn(title: 'Variance', minWidth: 120),
              RdxTableColumn(title: 'Stock status', minWidth: 120),
            ],
            rows: [
              [
                Text('Material'),
                Text('10 KG'),
                Text(''),
                Text(''),
                Text(''),
                Text('In stock'),
              ],
            ],
          ),
        ),
      ),
    );

    final statusColumnHeader = find.text('Stock status');
    final initialX = tester.getTopLeft(statusColumnHeader).dx;

    await tester.dragFrom(const Offset(600, 20), const Offset(-200, 0));
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(statusColumnHeader).dx, lessThan(initialX));
  });

  testWidgets('scroll footer appears after the table rows', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 280));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RdxTable(
            columns: const [
              RdxTableColumn(title: 'Item', minWidth: 180),
            ],
            rows: List.generate(
              8,
              (index) => [Text('Item $index')],
            ),
            scrollFooter: TextButton(
              onPressed: () {},
              child: const Text('Load more'),
            ),
          ),
        ),
      ),
    );

    await tester.dragFrom(const Offset(120, 240), const Offset(0, -600));
    await tester.pumpAndSettle();

    expect(find.text('Load more'), findsOneWidget);
  });

  testWidgets('notifies when the table scrolls near its end', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 280));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var loadMoreCalls = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RdxTable(
            columns: const [
              RdxTableColumn(title: 'Item', minWidth: 180),
            ],
            rows: List.generate(
              20,
              (index) => [Text('Item $index')],
            ),
            onScrollNearEnd: () => loadMoreCalls++,
          ),
        ),
      ),
    );

    await tester.dragFrom(const Offset(120, 240), const Offset(0, -600));
    await tester.pumpAndSettle();

    expect(loadMoreCalls, greaterThan(0));
  });

  testWidgets('empty state keeps table headers visible', (tester) async {
    await tester.binding.setSurfaceSize(const Size(600, 400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: RdxTable(
            columns: [
              RdxTableColumn(title: 'Category', minWidth: 180),
              RdxTableColumn(title: 'Actions', minWidth: 90),
            ],
            rows: [],
            emptyState: Text('No categories yet.'),
          ),
        ),
      ),
    );

    expect(find.text('Category'), findsOneWidget);
    expect(find.text('Actions'), findsOneWidget);
    expect(find.text('No categories yet.'), findsOneWidget);
  });
}
