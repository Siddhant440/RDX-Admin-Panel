import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/category_model.dart';
import '../services/category_service.dart';

final categoryServiceProvider =
    Provider<CategoryService>((ref) => CategoryService());

/// Categories fetched directly from Firestore `menu_categories` — the
/// same collection and model (`CategoryModel`) the admin panel reads
/// from, instead of deriving names from whatever happens to be
/// denormalized on menu item documents.
final categoriesProvider = StreamProvider<List<CategoryModel>>((ref) {
  return ref.watch(categoryServiceProvider).streamCategories();
});
