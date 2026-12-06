import 'package:flutter/material.dart';
import 'package:rdx_admin/widgets/reusable_widgets/loading_indicator.dart';

/// Branded loading screen shown while Firebase initializes.
class RdxLoadingScreen extends StatefulWidget {
  const RdxLoadingScreen({super.key});

  static const Color backgroundColor = Color(0xFF0B0B0B);
  static const Color primaryColor = Color(0xFFFF6B35);

  @override
  State<RdxLoadingScreen> createState() => _RdxLoadingScreenState();
}

class _RdxLoadingScreenState extends State<RdxLoadingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final Animation<double> _pulse;

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    _pulse = Tween<double>(begin: 0.96, end: 1.04).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: RdxLoadingScreen.backgroundColor,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ScaleTransition(
                scale: _pulse,
                child: Image.asset(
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
              ),
              const SizedBox(height: 28),
              const LoadingIndicator(
                size: 25,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
