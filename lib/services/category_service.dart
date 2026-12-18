import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/category_model.dart';
import '../models/category_page.dart';
import 'admin_success_notification_service.dart';

/// Handles reading and writing menu categories (and their nested
/// subcategories) to Firestore. Mirrors the style of [MenuService].
class CategoryService {
  CategoryService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  /// Kept for backward compatibility with any callers that still
  /// reference it. Subcategories are no longer hard-capped — users
  /// may add as many as they need via the one-at-a-time dialog UX.
  @Deprecated('Subcategories are unlimited; do not enforce a max.')
  static const maxSubcategories = 9999;

  // Change this value to adjust how many categories each table loads per request.
  static const int categoryPageSize = 10;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('menu_categories');

  Future<List<CategoryModel>> fetchCategories() async {
    final snapshot = await _col.get();
    final categories = snapshot.docs.map(CategoryModel.fromFirestore).toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    return categories;
  }

  Stream<List<CategoryModel>> streamCategories() {
    return _col.snapshots().map((snapshot) {
      final categories = snapshot.docs.map(CategoryModel.fromFirestore).toList()
        ..sort((a, b) => a.name.compareTo(b.name));
      return categories;
    });
  }

  Stream<CategoryPage> streamCategoryPage({
    required MenuCategoryType menuType,
  }) {
    return _categoryPageQuery(menuType).snapshots().map(_toCategoryPage);
  }

  Future<CategoryPage> fetchCategoryPage({
    required MenuCategoryType menuType,
    required CategoryPageCursor cursor,
  }) async {
    final snapshot = await _categoryPageQuery(menuType)
        .startAfter([cursor.name, cursor.id]).get();
    return _toCategoryPage(snapshot);
  }

  Future<int> countCategories({required MenuCategoryType menuType}) async {
    final snapshot =
        await _col.where('menu_type', isEqualTo: menuType.name).count().get();
    return snapshot.count ?? 0;
  }

  Query<Map<String, dynamic>> _categoryPageQuery(MenuCategoryType menuType) {
    return _col
        .where('menu_type', isEqualTo: menuType.name)
        .orderBy('name')
        .orderBy(FieldPath.documentId)
        .limit(categoryPageSize);
  }

  CategoryPage _toCategoryPage(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) {
    final items = snapshot.docs.map(CategoryModel.fromFirestore).toList();
    final lastItem = items.isEmpty ? null : items.last;
    return CategoryPage(
      items: items,
      cursor: lastItem == null
          ? null
          : CategoryPageCursor(name: lastItem.name, id: lastItem.id),
      hasMore: items.length == categoryPageSize,
    );
  }

  Future<CategoryModel> fetchCategoryById(String id) async {
    if (id.trim().isEmpty) {
      throw ArgumentError('Category ID cannot be empty.');
    }

    final doc = await _col.doc(id).get();

    if (!doc.exists) {
      throw Exception('Category not found.');
    }

    return CategoryModel.fromFirestore(doc);
  }

  /// Creates a category with any number of subcategories.
  ///
  /// Document IDs are readable slugs derived from the name (e.g.
  /// "Chineses" -> "chineses") to match the existing `menu_categories`
  /// naming convention, instead of Firestore's random auto-IDs. If the
  /// slug is already taken, a numeric suffix is appended. Subcategory IDs
  /// are namespaced under the category slug (e.g. "chineses-noodles").
  ///
  /// Empty/blank subcategory names are dropped since subcategories are
  /// optional.
  Future<String> createCategory({
    required String name,
    List<String> subcategoryNames = const [],
    MenuCategoryType menuType = MenuCategoryType.main,
  }) async {
    final trimmedName = name.trim();

    if (trimmedName.isEmpty) {
      throw ArgumentError('Category name cannot be empty.');
    }

    final cleanedSubcategoryNames = subcategoryNames
        .map((n) => n.trim())
        .where((n) => n.isNotEmpty)
        .toList();

    final categorySlug = await _uniqueSlug(_slugify(trimmedName));

    final subcategories = cleanedSubcategoryNames
        .map((subName) => SubcategoryModel(
              id: '$categorySlug-${_slugify(subName)}',
              name: subName,
            ).toMap())
        .toList();

    await _col.doc(categorySlug).set({
      'name': trimmedName,
      'menu_type': menuType.name,
      'subcategories': subcategories,
      'created_at': FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    });

    AdminSuccessNotificationService.show('Menu category created successfully.');
    return categorySlug;
  }

