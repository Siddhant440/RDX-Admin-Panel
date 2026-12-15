import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/core/store/inventory_cache.dart';
import 'package:rdx_admin/models/inventory_category_model.dart';
import 'package:rdx_admin/models/inventory_page.dart';
import 'package:rdx_admin/models/unit_model.dart';
import 'package:rdx_admin/screens/inventory/inventory_manage_category_screen.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_table.dart';

void main() {
  testWidgets('search continues through category pages for a match', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final categories = List.generate(
      12,
      (index) => InventoryCategoryModel(
        id: 'category-$index',
        name: 'Category ${index.toString().padLeft(2, '0')}',
      ),
    );
    var categoryFetches = 0;

    Future<InventoryPage<InventoryCategoryModel>> fetchCategoryPage({
      InventoryPageCursor? cursor,
    }) async {
      if (cursor != null) categoryFetches++;
      return _page(categories, cursor);
    }

    Future<InventoryPage<UnitModel>> fetchUnitPage({
      InventoryPageCursor? cursor,
    }) async =>
        InventoryPage(items: const [], cursor: cursor, hasMore: false);

    await tester.pumpWidget(
      MaterialApp(
        home: InventoryManageCategoryScreen(
          fetchCategoryPage: fetchCategoryPage,
          fetchUnitPage: fetchUnitPage,
          cache: _MemoryInventoryCache(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Category 11');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(categoryFetches, 1);
    expect(
      find.descendant(
        of: find.byType(RdxTable),
        matching: find.text('Category 11'),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'loads categories and units in 10-item pages and restores cached data',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final categories = List.generate(
        12,
        (index) => InventoryCategoryModel(
          id: 'category-$index',
          name: 'Category ${index.toString().padLeft(2, '0')}',
        ),
      );
      final units = List.generate(
        12,
        (index) => UnitModel(
          id: 'unit-$index',
          name: 'Unit ${index.toString().padLeft(2, '0')}',
        ),
      );
      final cache = _MemoryInventoryCache();
      var offline = false;
      var categoryFetches = 0;
      var unitFetches = 0;

      Future<InventoryPage<InventoryCategoryModel>> fetchCategoryPage({
        InventoryPageCursor? cursor,
      }) async {
        if (offline) throw StateError('offline');
        if (cursor != null) categoryFetches++;
        return _page(categories, cursor);
      }

      Future<InventoryPage<UnitModel>> fetchUnitPage({
        InventoryPageCursor? cursor,
      }) async {
        if (offline) throw StateError('offline');
        if (cursor != null) unitFetches++;
        return _page(units, cursor);
      }

      Widget screen() => MaterialApp(
            home: InventoryManageCategoryScreen(
              fetchCategoryPage: fetchCategoryPage,
              fetchUnitPage: fetchUnitPage,
              cache: cache,
            ),
          );

      await tester.pumpWidget(screen());
      await tester.pumpAndSettle();

      expect(find.text('Category 00'), findsOneWidget);
      expect(find.text('Category 10'), findsNothing);
      expect(find.text('Load more'), findsNothing);

      await _scrollTableToEnd(tester);
      await tester.pumpAndSettle();
      expect(categoryFetches, 1);
      expect(
        cache.snapshots['inventory_manage_category_tables']!['categories']
            .length,
        12,
      );

      await tester.tap(find.text('Units of Measurement'));
      await tester.pumpAndSettle();
      expect(find.text('Unit 00'), findsOneWidget);
      expect(find.text('Unit 10'), findsNothing);
      await _scrollTableToEnd(tester);
      await tester.pumpAndSettle();
      expect(unitFetches, 1);
      expect(
        cache.snapshots['inventory_manage_category_tables']!['units'].length,
        12,
      );
      expect(find.text('Load more'), findsNothing);

      offline = true;
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(screen());
      await tester.pumpAndSettle();

      expect(find.text('Category 00'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      await _scrollTableToEnd(tester);
      await tester.pumpAndSettle();
      expect(find.text('Category 11'), findsOneWidget);
    },
  );
}

InventoryPage<T> _page<T extends Object>(
  List<T> items,
  InventoryPageCursor? cursor,
) {
  final startIndex = cursor == null
      ? 0
      : items.indexWhere((item) => _id(item) == cursor.id) + 1;
  final page = items.skip(startIndex).take(10).toList();
  return InventoryPage(
    items: page,
    cursor: page.isEmpty
        ? cursor
        : InventoryPageCursor(name: _name(page.last), id: _id(page.last)),
    hasMore: page.length == 10,
  );
}

String _id(Object item) {
  if (item is InventoryCategoryModel) return item.id;
  if (item is UnitModel) return item.id;
  throw ArgumentError.value(item, 'item', 'Unsupported inventory entity');
}

String _name(Object item) {
  if (item is InventoryCategoryModel) return item.name;
  if (item is UnitModel) return item.name;
  throw ArgumentError.value(item, 'item', 'Unsupported inventory entity');
}

Future<void> _scrollTableToEnd(WidgetTester tester) async {
  final listView = find.descendant(
    of: find.byType(RdxTable),
    matching: find.byType(ListView),
  );
  await tester.drag(listView, const Offset(0, -800));
}

class _MemoryInventoryCache implements InventoryCache {
  final Map<String, Map<String, dynamic>> snapshots = {};

  @override
  Future<Map<String, dynamic>?> read(String key) async => snapshots[key];

  @override
  Future<void> write(String key, Map<String, dynamic> snapshot) async {
    snapshots[key] = Map<String, dynamic>.from(
      jsonDecode(jsonEncode(snapshot)) as Map,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
