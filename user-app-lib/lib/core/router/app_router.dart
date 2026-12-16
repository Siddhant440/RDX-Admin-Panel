import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:rdx_app/screens/main/widgets/animated_branch_container.dart';
import 'package:rdx_app/screens/menu/menu_screen.dart';
import 'package:rdx_app/screens/order/order_confirmation_screen.dart';
import 'package:rdx_app/screens/settings/address_editor_screen.dart';
import 'package:rdx_app/screens/settings/app_settings_screens.dart';
import 'package:rdx_app/screens/settings/legal_detail_screen.dart';
import 'package:rdx_app/screens/settings/legal_screen.dart';
import 'package:rdx_app/screens/settings/personal_info_screen.dart';
import 'package:rdx_app/screens/settings/referral_screen.dart';
import 'package:rdx_app/screens/settings/rewards_screen.dart';
import 'package:rdx_app/screens/settings/saved_addresses_screen.dart';
import 'package:rdx_app/screens/settings/settings_screen.dart';
import 'package:rdx_app/screens/notifications/notifications_screen.dart';
import '../widgets/full_screen_error_view.dart';
import '../../models/address_model.dart';
import '../../models/customer_notification_model.dart';
import '../../models/offer_model.dart';
import '../../models/order_model.dart';
import '../../models/product_model.dart';
import '../../screens/splash/splash_screen.dart';
import '../../screens/onboarding/onboarding_screen.dart';
import '../../screens/auth/login_screen.dart';
import '../../screens/auth/otp_screen.dart';
import '../../screens/main/main_shell_screen.dart';
import '../../screens/home/home_tab.dart';
import '../../screens/cart/cart_screen.dart';
import '../../screens/coupons/coupons_tab.dart';
import '../../screens/coupons/coupon_detail_screen.dart';
import '../../screens/coupons/offer_detail_screen.dart';
import '../../screens/order/order_history_tab.dart';
import '../../screens/product/product_detail_screen.dart';
import '../../screens/checkout/checkout_screen.dart';
import '../../screens/order/track_order_screen.dart';
import '../../screens/order/cancel_order_screen.dart';
import '../../screens/support/contact_support_screen.dart';
import '../../screens/support/help_center_screen.dart';
import '../../screens/support/support_topic_detail_screen.dart';

/// Route path constants.
///
/// Bottom navigation routes:
///   /home
///   /menu
///   /orders
///   /cart
///   /profile
///
/// These are owned by the StatefulShellRoute.
class AppRoutes {
  AppRoutes._();

  // Auth / startup
  static const splash = '/splash';
  static const onboarding = '/onboarding';
  static const login = '/login';
  static const otp = '/otp';
  static const firstLoginReferral = '/first-login-referral';
  static const firstLoginSetup = '/complete-profile';
  static const firstLoginTheme = '/complete-theme';

  // Bottom navigation
  static const home = '/home';
  static const menu = '/menu';
  static const coupons = '/coupons';
  static const couponDetails = '/coupon-details';
  static const couponDetail = couponDetails;
  static const orders = '/orders';

  // Product
  static const productDetail = '/product-detail';

  // Checkout
  static const checkout = '/checkout';
  static const cart = '/cart';

  // Orders
  static const orderSuccess = '/order-success';
  static const trackOrder = '/track-order';
  static const cancelOrder = '/cancel-order';
  static const orderCancelled = '/order-cancelled';

  // Profile
  static const profile = '/profile';
  static const personalInfo = '/personal-info';
  static const savedAddresses = '/saved-addresses';
  static const addressEditor = '/address-editor';
  static const rewards = '/rewards';
  static const referrals = '/refer-and-earn';
  static const themeSettings = '/theme-settings';
  static const languageSettings = '/language-settings';
  static const permissions = '/permissions';
  static const String legal = '/legal';
  static const String legalDetail = '/legal/detail';
  static const notifications = '/notifications';

  // Support
  static const contactSupport = '/contact-support';
  static const helpCenter = '/help-center';
  static const supportTopicDetail = '/help-center/topic';

  static const floatingCartSupportedPaths = {
    home,
    menu,
  };

  static bool supportsFloatingCart(String? path) =>
      path != null && floatingCartSupportedPaths.contains(path);
}

CustomTransitionPage<void> _slowSlideFadePage({
  required LocalKey key,
  required Widget child,
}) {
  const duration = Duration(milliseconds: 850);
  return CustomTransitionPage<void>(
    key: key,
    child: child,
    transitionDuration: duration,
    reverseTransitionDuration: duration,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeInOutCubic,
        reverseCurve: Curves.easeInOutCubic,
      );
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(1, 0),
          end: Offset.zero,
        ).animate(curved),
        child: FadeTransition(
          opacity: curved,
          child: child,
        ),
      );
    },
  );
}

CustomTransitionPage<void> _bottomUpFadePage({
  required LocalKey key,
  required Widget child,
}) {
  const duration = Duration(milliseconds: 850);
  return CustomTransitionPage<void>(
    key: key,
    child: child,
    transitionDuration: duration,
    reverseTransitionDuration: duration,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeInOutCubic,
        reverseCurve: Curves.easeInOutCubic,
      );
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 1),
          end: Offset.zero,
        ).animate(curved),
        child: FadeTransition(
          opacity: curved,
          child: child,
        ),
      );
    },
  );
}

