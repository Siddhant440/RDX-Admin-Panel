import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/models/category_model.dart';

void main() {
  test('category type defaults to main for existing category records', () {
    const category = CategoryModel(id: 'mains', name: 'Mains');

    expect(category.menuType, MenuCategoryType.main);
    expect(category.toFirestore()['menu_type'], 'main');
  });

  test('side category type is persisted', () {
    const category = CategoryModel(
      id: 'sides',
      name: 'Sides',
      menuType: MenuCategoryType.side,
    );

    expect(category.toFirestore()['menu_type'], 'side');
  });
}
