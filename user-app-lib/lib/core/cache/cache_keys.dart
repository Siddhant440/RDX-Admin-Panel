/// Stable cache entry keys and default TTLs for offline-first reads.
class CacheKeys {
  CacheKeys._();

  static const products = 'products_all';
  static const productsPagePrefix = 'products_page_';
  static const categories = 'categories';
  static const tags = 'tags';
  static const preparations = 'preparations';
  static const regionalities = 'regionalities';
  static const coupons = 'coupons_active';
  static const offers = 'offers_active';
  static const cartOfferProgressPrefix = 'cart_offer_progress_';
  static const userOrdersPrefix = 'user_orders_';
  static const profilePrefix = 'profile_';
  static const profileSetupCompletedPrefix = 'profile_setup_completed_';
  static const addressesPrefix = 'addresses_';
  static const menuFilterResultsPrefix = 'menu_filter_results_';
  static const referralOverviewPrefix = 'referral_overview_';
  static const rewardWalletPrefix = 'reward_wallet_';
  static const rewardTransactionsPrefix = 'reward_transactions_';
  static const notificationLastSeenPrefix = 'notification_last_seen_';

  static String productsPage(int page) => '$productsPagePrefix$page';
  static String userOrders(String uid) => '$userOrdersPrefix$uid';
  static String profile(String uid) => '$profilePrefix$uid';
  static String profileSetupCompleted(String uid) =>
      '$profileSetupCompletedPrefix$uid';
  static String addresses(String uid) => '$addressesPrefix$uid';
  static String referralOverview(String uid) => '$referralOverviewPrefix$uid';
  static String rewardWallet(String uid, double orderTotal) =>
      '$rewardWalletPrefix${uid}_${orderTotal.toStringAsFixed(2)}';
  static String rewardTransactions(String uid) =>
      '$rewardTransactionsPrefix$uid';
  static String notificationLastSeen(String uid) =>
      '$notificationLastSeenPrefix$uid';
  static String menuFilterResults(
    String filterType,
    String? filterValue,
    String sortOrder,
  ) {
    final valueKey = filterValue == null
        ? 'all'
        : 'value_${Uri.encodeComponent(filterValue)}';
    return '$menuFilterResultsPrefix${filterType}_${valueKey}_$sortOrder';
  }

  static String cartOfferProgress(String uid, String cartSignature) =>
      '$cartOfferProgressPrefix${uid}_$cartSignature';
}

/// How long a cached snapshot is considered "fresh" before a background refresh.
class CacheTtl {
  CacheTtl._();

  static const products = Duration(minutes: 15);
  static const categories = Duration(hours: 6);
  static const filters =
      Duration(hours: 6); // tags / preparations / regionalities
  static const menuFilterResults = Duration(minutes: 5);
  static const promotions = Duration(minutes: 10); // coupons + offers
  static const cartOfferProgress = Duration(minutes: 2);
  static const orders = Duration(minutes: 5);
  static const profile = Duration(hours: 1);
  static const addresses = Duration(hours: 1);
  static const referralOverview = Duration(minutes: 10);
  static const rewards = Duration(minutes: 10);
}
