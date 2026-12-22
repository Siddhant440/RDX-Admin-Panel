import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rdx_admin/screens/coupons/create_coupon_screen.dart';
import 'package:rdx_admin/screens/coupons/create_freebie_screen.dart';
import 'package:rdx_admin/screens/coupons/create_offer_screen.dart';
import 'package:rdx_admin/screens/coupons/widgets/coupon_card.dart';
import 'package:rdx_admin/screens/coupons/widgets/offer_card.dart';

import 'package:rdx_admin/widgets/reusable_widgets/rdx_action_menu_dialog.dart';
import 'package:rdx_admin/widgets/dialogs/rdx_delete_dialog.dart';
import 'package:rdx_admin/widgets/buttons/stats_collapse_button.dart';
import 'package:rdx_admin/widgets/buttons/rdx_header_action_button.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/responsive_size.dart';
import '../../models/coupon_model.dart';
import '../../models/offer_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/coupon_provider.dart';
import '../../providers/offer_provider.dart';
import '../../providers/menu_provider.dart';
import '../../widgets/reusable_widgets/empty_state.dart';
import '../../widgets/buttons/rdx_action_button.dart';
import '../../widgets/reusable_widgets/loading_indicator.dart';
import '../../widgets/reusable_widgets/rdx_error_banner.dart';
import '../../widgets/reusable_widgets/rdx_dropdown.dart';
import '../../widgets/reusable_widgets/rdx_search_bar.dart';
import '../../widgets/reusable_widgets/rdx_category_tabs.dart';
import '../../widgets/reusable_widgets/stat_card.dart';

class CouponsScreen extends ConsumerStatefulWidget {
  const CouponsScreen({super.key});

  @override
  ConsumerState<CouponsScreen> createState() => _CouponsScreenState();
}

class _CouponsScreenState extends ConsumerState<CouponsScreen> {
  final _searchController = TextEditingController();
  final _couponScrollController = ScrollController();
  final _offerScrollController = ScrollController();
  String _query = '';
  bool _statsCollapsed = false;
  PromotionAudience? _audienceFilter;

