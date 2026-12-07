import 'package:flutter_test/flutter_test.dart';

import '../user-app-lib/models/menu_item_model.dart';

void main() {
  test('uses the first gallery image as the cover and preserves all photos',
      () {
    final item = MenuItemModel.fromJson({
      'id': 'loaded-fries',
      'name': 'Loaded Fries',
      'description': '',
      'image': 'old-cover.jpg',
      'images': ['cover.jpg', 'detail-1.jpg', 'detail-2.jpg'],
    });

    expect(item.imageUrl, 'cover.jpg');
    expect(item.galleryImages, ['cover.jpg', 'detail-1.jpg', 'detail-2.jpg']);
  });

  test('uses an existing image URL when no gallery is stored', () {
    final item = MenuItemModel.fromJson({
      'id': 'coffee',
      'name': 'Coffee',
      'description': '',
      'image': 'https://example.com/coffee.jpg',
    });

    expect(item.galleryImages, ['https://example.com/coffee.jpg']);
  });
}
