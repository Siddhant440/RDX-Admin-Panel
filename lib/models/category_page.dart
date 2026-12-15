import 'category_model.dart';

class CategoryPageCursor {
  const CategoryPageCursor({
    required this.name,
    required this.id,
  });

  final String name;
  final String id;

  factory CategoryPageCursor.fromJson(Map<String, dynamic> json) {
    return CategoryPageCursor(
      name: json['name']?.toString() ?? '',
      id: json['id']?.toString() ?? '',
    );
  }

  Map<String, String> toJson() => {'name': name, 'id': id};
}

class CategoryPage {
  const CategoryPage({
    required this.items,
    required this.cursor,
    required this.hasMore,
  });

  final List<CategoryModel> items;
  final CategoryPageCursor? cursor;
  final bool hasMore;
}

class MenuManagePageCursor {
  const MenuManagePageCursor({
    required this.name,
    required this.id,
  });

  final String name;
  final String id;

  factory MenuManagePageCursor.fromJson(Map<String, dynamic> json) {
    return MenuManagePageCursor(
      name: json['name']?.toString() ?? '',
      id: json['id']?.toString() ?? '',
    );
  }

  Map<String, String> toJson() => {'name': name, 'id': id};
}

class MenuManagePage<T> {
  const MenuManagePage({
    required this.items,
    required this.cursor,
    required this.hasMore,
  });

  final List<T> items;
  final MenuManagePageCursor? cursor;
  final bool hasMore;
}
