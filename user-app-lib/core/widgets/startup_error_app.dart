import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'full_screen_error_view.dart';

class StartupErrorApp extends StatefulWidget {
  const StartupErrorApp({
    super.key,
    required this.onRetry,
  });

  final Future<void> Function() onRetry;

  @override
  State<StartupErrorApp> createState() => _StartupErrorAppState();
}

class _StartupErrorAppState extends State<StartupErrorApp> {
  bool _isRetrying = false;

  Future<void> _retry() async {
    if (_isRetrying) return;
    setState(() => _isRetrying = true);
    await widget.onRetry();
    if (mounted) setState(() => _isRetrying = false);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'RDX',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: AppColors.background,
      ),
      home: Scaffold(
        backgroundColor: AppColors.background,
        body: FullScreenErrorView(
          message: 'RDX could not start',
          supportText: _isRetrying
              ? 'Reconnecting...'
              : 'Please check your connection and try again.',
          onRetry: _isRetrying ? null : _retry,
          retryLabel: 'Retry',
        ),
      ),
    );
  }
}
