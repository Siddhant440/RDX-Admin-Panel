import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/core/store/inventory_cache.dart';
import 'package:rdx_admin/models/inventory_category_model.dart';
import 'package:rdx_admin/models/unit_model.dart';
import 'package:rdx_admin/screens/inventory/inventory_manage_category_screen.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_table.dart';

void main() {
  testWidgets(
    'paginates categories and units separately and restores cached pages offline',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final categories = List.generate(
        12,
        (index) => InventoryCategoryModel(
          id: 'category-$index',
          name: 'Category ${index.toString().padLeft(2, '0')}',
        ),
      );
      final units = List.generate(
        7,
        (index) => UnitModel(
          id: 'unit-$index',
          name: 'Unit ${index.toString().padLeft(2, '0')}',
        ),
      );
      final cache = _MemoryInventoryCache();
      var offline = false;

      Future<List<InventoryCategoryModel>> fetchCategories() async {
        if (offline) throw StateError('offline');
        return categories;
      }

      Future<List<UnitModel>> fetchUnits() async {
        if (offline) throw StateError('offline');
        return units;
      }

      Widget screen() => MaterialApp(
            home: InventoryManageCategoryScreen(
              fetchCategories: fetchCategories,
              fetchUnits: fetchUnits,
              cache: cache,
            ),
          );

      await tester.pumpWidget(screen());
      await tester.pumpAndSettle();

      expect(find.text('Category 00'), findsOneWidget);
      await _scrollTableToEnd(tester);
      expect(find.text('Category 04'), findsOneWidget);
      expect(find.text('Category 05'), findsNothing);
      expect(find.text('Load more'), findsOneWidget);

      await tester.tap(find.text('Load more'));
      await tester.pumpAndSettle();
      expect(
        cache.snapshots['inventory_manage_category_tables']!['visible_counts']
            ['categories'],
        10,
      );

      await tester.tap(find.text('Units of Measurement'));
      await tester.pumpAndSettle();
      expect(find.text('Unit 00'), findsOneWidget);
      expect(find.text('Unit 05'), findsNothing);
      await _scrollTableToEnd(tester);
      await tester.tap(find.text('Load more'));
      await tester.pumpAndSettle();
      expect(
        cache.snapshots['inventory_manage_category_tables']!['visible_counts']
            ['units'],
        10,
      );

      offline = true;
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(screen());
      await tester.pumpAndSettle();

      expect(find.textContaining('Showing saved data'), findsNothing);
      expect(find.text('Retry'), findsOneWidget);
      await tester.tap(find.text('Units of Measurement'));
      await tester.pumpAndSettle();
      await _scrollTableToEnd(tester);
      expect(find.text('Unit 05'), findsOneWidget);
    },
  );
}

Future<void> _scrollTableToEnd(WidgetTester tester) async {
  final listView = find.descendant(
      of: find.byType(RdxTable), matching: find.byType(ListView));
  await tester.drag(listView, const Offset(0, -800));
  await tester.pumpAndSettle();
}

class _MemoryInventoryCache extends InventoryCache {
  final Map<String, Map<String, dynamic>> snapshots = {};

  @override
  Future<Map<String, dynamic>?> read(String key) async => snapshots[key];

  @override
  Future<void> write(String key, Map<String, dynamic> snapshot) async {
    snapshots[key] = Map<String, dynamic>.from(
      jsonDecode(jsonEncode(snapshot)) as Map,
    );
  }
}
