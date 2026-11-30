import 'package:flutter_test/flutter_test.dart';
import '../userapplib/models/cart_item_model.dart';
import '../userapplib/models/menu_item_model.dart' as user_menu;
import '../userapplib/screens/cart/served_with_products.dart';

void main() {
  test('side items are configured extras and retain served-with targets', () {
    final side = user_menu.MenuItemModel.fromJson({
      'id': 'fries',
      'name': 'Fries',
      'description': '',
      'item_type': 'side',
      'served_with_targets': [
        {
          'type': 'category',
          'category_id': 'burgers',
          'category': 'Burgers',
        },
        {
          'type': 'item',
          'category_id': 'wraps',
          'category': 'Wraps',
          'item_id': 'chicken-wrap',
          'item': 'Chicken Wrap',
        },
      ],
    });

    expect(side.isConfiguredExtra, isTrue);
    expect(side.hasServedWithSelection, isTrue);
    expect(side.servedWithTargets, hasLength(2));
    expect(side.toFirestore()['item_type'], 'side');
    expect(side.toFirestore()['served_with_targets'], hasLength(2));
  });

  test('legacy served-with category fields still identify a side', () {
    final side = user_menu.MenuItemModel.fromJson({
      'id': 'fries',
      'name': 'Fries',
      'description': '',
      'served_with_category_id': 'burgers',
      'served_with_category': 'Burgers',
    });

    expect(side.itemType, user_menu.MenuItemType.side);
    expect(side.isConfiguredExtra, isTrue);
  });

  test('side extras match only their configured cart categories or items', () {
    final burger = user_menu.MenuItemModel(
      id: 'burger',
      name: 'Burger',
      description: '',
      primaryCategoryId: 'burgers',
      category: 'Burgers',
    );
    final wrap = user_menu.MenuItemModel(
      id: 'chicken-wrap',
      name: 'Chicken Wrap',
      description: '',
      primaryCategoryId: 'wraps',
      category: 'Wraps',
      subCategoryId: 'chicken',
      subCategory: 'Chicken',
    );
    final salad = user_menu.MenuItemModel(
      id: 'salad',
      name: 'Salad',
      description: '',
      primaryCategoryId: 'starters',
      category: 'Starters',
      subCategoryId: 'salads',
      subCategory: 'Salads',
    );
    final unrelated = user_menu.MenuItemModel(
      id: 'soup',
      name: 'Soup',
      description: '',
      primaryCategoryId: 'soups',
      category: 'Soups',
    );
    final side = user_menu.MenuItemModel.fromJson({
      'id': 'fries',
      'name': 'Fries',
      'description': '',
      'item_type': 'side',
      'served_with_targets': [
        {
          'type': 'category',
          'category_id': 'burgers',
          'category': 'Burgers',
        },
        {
          'type': 'subcategory',
          'category_id': 'starters',
          'category': 'Starters',
          'subcategory_id': 'salads',
          'subcategory': 'Salads',
        },
        {
          'type': 'item',
          'category_id': 'wraps',
          'category': 'Wraps',
          'subcategory_id': 'chicken',
          'subcategory': 'Chicken',
          'item_id': 'chicken-wrap',
          'item': 'Chicken Wrap',
        },
      ],
    });

    final matches = resolveApplicableExtras(
      cart: [
        CartItemModel(product: burger),
        CartItemModel(product: wrap),
        CartItemModel(product: salad),
        CartItemModel(product: unrelated),
      ],
      availableProducts: [burger, wrap, salad, unrelated, side],
      categories: const [],
    );

    expect(
      matches
          .map((match) => '${match.product.id}:${match.forProduct.id}')
          .toSet(),
      {'fries:burger', 'fries:salad', 'fries:chicken-wrap'},
    );
  });

  test('main items remain normal menu items', () {
    final main = user_menu.MenuItemModel.fromJson({
      'id': 'burger',
      'name': 'Burger',
      'description': '',
      'item_type': 'main',
    });

    expect(main.isConfiguredExtra, isFalse);
  });
}
