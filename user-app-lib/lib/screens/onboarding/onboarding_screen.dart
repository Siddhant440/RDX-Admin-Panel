import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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
/// - Pages slide slowly while their text and imagery animate into view.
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

class _OnboardingScreenState extends State<OnboardingScreen>
    with TickerProviderStateMixin {
  late final PageController _controller;
  late final AnimationController _screenEntranceController;
  late final Animation<Offset> _screenEntrance;
  late final AnimationController _initialTextController;
  late final Animation<double> _initialTextFade;
  late final AnimationController _buttonFadeController;
  late final Animation<double> _buttonFade;
  int _currentPage = 0;
  Timer? _initialRevealTimer;
  Timer? _autoSlideTimer;
  bool _lockedOnLast = false;
  bool _isAnimating = true;
  bool _initialEntranceFinished = false;
  bool _initialTextRevealFinished = false;
  bool _pageTransitionActive = false;
  bool _pageControlsRevealStarted = false;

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

  static const _pageDurationMilliseconds = 2400;
  static const _pageDuration =
      Duration(milliseconds: _pageDurationMilliseconds);
  static const _pageCurve = Curves.easeInOutCubic;
  static const _transitionButtonFadeOutDuration = Duration(milliseconds: 500);
  static const _transitionButtonFadeInDuration = Duration(milliseconds: 700);
  static const _initialRevealDelay = Duration(
    milliseconds: _pageDurationMilliseconds * 3 ~/ 4,
  );

  int get _lastIndex => _pages.length - 1;
  bool get _isLast => _currentPage >= _lastIndex;

  @override
  void initState() {
    super.initState();
    _controller = PageController();
    _screenEntranceController = AnimationController(
      vsync: this,
      duration: _pageDuration,
    );
    _screenEntrance = Tween<Offset>(
      begin: const Offset(1, 0),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _screenEntranceController,
        curve: _pageCurve,
      ),
    );
    _initialTextController = AnimationController(
      vsync: this,
      duration: _pageDuration,
    );
    _initialTextFade = CurvedAnimation(
      parent: _initialTextController,
      curve: _pageCurve,
    );
    _buttonFadeController = AnimationController(
      vsync: this,
      duration: _pageDuration,
      reverseDuration: _pageDuration,
      value: 0,
    );
    _buttonFade = CurvedAnimation(
      parent: _buttonFadeController,
      curve: _pageCurve,
    );
    _buttonFadeController.addStatusListener(_onButtonFadeStatus);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _screenEntranceController.addStatusListener(_onScreenEntranceStatus);
      _screenEntranceController.forward();
      _initialRevealTimer = Timer(_initialRevealDelay, _showInitialContent);
    });
  }

  void _showInitialContent() {
    if (!mounted) return;
    _initialTextController.forward().whenComplete(() {
      if (!mounted) return;
      setState(() => _initialTextRevealFinished = true);
    });
    _buttonFadeController.forward();
  }

  void _onButtonFadeStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed ||
        !_isAnimating ||
        _pageTransitionActive ||
        !mounted) {
      return;
    }
    setState(() => _isAnimating = false);
    _startAutoSlide();
  }

  void _onScreenEntranceStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    setState(() => _initialEntranceFinished = true);
  }

  @override
  void dispose() {
    _initialRevealTimer?.cancel();
    _autoSlideTimer?.cancel();
    _controller.dispose();
    _screenEntranceController.dispose();
    _initialTextController.dispose();
    _buttonFadeController.dispose();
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

    _beginPageTransition();
    await _controller.animateToPage(
      target,
      duration: _pageDuration,
      curve: _pageCurve,
    );
  }

  void _onPageChanged(int index) {
    _beginPageTransition();
    setState(() => _currentPage = index);
    if (_pageTransitionActive) _showCurrentPageControls();

    if (index >= _lastIndex) {
      _lockedOnLast = true;
      _stopAutoSlide();
    }
  }

  void _beginPageTransition() {
    if (_pageTransitionActive || !_initialTextRevealFinished) return;
    _pageTransitionActive = true;
    _pageControlsRevealStarted = false;
    _stopAutoSlide();
    setState(() => _isAnimating = true);
    _buttonFadeController.reverseDuration = _transitionButtonFadeOutDuration;
    _buttonFadeController.reverse();
  }

  void _showCurrentPageControls() {
    if (_pageControlsRevealStarted) return;
    _pageControlsRevealStarted = true;
    _buttonFadeController.duration = _transitionButtonFadeInDuration;
    _buttonFadeController.forward();
  }

  void _finishPageTransition() {
    _pageTransitionActive = false;
    _showCurrentPageControls();
    if (_buttonFadeController.status == AnimationStatus.completed) {
      _onButtonFadeStatus(AnimationStatus.completed);
    }
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification is UserScrollNotification &&
        notification.direction != ScrollDirection.idle) {
      _beginPageTransition();
    } else if (notification is ScrollUpdateNotification) {
      setState(() {});
    } else if (notification is ScrollEndNotification && _pageTransitionActive) {
      _finishPageTransition();
    }
    return false;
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
          // The text and image reveals are driven by each page's scroll progress.
          SlideTransition(
            position: _screenEntrance,
            child: NotificationListener<ScrollNotification>(
              onNotification: _onScrollNotification,
              child: PageView.builder(
                controller: _controller,
                itemCount: _pages.length,
                physics: _lockedOnLast || !_initialTextRevealFinished
                    ? const NeverScrollableScrollPhysics()
                    : const BouncingScrollPhysics(
                        parent: PageScrollPhysics(),
                      ),
                onPageChanged: _onPageChanged,
                itemBuilder: (context, index) {
                  return AnimatedBuilder(
                    animation: Listenable.merge(
                      [
                        _controller,
                        _initialTextController,
                        _screenEntranceController,
                      ],
                    ),
                    builder: (context, child) {
                      double page = _currentPage.toDouble();
                      if (_controller.hasClients &&
                          _controller.position.haveDimensions) {
                        page = _controller.page ?? page;
                      }

                      final distance = (page - index).abs();
                      final proximity = (1.0 - distance).clamp(0.0, 1.0);
                      final scale = 0.94 + (0.06 * proximity);
                      final pageReveal = _pageCurve.transform(proximity);
                      final textReveal =
                          index == 0 && !_initialTextRevealFinished
                              ? _initialTextFade.value
                              : pageReveal;
                      final imageReveal =
                          index == 0 && !_initialEntranceFinished
                              ? 1 - _screenEntrance.value.dx
                              : pageReveal;

                      return Transform.scale(
                        scale: scale,
                        alignment: Alignment.center,
                        child: _OnboardingPageContent(
                          page: _pages[index],
                          textReveal: textReveal,
                          imageReveal: imageReveal,
                          textComesFromRight: page <= index,
                        ),
                      );
                    },
                  );
                },
              ),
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
                    child: IgnorePointer(
                      ignoring: _isAnimating,
                      child: TextButton(
                        onPressed: _skipToLast,
                        child: FadeTransition(
                          opacity: _buttonFade,
                          child: Text(
                            'Skip',
                            style: AppTextStyles.bodySemi(context).copyWith(
                              color: AppColors.primaryRedDark,
                            ),
                          ),
                        ),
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
                  FadeTransition(
                    opacity: _buttonFade,
                    child: IgnorePointer(
                      ignoring: _isAnimating,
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
                                width: active ? context.w(22) : context.w(8),
                                height: context.h(6),
                                decoration: BoxDecoration(
                                  color: active
                                      ? AppColors.primaryRedDark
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
                  ),
                  FadeTransition(
                    opacity: _buttonFade,
                    child: IgnorePointer(
                      ignoring: _isAnimating,
                      child: CustomButton(
                        label: _isLast ? 'Get Started' : 'Continue',
                        color: AppColors.primaryRedDark,
                        labelChild: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 700),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          child: Text(
                            _isLast ? 'Get Started' : 'Continue',
                            key: ValueKey(_isLast),
                            style: AppTextStyles.bodySemi(context).copyWith(
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        trailingIcon: Icons.arrow_forward,
                        onPressed: _next,
                      ),
                    ),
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
  final double textReveal;
  final double imageReveal;
  final bool textComesFromRight;

  const _OnboardingPageContent({
    required this.page,
    required this.textReveal,
    required this.imageReveal,
    required this.textComesFromRight,
  });

  @override
  Widget build(BuildContext context) {
    final hasAsset = page.assetImage != null;
    final bottomReserve = context.h(160) + MediaQuery.paddingOf(context).bottom;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (hasAsset)
          ClipRect(
            child: Opacity(
              opacity: imageReveal,
              child: Transform.scale(
                scale: 1.1 - (0.1 * imageReveal),
                child: Image.asset(
                  page.assetImage!,
                  fit: BoxFit.cover,
                  width: double.infinity,
                  height: double.infinity,
                  errorBuilder: (_, __, ___) => _fallbackBackground(),
                ),
              ),
            ),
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
              child: Opacity(
                opacity: textReveal,
                child: Transform.translate(
                  offset: Offset(
                    textComesFromRight ? 18 * (1 - textReveal) : 0,
                    0,
                  ),
                  child: SizedBox(
                    width: double.infinity,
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
