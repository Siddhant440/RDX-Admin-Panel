import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:rdx_app/core/router/app_router.dart';
import 'package:rdx_app/core/theme/app_colors.dart';
import 'package:rdx_app/core/theme/text_styles.dart';
import 'package:rdx_app/core/utils/responsive.dart';
import 'package:rdx_app/screens/home/widgets/video_promo_cache.dart';
import 'package:video_player/video_player.dart';

/// An auto-advancing, crossfading carousel of promotional videos that
/// plays locally cached copies of Firebase Storage videos.
///
/// The visible page and its immediate neighbors are kept ready. Older
/// controllers are disposed to bound native video buffer usage.
class VideoPromoCarousel extends StatefulWidget {
  final bool isActive;

  const VideoPromoCarousel({
    super.key,
    this.isActive = true,
  });

  @override
  State<VideoPromoCarousel> createState() => _VideoPromoCarouselState();
}

class _VideoPromoCarouselState extends State<VideoPromoCarousel>
    with WidgetsBindingObserver {
  GoRouterDelegate? _routerDelegate;
  final ValueNotifier<int> _currentPage = ValueNotifier<int>(0);

  final Map<int, VideoPlayerController> _controllers = {};
  final Map<int, Future<void>> _initFutures = {};
  final Map<int, bool> _muted = {};

  Timer? _autoAdvanceTimer;
  List<CachedPromoVideo> _videos = const [];
  int _itemCount = 0;
  bool _isAppActive = true;
  bool _isRouteVisible = false;
  bool _isRouteCurrent = true;
  bool _isLoadingVideos = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updatePlayback();
    });
  }

  @override
  void didUpdateWidget(covariant VideoPromoCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive != widget.isActive) _updatePlayback();
  }

  Future<void> _loadVideos() async {
    if (_isLoadingVideos || !_canPlay) return;
    _isLoadingVideos = true;
    try {
      final videos = await VideoPromoCache.instance.loadVideos(
        onCachedVideos: _setVideos,
      );
      _setVideos(videos);
    } catch (error) {
      debugPrint('[VideoPromo] Failed to load cached videos: $error');
    } finally {
      _isLoadingVideos = false;
    }
  }

  void _setVideos(List<CachedPromoVideo> videos) {
    if (!mounted) return;
    final unchanged = _videos.length == videos.length &&
        List.generate(videos.length, (index) {
          final previous = _videos[index];
          final updated = videos[index];
          return previous.name == updated.name &&
              previous.caption == updated.caption &&
              previous.mediaSignature == updated.mediaSignature;
        }).every((same) => same);
    if (unchanged) return;

    for (final controller in _controllers.values) {
      unawaited(controller.dispose());
    }
    _controllers.clear();
    _initFutures.clear();
    _muted.clear();
    _currentPage.value = 0;
    setState(() {
      _videos = videos;
      _itemCount = videos.length;
    });
    if (_itemCount > 0 && _canPlay) {
      _updatePlayback();
    } else if (!_canPlay) {
      _stopAndReleasePlayers();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final routerDelegate = GoRouter.of(context).routerDelegate;
    if (_routerDelegate != routerDelegate) {
      _routerDelegate?.removeListener(_handleRouteChange);
      _routerDelegate = routerDelegate..addListener(_handleRouteChange);
    }
    // False when any route/sheet is pushed above this page in the same navigator.
    final isCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    if (_isRouteCurrent != isCurrent) {
      _isRouteCurrent = isCurrent;
    }
    _handleRouteChange();
  }

  @override
  void dispose() {
    _autoAdvanceTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _routerDelegate?.removeListener(_handleRouteChange);
    for (final c in _controllers.values) {
      unawaited(c.dispose());
    }
    _controllers.clear();
    _currentPage.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isAppActive = state == AppLifecycleState.resumed;
    _updatePlayback();
  }

  /// Only play when: app resumed, home is the active location, this route is
  /// the top-most route (nothing pushed above), and the parent says active.
  bool get _canPlay =>
      _isAppActive && _isRouteVisible && _isRouteCurrent && widget.isActive;

  bool _isHomeLocation(String? path) {
    if (path == null) return false;
    final home = AppRoutes.home;
    // Exact home only — any nested / pushed path must stop videos.
    return path == home ||
        path == '$home/' ||
        (home == '/' && (path.isEmpty || path == '/'));
  }

  void _handleRouteChange() {
    final path = _routerDelegate?.currentConfiguration.uri.path;
    final isHomeRoute = _isHomeLocation(path);
    if (mounted) {
      // Refresh cover state whenever the router notifies (push / pop / tab).
      _isRouteCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    }
    _isRouteVisible = isHomeRoute;
    _updatePlayback();
  }

  void _stopAndReleasePlayers() {
    _autoAdvanceTimer?.cancel();
    _autoAdvanceTimer = null;
    // Dispose every controller so native buffers are freed immediately.
    final all = _controllers.values.toList();
    _controllers.clear();
    _initFutures.clear();
    _muted.clear();
    for (final controller in all) {
      unawaited(() async {
        try {
          if (controller.value.isInitialized) {
            await controller.pause();
          }
        } catch (_) {}
        await controller.dispose();
      }());
    }
  }

  void _updatePlayback() {
    if (_canPlay) {
      if (_videos.isEmpty) {
        unawaited(_loadVideos());
        return;
      }
      _preloadAround(_currentPage.value);
      _playCurrent();
      _startAutoAdvance();
    } else {
      _stopAndReleasePlayers();
    }
  }

  void _startAutoAdvance() {
    _autoAdvanceTimer?.cancel();
    if (_itemCount <= 1 || !_canPlay) return;
    _autoAdvanceTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!_canPlay || !mounted) return;
      _onPageChanged((_currentPage.value + 1) % _itemCount);
    });
  }

  void _disposeControllersOutside(Set<int> retainedIndices) {
    final expiredIndices = _controllers.keys
        .where((index) => !retainedIndices.contains(index))
        .toList();

    for (final index in expiredIndices) {
      final controller = _controllers.remove(index);
      _initFutures.remove(index);
      _muted.remove(index);
      if (controller != null) unawaited(controller.dispose());
    }
  }

  Future<void> _ensureController(int logicalIndex) async {
    // Never allocate players when home is covered by another screen.
    if (!_canPlay) return;
    if (_controllers.containsKey(logicalIndex)) return;
    if (logicalIndex < 0 || logicalIndex >= _videos.length) return;

    final video = _videos[logicalIndex];
    final controller = VideoPlayerController.file(video.file);
    _controllers[logicalIndex] = controller;
    _muted[logicalIndex] = true;

    final init = controller.initialize().then((_) {
      // Route may have changed while initializing — drop the player.
      if (!mounted || !_canPlay || _controllers[logicalIndex] != controller) {
        unawaited(controller.dispose());
        _controllers.remove(logicalIndex);
        _initFutures.remove(logicalIndex);
        _muted.remove(logicalIndex);
        return;
      }
      controller
        ..setLooping(true)
        ..setVolume(0);
      setState(() {});
      if (logicalIndex == _currentPage.value % _itemCount) {
        _playCurrent();
      }
    }).catchError((Object e) {
      if (_controllers[logicalIndex] == controller) {
        debugPrint('[VideoPromo] Init failed for ${video.name}: $e');
      }
    });

    _initFutures[logicalIndex] = init;
    await init;
  }

  void _preloadAround(int pageIndex) {
    if (!_canPlay || _itemCount == 0) return;
    final logical = pageIndex % _itemCount;
    final retainedIndices = <int>{};
    for (final offset in [-1, 0, 1]) {
      final idx = (logical + offset) % _itemCount;
      if (idx < 0) continue;
      retainedIndices.add(idx);
    }
    _disposeControllersOutside(retainedIndices);
    for (final idx in retainedIndices) {
      unawaited(_ensureController(idx));
    }
  }

  void _playCurrent() {
    if (!_canPlay || _itemCount == 0) return;
    final logical = _currentPage.value % _itemCount;
    final controller = _controllers[logical];
    if (controller != null &&
        controller.value.isInitialized &&
        !controller.value.isPlaying) {
      controller.play();
    }
  }

  void _onPageChanged(int page) {
    if (_itemCount == 0) return;
    final previous = _currentPage.value;
    if (previous == page) return;
    _currentPage.value = page;
    setState(() {});

    final prevCtrl = _controllers[previous];
    if (prevCtrl != null && prevCtrl.value.isPlaying) {
      prevCtrl.pause();
    }

    _preloadAround(page);
    _playCurrent();
    _startAutoAdvance();
  }

  void _toggleMute(int logicalIndex) {
    final controller = _controllers[logicalIndex];
    if (controller == null || !controller.value.isInitialized) return;
    final currentlyMuted = _muted[logicalIndex] ?? true;
    controller.setVolume(currentlyMuted ? 1.0 : 0.0);
    setState(() {
      _muted[logicalIndex] = !currentlyMuted;
    });
  }

  @override
  Widget build(BuildContext context) {
    final height = context.h(320);
    if (!widget.isActive || _itemCount == 0) {
      return SizedBox(
          height: height, child: const ColoredBox(color: Colors.black));
    }
    final currentIndex = _currentPage.value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: height,
          width: double.infinity,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 700),
            switchInCurve: Curves.easeInOut,
            switchOutCurve: Curves.easeInOut,
            layoutBuilder: (currentChild, previousChildren) => Stack(
              fit: StackFit.expand,
              children: [
                ...previousChildren,
                if (currentChild != null) currentChild,
              ],
            ),
            transitionBuilder: (child, animation) =>
                FadeTransition(opacity: animation, child: child),
            child: _VideoPage(
              key: ValueKey<int>(currentIndex),
              logicalIndex: currentIndex,
              caption: _videos[currentIndex].caption,
              height: height,
              ensureController: () => _ensureController(currentIndex),
              controller: _controllers[currentIndex],
              initFuture: _initFutures[currentIndex],
              isMuted: _muted[currentIndex] ?? true,
              onToggleMute: () => _toggleMute(currentIndex),
            ),
          ),
        ),
      ],
    );
  }
}

