import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/responsive.dart';
import '../../core/router/app_router.dart';
import '../../core/constants/storage_keys.dart';
import '../../providers/auth_provider.dart';
import '../../providers/bootstrap_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/first_login_setup_service.dart';
import '../../services/referral_service.dart';

/// Splash sequence (one master timeline, ~2.4s, then a short exit):
///
///  1. A soft glow warms up behind the logo.
///  2. The logo pops in: scale-up with a slight overshoot + blur-to-sharp.
///  3. Soft colour waves rise behind the logo and drift sideways while their
///     colour slowly cycles (the "one memorable moment").
///  4. A single light sweep glides across the logo.
///  5. The slogan rises into place word by word, each word masked so it
///     slides up out of nowhere.
///  6. Content eases out and we navigate.
///
/// Session lookup runs in parallel with the animation, so there's no extra
/// wait after the intro finishes.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with TickerProviderStateMixin {
  static const _words = ['We', 'Serve', 'Passion'];
  static const _introDuration = Duration(milliseconds: 2400);
  static const _holdAfterIntro = Duration(milliseconds: 1350);

  /// Drives the whole intro. Everything below is an Interval of this.
  late final AnimationController _intro;

  /// Fade/scale-out right before leaving the screen.
  late final AnimationController _exit;

  /// Loops forever; drives the drifting + colour-cycling background waves.
  late final AnimationController _waves;

  /// Colours the waves cycle through. Tweak to taste.
  static const _wavePalette = [
    Color(0xFFFF3B47),
    Color(0xFFFF8A2B),
    Color(0xFFFFC83D),
    Color(0xFFFF4D8D),
  ];

  late final Animation<double> _logoOpacity;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoBlur;
  late final Animation<double> _waveReveal;
  late final Animation<double> _shine;
  late final List<Animation<double>> _wordReveal;

  @override
  void initState() {
    super.initState();

    _intro = AnimationController(vsync: this, duration: _introDuration);
    _exit = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _waves = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 9),
    );

    // A slice of the master timeline (0..1) with its own easing.
    Animation<double> segment(double begin, double end, Curve curve) =>
        _intro.drive(CurveTween(curve: Interval(begin, end, curve: curve)));

    // ── Timeline tweak sheet ────────────────────────────────────────────
    _logoOpacity = segment(0.04, 0.24, Curves.easeOut);
    _logoScale = _intro.drive(
      Tween<double>(begin: 0.70, end: 1.0).chain(
        CurveTween(
            curve: const Interval(0.04, 0.46, curve: Curves.easeOutBack)),
      ),
    );
    _logoBlur = _intro.drive(
      Tween<double>(begin: 16, end: 0).chain(
        CurveTween(curve: const Interval(0.04, 0.40, curve: Curves.easeOut)),
      ),
    );
    _waveReveal = segment(0.00, 0.55, Curves.easeOutCubic);
    _shine = segment(0.46, 0.72, Curves.easeInOut);
    _wordReveal = List.generate(_words.length, (i) {
      final start = 0.54 + i * 0.09;
      return segment(start, start + 0.26, Curves.easeOutCubic);
    });
    // ────────────────────────────────────────────────────────────────────

    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  Future<void> _run() async {
    if (!mounted) return;
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    // Resolve where to go while the animation plays.
    final destination = _resolveDestination();

    if (reduceMotion) {
      // Respect the OS "reduce motion" setting: show the final frame briefly.
      _intro.value = 1;
      await Future.delayed(const Duration(milliseconds: 1600));
    } else {
      _waves.repeat();
      await _intro.forward();
      await Future.delayed(_holdAfterIntro);
    }

    final route = await destination;
    if (!mounted) return;

    if (!reduceMotion) {
      await _exit.forward();
      if (!mounted) return;
    }

    _goTo(route);
  }

  /// Same routing rules as before, just decoupled from the animation.
  Future<String> _resolveDestination() async {
    var isLoggedIn = false;
    try {
      isLoggedIn = (await ref.read(authStateProvider.future)) != null;
    } catch (_) {
      // If the session lookup fails, treat the user as signed out.
    }

    // Screen was disposed while we were waiting; the result won't be used.
    if (!mounted) return AppRoutes.login;

    if (isLoggedIn) {
      try {
        final referralOverview = await ReferralService().getOverview();
        if (referralOverview.opportunityOpen) {
          return AppRoutes.firstLoginReferral;
        }
      } catch (error) {
        debugPrint(
            '[Referral] Could not check first-login opportunity: $error');
      }

      if (await FirstLoginSetupService.shouldShowProfileSetup) {
        return AppRoutes.firstLoginSetup;
      }
      // Theme selection screen disabled for first-time login
      // if (!await FirstLoginSetupService.isThemeModeSelected) {
      //   return AppRoutes.firstLoginTheme;
      // }
      return AppRoutes.home;
    }

    final onboardingCompleted = Hive.box<bool>(StorageKeys.preferencesBox)
            .get(StorageKeys.onboardingCompleted) ??
        false;
    return onboardingCompleted ? AppRoutes.login : AppRoutes.onboarding;
  }

  void _goTo(String route) {
    if (route == AppRoutes.home) {
      unawaited(
          ref.read(appBootstrapProvider.future).catchError((Object _) {}));
    }
    context.go(route);
  }

  @override
  void dispose() {
    _intro.dispose();
    _exit.dispose();
    _waves.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final logoHeight = context.h(160); // design px → scales cleanly

    // Default is dark (ThemeModeController falls back to ThemeMode.dark).
    // Light mode uses the black logo so it stays visible on a light splash.
    final isDark = ref.watch(isDarkModeProvider);
    final logoAsset = isDark
        ? 'assets/images/logo/rdx_logo.png'
        : 'assets/images/logo/rdx_logo_black.png';

    final sloganStyle = AppTextStyles.body(context).copyWith(
      color: isDark ? AppColors.textPrimary : const Color(0xFF1A1A1A),
    );

    // Built once; the animated wrappers below reuse it every frame.
    final logo = Image.asset(
      logoAsset,
      height: logoHeight,
      fit: BoxFit.contain,
    );

    final splashDecoration = isDark
        ? const BoxDecoration(gradient: AppColors.splashGradient)
        : const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFF7F7F7), Color(0xFFFFFFFF)],
            ),
          );

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: splashDecoration,
        // The waves are painted behind the child, so logo and slogan stay a
        // plain Column with nothing stacked over or under them.
        child: CustomPaint(
          painter: _WavePainter(
            time: _waves,
            reveal: _waveReveal,
            exit: _exit,
            palette: _wavePalette,
          ),
          child: Center(
            child: AnimatedBuilder(
              animation: _exit,
              builder: (context, child) {
                final t = Curves.easeIn.transform(_exit.value);
                return Opacity(
                  opacity: 1 - t,
                  child: Transform.scale(scale: 1 + 0.06 * t, child: child),
                );
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildLogoStage(
                    logo: logo,
                    logoHeight: logoHeight,
                  ),
                  SizedBox(height: context.h(2)),
                  _buildSlogan(sloganStyle),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLogoStage({
    required Widget logo,
    required double logoHeight,
  }) {
    return SizedBox(
      height: logoHeight,
      child: ClipRect(
        child: Center(
          child: AnimatedBuilder(
            animation: _intro,
            child: logo,
            builder: (context, child) {
              final slide = -1.2 + 2.4 * _shine.value;
              final sigma = _logoBlur.value;
              return Opacity(
                opacity: _logoOpacity.value,
                child: Transform.scale(
                  scale: _logoScale.value,
                  child: ShaderMask(
                    blendMode: BlendMode.srcATop,
                    shaderCallback: (bounds) => LinearGradient(
                      begin: const Alignment(-1, -0.3),
                      end: const Alignment(1, 0.3),
                      colors: const [
                        Color(0x00FFFFFF),
                        Color(0x80FFFFFF),
                        Color(0x00FFFFFF),
                      ],
                      stops: const [0.35, 0.5, 0.65],
                      transform: _SlideGradientTransform(slide),
                    ).createShader(bounds),
                    child: ImageFiltered(
                      imageFilter: ImageFilter.blur(
                        sigmaX: sigma,
                        sigmaY: sigma,
                        tileMode: TileMode.decal,
                      ),
                      child: child,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildSlogan(TextStyle style) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < _words.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          _RevealWord(
            text: _words[i],
            animation: _wordReveal[i],
            style: style,
          ),
        ],
      ],
    );
  }
}

/// A word that slides up from behind an invisible mask.
class _RevealWord extends StatelessWidget {
  const _RevealWord({
    required this.text,
    required this.animation,
    required this.style,
  });

  final String text;
  final Animation<double> animation;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: AnimatedBuilder(
        animation: animation,
        child: Text(text, style: style),
        builder: (context, child) {
          final t = animation.value;
          return FractionalTranslation(
            translation: Offset(0, 1 - t),
            child: Opacity(opacity: t, child: child),
          );
        },
      ),
    );
  }
}

class _WaveLayer {
  const _WaveLayer({
    required this.y,
    required this.amp,
    required this.waves,
    required this.drift,
    required this.hue,
    required this.alpha,
  });

  final double y; // vertical position, fraction of height
  final double amp; // wave height, fraction of height
  final double waves; // crests across the screen
  final int drift; // whole cycles per loop (sign = direction)
  final double hue; // offset into the colour palette (0..1)
  final double alpha; // peak opacity
}

/// Three layered waves that drift sideways while their colour slowly cycles
/// through [palette]. Each is a soft vertical gradient, so it stays minimal.
class _WavePainter extends CustomPainter {
  _WavePainter({
    required this.time,
    required this.reveal,
    required this.exit,
    required this.palette,
  }) : super(repaint: Listenable.merge([time, reveal, exit]));

  static const _layers = [
    _WaveLayer(
        y: 0.74, amp: 0.028, waves: 1.2, drift: 1, hue: 0.00, alpha: 0.26),
    _WaveLayer(
        y: 0.81, amp: 0.034, waves: 1.6, drift: -2, hue: 0.33, alpha: 0.20),
    _WaveLayer(
        y: 0.88, amp: 0.024, waves: 2.2, drift: 3, hue: 0.66, alpha: 0.16),
  ];

  final Animation<double> time;
  final Animation<double> reveal;
  final Animation<double> exit;
  final List<Color> palette;

  Color _colorAt(double t) {
    final pos = (t % 1.0) * palette.length;
    final i = pos.floor() % palette.length;
    return Color.lerp(
      palette[i],
      palette[(i + 1) % palette.length],
      pos - pos.floor(),
    )!;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final fade = 1 - Curves.easeIn.transform(exit.value);
    final r = reveal.value;
    if (r <= 0 || fade <= 0) return;

    final w = size.width;
    final h = size.height;

    for (final l in _layers) {
      final color = _colorAt(time.value + l.hue);
      final baseY = h * l.y + (1 - r) * h * 0.18; // rises into place
      final amp = h * l.amp * r;
      final phase = time.value * l.drift;

      final path = Path()..moveTo(0, h);
      for (double x = 0; x <= w + 6; x += 6) {
        final y =
            baseY + amp * math.sin(2 * math.pi * (x / w * l.waves + phase));
        path.lineTo(x, y);
      }
      path
        ..lineTo(w + 6, h)
        ..close();

      final rect = Rect.fromLTWH(0, baseY - amp, w, h - baseY + amp);
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              color.withAlpha((l.alpha * r * fade * 255).round()),
              color.withAlpha(0),
            ],
          ).createShader(rect),
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.palette != palette;
}

/// Slides a gradient horizontally by a fraction of the shaded area's width.
class _SlideGradientTransform extends GradientTransform {
  const _SlideGradientTransform(this.slide);

  final double slide;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    return Matrix4.translationValues(bounds.width * slide, 0, 0);
  }
}
