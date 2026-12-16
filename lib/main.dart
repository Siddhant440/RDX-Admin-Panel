import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:rdx_admin/screens/auth/login_screen.dart';
import 'package:rdx_admin/screens/auth/rdx_loading_screen.dart';
import 'package:rdx_admin/screens/main/main_screen.dart';
import 'firebase_options.dart';
import 'core/errors/error_handler.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/text_styles.dart';
import 'core/utils/responsive_size.dart';
import 'core/web/recaptcha_badge_visibility.dart';
import 'providers/auth_provider.dart';
import 'widgets/dialogs/admin_success_notification_overlay.dart';

/// Lets the app navigate from outside a widget's BuildContext (e.g. on logout).
final GlobalKey<NavigatorState> adminAppNavigatorKey =
    GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ErrorHandler.install();

  // Start Flutter immediately instead of waiting for Firebase.
  runApp(const FirebaseBootstrap());
}

/// Initializes Firebase while Flutter displays the branded loading screen.
///
/// ProviderScope and the actual application are created only after Firebase
/// initialization completes, so Firebase-dependent providers are not accessed
/// prematurely.
class FirebaseBootstrap extends StatefulWidget {
  const FirebaseBootstrap({super.key});

  @override
  State<FirebaseBootstrap> createState() => _FirebaseBootstrapState();
}

class _FirebaseBootstrapState extends State<FirebaseBootstrap> {
  late Future<void> _initialization;

  @override
  void initState() {
    super.initState();
    _initialization = _initializeFirebase();
  }

  Future<void> _initializeFirebase() async {
    try {
      final hasDefaultApp = Firebase.apps.any(
        (app) => app.name == '[DEFAULT]',
      );

      if (!hasDefaultApp) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
    } catch (error, stackTrace) {
      ErrorHandler.handle(
        error,
        stackTrace: stackTrace,
        context: 'App startup',
        operation: 'initialize Firebase',
      );
      rethrow;
    }
  }

  void _retryInitialization() {
    setState(() {
      _initialization = _initializeFirebase();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _initialization,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const MaterialApp(
            debugShowCheckedModeBanner: false,
            home: RdxLoadingScreen(),
          );
        }

        if (snapshot.hasError) {
          return FirebaseInitializationError(
            onRetry: _retryInitialization,
          );
        }

        return const ProviderScope(
          observers: [AppErrorProviderObserver()],
          child: RdxAdminApp(),
        );
      },
    );
  }
}

/// App-wide light theme built from AppColors tokens.
ThemeData _buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: AppColors.background,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppColors.primary,
      onPrimary: AppColors.white,
      surface: AppColors.surface,
      onSurface: AppColors.textPrimary,
      error: AppColors.danger,
      outline: AppColors.border,
    ),
    dividerColor: AppColors.divider,
    extensions: const <ThemeExtension<dynamic>>[
      AppColorScheme.light,
    ],
  );

  return base.copyWith(
    textTheme: GoogleFonts.poppinsTextTheme(base.textTheme).apply(
      bodyColor: AppColors.textPrimary,
      displayColor: AppColors.textPrimary,
    ),
  );
}

class RdxAdminApp extends ConsumerStatefulWidget {
  const RdxAdminApp({super.key});

  @override
  ConsumerState<RdxAdminApp> createState() => _RdxAdminAppState();
}

class _RdxAdminAppState extends ConsumerState<RdxAdminApp> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setRecaptchaBadgeHidden(ref.read(authProvider).canAccessApp);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);

    // When access is lost (sign-out), close every pushed screen
    // (detail pages, forms, dialogs) so the login screen is visible.
    ref.listen<AuthProvider>(authProvider, (previous, next) {
      final hadAccess = previous?.canAccessApp ?? false;
      if (previous?.canAccessApp != next.canAccessApp) {
        setRecaptchaBadgeHidden(next.canAccessApp);
      }
      if (hadAccess && !next.canAccessApp) {
        adminAppNavigatorKey.currentState?.popUntil((route) => route.isFirst);
      }
    });

    final Widget home;
    if (auth.canAccessApp) {
      home = const KeyedSubtree(key: ValueKey('main'), child: MainScreen());
    } else if (auth.isResolvingAccess && !auth.isLoading) {
      // Existing session being verified (e.g. page reload).
      home = const RdxLoadingScreen(key: ValueKey('resolving'));
    } else {
      home = const KeyedSubtree(key: ValueKey('login'), child: LoginScreen());
    }

    return MaterialApp(
      title: 'RDX Admin',
      navigatorKey: adminAppNavigatorKey,
      debugShowCheckedModeBanner: false,
      theme: _buildTheme(),
      builder: (context, child) {
        final bottomInset = Responsive.useBottomNav(context)
            ? Responsive.bottomNavHeight(context) + context.h(16)
            : context.h(24);
        return TextButtonTheme(
          data: TextButtonThemeData(
            style: TextButton.styleFrom(
              textStyle: AppTextStyles.buttonLabel(context),
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (child != null) child,
              AdminSuccessNotificationOverlay(bottomInset: bottomInset),
            ],
          ),
        );
      },
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: home,
      ),
      onGenerateRoute: AppRoutes.generateRoute,
    );
  }
}

/// Displays an error if Firebase cannot initialize.
class FirebaseInitializationError extends StatelessWidget {
  const FirebaseInitializationError({
    super.key,
    required this.onRetry,
  });

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: RdxLoadingScreen.backgroundColor,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.cloud_off_rounded,
                  color: Colors.white70,
                  size: 42,
                ),
                const SizedBox(height: 20),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: onRetry,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: RdxLoadingScreen.primaryColor,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
