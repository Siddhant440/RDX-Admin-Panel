import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/core/auth/role_permissions.dart';
import 'package:rdx_admin/core/store/menu_screen_cache.dart';
import 'package:rdx_admin/core/theme/app_colors.dart';
import 'package:rdx_admin/models/category_model.dart';
import 'package:rdx_admin/models/menu_item_model.dart';
import 'package:rdx_admin/models/user_role.dart';
import 'package:rdx_admin/providers/auth_provider.dart';
import 'package:rdx_admin/providers/menu_provider.dart';
import 'package:rdx_admin/screens/menu/menu_screen.dart';
import 'package:rdx_admin/services/category_service.dart';
import 'package:rdx_admin/services/menu_service.dart';

class _AdminAuthProvider extends AuthProvider {
  @override
  RolePermissions get permissions => const RolePermissions(UserRole.admin);
}

class _EmptyMenuService extends MenuService {
  _EmptyMenuService() : super(firestore: _UnusedFirestore());

  final List<MenuItemType?> requestedTypes = [];

  @override
  Future<MenuItemsPage> fetchMenuItemsPage({
    MenuItemPageCursor? cursor,
    MenuItemType? itemType,
  }) async {
    requestedTypes.add(itemType);
    return const MenuItemsPage(items: [], cursor: null, hasMore: false);
  }

  @override
  Future<({int total, int available})> fetchMenuItemCounts({
    MenuItemType? itemType,
  }) async =>
      (total: 0, available: 0);
}

class _EmptyCategoryService extends CategoryService {
  _EmptyCategoryService() : super(firestore: _UnusedFirestore());

  @override
  Stream<List<CategoryModel>> streamCategories() => Stream.value([]);
}

class _UnusedFirestore implements FirebaseFirestore {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MemoryMenuScreenCache extends MenuScreenCache {
  @override
  Future<Map<String, dynamic>?> read() async => null;

  @override
  Future<void> write(Map<String, dynamic> value) async {}
}

void main() {
  testWidgets('menu Main/Side switch uses the source toggle and changes type',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = _EmptyMenuService();
    final provider = MenuProvider(
      service,
      categoryService: _EmptyCategoryService(),
      menuScreenCache: _MemoryMenuScreenCache(),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith((ref) => _AdminAuthProvider()),
          menuProvider.overrideWith((ref) => provider),
        ],
        child: const MaterialApp(home: MenuScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final toggle = find.byKey(const ValueKey('menu-item-type-switch'));
    final mainOption = find.byKey(const ValueKey('menu-item-type-main'));
    final sideOption = find.byKey(const ValueKey('menu-item-type-side'));
    expect(toggle, findsOneWidget);
    expect(tester.widget<Material>(mainOption).color, AppColors.primary);

    await tester.tap(sideOption);
    await tester.pumpAndSettle();

    expect(provider.selectedMenuItemType, MenuItemType.side);
    expect(tester.widget<Material>(sideOption).color, AppColors.primary);
    expect(service.requestedTypes, contains(MenuItemType.side));
    expect(tester.takeException(), isNull);
  });
}
