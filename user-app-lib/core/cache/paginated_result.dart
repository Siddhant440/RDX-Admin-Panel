/// Generic page of items returned by a paginated fetch.
class PaginatedResult<T> {
  final List<T> items;
  final int page;
  final int pageSize;
  final bool hasMore;
  final bool isFromCache;

  const PaginatedResult({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.hasMore,
    this.isFromCache = false,
  });

  PaginatedResult<T> copyWith({
    List<T>? items,
    int? page,
    int? pageSize,
    bool? hasMore,
    bool? isFromCache,
  }) {
    return PaginatedResult<T>(
      items: items ?? this.items,
      page: page ?? this.page,
      pageSize: pageSize ?? this.pageSize,
      hasMore: hasMore ?? this.hasMore,
      isFromCache: isFromCache ?? this.isFromCache,
    );
  }
}
