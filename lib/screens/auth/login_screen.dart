import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rdx_admin/core/theme/app_colors.dart';
import 'package:rdx_admin/core/theme/text_styles.dart';
import 'package:rdx_admin/core/utils/responsive_size.dart';
import 'package:rdx_admin/screens/main/main_screen.dart';
import 'package:rdx_admin/widgets/buttons/rdx_action_button.dart';
import 'package:rdx_admin/widgets/dialogs/category_dialog.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_text_field.dart';

import '../../providers/auth_provider.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with TickerProviderStateMixin {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;

  // ── Animation Controllers ─────────────────────────────────────────────
  late final AnimationController _mainController;

  // Branding staggered animations
  late final Animation<double> _logoFade;
  late final Animation<Offset> _logoSlide;
  late final Animation<double> _titleFade;
  late final Animation<Offset> _titleSlide;
  late final Animation<double> _subtitleFade;
  late final Animation<double> _featuresFade;
  late final Animation<Offset> _featuresSlide;

  // Form card
  late final Animation<double> _cardFade;
  late final Animation<Offset> _cardSlide;
  late final Animation<double> _cardScale;

  // Continuous

  void _log(String message) {
    if (kDebugMode) debugPrint('[LoginScreen] $message');
  }

  @override
  void initState() {
    super.initState();

    // Main entrance (1.1s)
    _mainController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );

    // ── Staggered branding ─────────────────────────────────────────────
    _logoFade = CurvedAnimation(
      parent: _mainController,
      curve: const Interval(0.0, 0.4, curve: Curves.easeOutCubic),
    );
    _logoSlide = Tween<Offset>(
      begin: const Offset(0, 0.15),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _mainController,
      curve: const Interval(0.0, 0.4, curve: Curves.easeOutCubic),
    ));

    _titleFade = CurvedAnimation(
      parent: _mainController,
      curve: const Interval(0.15, 0.55, curve: Curves.easeOutCubic),
    );
    _titleSlide = Tween<Offset>(
      begin: const Offset(0, 0.12),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _mainController,
      curve: const Interval(0.15, 0.55, curve: Curves.easeOutCubic),
    ));

    _subtitleFade = CurvedAnimation(
      parent: _mainController,
      curve: const Interval(0.28, 0.65, curve: Curves.easeOutCubic),
    );

    _featuresFade = CurvedAnimation(
      parent: _mainController,
      curve: const Interval(0.4, 0.8, curve: Curves.easeOutCubic),
    );
    _featuresSlide = Tween<Offset>(
      begin: const Offset(0, 0.1),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _mainController,
      curve: const Interval(0.4, 0.8, curve: Curves.easeOutCubic),
    ));

    // ── Form card ──────────────────────────────────────────────────────
    _cardFade = CurvedAnimation(
      parent: _mainController,
      curve: const Interval(0.25, 0.85, curve: Curves.easeOutCubic),
    );
    _cardSlide = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _mainController,
      curve: const Interval(0.25, 0.85, curve: Curves.easeOutCubic),
    ));
    _cardScale = Tween<double>(begin: 0.94, end: 1.0).animate(
      CurvedAnimation(
        parent: _mainController,
        curve: const Interval(0.25, 0.9, curve: Curves.easeOutBack),
      ),
    );

    _mainController.forward();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _mainController.dispose();
    super.dispose();
  }

  // Future<void> _submit() async {
  //   _log('Step 1: login form submitted.');
  //   FocusScope.of(context).unfocus();

  //   final auth = ref.read(authProvider);

  //   _log('Step 2: forwarding sign-in to AuthProvider.');
  //   final success = await auth.signIn(
  //     _emailController.text.trim(),
  //     _passwordController.text,
  //   );
  //   _log('Step 3: sign-in flow returned success=$success.');

  //   if (!success && mounted) {
  //     _log('Step 4: displaying login failure message.');
  //     ScaffoldMessenger.of(context).showSnackBar(
  //       SnackBar(
  //         content: Text(auth.errorMessage ?? 'Unable to continue.'),
  //         behavior: SnackBarBehavior.floating,
  //         margin: EdgeInsets.all(context.w(20)),
  //         elevation: 0,
  //       ),
  //     );
  //   } else if (success) {
  //     _log('Step 4: login accepted; app navigation is handled by auth state.');
  //   }
  // }

  Future<void> _submit() async {
    _log('Step 1: login form submitted.');
    FocusScope.of(context).unfocus();

    final auth = ref.read(authProvider);

    _log('Step 2: forwarding sign-in to AuthProvider.');
    final success = await auth.signIn(
      _emailController.text.trim(),
      _passwordController.text,
    );
    _log('Step 3: sign-in flow returned success=$success.');

    if (!mounted) return;

    if (!success) {
      _log('Step 4: displaying login failure message.');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(auth.errorMessage ?? 'Unable to continue.'),
          behavior: SnackBarBehavior.floating,
          margin: EdgeInsets.all(context.w(20)),
          elevation: 0,
        ),
      );
      return;
    }

    // Success → go to MainScreen
    _log('Step 4: login accepted; navigating to MainScreen.');
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => const MainScreen(),
        transitionsBuilder: (_, animation, __, child) {
          return FadeTransition(
            opacity: CurvedAnimation(
              parent: animation,
              curve: Curves.easeOut,
            ),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 480),
      ),
    );
  }

  Future<void> _showForgotPassword() async {
    _log('Password reset flow opened.');
    final sent = await CategoryEntryDialog.show<bool>(
      context,
      title: 'Reset password',
      nameLabel: 'Email Address',
      nameHint: 'Enter your email address',
      nameMaxLength: 50,
      description: 'Enter your email address to receive a reset link.',
      initialName: _emailController.text,
      saveButtonLabel: 'Send reset link',
      onSave: (email, _) async {
        _log('Password reset request submitted to AuthProvider.');
        final success = await ref.read(authProvider).sendPasswordReset(email);
        if (!success) {
          _log('Password reset request failed.');
          throw StateError(
            ref.read(authProvider).errorMessage ?? 'Unable to send reset link.',
          );
        }
        _log('Password reset request accepted.');
        return true;
      },
    );

    _log('Password reset dialog completed (sent: ${sent == true}).');
    if (sent == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password reset link sent.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final size = MediaQuery.sizeOf(context);
    final isWide = size.width >= 900;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // ── Full-screen professional image ───────────────────────────
          Image.network(
            'https://images.unsplash.com/photo-1517248135467-4c7edcad34c4?auto=format&fit=crop&w=1920&q=80',
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            errorBuilder: (_, __, ___) =>
                Container(color: const Color(0xFF0F0F0F)),
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return Container(
                color: const Color(0xFF0F0F0F),
                child: const Center(
                  child: CircularProgressIndicator(
                    color: AppColors.primary,
                    strokeWidth: 2,
                  ),
                ),
              );
            },
          ),

          // ── Dark elegant overlay ─────────────────────────────────────
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Colors.black.withOpacity(0.80),
                  Colors.black.withOpacity(0.58),
                  Colors.black.withOpacity(0.75),
                ],
              ),
            ),
          ),

          // ── Soft vignette ────────────────────────────────────────────
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withOpacity(0.40),
                  Colors.transparent,
                  Colors.transparent,
                  Colors.black.withOpacity(0.50),
                ],
                stops: const [0.0, 0.18, 0.72, 1.0],
              ),
            ),
          ),

          // ── Main content ─────────────────────────────────────────────
          SafeArea(
            child: isWide
                ? _buildDesktopLayout(context, auth)
                : _buildMobileLayout(context, auth),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // DESKTOP
  // ===========================================================================

  Widget _buildDesktopLayout(BuildContext context, AuthProvider auth) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: context.w(56),
        vertical: context.h(40),
      ),
      child: Row(
        children: [
          // Left branding
          Expanded(
            flex: 5,
            child: _buildBrandContent(context),
          ),
          SizedBox(width: context.w(48)),
          // Right form card (static)
          Expanded(
            flex: 4,
            child: Align(
              alignment: Alignment.centerRight,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(context.w(24)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.28),
                      blurRadius: 40,
                      offset: const Offset(0, 22),
                    ),
                  ],
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: context.w(440)),
                  child: FadeTransition(
                    opacity: _cardFade,
                    child: SlideTransition(
                      position: _cardSlide,
                      child: ScaleTransition(
                        scale: _cardScale,
                        child: _buildFormCard(context, auth),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // MOBILE
  // ===========================================================================

  Widget _buildMobileLayout(BuildContext context, AuthProvider auth) {
    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(
        horizontal: context.w(24),
        vertical: context.h(32),
      ),
      child: Column(
        children: [
          _buildBrandContent(context, isMobile: true),
          SizedBox(height: context.h(36)),
          FadeTransition(
            opacity: _cardFade,
            child: SlideTransition(
              position: _cardSlide,
              child: ScaleTransition(
                scale: _cardScale,
                child: _buildFormCard(context, auth),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // BRANDING (staggered)
  // ===========================================================================

  Widget _buildBrandContent(BuildContext context, {bool isMobile = false}) {
    return Column(
      crossAxisAlignment:
          isMobile ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Logo
        FadeTransition(
          opacity: _logoFade,
          child: SlideTransition(
            position: _logoSlide,
            child: Image.asset(
              'assets/images/logo/rdx_logo.png',
              height: context.h(isMobile ? 150 : 210),
              fit: BoxFit.contain,
              alignment:
                  isMobile ? Alignment.center : Alignment.centerLeft,
              errorBuilder: (context, error, stack) => Text(
                'RDX',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: context.w(26),
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.8,
                ),
              ),
            ),
          ),
        ),

        SizedBox(height: context.h(isMobile ? 28 : 48)),

        // Title
        FadeTransition(
          opacity: _titleFade,
          child: SlideTransition(
            position: _titleSlide,
            child: Text(
              'Operations\nPanel',
              textAlign: isMobile ? TextAlign.center : TextAlign.left,
              style: TextStyle(
                color: Colors.white,
                fontSize: context.w(isMobile ? 34 : 48),
                fontWeight: FontWeight.w700,
                height: 1.12,
                letterSpacing: -1.2,
              ),
            ),
          ),
        ),

        SizedBox(height: context.h(18)),

        // Subtitle
        FadeTransition(
          opacity: _subtitleFade,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: context.w(420)),
            child: Text(
              'Manage orders, menu, inventory, staff and rewards from one powerful, modern workspace.',
              textAlign: isMobile ? TextAlign.center : TextAlign.left,
              style: TextStyle(
                color: Colors.white.withOpacity(0.72),
                fontSize: context.w(16),
                height: 1.55,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
        ),

        if (!isMobile) ...[
          SizedBox(height: context.h(42)),
          FadeTransition(
            opacity: _featuresFade,
            child: SlideTransition(
              position: _featuresSlide,
              child: Wrap(
                spacing: context.w(28),
                runSpacing: context.h(14),
                children: [
                  _featureItem(Icons.receipt_long_rounded, 'Live Orders'),
                  _featureItem(Icons.restaurant_menu_rounded, 'Menu Control'),
                  _featureItem(Icons.inventory_2_outlined, 'Inventory'),
                  _featureItem(Icons.people_alt_outlined, 'Staff Access'),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _featureItem(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: AppColors.primary),
        const SizedBox(width: 8),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withOpacity(0.78),
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // FORM CARD
  // ===========================================================================

  Widget _buildFormCard(BuildContext context, AuthProvider auth) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        context.w(36),
        context.h(40),
        context.w(36),
        context.h(36),
      ),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.97),
        borderRadius: BorderRadius.circular(context.w(24)),
        border: Border.all(
          color: Colors.white.withOpacity(0.25),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Welcome back',
            style: AppTextStyles.h1(context).copyWith(
              color: AppColors.textPrimary,
              fontSize: context.w(28),
              letterSpacing: -0.6,
            ),
          ),
          SizedBox(height: context.h(8)),
          Text(
            'Sign in with your admin or staff account',
            style: AppTextStyles.body(context).copyWith(
              color: AppColors.textMuted,
              height: 1.4,
            ),
          ),
          SizedBox(height: context.h(32)),

          // Email
          Text(
            'Email Address',
            style: AppTextStyles.bodySemi(context).copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          SizedBox(height: context.h(8)),
          RdxTextField(
            controller: _emailController,
            maxLength: 50,
            keyboardType: TextInputType.emailAddress,
            hint: 'Enter your email address',
            prefixIcon: Icon(
              Icons.mail_outline_rounded,
              size: context.w(18),
            ),
          ),

          SizedBox(height: context.h(20)),

          // Password
          Text(
            'Password',
            style: AppTextStyles.bodySemi(context).copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          SizedBox(height: context.h(8)),
          RdxTextField(
            controller: _passwordController,
            maxLength: 50,
            obscureText: _obscurePassword,
            hint: 'Enter your password',
            prefixIcon: Icon(
              Icons.lock_outline_rounded,
              size: context.w(18),
            ),
            suffixIcon: IconButton(
              tooltip: _obscurePassword ? 'Show password' : 'Hide password',
              onPressed: () {
                setState(() => _obscurePassword = !_obscurePassword);
              },
              icon: Icon(
                _obscurePassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: context.w(18),
              ),
            ),
          ),

          SizedBox(height: context.h(10)),

          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: auth.isLoading ? null : _showForgotPassword,
              style: TextButton.styleFrom(
                padding: EdgeInsets.symmetric(
                  horizontal: context.w(2),
                  vertical: context.h(4),
                ),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                'Forgot password?',
                style: AppTextStyles.bodySemi(context).copyWith(
                  color: AppColors.primary,
                ),
              ),
            ),
          ),

          SizedBox(height: context.h(24)),

          // Sign In button
          SizedBox(
            width: double.infinity,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(context.w(24)),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withOpacity(0.35),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(context.w(24)),
                child: RdxActionButton(
                  label: 'Sign In',
                  onPressed: _submit,
                  isPrimary: true,
                  isLoading: auth.isLoading,
                ),
              ),
            ),
          ),

          SizedBox(height: context.h(22)),

          Center(
            child: Text(
              'Need access? Ask your restaurant admin\nto create an account.',
              textAlign: TextAlign.center,
              style: AppTextStyles.body(context).copyWith(
                color: AppColors.textMuted,
                fontSize: context.w(13),
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}