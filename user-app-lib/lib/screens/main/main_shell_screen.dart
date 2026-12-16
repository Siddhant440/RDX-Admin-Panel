import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/error_utils.dart';
import '../../models/product_model.dart';
import '../../providers/address_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/bottom_sheet_provider.dart';
import '../../providers/bootstrap_provider.dart';
import '../../providers/category_provider.dart';
import '../../providers/coupon_provider.dart';
import '../../providers/filter_provider.dart';
import '../../providers/offer_provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/reward_provider.dart';
import '../../providers/home_visibility_provider.dart';
import '../../widgets/rdx_header.dart';
import 'main_bottom_nav.dart';
import '../cart/widgets/floating_cart.dart';

/// Main application shell.
///
/// GoRouter's StatefulShellRoute owns the tab navigation and preserves
/// the navigation state of each branch.
class MainShellScreen extends ConsumerStatefulWidget {
  final StatefulNavigationShell navigationShell;
  final String currentPath;

  const MainShellScreen({
    super.key,
    required this.navigationShell,
    required this.currentPath,
  });

  @override
  ConsumerState<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends ConsumerState<MainShellScreen>
    with WidgetsBindingObserver {
  GoRouterDelegate? _routerDelegate;
  String? _lastPath;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _updateHomeScreenVisibility(
        _routerDelegate?.currentConfiguration.uri.path ?? widget.currentPath,
      );
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final routerDelegate = GoRouter.of(context).routerDelegate;
    if (_routerDelegate == routerDelegate) return;

    _routerDelegate?.removeListener(_handleRouteChange);
    _routerDelegate = routerDelegate;
    _lastPath ??= routerDelegate.currentConfiguration.uri.path;
    _routerDelegate!.addListener(_handleRouteChange);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _routerDelegate?.removeListener(_handleRouteChange);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _triggerRefresh(
        _routerDelegate?.currentConfiguration.uri.path ?? widget.currentPath,
        widget.navigationShell.currentIndex,
      );
    }
  }

  void _handleRouteChange() {
    if (!mounted) return;

    final path = _routerDelegate?.currentConfiguration.uri.path;
    _updateHomeScreenVisibility(path);
    final previousPath = _lastPath;
    _lastPath = path;

    if (previousPath != null && previousPath != path && path != null) {
      _triggerRefresh(path, widget.navigationShell.currentIndex);
    }

    if (previousPath != path) setState(() {});
  }

  void _updateHomeScreenVisibility(String? path) {
    final isHomeVisible = widget.navigationShell.currentIndex == 0 &&
        (path == AppRoutes.home || path == '${AppRoutes.home}/');
    final visibility = ref.read(homeScreenVisibleProvider.notifier);
    if (visibility.state != isHomeVisible) {
      visibility.state = isHomeVisible;
    }
  }

  int? _tabIndexForPath(String? path) {
    switch (path) {
      case AppRoutes.home:
        return 0;
      case AppRoutes.menu:
        return 1;
      case AppRoutes.orders:
        return 2;
      case AppRoutes.cart:
        return 3;
      case AppRoutes.profile:
        return 4;
      default:
        return null;
    }
  }

  void _triggerRefresh(String routePath, int tabIndex) {
    unawaited(
      ref
          .read(appRefreshControllerProvider)
          .refreshScreen(routePath, tabIndex)
          .catchError((Object _) {}),
    );
  }

  bool _hasActiveScreenError(String? path) {
    if (path == AppRoutes.home) {
      return firstScreenError([
            ref.watch(productsProvider),
            ref.watch(popularProductsProvider),
            ref.watch(topSellingProductsProvider),
            ref.watch(categoriesProvider),
            ref.watch(couponsProvider),
            ref.watch(offersProvider),
            ref.watch(addressControllerProvider),
            ref.watch(rewardWalletProvider(0)),
            ref.watch(serverCartOfferProgressProvider),
          ]) !=
          null;
    }

    if (path != AppRoutes.menu) return false;

    final pageState = ref.watch(productsPaginationProvider);
    final pageProducts = pageState.items;
    final products = pageState.error != null && pageProducts.isEmpty
        ? AsyncError<List<ProductModel>>(
            pageState.error!,
            StackTrace.current,
          )
        : pageState.isLoading && pageProducts.isEmpty
            ? const AsyncLoading<List<ProductModel>>()
            : AsyncData<List<ProductModel>>(pageProducts);
    final preparations = ref.watch(preparationsProvider);
    final filterType = ref.watch(selectedFilterTypeProvider);
    final filterResult = ref.watch(menuFilterResultProvider);
    final menuProducts = ref.watch(menuProductsProvider);
    final addresses = ref.watch(addressControllerProvider);
    final rewards = ref.watch(rewardWalletProvider(0));
    final serverProgress = ref.watch(serverCartOfferProgressProvider);
    final productPreparationOptions = pageProducts
        .map((product) => product.preparation.trim())
        .where((preparation) => preparation.isNotEmpty)
        .toSet();

    final filterValueOptions = switch (filterType) {
      MenuFilterType.tag => ref.watch(tagsProvider),
      MenuFilterType.preparation => preparations.hasError &&
              productPreparationOptions.isEmpty &&
              !products.isLoading
          ? preparations
          : null,
      _ => ref.watch(filterValueOptionsProvider),
    };

    return firstScreenError([
          products,
          menuProducts,
          addresses,
          rewards,
          serverProgress,
          if (filterValueOptions != null) filterValueOptions,
          if (filterResult != null) filterResult,
        ]) !=
        null;
  }

  void _onTabSelected(BuildContext context, int index) {
    if (index < 0 || index >= widget.navigationShell.route.branches.length) {
      return;
    }

    final wasSelected = index == widget.navigationShell.currentIndex;
    ref.read(homeScreenVisibleProvider.notifier).state = index == 0;

    if (index == 1) {
      ref.read(selectedFilterTypeProvider.notifier).state =
          MenuFilterType.category;
      ref.read(selectedFilterValueProvider.notifier).state = null;
      ref.read(menuProvider.notifier).state = null;
    }

    widget.navigationShell.goBranch(
      index,
      initialLocation: wasSelected,
    );

    if (wasSelected && _tabIndexForPath(widget.currentPath) == index) {
      _triggerRefresh(widget.currentPath, index);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentPath =
        _routerDelegate?.currentConfiguration.uri.path ?? widget.currentPath;
    final profile = ref.watch(profileControllerProvider).valueOrNull;
    final profileInitial = RdxHeader.accountInitial(profile?.fullName);
    final supportsFloatingCart = AppRoutes.supportsFloatingCart(currentPath);
    final isBottomSheetOpen = ref.watch(activeBottomSheetCountProvider) > 0;
    final hasActiveScreenError = _hasActiveScreenError(currentPath);
    final showCart = supportsFloatingCart &&
        !isBottomSheetOpen &&
        !hasActiveScreenError &&
        ref.watch(cartControllerProvider).isNotEmpty;

    return Scaffold(
      backgroundColor: AppColors.background,
      extendBody: true,
      body: widget.navigationShell,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showCart) const FloatingCart(),
          MainBottomNav(
            selectedIndex: widget.navigationShell.currentIndex,
            onTap: (index) => _onTabSelected(context, index),
            profileInitial: profileInitial,
          ),
        ],
      ),
    );
  }
}