class _VideoPage extends StatelessWidget {
  const _VideoPage({
    super.key,
    required this.logicalIndex,
    required this.caption,
    required this.height,
    required this.ensureController,
    required this.controller,
    required this.initFuture,
    required this.isMuted,
    required this.onToggleMute,
  });

  final int logicalIndex;
  final String caption;
  final double height;
  final Future<void> Function() ensureController;
  final VideoPlayerController? controller;
  final Future<void>? initFuture;
  final bool isMuted;
  final VoidCallback onToggleMute;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: initFuture ?? ensureController(),
      builder: (context, snapshot) {
        final ready = controller != null &&
            controller!.value.isInitialized &&
            snapshot.connectionState == ConnectionState.done;

        return ClipRRect(
          borderRadius: BorderRadius.vertical(
            bottom: Radius.circular(context.w(16)),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (ready)
                FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: controller!.value.size.width,
                    height: controller!.value.size.height,
                    child: VideoPlayer(controller!),
                  ),
                )
              else
                const ColoredBox(color: Colors.black),

              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: context.h(130),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.72),
                        Colors.black.withValues(alpha: 0.32),
                        Colors.transparent,
                      ],
                      stops: const [0, 0.58, 1],
                    ),
                  ),
                ),
              ),

              // Fade a darker overlay upward from the bottom of the video.
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: context.h(96),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.65),
                      ],
                    ),
                  ),
                ),
              ),

              // Mute / unmute
              /*
              Positioned(
                right: context.w(12),
                bottom: context.h(12),
                child: Material(
                  color: Colors.black.withValues(alpha: 0.45),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: ready ? onToggleMute : null,
                    child: Padding(
                      padding: EdgeInsets.all(context.w(8)),
                      child: Icon(
                        isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                        color: AppColors.textPrimary,
                        size: context.w(20),
                      ),
                    ),
                  ),
                ),
              ),
              */

              // Optional label
              Positioned(
                left: context.w(12),
                right: context.w(12),
                bottom: context.h(24),
                child: Text(
                  caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.overline(context).copyWith(
                    color: AppColors.textOnDark,
                    shadows: const [
                      Shadow(
                        blurRadius: 3,
                        color: AppColors.overlayDark,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
