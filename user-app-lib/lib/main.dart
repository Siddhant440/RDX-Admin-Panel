// import 'package:firebase_app_check/firebase_app_check.dart';
// import 'package:flutter/material.dart';
// import 'package:flutter/foundation.dart';
// import 'package:flutter/services.dart';
// import 'package:flutter_riverpod/flutter_riverpod.dart';
// import 'package:firebase_core/firebase_core.dart';
// import 'package:hive_flutter/hive_flutter.dart';
// import 'core/theme/app_colors.dart';
// import 'core/router/app_router.dart';
// import 'core/constants/storage_keys.dart';
// import 'core/cache/cache_service.dart';
// import 'core/errors/error_handler.dart';
// import 'core/widgets/startup_error_app.dart';
// import 'services/notification_service.dart';

// Future<void> main() async {
//   WidgetsFlutterBinding.ensureInitialized();
//   ErrorHandler.install();

//   try {
//     await _initializeApp();
//     _runMainApp();
//   } catch (_) {
//     _runStartupErrorApp();
//   }
// }

// Future<void> _initializeApp() async {
//   var startupOperation = 'initialize Firebase';
//   try {
//     // Firebase reads its config directly from the native platform files:
//     //   Android -> android/app/google-services.json
//     //   iOS     -> ios/Runner/GoogleService-Info.plist
//     //   Web     -> the <script> config block in web/index.html
//     if (Firebase.apps.isEmpty) {
//       await Firebase.initializeApp();
//     }
//     startupOperation = 'set preferred orientation';
//     try {
//       await SystemChrome.setPreferredOrientations(
//         [DeviceOrientation.portraitUp],
//       );
//     } catch (error, stackTrace) {
//       ErrorHandler.handle(
//         error,
//         stackTrace: stackTrace,
//         context: 'App startup',
//         operation: startupOperation,
//       );
//     }
//     startupOperation = 'activate Firebase App Check';
//     await _activateAppCheck();
//     startupOperation = 'initialize local storage';
//     await Hive.initFlutter();
//     await Hive.openBox<bool>(StorageKeys.preferencesBox);
//     await Hive.openBox<String>(StorageKeys.themePreferencesBox);
//     startupOperation = 'initialize notifications';
//     try {
//       await NotificationService.instance.initialize();
//     } catch (error, stackTrace) {
//       ErrorHandler.handle(
//         error,
//         stackTrace: stackTrace,
//         context: 'App startup',
//         operation: startupOperation,
//       );
//     }
//     startupOperation = 'initialize local cache';
//     await CacheService.instance.init();
//   } catch (error, stackTrace) {
//     ErrorHandler.handle(
//       error,
//       stackTrace: stackTrace,
//       context: 'App startup',
//       operation: startupOperation,
//     );
//     Error.throwWithStackTrace(error, stackTrace);
//   }
// }

// Future<void> _retryStartup() async {
//   await _initializeApp();
//   _runMainApp();
// }

// void _runMainApp() {
//   runApp(
//     const ProviderScope(
//       observers: [AppErrorProviderObserver()],
//       child: RdxApp(),
//     ),
//   );
// }

// void _runStartupErrorApp() {
//   runApp(const StartupErrorApp(onRetry: _retryStartup));
// }

// Future<void> _activateAppCheck() async {
//   if (kIsWeb) return;

//   try {
//     switch (defaultTargetPlatform) {
//       case TargetPlatform.android:
//         await FirebaseAppCheck.instance.activate(
//           androidProvider: kDebugMode
//               ? AndroidProvider.debug
//               : AndroidProvider.playIntegrity,
//         );
//         debugPrint(
//           '[AppCheck] Activated Android '
//           '${kDebugMode ? 'debug' : 'Play Integrity'} provider.',
//         );
//         break;
//       case TargetPlatform.iOS:
//         await FirebaseAppCheck.instance.activate(
//           appleProvider: kDebugMode
//               ? AppleProvider.debug
//               : AppleProvider.appAttestWithDeviceCheckFallback,
//         );
//         debugPrint(
//           '[AppCheck] Activated Apple '
//           '${kDebugMode ? 'debug' : 'App Attest'} provider.',
//         );
//         break;
//       default:
//         break;
//     }
//   } catch (error, stackTrace) {
//     // App Check remains enforced by Firebase; an activation failure must not
//     // prevent the app from opening its cached/offline UI.
//     ErrorHandler.handle(
//       error,
//       stackTrace: stackTrace,
//       context: 'App startup',
//       operation: 'activate Firebase App Check',
//     );
//   }
// }

