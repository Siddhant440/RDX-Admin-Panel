import 'dart:math' as math;

import 'package:flutter/material.dart';

class RdxLoadingScreen extends StatefulWidget {
  const RdxLoadingScreen({
    super.key,
    this.logoAsset = 'assets/images/launcher/rdx_laucher_icon.png',
  });

  final String logoAsset;

  static const Color backgroundColor = Color(0xFF0B0B0B);
  static const Color primaryColor = Color(0xFFFF6B35);

  @override
  State<RdxLoadingScreen> createState() => _RdxLoadingScreenState();
}

class _RdxLoadingScreenState extends State<RdxLoadingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spinnerController;
  late final AnimationController _logoController;

  late final Animation<double> _logoAnimation;

  @override
  void initState() {
    super.initState();

    // Original HTML spinner: 800ms.
    _spinnerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat();

    // Original HTML logo entrance: none.
    // Keep the logo immediately visible to avoid adding startup delay.
    _logoController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );

    _logoAnimation = Tween<double>(
      begin: 0.94,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: _logoController,
        curve: Curves.easeOut,
      ),
    );

    _logoController.forward();
  }

  @override
  void dispose() {
    _spinnerController.dispose();
    _logoController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RdxLoadingScreen.backgroundColor,
      body: SizedBox.expand(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Logo container: 88 x 88
            ScaleTransition(
              scale: _logoAnimation,
              child: Container(
                width: 88,
                height: 88,
                margin: const EdgeInsets.only(bottom: 28),
                decoration: BoxDecoration(
                  color: const Color(0x14FFFFFF),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: const Color(0x24FFFFFF),
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: RdxLoadingScreen.primaryColor.withValues(
                        alpha: 0.18,
                      ),
                      blurRadius: 40,
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Image.asset(
                  widget.logoAsset,
                  width: 48,
                  height: 48,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) {
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ),

            // Brand name
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'RDX',
                style: TextStyle(
                  fontFamily: 'Roboto',
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2.4,
                ),
              ),
            ),

            // Tagline
            const Padding(
              padding: EdgeInsets.only(bottom: 36),
              child: Text(
                'Restaurant Admin',
                style: TextStyle(
                  fontFamily: 'Roboto',
                  color: Color(0x8CFFFFFF),
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  letterSpacing: 0.3,
                ),
              ),
            ),

            // Original HTML spinner: 28 x 28
            AnimatedBuilder(
              animation: _spinnerController,
              builder: (context, child) {
                return Transform.rotate(
                  angle: _spinnerController.value * 2 * math.pi,
                  child: child,
                );
              },
              child: CustomPaint(
                size: const Size(28, 28),
                painter: _RdxSpinnerPainter(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RdxSpinnerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 1.25;

    final trackPaint = Paint()
      ..color = const Color(0x1FFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;

    final activePaint = Paint()
      ..color = RdxLoadingScreen.primaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.square;

    canvas.drawCircle(center, radius, trackPaint);

    // Same short orange segment as the CSS border-top-color.
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi / 2,
      false,
      activePaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
