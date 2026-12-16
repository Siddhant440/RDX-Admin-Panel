import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/responsive.dart';
import '../../core/errors/error_handler.dart';
import '../../services/notification_service.dart';
import '../../widgets/app_back_button.dart';
import '../../widgets/rdx_compact_switch.dart';

/// Theme settings screen is temporarily disabled.
/// Kept as a thin redirect so existing routes still compile.
class ThemeSettingsScreen extends StatelessWidget {
  const ThemeSettingsScreen({
    super.key,
    this.isFirstLogin = false,
  });

  final bool isFirstLogin;

  @override
  Widget build(BuildContext context) {
    // Theme selection is disabled — send first-login users home,
    // and pop for normal settings navigation.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;
      if (isFirstLogin) {
        context.go(AppRoutes.home);
      } else if (context.canPop()) {
        context.pop();
      } else {
        context.go(AppRoutes.home);
      }
    });
    return const Scaffold(
      body: SizedBox.shrink(),
    );
  }
}

class LanguageSettingsScreen extends StatelessWidget {
  const LanguageSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _AppSettingDetailScreen(
      title: 'Language',
      child: _LanguageOptions(),
    );
  }
}

class PermissionsSettingsScreen extends StatelessWidget {
  const PermissionsSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _AppSettingDetailScreen(
      title: 'Permissions',
      child: _NotificationPermissionToggle(),
    );
  }
}

class _NotificationPermissionToggle extends StatefulWidget {
  const _NotificationPermissionToggle();

  @override
  State<_NotificationPermissionToggle> createState() =>
      _NotificationPermissionToggleState();
}

class _NotificationPermissionToggleState
    extends State<_NotificationPermissionToggle> {
  bool? _notificationsEnabled;
  bool _isLoading = true;
  bool _isSaving = false;
  Object? _loadError;

  NotificationService get _notificationService => NotificationService.instance;

  @override
  void initState() {
    super.initState();
    _notificationsEnabled = _notificationService.cachedNotificationsEnabled;
    _loadNotificationsEnabled();
  }

  Future<void> _loadNotificationsEnabled() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final enabled = await _notificationService.getNotificationsEnabled();
      if (!mounted) return;
      setState(() {
        _notificationsEnabled = enabled;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = error;
        _isLoading = false;
      });
    }
  }

  Future<void> _updateNotifications(bool enabled) async {
    setState(() => _isSaving = true);
    try {
      final updated =
          await _notificationService.setNotificationsEnabled(enabled);
      if (!mounted) return;
      setState(() {
        _notificationsEnabled = updated;
        _isSaving = false;
      });
      if (enabled && !updated) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Notifications are blocked. Allow them in your device settings '
              'to turn them on.',
            ),
          ),
        );
      }
    } catch (error, stackTrace) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      final exception = ErrorHandler.handle(
        error,
        stackTrace: stackTrace,
        context: 'Permissions',
        operation: 'update notification preference',
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(exception.message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final serviceSupportsNotifications =
        _notificationService.supportsNotifications;

    if (_loadError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Could not load notification permissions.',
            style: AppTextStyles.body(context),
          ),
          TextButton(
            onPressed: _loadNotificationsEnabled,
            child: const Text('Try again'),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Manage which notifications this app can send.',
          style: AppTextStyles.body(context).copyWith(
            color: AppColors.textMuted,
          ),
        ),
        SizedBox(height: context.h(14)),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(context.w(12)),
            border: Border.all(color: AppColors.border),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: context.w(16),
              vertical: context.h(10),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.notifications_active_outlined,
                  color: AppColors.primaryRedDark,
                ),
                SizedBox(width: context.w(12)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Notifications',
                        style: AppTextStyles.bodyLarge(context),
                      ),
                      SizedBox(height: context.h(2)),
                      Text(
                        serviceSupportsNotifications
                            ? 'Receive order updates and other important alerts.'
                            : 'Notifications are not available on this device.',
                        style: AppTextStyles.bodySmall(context).copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                RdxCompactSwitch(
                  value: _notificationsEnabled ?? false,
                  onChanged:
                      _isLoading || _isSaving || !serviceSupportsNotifications
                          ? null
                          : _updateNotifications,
                ),
              ],
            ),
          ),
        ),
        if (_isLoading || _isSaving) ...[
          SizedBox(height: context.h(12)),
          const Center(child: CircularProgressIndicator()),
        ],
      ],
    );
  }
}

class _AppSettingDetailScreen extends StatelessWidget {
  final String title;
  final Widget child;

  const _AppSettingDetailScreen({
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final gutter = context.screenGutter;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        centerTitle: true,
        leading: Padding(
          padding: EdgeInsets.only(left: gutter),
          child: const AppBackButton(),
        ),
        title: Text(title, style: AppTextStyles.h3(context)),
      ),
      body: ListView(
        padding: context.defaultScreenPadding(
          top: context.h(16),
          bottom: context.h(24),
        ),
        children: [child],
      ),
    );
  }
}

