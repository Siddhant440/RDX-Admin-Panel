import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/utils/responsive.dart';
import '../screens/main/main_bottom_nav.dart';
import 'shimmer_skeleton.dart';

class HomeScreenShimmer extends StatelessWidget {
  const HomeScreenShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    final gutter = context.screenGutter;
    return Shimmer(
      child: ListView.separated(
        padding: EdgeInsets.fromLTRB(
          gutter,
          context.h(12),
          gutter,
          context.h(24),
        ),
        itemCount: 8,
        separatorBuilder: (context, index) => SizedBox(height: context.h(18)),
        itemBuilder: (context, index) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ShimmerBox(
              height: context.h(112),
              radius: context.w(12),
            ),
            SizedBox(height: context.h(10)),
            ShimmerBox(
              width: context.w(190),
              height: context.h(10),
            ),
            SizedBox(height: context.h(6)),
            ShimmerBox(
              width: context.w(125),
              height: context.h(8),
            ),
          ],
        ),
      ),
    );
  }
}

class QuickPicksLoadingShimmer extends StatelessWidget {
  const QuickPicksLoadingShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final gap = context.w(12);
          final tileWidth = (constraints.maxWidth - gap * 3) / 4;
          return Row(
            children: List.generate(4, (index) {
              return Padding(
                padding: EdgeInsets.only(right: index == 3 ? 0 : gap),
                child: SizedBox(
                  width: tileWidth,
                  child: Column(
                    children: [
                      ShimmerBox(
                        width: tileWidth * 0.88,
                        height: tileWidth * 0.88,
                        radius: tileWidth * 0.22,
                      ),
                      SizedBox(height: context.h(8)),
                      ShimmerBox(
                        width: tileWidth * 0.72,
                        height: context.h(10),
                      ),
                    ],
                  ),
                ),
              );
            }),
          );
        },
      ),
    );
  }
}

