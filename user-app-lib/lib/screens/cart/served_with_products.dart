import '../../models/cart_item_model.dart';
import '../../models/category_model.dart';
import '../../models/product_model.dart';

class ExtraProductMatch {
  const ExtraProductMatch({
    required this.product,
    required this.forProduct,
    required this.scope,
  });

  final ProductModel product;
  final ProductModel forProduct;
  final String scope;
}

bool _isSelectedValue(String value) =>
    value.trim().isNotEmpty && value.trim().toLowerCase() != 'all';

bool _matchesSelection(List<String> selection, Iterable<String> values) {
  final normalizedSelection =
      selection.where(_isSelectedValue).map(_normalizeName).toSet();
  return normalizedSelection.isNotEmpty &&
      values.map(_normalizeName).any(normalizedSelection.contains);
}

bool _matchesSelectedContext(ProductModel extra, ProductModel item) {
  final categories =
      extra.servedWithCategories.where(_isSelectedValue).toList();
  final subcategories =
      extra.servedWithSubcategories.where(_isSelectedValue).toList();
  return (categories.isEmpty ||
          _matchesSelection(
            categories,
            [item.primaryCategoryId, item.category],
          )) &&
      (subcategories.isEmpty ||
          _matchesSelection(
            subcategories,
            [item.subCategoryId, item.subCategory],
          ));
}

bool _targetMatchesCategory(ServedWithTarget target, ProductModel item) {
  final selection =
      [target.categoryId, target.categoryName].where(_isSelectedValue).toList();
  return selection.isNotEmpty &&
      _matchesSelection(
        selection,
        [item.primaryCategoryId, item.category],
      );
}

bool _targetMatchesSubcategory(ServedWithTarget target, ProductModel item) {
  final selection = [target.subcategoryId, target.subcategoryName]
      .where(_isSelectedValue)
      .toList();
  return selection.isNotEmpty &&
      _matchesSelection(
        selection,
        [item.subCategoryId, item.subCategory],
      );
}

bool _targetMatchesItem(ServedWithTarget target, ProductModel item) {
  final selection =
      [target.itemId, target.itemName].where(_isSelectedValue).toList();
  return selection.isNotEmpty &&
      _matchesSelection(selection, [item.id, item.name]);
}

String? _configuredExtraScope(ProductModel extra, ProductModel item) {
  if (extra.servedWithTargets.isNotEmpty) {
    String? matchedScope;
    for (final target in extra.servedWithTargets) {
      if (!_targetMatchesCategory(target, item)) continue;
      if (target.subcategoryId.isNotEmpty ||
          target.subcategoryName.isNotEmpty) {
        if (!_targetMatchesSubcategory(target, item)) continue;
      }

      switch (target.type) {
        case ServedWithTargetType.category:
          matchedScope ??= 'category';
          break;
        case ServedWithTargetType.subcategory:
          if (matchedScope != 'item') matchedScope = 'subcategory';
          break;
        case ServedWithTargetType.item:
          if (_targetMatchesItem(target, item)) matchedScope = 'item';
          break;
      }
    }
    return matchedScope;
  }

  final selectedItems = extra.servedWithItems.where(_isSelectedValue).toList();
  if (selectedItems.isNotEmpty) {
    return _matchesSelection(selectedItems, [item.id, item.name]) &&
            _matchesSelectedContext(extra, item)
        ? 'item'
        : null;
  }

  final selectedSubcategories =
      extra.servedWithSubcategories.where(_isSelectedValue).toList();
  if (selectedSubcategories.isNotEmpty) {
    return _matchesSelection(
              selectedSubcategories,
              [item.subCategoryId, item.subCategory],
            ) &&
            _matchesSelectedContext(extra, item)
        ? 'subcategory'
        : null;
  }

  final selectedCategories =
      extra.servedWithCategories.where(_isSelectedValue).toList();
  if (selectedCategories.isNotEmpty) {
    return _matchesSelection(
      selectedCategories,
      [item.primaryCategoryId, item.category],
    )
        ? 'category'
        : null;
  }
  return null;
}

List<ExtraProductMatch> resolveApplicableExtras({
  required List<CartItemModel> cart,
  required List<ProductModel> availableProducts,
  required List<CategoryModel> categories,
}) {
  final productsById = {
    for (final product in availableProducts)
      if (product.isAvailable) product.id: product,
  };
  final productsByName = <String, ProductModel>{};
  for (final product
      in availableProducts.where((product) => product.isAvailable)) {
    productsByName.putIfAbsent(_normalizeName(product.name), () => product);
  }
  final categoriesById = {
    for (final category in categories) category.id: category
  };
  final resolved = <ExtraProductMatch>[];
  final seenIds = <String>{};

  for (final cartItem in cart) {
    if (cartItem.extraForProductId != null ||
        cartItem.product.isConfiguredExtra ||
        cartItem.product.hasServedWithSelection) {
      continue;
    }

    final itemReferences = cartItem.product.servedWith;
    for (final extra in availableProducts) {
      final scope = _configuredExtraScope(extra, cartItem.product);
      if (scope == null) continue;
      if (seenIds.add('${extra.id}:${cartItem.product.id}')) {
        resolved.add(
          ExtraProductMatch(
            product: extra,
            forProduct: cartItem.product,
            scope: scope,
          ),
        );
      }
    }

    final category = categoriesById[cartItem.product.primaryCategoryId];
    final subcategory = category?.subcategories
        .where(
          (candidate) =>
              candidate.id == cartItem.product.subCategoryId ||
              _normalizeName(candidate.name) ==
                  _normalizeName(cartItem.product.subCategory),
        )
        .firstOrNull;
    final references = itemReferences.isNotEmpty
        ? itemReferences
        : subcategory?.servedWith.isNotEmpty == true
            ? subcategory!.servedWith
            : category?.servedWith ?? const <String>[];
    final scope = itemReferences.isNotEmpty
        ? 'item'
        : subcategory?.servedWith.isNotEmpty == true
            ? 'subcategory'
            : 'category';

    for (final reference in references) {
      final product =
          productsById[reference] ?? productsByName[_normalizeName(reference)];
      if (product == null ||
          !seenIds.add('${product.id}:${cartItem.product.id}')) {
        continue;
      }
      resolved.add(
        ExtraProductMatch(
          product: product,
          forProduct: cartItem.product,
          scope: scope,
        ),
      );
    }
  }
  return resolved;
}

Set<String> resolveConfiguredExtraProductIds({
  required List<ProductModel> menuProducts,
  required List<CategoryModel> categories,
}) {
  final configuredProducts = menuProducts
      .where((product) => product.hasServedWithSelection)
      .map((product) => product.id)
      .toSet();
  return {
    ...configuredProducts,
    ...resolveApplicableExtras(
      cart: menuProducts
          .map((product) => CartItemModel(product: product))
          .toList(),
      availableProducts: menuProducts,
      categories: categories,
    ).map((match) => match.product.id),
  };
}

List<ProductModel> resolveServedWithProducts({
  required List<CartItemModel> cart,
  required List<ProductModel> availableProducts,
}) {
  final matches = resolveApplicableExtras(
    cart: cart,
    availableProducts: availableProducts,
    categories: const [],
  );
  final seen = <String>{};
  return matches
      .map((match) => match.product)
      .where((product) => seen.add(product.id))
      .toList();
}

String _normalizeName(String value) =>
    value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
