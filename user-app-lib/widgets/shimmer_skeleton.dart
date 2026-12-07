import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/utils/responsive.dart';

/// Lightweight shimmer base — pure Flutter, no external package.
class Shimmer extends StatefulWidget {
  final Widget child;
  final Duration duration;

  const Shimmer({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 1400),
  });

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration)
      ..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            final t = _controller.value;
            return LinearGradient(
              begin: Alignment(-1.0 - t * 2, 0),
              end: Alignment(1.0 + t * 2, 0),
              colors: const [
                AppColors.surfaceElevated,
                AppColors.borderStrong,
                AppColors.surfaceElevated,
              ],
              stops: const [0.25, 0.5, 0.75],
            ).createShader(bounds);
          },
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

class ShimmerBox extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;

  const ShimmerBox({
    super.key,
    this.width,
    required this.height,
    this.radius = 10,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

class ShimmerCircle extends StatelessWidget {
  final double size;

  const ShimmerCircle({super.key, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        color: AppColors.surfaceLight,
        shape: BoxShape.circle,
      ),
    );
  }
}

/// Generic fallback shimmer for loading states without a screen-specific
/// skeleton. Main screens should use their matching layouts from
/// `screen_loading_shimmers.dart`.
class AppLoadingShimmer extends StatelessWidget {
  /// When true, fills remaining space inside a parent that already has padding.
  final bool embedded;

  const AppLoadingShimmer({
    super.key,
    this.embedded = false,
  });

  @override
  Widget build(BuildContext context) {
    final content = Shimmer(
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: embedded ? 0 : context.screenGutter,
          vertical: context.h(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ShimmerCircle(size: context.h(40)),
                SizedBox(width: context.w(12)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ShimmerBox(
                        width: context.w(160),
                        height: context.h(16),
                      ),
                      SizedBox(height: context.h(6)),
                      ShimmerBox(
                        width: context.w(100),
                        height: context.h(12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: context.h(24)),
            ShimmerBox(
              width: double.infinity,
              height: context.h(160),
              radius: 16,
            ),
            SizedBox(height: context.h(20)),
            ShimmerBox(width: context.w(120), height: context.h(14)),
            SizedBox(height: context.h(12)),
            ...List.generate(4, (_) {
              return Padding(
                padding: EdgeInsets.only(bottom: context.h(12)),
                child: Container(
                  padding: EdgeInsets.all(context.w(14)),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(context.w(14)),
                  ),
                  child: Row(
                    children: [
                      ShimmerBox(
                        width: context.h(64),
                        height: context.h(64),
                        radius: 12,
                      ),
                      SizedBox(width: context.w(14)),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ShimmerBox(
                              width: double.infinity,
                              height: context.h(14),
                            ),
                            SizedBox(height: context.h(8)),
                            ShimmerBox(
                              width: context.w(140),
                              height: context.h(12),
                            ),
                            SizedBox(height: context.h(8)),
                            ShimmerBox(
                              width: context.w(80),
                              height: context.h(12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );

    if (embedded) {
      return SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: content,
      );
    }

    return SizedBox.expand(
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: content,
      ),
    );
  }
}

// Backwards-compatible aliases for older call sites.
class ProductGridShimmer extends StatelessWidget {
  final int itemCount;
  final double imageHeight;

  const ProductGridShimmer({
    super.key,
    this.itemCount = 6,
    this.imageHeight = 155,
  });

  @override
  Widget build(BuildContext context) => const AppLoadingShimmer(embedded: true);
}

class CarouselShimmer extends StatelessWidget {
  final double height;

  const CarouselShimmer({super.key, this.height = 200});

  @override
  Widget build(BuildContext context) => const AppLoadingShimmer(embedded: true);
}

class QuickPicksShimmer extends StatelessWidget {
  const QuickPicksShimmer({super.key});

  @override
  Widget build(BuildContext context) => const AppLoadingShimmer(embedded: true);
}

class FilterChipsShimmer extends StatelessWidget {
  final int count;

  const FilterChipsShimmer({super.key, this.count = 5});

  @override
  Widget build(BuildContext context) => const AppLoadingShimmer(embedded: true);
}

class CouponListShimmer extends StatelessWidget {
  final int itemCount;

  const CouponListShimmer({super.key, this.itemCount = 5});

  @override
  Widget build(BuildContext context) => const AppLoadingShimmer(embedded: true);
}

class OrderListShimmer extends StatelessWidget {
  final int itemCount;

  const OrderListShimmer({super.key, this.itemCount = 4});

  @override
  Widget build(BuildContext context) => const AppLoadingShimmer(embedded: true);
}

class ProfileHeaderShimmer extends StatelessWidget {
  const ProfileHeaderShimmer({super.key});

  @override
  Widget build(BuildContext context) => const AppLoadingShimmer(embedded: true);
}

class AddressListShimmer extends StatelessWidget {
  final int itemCount;

  const AddressListShimmer({super.key, this.itemCount = 3});

  @override
  Widget build(BuildContext context) => const AppLoadingShimmer(embedded: true);
}

class HorizontalProductShimmer extends StatelessWidget {
  final int itemCount;

  const HorizontalProductShimmer({super.key, this.itemCount = 3});

  @override
  Widget build(BuildContext context) => const AppLoadingShimmer(embedded: true);
}

class PageShimmer extends StatelessWidget {
  final Widget child;

  const PageShimmer({super.key, required this.child});

  @override
  Widget build(BuildContext context) => const AppLoadingShimmer();
}