/// Global application router.
final rootNavigatorKey = GlobalKey<NavigatorState>();

final GoRouter appRouter = GoRouter(
  navigatorKey: rootNavigatorKey,
  initialLocation: AppRoutes.splash,
  errorBuilder: (context, state) => FullScreenErrorView(
    message: 'We could not open this page',
    supportText: 'Please return to the start of the app and try again.',
    retryLabel: 'Go to start',
    onRetry: () => GoRouter.of(context).go(AppRoutes.splash),
  ),
  routes: [
    // -----------------------------------------------------------------------
    // STARTUP / AUTH
    // -----------------------------------------------------------------------

    GoRoute(
      path: AppRoutes.splash,
      builder: (context, state) => const SplashScreen(),
    ),

    GoRoute(
      path: AppRoutes.onboarding,
      builder: (context, state) => const OnboardingScreen(),
    ),

    GoRoute(
      path: AppRoutes.login,
      builder: (context, state) => const LoginScreen(),
    ),

    GoRoute(
      path: AppRoutes.otp,
      pageBuilder: (context, state) {
        final phoneNumber = state.extra as String? ?? '';

        return _slowSlideFadePage(
          key: state.pageKey,
          child: OtpScreen(phoneNumber: phoneNumber),
        );
      },
    ),

    GoRoute(
      path: AppRoutes.firstLoginSetup,
      pageBuilder: (context, state) => _slowSlideFadePage(
        key: state.pageKey,
        child: const PersonalInfoScreen(isFirstLogin: true),
      ),
    ),
    GoRoute(
      path: AppRoutes.firstLoginReferral,
      builder: (context, state) => const ReferralScreen(isFirstLogin: true),
    ),
    GoRoute(
      path: AppRoutes.firstLoginTheme,
      builder: (context, state) =>
          const ThemeSettingsScreen(isFirstLogin: true),
    ),

    // -----------------------------------------------------------------------
    // MAIN APPLICATION
    // -----------------------------------------------------------------------

    StatefulShellRoute(
      builder: (
        context,
        state,
        navigationShell,
      ) {
        return MainShellScreen(
          navigationShell: navigationShell,
          currentPath: state.uri.path,
        );
      },
      navigatorContainerBuilder: (
        context,
        navigationShell,
        children,
      ) {
        return AnimatedBranchContainer(
          currentIndex: navigationShell.currentIndex,
          children: children,
          onPageChanged: (index) => navigationShell.goBranch(index),
        );
      },
      branches: [
        // -------------------------------------------------------------------
        // HOME BRANCH
        // -------------------------------------------------------------------

        StatefulShellBranch(
          routes: [
            // GoRoute(
            //   path: AppRoutes.home,
            //   builder: (context, state) {
            //     return const HomeTab();
            //   },

            //   routes: [
            //     GoRoute(
            //       path: 'product-detail',
            //       builder: (context, state) {
            //         final product = state.extra as ProductModel;

            //         return ProductDetailScreen(
            //           product: product,
            //         );
            //       },
            //     ),
            //   ],
            // ),
            GoRoute(
              path: AppRoutes.home,
              name: 'home',
              pageBuilder: (context, state) => _bottomUpFadePage(
                key: state.pageKey,
                child: const HomeTab(),
              ),
            ),
          ],
        ),

        // -------------------------------------------------------------------
        // MENU BRANCH
        // -------------------------------------------------------------------

        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.menu,
              builder: (context, state) {
                return const MenuScreen();
              },
            ),
          ],
        ),

        // -------------------------------------------------------------------
        // ORDERS BRANCH
        // -------------------------------------------------------------------

        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.orders,
              builder: (context, state) {
                return const OrderHistoryTab();
              },
            ),
          ],
        ),

        // -------------------------------------------------------------------
        // CART BRANCH
        // -------------------------------------------------------------------

        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.cart,
              builder: (context, state) {
                return const CartScreen();
              },
            ),
          ],
        ),

        // -------------------------------------------------------------------
        // PROFILE BRANCH
        // -------------------------------------------------------------------

        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.profile,
              builder: (context, state) => const SettingScreen(),
            ),
          ],
        ),
      ],
    ),

    GoRoute(
      path: AppRoutes.notifications,
      builder: (context, state) => NotificationsScreen(
        initialNotification: state.extra is CustomerNotification
            ? state.extra as CustomerNotification
            : null,
      ),
    ),

    // Coupons are intentionally outside the bottom-navigation shell.
    // Checkout is the only in-app entry point to this screen.
    GoRoute(
      path: AppRoutes.productDetail,
      name: 'productDetail',
      pageBuilder: (context, state) {
        return NoTransitionPage(
          child: ProductDetailScreen(
            product: state.extra as ProductModel,
            isCartAddOn: state.uri.queryParameters['cartAddOn'] == 'true',
          ),
        );
      },
    ),
    GoRoute(
      path: AppRoutes.coupons,
      builder: (context, state) {
        return const CouponsTab();
      },
    ),
    GoRoute(
      path: AppRoutes.couponDetails,
      builder: (context, state) {
        final promotion = state.extra;
        if (promotion is CouponModel) {
          return CouponDetailScreen(coupon: promotion);
        }
        if (promotion is OfferModel) {
          return OfferDetailScreen(offer: promotion);
        }
        return const Scaffold(
          body: Center(child: Text('Promotion not found')),
        );
      },
    ),

    // -----------------------------------------------------------------------
    // CHECKOUT
    // -----------------------------------------------------------------------

    GoRoute(
      path: AppRoutes.checkout,
      builder: (context, state) {
        return const CheckoutScreen();
      },
    ),

    // -----------------------------------------------------------------------
    // ORDER FLOW
    // -----------------------------------------------------------------------

    GoRoute(
      path: AppRoutes.orderSuccess,
      pageBuilder: (context, state) => _slowSlideFadePage(
        key: state.pageKey,
        child: const OrderConfirmationScreen(isCancelled: false),
      ),
    ),

    GoRoute(
      path: AppRoutes.trackOrder,
      builder: (context, state) {
        final order = state.extra;
        return TrackOrderScreen(
          order: order is OrderModel ? order : null,
        );
      },
    ),

    GoRoute(
      path: AppRoutes.cancelOrder,
      builder: (context, state) {
        final order = state.extra;
        return CancelOrderScreen(
          order: order is OrderModel ? order : null,
        );
      },
    ),

    GoRoute(
      path: AppRoutes.orderCancelled,
      pageBuilder: (context, state) {
        final order = state.extra;
        return _slowSlideFadePage(
          key: state.pageKey,
          child: OrderConfirmationScreen(
            isCancelled: true,
            order: order is OrderModel ? order : null,
          ),
        );
      },
    ),

    // -----------------------------------------------------------------------
    // PROFILE
    // -----------------------------------------------------------------------

    GoRoute(
      path: AppRoutes.personalInfo,
      pageBuilder: (context, state) => _slowSlideFadePage(
        key: state.pageKey,
        child: const PersonalInfoScreen(),
      ),
    ),
    GoRoute(
      path: AppRoutes.themeSettings,
      pageBuilder: (context, state) => _slowSlideFadePage(
        key: state.pageKey,
        child: const ThemeSettingsScreen(),
      ),
    ),
    GoRoute(
      path: AppRoutes.languageSettings,
      pageBuilder: (context, state) => _slowSlideFadePage(
        key: state.pageKey,
        child: const LanguageSettingsScreen(),
      ),
    ),
    GoRoute(
      path: AppRoutes.permissions,
      pageBuilder: (context, state) => _slowSlideFadePage(
        key: state.pageKey,
        child: const PermissionsSettingsScreen(),
      ),
    ),
    GoRoute(
      path: AppRoutes.rewards,
      pageBuilder: (context, state) => _slowSlideFadePage(
        key: state.pageKey,
        child: const RewardsScreen(),
      ),
    ),
    GoRoute(
      path: AppRoutes.referrals,
      pageBuilder: (context, state) => _slowSlideFadePage(
        key: state.pageKey,
        child: const ReferralScreen(),
      ),
    ),

    GoRoute(
      path: AppRoutes.savedAddresses,
      pageBuilder: (context, state) => _slowSlideFadePage(
        key: state.pageKey,
        child: SavedAddressesScreen(
          selectionMode: state.extra == true,
        ),
      ),
    ),

    GoRoute(
      path: AppRoutes.addressEditor,
      pageBuilder: (context, state) => _slowSlideFadePage(
        key: state.pageKey,
        child: AddressEditorScreen(
          address: state.extra as AddressModel?,
        ),
      ),
    ),

    GoRoute(
      path: AppRoutes.legal,
      name: 'legal',
      pageBuilder: (context, state) => _slowSlideFadePage(
        key: state.pageKey,
        child: const LegalScreen(),
      ),
    ),
    GoRoute(
      path: AppRoutes.legalDetail,
      name: 'legalDetail',
      pageBuilder: (context, state) {
        final id = state.extra as String? ?? '';
        return _slowSlideFadePage(
          key: state.pageKey,
          child: LegalDetailScreen(documentId: id),
        );
      },
    ),

    // -----------------------------------------------------------------------
    // SUPPORT
    // -----------------------------------------------------------------------

    GoRoute(
      path: AppRoutes.contactSupport,
      pageBuilder: (context, state) => _slowSlideFadePage(
        key: state.pageKey,
        child: const ContactSupportScreen(),
      ),
    ),

    GoRoute(
      path: AppRoutes.helpCenter,
      pageBuilder: (context, state) => _slowSlideFadePage(
        key: state.pageKey,
        child: const HelpCenterScreen(),
      ),
    ),
    GoRoute(
      path: AppRoutes.supportTopicDetail,
      pageBuilder: (context, state) => _slowSlideFadePage(
        key: state.pageKey,
        child: SupportTopicDetailScreen(
          topicId: state.extra as String? ?? '',
        ),
      ),
    ),
  ],
);
