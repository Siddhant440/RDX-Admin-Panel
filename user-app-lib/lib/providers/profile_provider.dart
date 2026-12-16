import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/user_profile_model.dart';
import '../services/user_service.dart';

final userServiceProvider = Provider<UserService>((ref) => UserService());

class ProfileController extends StateNotifier<AsyncValue<UserProfileModel>> {
  final UserService _service;

  ProfileController(this._service) : super(const AsyncValue.loading()) {
    final cachedProfile = _service.readCachedProfile();
    if (cachedProfile != null) state = AsyncData(cachedProfile);
    load();
  }

  Future<void> load() async {
    state = const AsyncLoading<UserProfileModel>().copyWithPrevious(state);
    state = await AsyncValue.guard(() => _service.fetchProfile());
  }

  Future<void> updateProfile({
    required String fullName,
    required String email,
    required String phone,
  }) async {
    final current = state.valueOrNull ??
        const UserProfileModel(fullName: '', email: '', phone: '');
    final updated = current.copyWith(
      fullName: fullName,
      email: email,
      phone: phone,
    );
    await _service.updateProfile(updated);
    state = AsyncValue.data(updated);
  }

  Future<void> updateThemeMode(String themeMode) async {
    final current = state.valueOrNull;
    if (current == null) {
      throw StateError(
          'Profile must be loaded before saving theme preference.');
    }

    final updated = current.copyWith(themeMode: themeMode);
    await _service.updateProfile(updated);
    state = AsyncValue.data(updated);
  }
}

final profileControllerProvider =
    StateNotifierProvider<ProfileController, AsyncValue<UserProfileModel>>(
        (ref) {
  return ProfileController(ref.watch(userServiceProvider));
});