// class RdxApp extends StatelessWidget {
//   const RdxApp({super.key});

//   @override
//   Widget build(BuildContext context) {
//     return MaterialApp.router(
//       title: 'RDX',
//       debugShowCheckedModeBanner: false,
//       theme: ThemeData(
//         useMaterial3: true,
//         brightness: Brightness.dark,
//         scaffoldBackgroundColor: AppColors.background,
//         primaryColor: AppColors.primaryRedDark,
//         colorScheme: const ColorScheme.dark(
//           primary: AppColors.primaryRedDark,
//           surface: AppColors.surface,
//         ),
//         fontFamily: 'Poppins',
//       ),
//       routerConfig: appRouter,
//     );
//   }
// }

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'core/theme/app_colors.dart';
import 'core/router/app_router.dart';
import 'core/constants/storage_keys.dart';
import 'core/cache/cache_service.dart';
import 'core/errors/error_handler.dart';
import 'core/widgets/startup_error_app.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ErrorHandler.install();
  await _initializeApp();
}

Future<void> _initializeApp() async {
  var startupOperation = 'initialize Firebase';

  try {
    // Firebase reads its config directly from the native platform files:
    //   Android -> android/app/google-services.json
    //   iOS     -> ios/Runner/GoogleService-Info.plist
    //   Web     -> the <script> config block in web/index.html
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }

    // Non-fatal – orientation failures must not block the app
    startupOperation = 'set preferred orientation';
    try {
      await SystemChrome.setPreferredOrientations(
        [DeviceOrientation.portraitUp],
      );
    } catch (error, stackTrace) {
      ErrorHandler.handle(
        error,
        stackTrace: stackTrace,
        context: 'App startup',
        operation: startupOperation,
      );
    }

    // Non-fatal – App Check activation failure must not prevent offline / cached UI
    startupOperation = 'activate Firebase App Check';
    await _activateAppCheck();

    startupOperation = 'initialize local storage';
    await Hive.initFlutter();
    await Hive.openBox<bool>(StorageKeys.preferencesBox);
    await Hive.openBox<String>(StorageKeys.themePreferencesBox);

    // Non-fatal – notification init can fail (permissions, missing config, etc.)
    startupOperation = 'initialize notifications';
    try {
      await NotificationService.instance.initialize();
    } catch (error, stackTrace) {
      ErrorHandler.handle(
        error,
        stackTrace: stackTrace,
        context: 'App startup',
        operation: startupOperation,
      );
    }

    startupOperation = 'initialize local cache';
    await CacheService.instance.init();

    // Everything succeeded → show the real app
    runApp(
      const ProviderScope(
        observers: [AppErrorProviderObserver()],
        child: RdxApp(),
      ),
    );
  } catch (error, stackTrace) {
    ErrorHandler.handle(
      error,
      stackTrace: stackTrace,
      context: 'App startup',
      operation: startupOperation,
    );
    // Replace the whole tree with the recoverable error screen
    runApp(StartupErrorApp(onRetry: _initializeApp));
  }
}

Future<void> _activateAppCheck() async {
  if (kIsWeb) return;

  try {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        await FirebaseAppCheck.instance.activate(
          androidProvider: kDebugMode
              ? AndroidProvider.debug
              : AndroidProvider.playIntegrity,
        );
        debugPrint(
          '[AppCheck] Activated Android '
          '${kDebugMode ? 'debug' : 'Play Integrity'} provider.',
        );
        break;
      case TargetPlatform.iOS:
        await FirebaseAppCheck.instance.activate(
          appleProvider: kDebugMode
              ? AppleProvider.debug
              : AppleProvider.appAttestWithDeviceCheckFallback,
        );
        debugPrint(
          '[AppCheck] Activated Apple '
          '${kDebugMode ? 'debug' : 'App Attest'} provider.',
        );
        break;
      default:
        break;
    }
  } catch (error, stackTrace) {
    // App Check remains enforced by Firebase; an activation failure must not
    // prevent the app from opening its cached/offline UI.
    ErrorHandler.handle(
      error,
      stackTrace: stackTrace,
      context: 'App startup',
      operation: 'activate Firebase App Check',
    );
  }
}

class RdxApp extends StatelessWidget {
  const RdxApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'RDX',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: AppColors.background,
        primaryColor: AppColors.primaryRedDark,
        colorScheme: const ColorScheme.dark(
          primary: AppColors.primaryRedDark,
          surface: AppColors.surface,
        ),
        fontFamily: 'Poppins',
      ),
      routerConfig: appRouter,
    );
  }
}