class HomeProductCarouselLoadingShimmer extends StatelessWidget {
  const HomeProductCarouselLoadingShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: SizedBox(
        height: context.h(220),
        width: double.infinity,
        child: Stack(
          children: [
            Positioned.fill(
              child: ShimmerBox(
                height: context.h(220),
                radius: context.w(16),
              ),
            ),
            Positioned(
              left: context.w(16),
              bottom: context.h(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ShimmerBox(width: context.w(118), height: context.h(11)),
                  SizedBox(height: context.h(8)),
                  ShimmerBox(width: context.w(176), height: context.h(18)),
                  SizedBox(height: context.h(9)),
                  ShimmerBox(width: context.w(70), height: context.h(13)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PromoCarouselLoadingShimmer extends StatelessWidget {
  final double height;

  const PromoCarouselLoadingShimmer({
    super.key,
    required this.height,
  });

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          children: [
            Positioned.fill(
              child: ShimmerBox(height: height, radius: context.w(16)),
            ),
            Positioned(
              left: context.w(16),
              top: context.h(14),
              child: ShimmerBox(
                width: context.w(70),
                height: context.h(24),
                radius: 16,
              ),
            ),
            Positioned(
              left: context.w(16),
              bottom: context.h(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ShimmerBox(width: context.w(152), height: context.h(18)),
                  SizedBox(height: context.h(8)),
                  ShimmerBox(width: context.w(190), height: context.h(12)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MenuFilterLoadingShimmer extends StatelessWidget {
  const MenuFilterLoadingShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: SizedBox(
        height: context.h(40),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ShimmerBox(
                width: context.w(62),
                height: context.h(32),
                radius: 20,
              ),
              SizedBox(width: context.w(8)),
              ShimmerBox(
                width: context.w(82),
                height: context.h(32),
                radius: 20,
              ),
              SizedBox(width: context.w(8)),
              ShimmerBox(
                width: context.w(76),
                height: context.h(32),
                radius: 20,
              ),
              SizedBox(width: context.w(8)),
              ShimmerBox(
                width: context.w(88),
                height: context.h(32),
                radius: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MenuCatalogLoadingShimmer extends StatelessWidget {
  final int itemCount;

  const MenuCatalogLoadingShimmer({
    super.key,
    this.itemCount = 4,
  });

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: SingleChildScrollView(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final spacing = context.w(10);
            final width = (constraints.maxWidth - spacing) / 2;
            return Wrap(
              spacing: spacing,
              runSpacing: context.h(8),
              children: List.generate(
                itemCount,
                (_) => SizedBox(
                  width: width,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(context.w(12)),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ShimmerBox(
                          width: width,
                          height: context.h(108),
                          radius: context.w(12),
                        ),
                        Padding(
                          padding: EdgeInsets.all(context.w(9)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ShimmerBox(
                                width: width * 0.38,
                                height: context.h(9),
                              ),
                              SizedBox(height: context.h(5)),
                              ShimmerBox(
                                width: width * 0.86,
                                height: context.h(13),
                              ),
                              SizedBox(height: context.h(5)),
                              ShimmerBox(
                                width: width * 0.66,
                                height: context.h(10),
                              ),
                              SizedBox(height: context.h(12)),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  ShimmerBox(
                                    width: context.w(42),
                                    height: context.h(14),
                                  ),
                                  ShimmerCircle(size: context.w(28)),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class OrderHistoryLoadingShimmer extends StatelessWidget {
  const OrderHistoryLoadingShimmer({super.key});

  Widget _section(BuildContext context) => Row(
        children: [
          ShimmerBox(
            width: context.h(38),
            height: context.h(38),
            radius: context.h(12),
          ),
          SizedBox(width: context.w(12)),
          ShimmerBox(width: context.w(125), height: context.h(18)),
        ],
      );

  Widget _orderCard(BuildContext context) => Container(
        padding: EdgeInsets.all(context.h(14)),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(context.h(14)),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                ShimmerBox(width: context.w(100), height: context.h(11)),
                ShimmerBox(
                    width: context.w(70), height: context.h(24), radius: 20),
              ],
            ),
            SizedBox(height: context.h(10)),
            ShimmerBox(width: context.w(82), height: context.h(10)),
            SizedBox(height: context.h(14)),
            Row(
              children: [
                ShimmerBox(
                  width: context.h(56),
                  height: context.h(56),
                  radius: 10,
                ),
                SizedBox(width: context.w(18)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ShimmerBox(
                        width: double.infinity,
                        height: context.h(14),
                      ),
                      SizedBox(height: context.h(8)),
                      ShimmerBox(width: context.w(88), height: context.h(11)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: ListView(
        padding: context.defaultScreenPadding(
          top: context.h(24),
          bottom: MainBottomNav.contentClearance(context),
        ),
        children: [
          ShimmerBox(width: context.w(115), height: context.h(30)),
          SizedBox(height: context.h(8)),
          ShimmerBox(width: context.w(235), height: context.h(14)),
          SizedBox(height: context.h(24)),
          _section(context),
          SizedBox(height: context.h(14)),
          _orderCard(context),
          SizedBox(height: context.h(30)),
          _section(context),
          SizedBox(height: context.h(14)),
          _orderCard(context),
        ],
      ),
    );
  }
}

class CartLoadingShimmer extends StatelessWidget {
  const CartLoadingShimmer({super.key});

  Widget _itemCard(BuildContext context, double width) => Container(
        width: width,
        padding: EdgeInsets.all(context.w(10)),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(context.w(14)),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ShimmerBox(
              width: double.infinity,
              height: context.h(118),
              radius: context.w(10),
            ),
            SizedBox(height: context.h(10)),
            ShimmerBox(width: width * 0.72, height: context.h(14)),
            SizedBox(height: context.h(8)),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                ShimmerBox(width: context.w(54), height: context.h(14)),
                ShimmerBox(
                  width: context.w(72),
                  height: context.h(28),
                  radius: 20,
                ),
              ],
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final gutter = context.screenGutter;
    final spacing = context.w(10);
    final cardWidth =
        (MediaQuery.sizeOf(context).width - gutter * 2 - spacing) / 2;

    return Shimmer(
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                gutter,
                context.h(8),
                gutter,
                context.h(16),
              ),
              children: [
                Wrap(
                  spacing: spacing,
                  runSpacing: context.h(8),
                  children: List.generate(
                    4,
                    (_) => _itemCard(context, cardWidth),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: EdgeInsets.fromLTRB(
              gutter,
              context.h(12),
              gutter,
              context.h(16),
            ),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    ShimmerBox(width: context.w(52), height: context.h(14)),
                    ShimmerBox(width: context.w(48), height: context.h(14)),
                  ],
                ),
                SizedBox(height: context.h(10)),
                ShimmerBox(
                  width: double.infinity,
                  height: context.h(52),
                  radius: context.w(50),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class CheckoutLoadingShimmer extends StatelessWidget {
  const CheckoutLoadingShimmer({super.key});

  Widget _card(BuildContext context, Widget child) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(context.w(16)),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(context.w(15)),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }

  Widget _line(BuildContext context, {double? width, double height = 14}) {
    return ShimmerBox(width: width, height: context.h(height));
  }

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: ListView(
        padding: context.defaultScreenPadding(),
        children: [
          _card(
            context,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _line(context, width: context.w(120), height: 20),
                SizedBox(height: context.h(16)),
                ...List.generate(
                  2,
                  (index) => Padding(
                    padding: EdgeInsets.only(
                      bottom: index == 1 ? 0 : context.h(10),
                    ),
                    child: Row(
                      children: [
                        ShimmerBox(
                          width: context.h(72),
                          height: context.h(72),
                          radius: context.w(10),
                        ),
                        SizedBox(width: context.w(12)),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _line(context, width: context.w(150)),
                              SizedBox(height: context.h(8)),
                              _line(context, width: context.w(90)),
                            ],
                          ),
                        ),
                        ShimmerBox(
                          width: context.w(72),
                          height: context.h(30),
                          radius: 20,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: context.h(20)),
          _card(
            context,
            Row(
              children: [
                ShimmerBox(
                  width: context.h(64),
                  height: context.h(64),
                  radius: context.w(10),
                ),
                SizedBox(width: context.w(16)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _line(context, width: context.w(130)),
                      SizedBox(height: context.h(8)),
                      _line(context, width: context.w(190), height: 11),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: context.h(20)),
          _card(
            context,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _line(context, width: context.w(150), height: 20),
                SizedBox(height: context.h(16)),
                Row(
                  children: [
                    Expanded(child: _line(context, height: 44)),
                    SizedBox(width: context.w(10)),
                    ShimmerBox(
                      width: context.w(80),
                      height: context.h(44),
                      radius: 24,
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(height: context.h(20)),
          _card(
            context,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _line(context, width: context.w(140), height: 20),
                SizedBox(height: context.h(16)),
                Row(
                  children: [
                    ShimmerCircle(size: context.w(24)),
                    SizedBox(width: context.w(10)),
                    Expanded(child: _line(context, width: context.w(160))),
                    ShimmerBox(
                      width: context.w(42),
                      height: context.h(24),
                      radius: 16,
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(height: context.h(20)),
          _card(
            context,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _line(context, width: context.w(120), height: 20),
                SizedBox(height: context.h(16)),
                ...List.generate(
                  4,
                  (index) => Padding(
                    padding: EdgeInsets.only(
                      bottom: index == 3 ? 0 : context.h(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _line(context, width: context.w(104), height: 12),
                        _line(context, width: context.w(62), height: 12),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: context.h(20)),
          ShimmerBox(
            width: double.infinity,
            height: context.h(52),
            radius: context.w(50),
          ),
        ],
      ),
    );
  }
}

class CouponsLoadingShimmer extends StatelessWidget {
  const CouponsLoadingShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: ListView(
        padding: context.defaultScreenPadding(),
        children: [
          ShimmerBox(width: context.w(200), height: context.h(24)),
          SizedBox(height: context.h(14)),
          Row(
            children: [
              ShimmerBox(
                  width: context.w(90), height: context.h(34), radius: 20),
              SizedBox(width: context.w(8)),
              ShimmerBox(
                  width: context.w(82), height: context.h(34), radius: 20),
            ],
          ),
          SizedBox(height: context.h(18)),
          ...List.generate(
            4,
            (_) => Padding(
              padding: EdgeInsets.only(bottom: context.h(12)),
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: context.w(16),
                  vertical: context.h(14),
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(context.w(16)),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    ShimmerBox(
                      width: context.w(44),
                      height: context.w(44),
                      radius: context.w(12),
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
                          SizedBox(height: context.h(7)),
                          ShimmerBox(
                              width: context.w(96), height: context.h(11)),
                        ],
                      ),
                    ),
                    SizedBox(width: context.w(10)),
                    ShimmerBox(
                      width: context.w(58),
                      height: context.h(30),
                      radius: 20,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ProfileLoadingShimmer extends StatelessWidget {
  const ProfileLoadingShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: ListView(
        padding: context.defaultScreenPadding(
          top: context.h(12),
          bottom: MainBottomNav.contentClearance(context),
        ),
        children: [
          Container(
            padding: EdgeInsets.all(context.w(16)),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(context.w(14)),
            ),
            child: Row(
              children: [
                ShimmerCircle(size: context.h(56)),
                SizedBox(width: context.w(14)),
                ShimmerBox(width: context.w(150), height: context.h(20)),
              ],
            ),
          ),
          SizedBox(height: context.h(28)),
          ShimmerBox(width: context.w(135), height: context.h(12)),
          SizedBox(height: context.h(12)),
          ...List.generate(
            4,
            (_) => Padding(
              padding: EdgeInsets.only(bottom: context.h(10)),
              child: _settingsTile(context),
            ),
          ),
          SizedBox(height: context.h(18)),
          ShimmerBox(width: context.w(110), height: context.h(12)),
          SizedBox(height: context.h(12)),
          _settingsTile(context),
          SizedBox(height: context.h(10)),
          _settingsTile(context),
          SizedBox(height: context.h(24)),
          ShimmerBox(
            width: double.infinity,
            height: context.h(48),
            radius: 14,
          ),
        ],
      ),
    );
  }

  Widget _settingsTile(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(
          horizontal: context.w(14),
          vertical: context.h(14),
        ),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(context.w(12)),
        ),
        child: Row(
          children: [
            ShimmerBox(
              width: context.h(40),
              height: context.h(40),
              radius: context.w(10),
            ),
            SizedBox(width: context.w(12)),
            ShimmerBox(width: context.w(170), height: context.h(14)),
          ],
        ),
      );
}

class SavedAddressesLoadingShimmer extends StatelessWidget {
  const SavedAddressesLoadingShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: ListView(
        padding: context.defaultScreenPadding(
          top: context.h(12),
          bottom: context.h(16),
        ),
        children: [
          Container(
            padding: EdgeInsets.all(context.w(14)),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(context.w(14)),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                ShimmerCircle(size: context.h(40)),
                SizedBox(width: context.w(12)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ShimmerBox(width: context.w(145), height: context.h(15)),
                      SizedBox(height: context.h(6)),
                      ShimmerBox(width: context.w(180), height: context.h(11)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: context.h(24)),
          ShimmerBox(width: context.w(145), height: context.h(12)),
          SizedBox(height: context.h(12)),
          ...List.generate(
            3,
            (_) => Padding(
              padding: EdgeInsets.only(bottom: context.h(12)),
              child: Container(
                padding: EdgeInsets.all(context.w(14)),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(context.w(14)),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ShimmerCircle(size: context.h(36)),
                    SizedBox(width: context.w(12)),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ShimmerBox(
                              width: context.w(105), height: context.h(15)),
                          SizedBox(height: context.h(8)),
                          ShimmerBox(
                            width: double.infinity,
                            height: context.h(11),
                          ),
                          SizedBox(height: context.h(5)),
                          ShimmerBox(
                            width: context.w(190),
                            height: context.h(11),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
