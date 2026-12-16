class StorageKeys {
  StorageKeys._();

  static const preferencesBox = 'app_preferences';
  static const onboardingCompleted = 'onboarding_completed';
  static const notificationsEnabled = 'notifications_enabled';
  static const themePreferencesBox = 'theme_preferences';
  static const themeMode = 'theme_mode';

  /// Hive box that stores offline API/Firestore snapshots (JSON maps).
  static const cacheBox = 'app_data_cache';
}
