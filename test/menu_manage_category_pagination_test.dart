import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/core/store/menu_category_cache.dart';
import 'package:rdx_admin/models/category_model.dart';
import 'package:rdx_admin/models/category_page.dart';
import 'package:rdx_admin/models/preparation_model.dart';
import 'package:rdx_admin/models/regionality_model.dart';
import 'package:rdx_admin/models/tag_model.dart';
import 'package:rdx_admin/screens/menu/menu_manage_category_screen.dart';
import 'package:rdx_admin/services/category_service.dart';
import 'package:rdx_admin/services/preparation_service.dart';
import 'package:rdx_admin/services/regionality_service.dart';
import 'package:rdx_admin/services/tag_service.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_table.dart';

void main() {
  testWidgets(
    'loads Main and Side categories independently and restores cached pages',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final service = _FakeCategoryService();
      final cache = _MemoryCategoryCache();

      Widget screen() => MaterialApp(
            home: MenuManageCategoryScreen(
              categoryService: service,
              preparationService: _FakePreparationService(),
              regionalityService: _FakeRegionalityService(),
              tagService: _FakeTagService(),
              cache: cache,
            ),
          );

      await tester.pumpWidget(screen());
      await tester.pumpAndSettle();

      expect(find.text('Main 00'), findsOneWidget);
      expect(find.text('Main 10'), findsNothing);
      expect(find.text('Side 00'), findsOneWidget);
      expect(find.text('Side 10'), findsNothing);
      expect(find.text('Load more'), findsNothing);

      final mainTable = find.byType(RdxTable).first;
      final mainList = find.descendant(
        of: mainTable,
        matching: find.byType(ListView),
      );
      await tester.drag(mainList, const Offset(0, -1200));
      await tester.pumpAndSettle();

      expect(service.fetchCalls[MenuCategoryType.main], 1);
      expect(service.fetchCalls[MenuCategoryType.side] ?? 0, 0);
      expect(
        (cache.snapshot!['category_pages'] as Map)['main']['items'].length,
        12,
      );

      final sideTable = find.byType(RdxTable).last;
      final sideList = find.descendant(
        of: sideTable,
        matching: find.byType(ListView),
      );
      await tester.drag(sideList, const Offset(0, -1200));
      await tester.pumpAndSettle();

      expect(service.fetchCalls[MenuCategoryType.side], 1);
      expect(
        (cache.snapshot!['category_pages'] as Map)['side']['items'].length,
        12,
      );
      expect(
        (cache.snapshot!['category_pages'] as Map)['main']['items'].length,
        12,
      );

      service.offline = true;
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(screen());
      await tester.pumpAndSettle();

      await tester.drag(
        find.descendant(
          of: find.byType(RdxTable).first,
          matching: find.byType(ListView),
        ),
        const Offset(0, -1200),
      );
      await tester.pumpAndSettle();
      expect(find.text('Main 11'), findsOneWidget);
      await tester.drag(
        find.descendant(
          of: find.byType(RdxTable).last,
          matching: find.byType(ListView),
        ),
        const Offset(0, -1200),
      );
      await tester.pumpAndSettle();
      expect(find.text('Side 11'), findsOneWidget);
    },
  );
}

class _FakeCategoryService implements CategoryService {
  final Map<MenuCategoryType, List<CategoryModel>> _categories = {
    for (final type in MenuCategoryType.values)
      type: List.generate(
        12,
        (index) => CategoryModel(
          id: '${type.name}-$index',
          name: '${type.name == 'main' ? 'Main' : 'Side'} '
              '${index.toString().padLeft(2, '0')}',
          menuType: type,
        ),
      ),
  };
  final Map<MenuCategoryType, int> fetchCalls = {};
  bool offline = false;

  @override
  Stream<CategoryPage> streamCategoryPage({
    required MenuCategoryType menuType,
  }) {
    if (offline) return const Stream.empty();
    return Stream.value(_page(menuType, 0));
  }

  @override
  Future<CategoryPage> fetchCategoryPage({
    required MenuCategoryType menuType,
    required CategoryPageCursor cursor,
  }) async {
    fetchCalls.update(menuType, (count) => count + 1, ifAbsent: () => 1);
    final items = _categories[menuType]!;
    final startIndex = items.indexWhere((item) => item.id == cursor.id) + 1;
    return _page(menuType, startIndex);
  }

  @override
  Future<int> countCategories({required MenuCategoryType menuType}) async {
    return _categories[menuType]!.length;
  }

  CategoryPage _page(MenuCategoryType type, int startIndex) {
    final items = _categories[type]!;
    final page = items.skip(startIndex).take(10).toList();
    return CategoryPage(
      items: page,
      cursor: page.isEmpty
          ? null
          : CategoryPageCursor(name: page.last.name, id: page.last.id),
      hasMore: page.length == 10,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePreparationService implements PreparationService {
  @override
  Stream<List<PreparationModel>> streamPreparations() => Stream.value([]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeRegionalityService implements RegionalityService {
  @override
  Stream<List<RegionalityModel>> streamRegionalities() => Stream.value([]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeTagService implements TagService {
  @override
  Stream<List<TagModel>> streamTags() => Stream.value([]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MemoryCategoryCache implements MenuCategoryCache {
  Map<String, dynamic>? snapshot;

  @override
  Future<Map<String, dynamic>?> read() async => snapshot;

  @override
  Future<void> write(Map<String, dynamic> value) async {
    snapshot = Map<String, dynamic>.from(
      jsonDecode(jsonEncode(value)) as Map,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
