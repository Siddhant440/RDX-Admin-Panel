import 'package:flutter/material.dart';
import 'package:rdx_admin/widgets/reusable_widgets/loading_indicator.dart';

/// Static branded loading screen used during startup and access verification.
class RdxLoadingScreen extends StatelessWidget {
  const RdxLoadingScreen({super.key});

  static const Color backgroundColor = Color(0xFF0B0B0B);
  static const Color primaryColor = Color(0xFFFF6B35);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RdxLoadingScreen.backgroundColor,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/images/logo/rdx_logo.png',
              height: 150,
              fit: BoxFit.contain,
              // Fall back to plain text if the logo can't be loaded.
              errorBuilder: (context, error, stack) => const Text(
                'RDX',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2.2,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
            const SizedBox(height: 28),
            const LoadingIndicator(size: 25),
          ],
        ),
      ),
    );
  }
}
