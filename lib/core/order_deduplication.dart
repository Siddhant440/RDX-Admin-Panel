/// Keeps one Firestore document for each logical order.
///
/// Backfill source documents remain at `/orders/{id}` during rollout. When
/// both a source and its nested destination are returned, nested destinations
/// win so readers observe the current order state.
List<T> deduplicateOrderDocuments<T>(
  Iterable<T> documents, {
  required String Function(T document) documentId,
  required String? Function(T document) orderId,
  required String Function(T document) documentPath,
}) {
  final selected = <String, T>{};

  for (final document in documents) {
    final id = orderId(document)?.trim();
    final key = id == null || id.isEmpty ? documentId(document) : id;
    final existing = selected[key];

    if (existing == null ||
        _orderLocationPriority(documentPath(document)) >
            _orderLocationPriority(documentPath(existing)) ||
        (_orderLocationPriority(documentPath(document)) ==
                _orderLocationPriority(documentPath(existing)) &&
            documentPath(document).compareTo(documentPath(existing)) < 0)) {
      selected[key] = document;
    }
  }

  return selected.values.toList();
}

int _orderLocationPriority(String path) {
  final segments =
      path.split('/').where((segment) => segment.isNotEmpty).toList();
  if (segments.length == 4 &&
      ((segments[0] == 'users' && segments[2] == 'orders') ||
          (segments[0] == 'admin' &&
              segments[1] == 'operations' &&
              segments[2] == 'orders'))) {
    return 2;
  }
  if (segments.length == 2 && segments[0] == 'orders') return 0;
  return 1;
}
