import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/preparation_model.dart';
import '../models/regionality_model.dart';
import '../models/tag_model.dart';
import '../services/preparation_service.dart';
import '../services/regionality_service.dart';
import '../services/tag_service.dart';
import 'category_provider.dart';

/// The dimension the menu's single filter row is currently showing.
/// Picked from the FAB's bottom sheet.
enum MenuFilterType { category, regionality, tag, preparation }

enum MenuSortOrder { none, priceLowToHigh, priceHighToLow }

extension MenuSortOrderLabel on MenuSortOrder {
  String get label {
    switch (this) {
      case MenuSortOrder.none:
        return 'None';
      case MenuSortOrder.priceLowToHigh:
        return 'Low to high prices';
      case MenuSortOrder.priceHighToLow:
        return 'High to low prices';
    }
  }
}

extension MenuFilterTypeLabel on MenuFilterType {
  /// Label shown on the type option in the filter sheet.
  String get label {
    switch (this) {
      case MenuFilterType.category:
        return 'Category';
      case MenuFilterType.regionality:
        return 'Regionality';
      case MenuFilterType.tag:
        return 'Tags';
      case MenuFilterType.preparation:
        return 'Preparation';
    }
  }
}

final tagServiceProvider = Provider<TagService>((ref) => TagService());
final preparationServiceProvider =
    Provider<PreparationService>((ref) => PreparationService());
final regionalityServiceProvider =
    Provider<RegionalityService>((ref) => RegionalityService());

final tagsProvider = StreamProvider<List<TagModel>>((ref) {
  return ref.watch(tagServiceProvider).streamTags();
});

final preparationsProvider = StreamProvider<List<PreparationModel>>((ref) {
  return ref.watch(preparationServiceProvider).streamPreparations();
});

final regionalitiesProvider = StreamProvider<List<RegionalityModel>>((ref) {
  return ref.watch(regionalityServiceProvider).streamRegionalities();
});

/// Which filter dimension the menu screen's single chip row is showing.
/// Defaults to Category, matching the original behaviour.
final selectedFilterTypeProvider =
    StateProvider<MenuFilterType>((ref) => MenuFilterType.category);

/// The specific value picked within the current filter type's chip row,
/// e.g. "Punjabi" when the type is regionality. `null` means "All" —
/// no value-level filter, the item list is unfiltered.
final selectedFilterValueProvider = StateProvider<String?>((ref) => null);

/// Price ordering for the menu results. Sorting only changes presentation;
/// order prices are independently recalculated by the order Cloud Functions.
final selectedMenuSortOrderProvider =
    StateProvider<MenuSortOrder>((ref) => MenuSortOrder.none);

/// Server-validated product IDs in backend filter/sort order. Null means the
/// default unfiltered catalog is being shown.
final menuFilterResultProvider =
    StateProvider<AsyncValue<List<String>>?>((ref) => null);

/// The chip labels to show in the menu screen's one filter row, sourced
/// from whichever collection matches [selectedFilterTypeProvider].
final filterValueOptionsProvider = Provider<AsyncValue<List<String>>>((ref) {
  final type = ref.watch(selectedFilterTypeProvider);

  switch (type) {
    case MenuFilterType.category:
      return ref.watch(categoriesProvider).whenData((list) => list
          .map((category) => category.name)
          .where((name) => name.trim().toLowerCase() != 'dips')
          .toList());
    case MenuFilterType.regionality:
      return ref
          .watch(regionalitiesProvider)
          .whenData((list) => list.map((r) => r.name).toList());
    case MenuFilterType.tag:
      return ref
          .watch(tagsProvider)
          .whenData((list) => list.map((t) => t.name).toList());
    case MenuFilterType.preparation:
      return ref
          .watch(preparationsProvider)
          .whenData((list) => list.map((p) => p.name).toList());
  }
});
