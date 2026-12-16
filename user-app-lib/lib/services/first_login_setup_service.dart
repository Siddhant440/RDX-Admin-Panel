import 'package:firebase_auth/firebase_auth.dart';

import '../core/cache/cache_keys.dart';
import '../core/cache/cache_service.dart';
import '../models/user_profile_model.dart';
import 'user_service.dart';

class FirstLoginSetupService {
  static Future<bool> get shouldShowProfileSetup async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return false;

    final cache = CacheService.instance;
    final completionKey = CacheKeys.profileSetupCompleted(uid);
    if (cache.getPayload(completionKey) == true) return false;

    final profile = await _fetchProfile();
    final isComplete = profile.fullName.trim().isNotEmpty &&
        profile.email.trim().isNotEmpty &&
        profile.phone.trim().isNotEmpty;
    if (isComplete) {
      await cache.put(completionKey, true);
    }
    return !isComplete;
  }

  static Future<void> markProfileSetupCompleted() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      throw StateError('Cannot mark profile setup complete while signed out.');
    }
    await CacheService.instance
        .put(CacheKeys.profileSetupCompleted(uid), true);
  }

  static Future<bool> get isThemeModeSelected async =>
      (await _fetchProfile()).themeMode.trim().isNotEmpty;

  static Future<UserProfileModel> _fetchProfile() =>
      UserService().fetchProfile();
}
