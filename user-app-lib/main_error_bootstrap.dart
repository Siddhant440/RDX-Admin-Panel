// Example bootstrap for global error handling.
// Merge the install() call into your existing main() — do not replace the
// whole entrypoint.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/errors/error_handler.dart';

Future<void> bootstrapApp(Widget app) async {
  // Capture zone errors before runApp.
  await runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();
    ErrorHandler.install();

    runApp(
      ProviderScope(
        child: app,
      ),
    );
  }, (error, stack) {
    ErrorHandler.handle(
      error,
      stackTrace: stack,
      context: 'runZonedGuarded',
    );
  });
}
