import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/models/menu_item_model.dart';

void main() {
  group('MenuItemModel size pricing', () {
    test('derives displayed price from sizes instead of stale item price', () {
      final item = MenuItemModel.fromJson({
        'id': 'iced-tea',
        'name': 'Iced Tea',
        'description': '',
        'price': 50,
        'sizes': [
          {'name': 'Small', 'price': 70},
          {'name': 'Large', 'price': 90},
        ],
      });

      expect(item.price, 70);
      expect(item.toFirestore().containsKey('price'), isFalse);
    });

    test('reflects changed size prices even when stored price is stale', () {
      final item = MenuItemModel.fromJson({
        'id': 'iced-tea',
        'name': 'Iced Tea',
        'description': '',
        'price': 70,
        'sizes': [
          {'name': 'Small', 'price': 85},
          {'name': 'Large', 'price': 105},
        ],
      });

      expect(item.price, 85);
    });

    test('keeps the standalone price for an item without sizes', () {
      final item = MenuItemModel(
        id: '',
        name: 'Coffee',
        description: '',
        price: 45,
      );

      expect(item.toFirestore()['price'], 45);
      expect(item.toFirestore()['sizes'], isEmpty);
    });
  });

  test('reads and preserves live app visibility from Firestore data', () {
    final hiddenItem = MenuItemModel.fromJson({
      'id': 'hidden-item',
      'name': 'Hidden Item',
      'description': '',
      'show_on_mobile_app': false,
    });

    expect(hiddenItem.showOnMobileApp, isFalse);
    expect(hiddenItem.copyWith().showOnMobileApp, isFalse);
    expect(hiddenItem.toFirestore()['show_on_mobile_app'], isFalse);
  });

  test('keeps availability fields in sync for admin and app clients', () {
    final unavailableItem = MenuItemModel(
      id: 'coffee',
      name: 'Coffee',
      description: '',
      available: false,
    );

    final firestoreData = unavailableItem.toFirestore();

    expect(firestoreData['is_available'], isFalse);
    expect(firestoreData['available'], isFalse);

    final restoredData =
        unavailableItem.copyWith(available: true).toFirestore();
    expect(restoredData['is_available'], isTrue);
    expect(restoredData['available'], isTrue);
  });

  test('round trips up to three menu item photos with the first as cover', () {
    final item = MenuItemModel.fromJson({
      'id': 'loaded-fries',
      'name': 'Loaded Fries',
      'description': '',
      'image': 'legacy-cover.jpg',
      'images': ['cover.jpg', 'detail-1.jpg', 'detail-2.jpg', 'extra.jpg'],
    });

    expect(item.imageUrl, 'cover.jpg');
    expect(item.galleryImages, ['cover.jpg', 'detail-1.jpg', 'detail-2.jpg']);
    expect(item.toFirestore()['images'], item.galleryImages);
  });

  test('keeps URL-only menu items as a single-image gallery', () {
    final item = MenuItemModel.fromJson({
      'id': 'coffee',
      'name': 'Coffee',
      'description': '',
      'image': 'https://example.com/coffee.jpg',
    });

    expect(item.galleryImages, ['https://example.com/coffee.jpg']);
    expect(item.toFirestore()['images'], isEmpty);
  });

  test('falls back to legacy image URL fields when the cover field is empty',
      () {
    final item = MenuItemModel.fromJson({
      'id': 'coffee',
      'name': 'Coffee',
      'description': '',
      'image': '',
      'image_url': 'https://example.com/coffee.jpg',
      'images': [],
    });

    expect(item.imageUrl, 'https://example.com/coffee.jpg');
    expect(item.galleryImages, ['https://example.com/coffee.jpg']);
  });

  test('round trips a side item with multiple served-with targets', () {
    final item = MenuItemModel(
      id: 'fries',
      name: 'Fries',
      description: '',
      itemType: MenuItemType.side,
      servedWithTargets: const [
        ServedWithTarget(
          type: ServedWithTargetType.category,
          categoryId: 'burgers',
          categoryName: 'Burgers',
        ),
        ServedWithTarget(
          type: ServedWithTargetType.subcategory,
          categoryId: 'wraps',
          categoryName: 'Wraps',
          subcategoryId: 'chicken-wraps',
          subcategoryName: 'Chicken Wraps',
        ),
        ServedWithTarget(
          type: ServedWithTargetType.item,
          categoryId: 'drinks',
          categoryName: 'Drinks',
          itemId: 'cola',
          itemName: 'Cola',
        ),
      ],
    );

    final restored = MenuItemModel.fromJson(item.toFirestore());

    expect(restored.itemType, MenuItemType.side);
    expect(restored.servedWithTargets, item.servedWithTargets);
  });

  test('treats a legacy served-with item as a side target', () {
    final item = MenuItemModel.fromJson({
      'id': 'fries',
      'name': 'Fries',
      'description': '',
      'served_with_category_id': 'burgers',
      'served_with_category': 'Burgers',
      'served_with_subcategory_id': 'chicken-burgers',
      'served_with_subcategory': 'Chicken Burgers',
      'served_with_item_id': '__served_all__',
    });

    expect(item.itemType, MenuItemType.side);
    expect(item.servedWithTargets, [
      const ServedWithTarget(
        type: ServedWithTargetType.subcategory,
        categoryId: 'burgers',
        categoryName: 'Burgers',
        subcategoryId: 'chicken-burgers',
        subcategoryName: 'Chicken Burgers',
      ),
    ]);
  });
}
