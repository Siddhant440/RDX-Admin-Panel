// import 'package:firebase_core/firebase_core.dart';
// import 'package:flutter/material.dart';
// import 'package:flutter_riverpod/flutter_riverpod.dart';
// import 'package:google_fonts/google_fonts.dart';
// import 'package:rdx_admin/screens/auth/splash_onboarding_screen.dart';

// import 'firebase_options.dart';
// import 'core/router/app_router.dart';
// import 'core/theme/app_colors.dart';
// import 'providers/auth_provider.dart';
// import 'screens/auth/login_screen.dart';
// import 'screens/main/main_screen.dart';
// import 'widgets/reusable_widgets/loading_indicator.dart';

// Future<void> main() async {
//   WidgetsFlutterBinding.ensureInitialized();

//   final hasDefaultApp = Firebase.apps.any((app) => app.name == '[DEFAULT]');
//   if (!hasDefaultApp) {
//     await Firebase.initializeApp(
//       options: DefaultFirebaseOptions.currentPlatform,
//     );
//   }

//   runApp(
//     const ProviderScope(
//       child: RdxAdminApp(),
//     ),
//   );
// }

// /// App-wide light theme built from the [AppColors] tokens.
// /// [AppColorScheme.light] is registered as a theme extension so that
// /// `AppColors.of(context)` resolves to it everywhere.
// ThemeData _buildTheme() {
//   final base = ThemeData(
//     useMaterial3: true,
//     brightness: Brightness.light,
//     scaffoldBackgroundColor: AppColors.background,
//     colorScheme: ColorScheme.fromSeed(
//       seedColor: AppColors.primary,
//       brightness: Brightness.light,
//     ).copyWith(
//       primary: AppColors.primary,
//       onPrimary: AppColors.white,
//       surface: AppColors.surface,
//       onSurface: AppColors.textPrimary,
//       error: AppColors.danger,
//       outline: AppColors.border,
//     ),
//     dividerColor: AppColors.divider,
//     extensions: const <ThemeExtension<dynamic>>[AppColorScheme.light],
//   );

//   return base.copyWith(
//     textTheme: GoogleFonts.poppinsTextTheme(base.textTheme).apply(
//       bodyColor: AppColors.textPrimary,
//       displayColor: AppColors.textPrimary,
//     ),
//   );
// }

// class RdxAdminApp extends ConsumerWidget {
//   const RdxAdminApp({super.key});

//   @override
//   Widget build(BuildContext context, WidgetRef ref) {
//     final auth = ref.watch(authProvider);

//     return MaterialApp(
//       title: 'RDX Admin',
//       debugShowCheckedModeBanner: false,
//       theme: _buildTheme(),
//       // home: !auth.isLoggedIn
//       //     ? const LoginScreen()
//       //     : auth.isLoading
//       //         ? const LoginScreen()
//       //         : auth.isResolvingAccess
//       //             ? const Scaffold(body: LoadingIndicator())
//       //             : auth.canAccessApp
//       //                 ? const MainScreen()
//       //                 : const LoginScreen(),
//       home: const SplashOnboardingScreen(),
//       onGenerateRoute: AppRoutes.generateRoute,
//     );
//   }
// }

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:rdx_admin/screens/auth/splash_onboarding_screen.dart';
import 'package:rdx_admin/widgets/rdx_loading_screen.dart';

import 'firebase_options.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_colors.dart';
import 'providers/auth_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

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
    final hasDefaultApp = Firebase.apps.any(
      (app) => app.name == '[DEFAULT]',
    );

    if (!hasDefaultApp) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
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
        // Display the branded loader immediately.
        if (snapshot.connectionState != ConnectionState.done) {
          return const RdxLoadingScreen();
        }

        // Handle initialization errors without opening the app prematurely.
        if (snapshot.hasError) {
          return FirebaseInitializationError(
            onRetry: _retryInitialization,
          );
        }

        // Firebase is ready. Now initialize Riverpod and the existing app.
        return const ProviderScope(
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

class RdxAdminApp extends ConsumerWidget {
  const RdxAdminApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Preserve the existing authentication provider subscription.
    ref.watch(authProvider);

    return MaterialApp(
      title: 'RDX Admin',
      debugShowCheckedModeBanner: false,
      theme: _buildTheme(),

      // Preserve your existing onboarding screen.
      home: const SplashOnboardingScreen(),

      // Preserve your existing named route configuration.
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
                const Text(
                  'Unable to initialize the application',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Please check your connection and try again.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                  ),
                ),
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
