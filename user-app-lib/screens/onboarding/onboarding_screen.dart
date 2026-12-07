import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../core/constants/storage_keys.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/responsive.dart';
import '../../widgets/custom_button.dart';

/// Three-page onboarding shown only once for first-time users.
/// Completion is persisted in Hive `onboarding_completed`).
///
/// - Auto-advances every 4 seconds until the last page.
/// - Skip jumps to the final (Get Started) page; Skip is hidden there.
/// - Once on the last page, user cannot swipe back.
/// - Pages cross-fade (fade out outgoing / fade in incoming) while sliding.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingPage {
  final String title;
  final String subtitle;
  final String? assetImage;

  const _OnboardingPage({
    required this.title,
    required this.subtitle,
    this.assetImage,
  });
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  late final PageController _controller;
  int _currentPage = 0;
  Timer? _autoSlideTimer;
  bool _lockedOnLast = false;
  bool _isAnimating = false;

  static const _pages = [
    _OnboardingPage(
      title: 'Find your next\nRDX favourite',
      subtitle:
          'Browse the menu, discover new favourites, and order straight from the app.',
      assetImage: 'assets/images/onboarding/onboard-1.png',
    ),
    _OnboardingPage(
      title: 'Know your total\nbefore you order',
      subtitle:
          'Apply available offers and review delivery fees and GST before placing your order.',
      assetImage: 'assets/images/onboarding/onboard-2.png',
    ),
    _OnboardingPage(
      title: 'Track every step.\nEarn as you go.',
      subtitle:
          'Follow live order updates, earn points on eligible delivered orders, and redeem them for future discounts.',
      assetImage: 'assets/images/onboarding/onboard-3.png',
    ),
  ];

  static const _pageDuration = Duration(milliseconds: 650);
  static const _pageCurve = Curves.easeInOutCubic;

  int get _lastIndex => _pages.length - 1;
  bool get _isLast => _currentPage >= _lastIndex;

  @override
  void initState() {
    super.initState();
    _controller = PageController();
    _startAutoSlide();
  }

  @override
  void dispose() {
    _autoSlideTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _startAutoSlide() {
    _autoSlideTimer?.cancel();
    if (_lockedOnLast || _isLast) return;

    _autoSlideTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || _lockedOnLast || _isLast || _isAnimating) return;
      _goToPage(_currentPage + 1);
    });
  }

  void _stopAutoSlide() {
    _autoSlideTimer?.cancel();
    _autoSlideTimer = null;
  }

  Future<void> _goToPage(int index) async {
    final target = index.clamp(0, _lastIndex);
    if (!_controller.hasClients) {
      setState(() => _currentPage = target);
      return;
    }

    if (target >= _lastIndex) {
      _lockedOnLast = true;
      _stopAutoSlide();
    }

    if (target == (_controller.page?.round() ?? _currentPage)) return;

    _isAnimating = true;
    await _controller.animateToPage(
      target,
      duration: _pageDuration,
      curve: _pageCurve,
    );
    if (mounted) _isAnimating = false;
  }

  void _onPageChanged(int index) {
    setState(() => _currentPage = index);

    if (index >= _lastIndex) {
      _lockedOnLast = true;
      _stopAutoSlide();
    } else if (!_lockedOnLast) {
      _startAutoSlide();
    }
  }

  /// Skip advances to the final Get Started slide (does not finish onboarding).
  void _skipToLast() {
    _lockedOnLast = true;
    _stopAutoSlide();
    _goToPage(_lastIndex);
  }

  Future<void> _finishOnboarding() async {
    _stopAutoSlide();
    await Hive.box<bool>(StorageKeys.preferencesBox).put(
      StorageKeys.onboardingCompleted,
      true,
    );
    if (!mounted) return;
    context.go(AppRoutes.login);
  }

  void _next() {
    if (_isLast) {
      _finishOnboarding();
    } else {
      _goToPage(_currentPage + 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Smooth PageView with per-page fade in/out driven by scroll position.
          NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              // Rebuild while scrolling so fade values stay in sync.
              if (notification is ScrollUpdateNotification) {
                setState(() {});
              }
              return false;
            },
            child: PageView.builder(
              controller: _controller,
              itemCount: _pages.length,
              physics: _lockedOnLast
                  ? const NeverScrollableScrollPhysics()
                  : const BouncingScrollPhysics(
                      parent: PageScrollPhysics(),
                    ),
              onPageChanged: _onPageChanged,
              itemBuilder: (context, index) {
                return AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) {
                    double page = _currentPage.toDouble();
                    if (_controller.hasClients &&
                        _controller.position.haveDimensions) {
                      page = _controller.page ?? page;
                    }

                    // Distance from this page's center (0 = fully visible).
                    final distance = (page - index).abs();
                    // Fade: fully opaque at center, transparent by ±1 page.
                    final opacity = (1.0 - distance).clamp(0.0, 1.0);
                    // Subtle scale for a softer handoff.
                    final scale = 0.94 + (0.06 * opacity);

                    return Opacity(
                      opacity: Curves.easeOut.transform(opacity),
                      child: Transform.scale(
                        scale: scale,
                        alignment: Alignment.center,
                        child: child,
                      ),
                    );
                  },
                  child: _OnboardingPageContent(page: _pages[index]),
                );
              },
            ),
          ),

          // Skip — only on non-final slides
          if (!_isLast)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: EdgeInsets.only(
                      top: context.h(4),
                      right: context.screenGutter,
                    ),
                    child: TextButton(
                      onPressed: _skipToLast,
                      child: Text(
                        'Skip',
                        style: AppTextStyles.bodySemi(context)
                            .copyWith(color: AppColors.textOnDark),
                      ),
                    ),
                  ),
                ),
              ),
            ),

          // Fixed bottom: indicators above button
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: EdgeInsets.fromLTRB(
                context.screenGutter,
                context.h(16),
                context.screenGutter,
                context.h(20) + bottomInset,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Fade dots out as the last page slides in.
                  Builder(
                    builder: (context) {
                      // Prefer live scroll position for a continuous fade while
                      // swiping; fall back to discrete page index.
                      double page = _currentPage.toDouble();
                      if (_controller.hasClients &&
                          _controller.position.haveDimensions) {
                        page = _controller.page ?? page;
                      }
                      // 1 while on pages 0..n-2, ramps to 0 across the
                      // final swipe (from lastIndex-1 → lastIndex).
                      final dotsOpacity =
                          (1.0 - (page - (_lastIndex - 1)).clamp(0.0, 1.0));

                      return AnimatedOpacity(
                        opacity: dotsOpacity,
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOut,
                        child: IgnorePointer(
                          ignoring: dotsOpacity < 0.05,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: List.generate(_pages.length, (i) {
                                  final active = i == _currentPage;
                                  return AnimatedContainer(
                                    duration: const Duration(milliseconds: 350),
                                    curve: Curves.easeInOutCubic,
                                    margin: EdgeInsets.symmetric(
                                      horizontal: context.w(4),
                                    ),
                                    width:
                                        active ? context.w(22) : context.w(8),
                                    height: context.h(6),
                                    decoration: BoxDecoration(
                                      color: active
                                          ? AppColors.primaryRed
                                          : AppColors.textPrimary
                                              .withValues(alpha: 0.35),
                                      borderRadius:
                                          BorderRadius.circular(context.w(4)),
                                    ),
                                  );
                                }),
                              ),
                              SizedBox(height: context.h(20)),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  CustomButton(
                    label: _isLast ? 'Get Started' : 'Continue',
                    trailingIcon: Icons.arrow_forward,
                    onPressed: _next,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OnboardingPageContent extends StatelessWidget {
  final _OnboardingPage page;

  const _OnboardingPageContent({required this.page});

  @override
  Widget build(BuildContext context) {
    final hasAsset = page.assetImage != null;
    final bottomReserve = context.h(160) + MediaQuery.paddingOf(context).bottom;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (hasAsset)
          Image.asset(
            page.assetImage!,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            errorBuilder: (_, __, ___) => _fallbackBackground(),
          )
        else
          _fallbackBackground(),
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.transparent,
                Colors.transparent,
                Color.fromRGBO(0, 0, 0, 0.25),
                Color.fromRGBO(0, 0, 0, 0.85),
                Color.fromRGBO(0, 0, 0, 0.95),
              ],
              stops: [0.0, 0.35, 0.55, 0.8, 1.0],
            ),
          ),
        ),
        Positioned(
          left: context.screenGutter,
          right: context.screenGutter,
          bottom: bottomReserve,
          child: Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    page.title,
                    style: AppTextStyles.h1(context).copyWith(
                      color: AppColors.textPrimary,
                      height: 1.15,
                    ),
                  ),
                  SizedBox(height: context.h(10)),
                  Text(
                    page.subtitle,
                    style: AppTextStyles.bodyLarge(context).copyWith(
                      color: AppColors.textOnDark,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _fallbackBackground() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF1A0605),
            Color(0xFF000000),
            Color(0xFF0D0605),
          ],
        ),
      ),
    );
  }
}