// class _ThemeOptions extends ConsumerStatefulWidget {
//   const _ThemeOptions({required this.isFirstLogin});
//
//   final bool isFirstLogin;
//
//   @override
//   ConsumerState<_ThemeOptions> createState() => _ThemeOptionsState();
// }
//
// class _ThemeOptionsState extends ConsumerState<_ThemeOptions> {
//   ThemeMode? _selectedMode;
//   bool _isSaving = false;
//
//   @override
//   void initState() {
//     super.initState();
//     // Seed from the live Riverpod theme (Hive / previous session).
//     _selectedMode = ref.read(themeModeProvider);
//   }
//
//   Future<void> _select(ThemeMode mode) async {
//     setState(() => _selectedMode = mode);
//     // Apply immediately so the user sees the change on this screen.
//     await applyThemeMode(
//       ref,
//       mode: mode,
//       // On first login we still persist; Continue also boots the app.
//       persistToProfile: !widget.isFirstLogin,
//     );
//   }
//
//   Future<void> _continue() async {
//     final mode = _selectedMode;
//     if (mode == null || _isSaving) return;
//
//     setState(() => _isSaving = true);
//     try {
//       await applyThemeMode(ref, mode: mode, persistToProfile: true);
//       if (!mounted) return;
//       unawaited(
//         ref.read(appBootstrapProvider.future).catchError((Object error) {
//           debugPrint('App bootstrap after first-login setup failed: $error');
//         }),
//       );
//       context.go(AppRoutes.home);
//     } catch (error) {
//       if (!mounted) return;
//       ScaffoldMessenger.of(context).showSnackBar(
//         SnackBar(content: Text('Could not save your theme preference: $error')),
//       );
//     } finally {
//       if (mounted) setState(() => _isSaving = false);
//     }
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     // Keep local selection in sync if theme changed elsewhere.
//     final liveMode = ref.watch(themeModeProvider);
//     final selected = _selectedMode ?? liveMode;
//
//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         _SettingOption(
//           icon: Icons.light_mode_outlined,
//           title: 'Light mode',
//           isSelected: selected == ThemeMode.light,
//           onTap: () => _select(ThemeMode.light),
//         ),
//         SizedBox(height: context.h(10)),
//         _SettingOption(
//           icon: Icons.dark_mode_outlined,
//           title: 'Dark mode',
//           isSelected: selected == ThemeMode.dark,
//           onTap: () => _select(ThemeMode.dark),
//         ),
//         SizedBox(height: context.h(12)),
//         Text(
//           'Your choice is saved on this device and applied across every screen.',
//           style: AppTextStyles.bodySmall(context)
//               .copyWith(color: AppColors.textMuted),
//         ),
//         if (widget.isFirstLogin) ...[
//           SizedBox(height: context.h(24)),
//           CustomButton(
//             label: 'Continue',
//             isLoading: _isSaving,
//             onPressed: _selectedMode == null || _isSaving ? null : _continue,
//           ),
//         ],
//       ],
//     );
//   }
// }
//

class _LanguageOptions extends StatefulWidget {
  const _LanguageOptions();

  @override
  State<_LanguageOptions> createState() => _LanguageOptionsState();
}

class _LanguageOptionsState extends State<_LanguageOptions> {
  bool _englishSelected = true;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SettingOption(
          icon: Icons.language_rounded,
          title: 'English',
          isSelected: _englishSelected,
          onTap: () => setState(() => _englishSelected = true),
        ),
        SizedBox(height: context.h(12)),
        Text(
          'More languages will be available soon.',
          style: AppTextStyles.bodySmall(context)
              .copyWith(color: AppColors.textMuted),
        ),
      ],
    );
  }
}

class _SettingOption extends StatelessWidget {
  final IconData icon;
  final String title;
  final bool isSelected;
  final VoidCallback onTap;

  const _SettingOption({
    required this.icon,
    required this.title,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(context.w(12)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(context.w(12)),
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: context.w(14),
            vertical: context.h(14),
          ),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.primaryRedDark.withValues(alpha: 0.12)
                : AppColors.surface,
            borderRadius: BorderRadius.circular(context.w(12)),
            border: Border.all(
              color: isSelected ? AppColors.primaryRedDark : AppColors.border,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                color: isSelected
                    ? AppColors.primaryRedDark
                    : AppColors.textSecondary,
                size: context.w(22),
              ),
              SizedBox(width: context.w(12)),
              Expanded(
                child: Text(
                  title,
                  style: isSelected
                      ? AppTextStyles.bodyLargeSemi(context)
                          .copyWith(color: AppColors.textPrimary)
                      : AppTextStyles.bodyLarge(context)
                          .copyWith(color: AppColors.textPrimary),
                ),
              ),
              Icon(
                isSelected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color:
                    isSelected ? AppColors.primaryRedDark : AppColors.textMuted,
                size: context.w(20),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
