// Change this value to adjust how many coupons or offers each request loads.
const int promotionScreenPageSize = 4;

class PromotionPage<T> {
  const PromotionPage({
    required this.items,
    required this.cursor,
    required this.hasMore,
  });

  final List<T> items;
  final String? cursor;
  final bool hasMore;
}
