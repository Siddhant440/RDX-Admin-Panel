import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:rdx_app/core/constants/storage_keys.dart';
import 'profile_provider.dart';

/// App-wide theme mode managed by Riverpod.
///
/// The app is permanently locked to dark mode. Light / system modes are
/// ignored wherever they appear (Hive, profile, or API callers).
///
/// Wire this into [MaterialApp.themeMode] via [themeModeProvider].
class ThemeModeController extends StateNotifier<ThemeMode> {
  ThemeModeController() : super(ThemeMode.dark) {
    // Ensure any previously stored light preference is overwritten.
    _persistDark();
  }

  static const _hiveKey = StorageKeys.themeMode;

  Future<void> _persistDark() async {
    try {
      await Hive.box<String>(StorageKeys.themePreferencesBox).put(
        _hiveKey,
        'dark',
      );
    } catch (_) {
      // Local preference write failures must not block UI.
    }
  }

  /// No-op for non-dark modes — app is permanently dark.
  Future<void> setMode(ThemeMode mode) async {
    if (state != ThemeMode.dark) {
      state = ThemeMode.dark;
    }
    await _persistDark();
  }

  /// Profile sync cannot switch the app to light mode.
  Future<void> setFromProfile(String? themeMode) async {
    if (state != ThemeMode.dark) {
      state = ThemeMode.dark;
    }
    await _persistDark();
  }

  bool get isDark => true;
  bool get isLight => false;
}

final themeModeProvider =
    StateNotifierProvider<ThemeModeController, ThemeMode>((ref) {
  return ThemeModeController();
});

/// Always true — the app is permanently in dark mode.
final isDarkModeProvider = Provider<bool>((ref) {
  // Keep the watch so dependents still rebuild if the notifier is replaced.
  ref.watch(themeModeProvider);
  return true;
});

/// Applies theme to local Hive + optional profile when signed in.
///
/// Always forces dark mode regardless of the requested [mode].
Future<void> applyThemeMode(
  WidgetRef ref, {
  required ThemeMode mode,
  bool persistToProfile = true,
}) async {
  await ref.read(themeModeProvider.notifier).setMode(ThemeMode.dark);

  if (!persistToProfile) return;

  final profile = ref.read(profileControllerProvider).valueOrNull;
  if (profile == null) return;

  try {
    await ref.read(profileControllerProvider.notifier).updateThemeMode('dark');
  } catch (_) {
    // Profile sync is best-effort; local Hive already holds the choice.
  }
}
