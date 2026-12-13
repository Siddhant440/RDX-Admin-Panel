import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/models/category_model.dart';
import 'package:rdx_admin/models/menu_item_model.dart';
import 'package:rdx_admin/providers/menu_provider.dart';
import 'package:rdx_admin/services/category_service.dart';
import 'package:rdx_admin/services/menu_service.dart';

class _UnusedFirestore implements FirebaseFirestore {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordingMenuService extends MenuService {
  _RecordingMenuService() : super(firestore: _UnusedFirestore());

  final itemsStream = StreamController<List<MenuItemModel>>.broadcast(
    sync: true,
  );
  bool? createUsedGeneratedId;
  bool saveItemCalled = false;

  @override
  Stream<List<MenuItemModel>> streamMenuItems() => itemsStream.stream;

  @override
  Future<String> createItem(
    MenuItemModel item, {
    bool useGeneratedId = false,
  }) async {
    createUsedGeneratedId = useGeneratedId;
    return 'new-item-id';
  }

  @override
  Future<String?> saveItem(
    MenuItemModel item, {
    bool createNew = false,
  }) async {
    saveItemCalled = true;
    return item.id;
  }
}

class _RecordingCategoryService extends CategoryService {
  _RecordingCategoryService() : super(firestore: _UnusedFirestore());

  final categoriesStream = StreamController<List<CategoryModel>>.broadcast(
    sync: true,
  );

  @override
  Stream<List<CategoryModel>> streamCategories() => categoriesStream.stream;
}

void main() {
  test('copying always uses a generated document instead of item ID', () async {
    final service = _RecordingMenuService();
    final provider = MenuProvider(
      service,
      categoryService: CategoryService(firestore: _UnusedFirestore()),
    );
    final source = MenuItemModel(
      id: 'existing-item-id',
      name: 'Existing item',
      description: 'Original details',
    );

    final saved = await provider.copyItem(source);

    expect(saved, isTrue);
    expect(service.createUsedGeneratedId, isTrue);
    expect(service.saveItemCalled, isFalse);
    expect(source.id, 'existing-item-id');
  });

  test('search matches only names, categories, subcategories, and diet type',
      () async {
    final service = _RecordingMenuService();
    final categoryService = _RecordingCategoryService();
    final provider = MenuProvider(service, categoryService: categoryService);
    final item = MenuItemModel(
      id: 'item-1',
      name: 'Almond Shake',
      description: 'description-only',
      primaryCategoryId: 'beverages',
      subCategoryId: 'smoothies',
      dietaryType: DietaryType.egg,
      preparation: 'preparation-only',
      ingredients: const ['ingredient-only'],
      tags: const ['tag-only'],
    );

    await provider.load();
    service.itemsStream.add([item]);
    categoryService.categoriesStream.add([
      const CategoryModel(
        id: 'beverages',
        name: 'Beverages',
        subcategories: [
          SubcategoryModel(id: 'smoothies', name: 'Smoothies'),
        ],
      ),
    ]);

    for (final query in [
      'almond',
      'Beverages',
      'Smoothies',
      'Contains Egg',
      'egg',
    ]) {
      provider.setSearchQuery(query);
      expect(provider.filteredItems, [item], reason: 'query: $query');
    }

    for (final query in [
      'description-only',
      'preparation-only',
      'ingredient-only',
      'tag-only',
    ]) {
      provider.setSearchQuery(query);
      expect(provider.filteredItems, isEmpty, reason: 'query: $query');
    }

    provider.dispose();
    await service.itemsStream.close();
    await categoryService.categoriesStream.close();
  });
}
