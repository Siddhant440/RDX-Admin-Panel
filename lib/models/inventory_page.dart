class InventoryPageCursor {
  const InventoryPageCursor({
    required this.name,
    required this.id,
  });

  final String name;
  final String id;

  factory InventoryPageCursor.fromJson(Map<String, dynamic> json) {
    return InventoryPageCursor(
      name: json['name']?.toString() ?? '',
      id: json['id']?.toString() ?? '',
    );
  }

  Map<String, String> toJson() => {'name': name, 'id': id};
}

class InventoryPage<T> {
  const InventoryPage({
    required this.items,
    required this.cursor,
    required this.hasMore,
  });

  final List<T> items;
  final InventoryPageCursor? cursor;
  final bool hasMore;
}