  @override
  void initState() {
    super.initState();
    _couponScrollController.addListener(_handleCouponScroll);
    _offerScrollController.addListener(_handleOfferScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !ref.read(authProvider).permissions.canViewCoupons) {
        return;
      }
      ref.read(couponProvider).loadScreen();
      ref.read(couponProvider).loadScreenStats(_audienceFilter);
      ref.read(offerProvider).loadScreen();
      ref.read(offerProvider).loadScreenStats(_audienceFilter);
      ref.read(menuProvider).load();
    });
  }

  void _handleCouponScroll() {
    if (!_couponScrollController.hasClients ||
        _couponScrollController.position.extentAfter >= context.w(160)) {
      return;
    }
    unawaited(ref.read(couponProvider).loadMoreScreen());
  }

  void _handleOfferScroll() {
    if (!_offerScrollController.hasClients ||
        _offerScrollController.position.extentAfter >= context.w(160)) {
      return;
    }
    unawaited(ref.read(offerProvider).loadMoreScreen());
  }

  @override
  void dispose() {
    _searchController.dispose();
    _couponScrollController.dispose();
    _offerScrollController.dispose();
    super.dispose();
  }

  String _formatValidity(DateTime? startDate, DateTime? endDate) {
    final dates = [
      if (startDate != null) 'Starts ${Formatters.date(startDate)}',
      if (endDate != null) 'Ends ${Formatters.date(endDate)}',
    ];
    return dates.isEmpty ? 'No date restrictions' : dates.join(' · ');
  }

  String _selectedStatusLabel(CouponStatus? status) => switch (status) {
        CouponStatus.active => 'Active',
        CouponStatus.scheduled => 'All',
        CouponStatus.inactive => 'Inactive',
        CouponStatus.expired => 'Inactive',
        null => 'All',
      };

  CouponStatus? _statusForLabel(String label) => switch (label) {
        'Active' => CouponStatus.active,
        'Inactive' => CouponStatus.inactive,
        _ => null,
      };

  List<CouponModel> _filterCouponsByAudience(List<CouponModel> coupons) {
    final audience = _audienceFilter;
    if (audience == null) return coupons;
    return coupons.where((coupon) => coupon.audience == audience).toList();
  }

  List<OfferModel> _filterOffersByAudience(List<OfferModel> offers) {
    final audience = _audienceFilter;
    if (audience == null) return offers;
    return offers.where((offer) => offer.audience == audience).toList();
  }

  void _showCouponActions(BuildContext buttonContext, CouponModel coupon) {
    final renderObject = buttonContext.findRenderObject();
    if (renderObject is! RenderBox) return;
    final buttonPosition = renderObject.localToGlobal(Offset.zero);

    showGeneralDialog<void>(
      context: buttonContext,
      barrierDismissible: true,
      barrierLabel: 'Coupon actions',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 120),
      pageBuilder: (_, __, ___) {
        return RdxActionMenuDialog(
          position: buttonPosition,
          gap: 6,
          items: [
            RdxActionMenuItem(
              title: 'Edit',
              onTap: () => _openCreateCoupon(context, coupon: coupon),
            ),
            RdxActionMenuItem(
              title: 'Copy',
              onTap: () => _openCreateCoupon(context, copyFrom: coupon),
            ),
            RdxActionMenuItem(
              title: 'Delete',
              textColor: AppColors.danger,
              onTap: () => _confirmDeleteCoupon(context, coupon),
            ),
          ],
        );
      },
    );
  }

  void _showOfferActions(BuildContext buttonContext, OfferModel offer) {
    final renderObject = buttonContext.findRenderObject();
    if (renderObject is! RenderBox) return;
    final buttonPosition = renderObject.localToGlobal(Offset.zero);

    showGeneralDialog<void>(
      context: buttonContext,
      barrierDismissible: true,
      barrierLabel: 'Offer actions',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 120),
      pageBuilder: (_, __, ___) {
        return RdxActionMenuDialog(
          position: buttonPosition,
          gap: 6,
          items: [
            RdxActionMenuItem(
              title: 'Edit',
              onTap: () => _openCreateOffer(context, existing: offer),
            ),
            RdxActionMenuItem(
              title: 'Copy',
              onTap: () => _openCreateOffer(context, copyFrom: offer),
            ),
            RdxActionMenuItem(
              title: 'Delete',
              textColor: AppColors.danger,
              onTap: () => _confirmDeleteOffer(context, offer),
            ),
          ],
        );
      },
    );
  }

  Future<void> _setCouponActive(CouponModel coupon, bool isActive) async {
    final provider = ref.read(couponProvider);
    if (await provider.setCouponActive(coupon, isActive)) {
      await Future.wait([
        provider.refreshScreen(),
        provider.loadScreenStats(_audienceFilter),
      ]);
    }
  }

  Future<void> _setOfferActive(OfferModel offer, bool isActive) async {
    final provider = ref.read(offerProvider);
    if (await provider.setOfferActive(offer, isActive)) {
      await Future.wait([
        provider.refreshScreen(),
        provider.loadScreenStats(_audienceFilter),
      ]);
    }
  }

  Future<void> _confirmDeleteCoupon(
    BuildContext context,
    CouponModel coupon,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => RdxDeleteDialog(
        title: 'Delete Coupon',
        itemName: coupon.code,
        itemDetails: [
          if (coupon.description.isNotEmpty)
            Text(
              coupon.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.body(context).copyWith(
                color: AppColors.of(context).textSecondary,
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: RdxDeleteMetric(
                  label: 'Discount',
                  value: coupon.discountType == DiscountType.percentage
                      ? '${coupon.discountValue.toStringAsFixed(0)}% OFF'
                      : '${Formatters.currency(coupon.discountValue)} OFF',
                ),
              ),
              SizedBox(width: context.w(16)),
              Expanded(
                child: RdxDeleteMetric(
                  label: 'Usage',
                  value: coupon.usageLimit == null
                      ? '${coupon.usageCount} used'
                      : '${coupon.usageCount} / ${coupon.usageLimit}',
                ),
              ),
            ],
          ),
          RdxDeleteMetric(
            label: 'Validity',
            value: _formatValidity(coupon.startDate, coupon.endDate),
          ),
        ],
        deleteButtonLabel: 'Delete Coupon',
        warningMessage: 'Deleting this coupon will permanently remove it from '
            'your promotions. This action cannot be undone.',
      ),
    );

    if (confirmed == true && context.mounted) {
      await ref.read(couponProvider).deleteCoupon(coupon.id);
      await Future.wait([
        ref.read(couponProvider).refreshScreen(),
        ref.read(couponProvider).loadScreenStats(_audienceFilter),
      ]);
    }
  }

  Future<void> _confirmDeleteOffer(
    BuildContext context,
    OfferModel offer,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => RdxDeleteDialog(
        title: 'Delete Offer',
        itemName: offer.title,
        itemDetails: [
          if (offer.description.isNotEmpty)
            Text(
              offer.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.body(context).copyWith(
                color: AppColors.of(context).textSecondary,
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: RdxDeleteMetric(
                  label: 'Discount',
                  value: offer.discountType == DiscountType.percentage
                      ? '${offer.discountValue.toStringAsFixed(0)}% OFF'
                      : '${Formatters.currency(offer.discountValue)} OFF',
                ),
              ),
              SizedBox(width: context.w(16)),
              Expanded(
                child: RdxDeleteMetric(
                  label: 'Usage',
                  value: offer.usageLimit == null
                      ? '${offer.usageCount} used'
                      : '${offer.usageCount} / ${offer.usageLimit}',
                ),
              ),
            ],
          ),
          RdxDeleteMetric(
            label: 'Validity',
            value: _formatValidity(offer.startDate, offer.endDate),
          ),
        ],
        deleteButtonLabel: 'Delete Offer',
        warningMessage: 'Deleting this offer will permanently remove it from '
            'your promotions. This action cannot be undone.',
      ),
    );

    if (confirmed == true && context.mounted) {
      await ref.read(offerProvider).deleteOffer(offer.id);
      await Future.wait([
        ref.read(offerProvider).refreshScreen(),
        ref.read(offerProvider).loadScreenStats(_audienceFilter),
      ]);
    }
  }

  Future<void> _openCreateCoupon(
    BuildContext context, {
    CouponModel? coupon,
    CouponModel? copyFrom,
  }) async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            CreateCouponScreen(existing: coupon, copyFrom: copyFrom),
      ),
    );
    if (created == true && context.mounted) {
      await Future.wait([
        ref.read(couponProvider).loadScreen(forceRefresh: true),
        ref.read(couponProvider).loadScreenStats(_audienceFilter),
        ref.read(offerProvider).loadScreen(forceRefresh: true),
        ref.read(offerProvider).loadScreenStats(_audienceFilter),
      ]);
    }
  }

  Future<bool?> _openCreateOffer(
    BuildContext context, {
    OfferModel? existing,
    OfferModel? copyFrom,
  }) async {
    final offer = existing ?? copyFrom;
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => offer?.isFreebie == true
            ? CreateFreebieScreen(existing: existing, copyFrom: copyFrom)
            : CreateOfferScreen(existing: existing, copyFrom: copyFrom),
      ),
    );
    if (created == true && context.mounted) {
      await Future.wait([
        ref.read(offerProvider).loadScreen(forceRefresh: true),
        ref.read(offerProvider).loadScreenStats(_audienceFilter),
      ]);
    }
    return created;
  }

  Future<void> _createCoupon() async {
    await _openCreateCoupon(context);
  }

  void _retryFailedLoads() {
    unawaited(ref.read(couponProvider).loadScreen(forceRefresh: true));
    unawaited(ref.read(couponProvider).loadScreenStats(_audienceFilter));
    unawaited(ref.read(offerProvider).loadScreen(forceRefresh: true));
    unawaited(ref.read(offerProvider).loadScreenStats(_audienceFilter));
  }

  void _scheduleLoadMore({
    required bool hasItems,
    required bool hasMore,
    required bool isLoading,
    required ScrollController controller,
    required Future<void> Function() loadMore,
  }) {
    if (!hasMore || isLoading) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!hasItems ||
          !controller.hasClients ||
          controller.position.extentAfter < context.w(160)) {
        unawaited(loadMore());
      }
    });
  }

  Widget _buildPromotionGrid(
    BuildContext context,
    List<CouponModel> coupons,
    List<OfferModel> offers,
    Map<String, String> menuItemNames,
    CouponProvider couponState,
    OfferProvider offerState,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = Responsive.gridColumns(context);
        final spacing = context.w(16);
        final cardWidth =
            (constraints.maxWidth - ((columns - 1) * spacing)) / columns;
        final couponCards = coupons
            .map(
              (coupon) => SizedBox(
                width: cardWidth,
                child: CouponCard(
                  coupon: coupon,
                  onToggleActive: (isActive) =>
                      _setCouponActive(coupon, isActive),
                  onActions: (buttonContext) {
                    _showCouponActions(buttonContext, coupon);
                  },
                ),
              ),
            )
            .toList();
        final offerCards = offers
            .map(
              (offer) => SizedBox(
                width: cardWidth,
                child: OfferCard(
                  offer: offer,
                  menuItemNames: menuItemNames,
                  onToggleActive: (isActive) =>
                      _setOfferActive(offer, isActive),
                  onActions: (buttonContext) {
                    _showOfferActions(buttonContext, offer);
                  },
                ),
              ),
            )
            .toList();

        Widget horizontalRow(
          List<Widget> cards, {
          required ScrollController controller,
          required bool isLoadingMore,
        }) {
          return SingleChildScrollView(
            controller: controller,
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var index = 0; index < cards.length; index++) ...[
                  if (index > 0) SizedBox(width: spacing),
                  cards[index],
                ],
                if (isLoadingMore) ...[
                  if (cards.isNotEmpty) SizedBox(width: spacing),
                  SizedBox(
                    width: cardWidth,
                    child: const Center(child: LoadingIndicator()),
                  ),
                ],
              ],
            ),
          );
        }

        Widget section(
          String title,
          List<Widget> cards,
          Color color, {
          required ScrollController controller,
          required bool isLoadingMore,
        }) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.only(
                  left: context.w(3),
                  right: context.w(3),
                ),
                child: Row(
                  children: [
                    Container(
                      width: context.w(7),
                      height: context.h(7),
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    SizedBox(width: context.w(9)),
                    Flexible(
                      child: Text(
                        '${title.toUpperCase()} (${cards.length})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodyLargeSemi(context)
                            .copyWith(color: AppColors.primary),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: context.h(12)),
              horizontalRow(
                cards,
                controller: controller,
                isLoadingMore: isLoadingMore,
              ),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (couponCards.isNotEmpty)
              section(
                'Coupons',
                couponCards,
                AppColors.primary,
                controller: _couponScrollController,
                isLoadingMore: couponState.screenIsLoadingMore,
              ),
            if (couponCards.isNotEmpty && offerCards.isNotEmpty)
              Padding(
                padding: EdgeInsets.symmetric(vertical: context.h(16)),
                child: Divider(
                  height: context.h(1),
                  thickness: context.h(1),
                  color: AppColors.of(context).divider,
                ),
              ),
            if (offerCards.isNotEmpty)
              section(
                'Offers',
                offerCards,
                AppColors.accent,
                controller: _offerScrollController,
                isLoadingMore: offerState.screenIsLoadingMore,
              ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(
      authProvider.select((auth) => auth.permissions.canViewCoupons),
    )) {
      return const Scaffold(
        body: Center(child: Text('Coupons and offers are admin-only.')),
      );
    }
    final colors = AppColors.of(context);
    final couponState = ref.watch(couponProvider);
    final offerState = ref.watch(offerProvider);
    final menuItemNames = {
      for (final item in ref.watch(menuProvider).items) item.id: item.name,
    };
    final activeCouponCount = couponState.screenActiveCount;
    final activeOfferCount = offerState.screenActiveOfferCount;
    final activeFreebieCount = offerState.screenActiveFreebieCount;

    final visibleCoupons = _query.isEmpty
        ? couponState.filteredScreenCoupons
        : couponState.filteredScreenCoupons
            .where(
              (coupon) =>
                  coupon.code.toLowerCase().contains(_query.toLowerCase()) ||
                  coupon.description
                      .toLowerCase()
                      .contains(_query.toLowerCase()),
            )
            .toList();

    final visibleOffers = _query.isEmpty
        ? offerState.filteredScreenOffers
        : offerState.filteredScreenOffers
            .where(
              (offer) =>
                  offer.title.toLowerCase().contains(_query.toLowerCase()) ||
                  offer.description
                      .toLowerCase()
                      .contains(_query.toLowerCase()),
            )
            .toList();

    final audienceCoupons = _filterCouponsByAudience(visibleCoupons);
    final audienceOffers = _filterOffersByAudience(visibleOffers);
    final filteredCoupons = audienceCoupons;
    final filteredOffers = audienceOffers;

    final hasVisibleResults =
        filteredCoupons.isNotEmpty || filteredOffers.isNotEmpty;
    final noPromotionsCreated = _query.isEmpty &&
        _audienceFilter == null &&
        couponState.statusFilter == null &&
        offerState.statusFilter == null &&
        couponState.screenCoupons.isEmpty &&
        offerState.screenOffers.isEmpty &&
        !couponState.screenHasMore &&
        !offerState.screenHasMore;
    final screenError = couponState.screenError ??
        offerState.screenError ??
        couponState.screenStatsError ??
        offerState.screenStatsError ??
        couponState.errorMessage ??
        offerState.errorMessage;
    final hasLoadError = screenError != null;
    const emptyMessage = 'No coupons or offers found';

    final pagePad = context.defaultScreenPadding();
    _scheduleLoadMore(
      hasItems: filteredCoupons.isNotEmpty,
      hasMore: couponState.screenHasMore,
      isLoading: couponState.screenIsLoading ||
          couponState.screenIsRefreshing ||
          couponState.screenIsLoadingMore ||
          couponState.screenError != null,
      controller: _couponScrollController,
      loadMore: couponState.loadMoreScreen,
    );
    _scheduleLoadMore(
      hasItems: filteredOffers.isNotEmpty,
      hasMore: offerState.screenHasMore,
      isLoading: offerState.screenIsLoading ||
          offerState.screenIsRefreshing ||
          offerState.screenIsLoadingMore ||
          offerState.screenError != null,
      controller: _offerScrollController,
      loadMore: offerState.loadMoreScreen,
    );

    final Widget listBody;
    if (couponState.screenIsLoading || offerState.screenIsLoading) {
      listBody = const LoadingIndicator();
    } else if (!hasVisibleResults && hasLoadError) {
      listBody = const SizedBox.shrink();
    } else if (!hasVisibleResults &&
        (couponState.screenHasMore || offerState.screenHasMore)) {
      listBody = const LoadingIndicator();
    } else if (!hasVisibleResults && noPromotionsCreated) {
      listBody = Center(
        child: Padding(
          padding: EdgeInsets.all(context.w(24)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.local_offer_outlined,
                size: context.h(48).clamp(32.0, 56.0),
                color: colors.textMuted,
              ),
              SizedBox(height: context.h(12)),
              Text(
                'No coupons or offers yet. Start creating your first promotion.',
                textAlign: TextAlign.center,
                style: AppTextStyles.body(context),
              ),
              SizedBox(height: context.h(16)),
              RdxActionButton(
                label: 'Create Coupon or Offer',
                onPressed: _createCoupon,
                isPrimary: true,
              ),
            ],
          ),
        ),
      );
    } else if (!hasVisibleResults) {
      listBody = EmptyState(
        message: emptyMessage,
        icon: Icons.local_offer_outlined,
      );
    } else {
      listBody = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildPromotionGrid(
            context,
            filteredCoupons,
            filteredOffers,
            menuItemNames,
            couponState,
            offerState,
          ),
        ],
      );
    }

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // ── Heading + Create button (same row) + stats ────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  pagePad.left,
                  pagePad.top,
                  pagePad.right,
                  context.h(0),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Heading + Create button on the same row
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Coupons & Offers',
                                style: AppTextStyles.h2(context),
                              ),
                              SizedBox(height: context.h(4)),
                              Text(
                                'Manage active promotions.',
                                style: AppTextStyles.body(context)
                                    .copyWith(color: colors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: context.w(12)),
                        RdxHeaderActionButton(
                          label: 'Create',
                          onPressed: _createCoupon,
                        ),
                      ],
                    ),
                    SizedBox(height: context.h(20)),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: StatsCollapseButton(
                        collapsed: _statsCollapsed,
                        onPressed: () => setState(
                          () => _statsCollapsed = !_statsCollapsed,
                        ),
                      ),
                    ),
                    SizedBox(height: context.h(8)),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeInOut,
                      alignment: Alignment.topCenter,
                      child: _statsCollapsed
                          ? const SizedBox(width: double.infinity)
                          : LayoutBuilder(
                              builder: (context, constraints) {
                                final isNarrow = constraints.maxWidth < 600;
                                final spacing =
                                    isNarrow ? context.w(6) : context.w(16);
                                final minHeight =
                                    isNarrow ? context.h(62) : context.h(72);
                                final cards = [
                                  StatCard(
                                    label: 'Active Coupons',
                                    value: '$activeCouponCount',
                                    icon: Icons.local_offer_outlined,
                                    minHeight: minHeight,
                                  ),
                                  StatCard(
                                    label: 'Active Offers',
                                    value: '$activeOfferCount',
                                    icon: Icons.local_offer_outlined,
                                    accentColor: AppColors.accent,
                                    minHeight: minHeight,
                                  ),
                                  StatCard(
                                    label: 'Active Freebies',
                                    value: '$activeFreebieCount',
                                    icon: Icons.card_giftcard_outlined,
                                    accentColor: AppColors.success,
                                    minHeight: minHeight,
                                  ),
                                ];

                                return Row(
                                  children: [
                                    Expanded(child: cards[0]),
                                    SizedBox(width: spacing),
                                    Expanded(child: cards[1]),
                                    SizedBox(width: spacing),
                                    Expanded(child: cards[2]),
                                  ],
                                );
                              },
                            ),
                    ),
                    SizedBox(height: context.h(12)),
                  ],
                ),
              ),
            ),

            // ── Pinned: channel dropdown + search + status tabs ──────
            SliverPersistentHeader(
              pinned: true,
              delegate: _CouponsFiltersHeader(
                background: colors.background,
                horizontalPad: pagePad.left,
                child: Row(
                  children: [
                    // Channel dropdown (left)
                    SizedBox(
                      width: context.w(130),
                      height: RdxCategoryTabs.compactControlHeight(context),
                      child: RdxDropdown<String>(
                        items: const ['all', 'app', 'pos'],
                        value: _audienceFilter?.name ?? 'all',
                        height: RdxCategoryTabs.compactControlHeight(context),
                        labelBuilder: (value) => switch (value) {
                          'app' => 'User App',
                          'pos' => 'Live POS',
                          _ => 'All channels',
                        },
                        onChanged: (value) {
                          setState(() {
                            _audienceFilter = value == null || value == 'all'
                                ? null
                                : PromotionAudienceX.fromString(value);
                          });
                          unawaited(ref
                              .read(couponProvider)
                              .loadScreenStats(_audienceFilter));
                          unawaited(ref
                              .read(offerProvider)
                              .loadScreenStats(_audienceFilter));
                        },
                        isDense: true,
                      ),
                    ),
                    SizedBox(width: context.w(12)),

                    // Search bar (middle – takes remaining space)
                    Expanded(
                      child: RdxSearchBar(
                        height: RdxSearchBar.standardHeight(context),
                        hintText: 'Search coupons & offers',
                        controller: _searchController,
                        submitOnSearch: true,
                        onSubmitted: (value) =>
                            setState(() => _query = value.trim()),
                        onClear: () => setState(() => _query = ''),
                      ),
                    ),
                    SizedBox(width: context.w(12)),

                    // Status tabs (right)
                    RdxCategoryTabs(
                      expand: false,
                      labels: const ['Active', 'Inactive'],
                      allLabel: 'All',
                      selectedLabel: _selectedStatusLabel(
                        couponState.statusFilter ?? offerState.statusFilter,
                      ),
                      onSelected: (label) {
                        final status = _statusForLabel(label);
                        ref.read(couponProvider).setStatusFilter(status);
                        ref.read(offerProvider).setStatusFilter(status);
                      },
                    ),
                  ],
                ),
              ),
            ),

            if (screenError != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    pagePad.left,
                    context.h(8),
                    pagePad.right,
                    0,
                  ),
                  child: RdxErrorBanner(
                    message: screenError,
                    onRetry: _retryFailedLoads,
                  ),
                ),
              ),

            if (!couponState.screenIsLoading &&
                !offerState.screenIsLoading &&
                hasVisibleResults)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    pagePad.left,
                    context.h(12),
                    pagePad.right,
                    pagePad.bottom,
                  ),
                  child: listBody,
                ),
              )
            else
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    pagePad.left,
                    context.h(12),
                    pagePad.right,
                    pagePad.bottom,
                  ),
                  child: listBody,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Pinned search + status + type filter strip.
class _CouponsFiltersHeader extends SliverPersistentHeaderDelegate {
  final Widget child;
  final Color background;
  final double horizontalPad;

  _CouponsFiltersHeader({
    required this.child,
    required this.background,
    required this.horizontalPad,
  });

  static const double _height = 56;

  @override
  double get minExtent => _height;

  @override
  double get maxExtent => _height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Material(
      color: background,
      elevation: overlapsContent || shrinkOffset > 0 ? 1.5 : 0,
      shadowColor: AppColors.black.withValues(alpha: 0.26),
      child: Container(
        height: _height,
        alignment: Alignment.centerLeft,
        padding: EdgeInsets.symmetric(horizontal: horizontalPad),
        decoration: BoxDecoration(
          color: background,
          border: Border(
            bottom: BorderSide(
              color: overlapsContent || shrinkOffset > 0
                  ? AppColors.of(context).border
                  : Colors.transparent,
              width: context.w(1),
            ),
          ),
        ),
        child: child,
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _CouponsFiltersHeader oldDelegate) {
    return child != oldDelegate.child ||
        background != oldDelegate.background ||
        horizontalPad != oldDelegate.horizontalPad;
  }
}
