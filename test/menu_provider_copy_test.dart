import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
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

  bool? createUsedGeneratedId;
  bool saveItemCalled = false;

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
}