  Future<void> updateCategory(CategoryModel category) async {
    if (category.id.trim().isEmpty) {
      throw ArgumentError('Cannot update a category without an ID.');
    }

    final oldSnapshot = await _col.doc(category.id).get();
    final oldData = oldSnapshot.data();
    final oldSubcategories = <SubcategoryModel>[];
    if (oldData != null && oldData['subcategories'] is List) {
      for (final raw in oldData['subcategories'] as List) {
        if (raw is Map) {
          oldSubcategories.add(
            SubcategoryModel.fromMap(Map<String, dynamic>.from(raw)),
          );
        }
      }
    }

    await _col.doc(category.id).update({
      'name': category.name,
      'menu_type': category.menuType.name,
      'subcategories': category.subcategories.map((s) => s.toMap()).toList(),
      'updated_at': FieldValue.serverTimestamp(),
    });
    await _rewriteCategoryReferences(
      category: category,
      oldSubcategories: oldSubcategories,
      oldName: oldData?['name']?.toString() ?? '',
    );
    AdminSuccessNotificationService.show('Menu category updated successfully.');
  }

  Future<void> _rewriteCategoryReferences({
    required CategoryModel category,
    required List<SubcategoryModel> oldSubcategories,
    required String oldName,
  }) async {
    final menuItems = _db.collection('menu_items');
    final primarySnapshot = await menuItems
        .where('primary_category_id', isEqualTo: category.id)
        .get();
    final servedSnapshot = await menuItems
        .where('served_with_category_id', isEqualTo: category.id)
        .get();
    final documents = <String, QueryDocumentSnapshot<Map<String, dynamic>>>{};
    for (final document in primarySnapshot.docs) {
      documents[document.id] = document;
    }
    for (final document in servedSnapshot.docs) {
      documents[document.id] = document;
    }

    final docs = documents.values.toList(growable: false);
    for (var start = 0; start < docs.length; start += 450) {
      final batch = _db.batch();
      for (final document
          in docs.skip(start).take(450).toList(growable: false)) {
        final data = document.data();
        final updates = <String, dynamic>{
          'category': category.name,
          'updated_at': FieldValue.serverTimestamp(),
        };

        final subId = data['sub_category_id']?.toString() ?? '';
        SubcategoryModel? oldSub;
        SubcategoryModel? newSub;
        for (final candidate in oldSubcategories) {
          if (candidate.id == subId) {
            oldSub = candidate;
            break;
          }
        }
        if (oldSub != null) {
          for (final candidate in category.subcategories) {
            if (candidate.id == oldSub.id) {
              newSub = candidate;
              break;
            }
          }
        }
        if (newSub != null) {
          updates['sub_category'] = newSub.name;
        }

        final targets = data['served_with_targets'];
        if (targets is List) {
          updates['served_with_targets'] = targets.map((raw) {
            if (raw is! Map) return raw;
            final target = Map<String, dynamic>.from(raw);
            if (target['category_id'] == category.id ||
                target['category'] == oldName) {
              target['category'] = category.name;
              target['category_id'] = category.id;
            }
            if (target['subcategory_id'] == subId && newSub != null) {
              target['subcategory'] = newSub.name;
              target['subcategory_id'] = newSub.id;
            }
            return target;
          }).toList();
        }
        if (data['served_with_category_id'] == category.id) {
          updates['served_with_category'] = category.name;
        }
        if (data['served_with_subcategory_id'] == subId && newSub != null) {
          updates['served_with_subcategory'] = newSub.name;
          updates['served_with_subcategory_id'] = newSub.id;
        }

        batch.update(document.reference, updates);
      }
      await batch.commit();
    }
  }

  Future<void> deleteCategory(String id) async {
    if (id.trim().isEmpty) {
      throw ArgumentError('Cannot delete a category without an ID.');
    }

    await _col.doc(id).delete();
    AdminSuccessNotificationService.show('Menu category deleted successfully.');
  }

  /// Converts a name into a URL/document-id-safe slug, e.g.
  /// "Mojito Coolers & Mocktails!" -> "mojito-coolers-mocktails".
  String _slugify(String value) {
    final slug = value
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r"[^a-z0-9\s-]"), '')
        .replaceAll(RegExp(r'\s+'), '-')
        .replaceAll(RegExp(r'-+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');

    return slug.isEmpty ? 'category' : slug;
  }

  /// Appends `-2`, `-3`, ... to [baseSlug] until it no longer collides
  /// with an existing category document.
  Future<String> _uniqueSlug(String baseSlug) async {
    var slug = baseSlug;
    var suffix = 2;

    while ((await _col.doc(slug).get()).exists) {
      slug = '$baseSlug-$suffix';
      suffix++;
    }

    return slug;
  }
}
