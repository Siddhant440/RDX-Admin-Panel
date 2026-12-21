import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rdx_admin/core/theme/app_colors.dart';
import 'package:rdx_admin/core/theme/text_styles.dart';
import 'package:rdx_admin/core/utils/responsive_size.dart';
import 'package:rdx_admin/widgets/buttons/rdx_action_button.dart';
import 'package:rdx_admin/widgets/dialogs/rdx_notice_dialog.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_text_field.dart';
import 'package:rdx_admin/widgets/reusable_widgets/loading_indicator.dart';

import '../../providers/auth_provider.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with TickerProviderStateMixin {
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();
  Timer? _resendTimer;
  int _resendSeconds = 0;
  bool _otpFormVisible = false;
  bool _verifyingOtp = false;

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
    _resendTimer?.cancel();
    _phoneController.dispose();
    _otpController.dispose();
    _mainController.dispose();
    super.dispose();
  }

  void _startResendTimer() {
    _resendTimer?.cancel();
    setState(() => _resendSeconds = 30);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_resendSeconds <= 1) {
        timer.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds--);
      }
    });
  }

  Future<void> _showLoginError(String message) async {
    if (!mounted || message.trim().isEmpty) return;

    await RdxNoticeDialog.show(
      context,
      title: 'Unable to continue',
      message: message,
    );
  }

  Future<void> _sendOtp() async {
    final mobileNumber = _phoneController.text.trim();
    if (!RegExp(r'^\d{10}$').hasMatch(mobileNumber)) {
      await _showLoginError('Enter a valid 10-digit mobile number.');
      return;
    }

    FocusScope.of(context).unfocus();
    _otpController.clear();
    final phoneNumber = '+91$mobileNumber';
    final auth = ref.read(authProvider);
    final requested = await auth.sendLoginOtp(phoneNumber);
    if (!mounted) return;
    if (requested && ref.read(authProvider).loginOtpSent) {
      _otpFormVisible = true;
      _startResendTimer();
    } else if (!requested) {
      await _showLoginError(
        auth.errorMessage ?? 'Unable to send OTP. Please try again.',
      );
    }
  }

  Future<void> _verifyOtp() async {
    final code = _otpController.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      await _showLoginError('Enter the 6-digit OTP.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _verifyingOtp = true);
    var authenticated = false;
    String? verificationError;
    try {
      final auth = ref.read(authProvider);
      authenticated = await auth.verifyLoginOtp(code);
      if (!authenticated) {
        verificationError =
            auth.errorMessage ?? 'Unable to verify OTP. Please try again.';
      }
    } finally {
      if (mounted) {
        setState(() {
          _verifyingOtp = false;
          if (authenticated) _otpFormVisible = false;
        });
      }
    }
    if (!authenticated && mounted) {
      await _showLoginError(
        verificationError ?? 'Unable to verify OTP. Please try again.',
      );
    }
  }

  Future<void> _resendOtp() async {
    final auth = ref.read(authProvider);
    final phoneNumber = auth.loginPhoneNumber;
    if (phoneNumber == null || _resendSeconds > 0) return;
    _otpController.clear();
    final requested = await auth.sendLoginOtp(phoneNumber);
    if (!mounted) return;
    if (requested && auth.loginOtpSent) {
      _startResendTimer();
    } else if (!requested) {
      await _showLoginError(
        auth.errorMessage ?? 'Unable to send OTP. Please try again.',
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
                child: const LoadingIndicator(size: 24),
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
    final cardMaxWidth = 440 * _loginCardScale(context);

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
                  constraints: BoxConstraints(maxWidth: cardMaxWidth),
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
              alignment: isMobile ? Alignment.center : Alignment.centerLeft,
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
              'Operations Panel',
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

  double _loginCardScale(BuildContext context) {
    return (MediaQuery.sizeOf(context).width / 1440).clamp(0.8, 1.1);
  }

  TextStyle _scaledCardText(
    TextStyle style,
    double scale, {
    required double baseFontSize,
  }) {
    return style.copyWith(fontSize: baseFontSize * scale);
  }

  Widget _buildFormCard(BuildContext context, AuthProvider auth) {
    final scale = _loginCardScale(context);
    final showOtpForm = auth.loginOtpSent || _otpFormVisible || _verifyingOtp;
    final isVerifyingOtp = auth.isLoading || _verifyingOtp;
    final canRequestOtp = _resendSeconds == 0 && auth.loginPhoneNumber != null;

    return Container(
      key: const ValueKey('login-form-card'),
      width: double.infinity,
      constraints: BoxConstraints(maxWidth: 440 * scale),
      padding:
          EdgeInsets.fromLTRB(36 * scale, 40 * scale, 36 * scale, 36 * scale),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.97),
        borderRadius: BorderRadius.circular(24 * scale),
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
            style: _scaledCardText(
              AppTextStyles.h1(context).copyWith(
                color: AppColors.textPrimary,
                letterSpacing: -0.6,
              ),
              scale,
              baseFontSize: 28,
            ),
          ),
          SizedBox(height: 8 * scale),
          Text(
            'Sign in using the mobile number registered to your account.',
            style: _scaledCardText(
              AppTextStyles.body(context).copyWith(
                color: AppColors.textMuted,
                height: 1.4,
              ),
              scale,
              baseFontSize: 13.5,
            ),
          ),
          SizedBox(height: 24 * scale),
          Row(
            children: [
              Text(
                'Mobile number',
                style: _scaledCardText(
                  AppTextStyles.body(context)
                      .copyWith(color: AppColors.textMuted),
                  scale,
                  baseFontSize: 13.5,
                ),
              ),
              const Spacer(),
              if (showOtpForm)
                TextButton(
                  onPressed: isVerifyingOtp
                      ? null
                      : () {
                          _resendTimer?.cancel();
                          _otpController.clear();
                          ref.read(authProvider).clearLoginOtp();
                          setState(() {
                            _otpFormVisible = false;
                            _resendSeconds = 0;
                          });
                        },
                  child: const Text('Change'),
                ),
            ],
          ),
          SizedBox(height: 6 * scale),
          RdxTextField(
            controller: _phoneController,
            maxLength: 10,
            keyboardType: TextInputType.phone,
            hint: 'Enter Mobile Number',
            prefixIcon: SizedBox(
              width: 48 * scale,
              child: Center(
                child: Text(
                  '+91',
                  style: AppTextStyles.body(context).copyWith(
                    fontSize: RdxTextField.textFontSize(context),
                  ),
                ),
              ),
            ),
            enabled: !showOtpForm && !auth.isLoading,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
          ),
          if (showOtpForm) ...[
            SizedBox(height: 12 * scale),
            RdxTextField(
              controller: _otpController,
              label: 'Verification code',
              maxLength: 6,
              keyboardType: TextInputType.number,
              hint: 'Enter OTP',
              prefixIcon: Icon(
                Icons.sms_outlined,
                size: 18 * scale,
              ),
              enabled: !isVerifyingOtp && auth.loginOtpSent,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Enter the 6-digit OTP',
                    style: _scaledCardText(
                      AppTextStyles.bodySmall(context)
                          .copyWith(color: AppColors.textMuted),
                      scale,
                      baseFontSize: 12,
                    ),
                  ),
                ),
                TextButton(
                  onPressed:
                      isVerifyingOtp || _resendSeconds > 0 ? null : _resendOtp,
                  child: Text(
                    _resendSeconds == 0
                        ? 'Resend OTP'
                        : 'Resend in 00:${_resendSeconds.toString().padLeft(2, '0')}',
                  ),
                ),
              ],
            ),
          ],
          SizedBox(height: 20 * scale),
          SizedBox(
            width: double.infinity,
            child: RdxActionButton(
              label: showOtpForm
                  ? auth.loginOtpSent
                      ? 'Verify OTP'
                      : 'Request new OTP'
                  : 'Send OTP',
              requiresInternet: false,
              onPressed: isVerifyingOtp
                  ? null
                  : showOtpForm
                      ? auth.loginOtpSent
                          ? _verifyOtp
                          : canRequestOtp
                              ? _resendOtp
                              : null
                      : _sendOtp,
              isPrimary: true,
              isLoading: isVerifyingOtp,
            ),
          ),
          SizedBox(height: 22 * scale),
          Center(
            child: Text(
              'Need access? Ask your admin to create account.',
              textAlign: TextAlign.center,
              style: _scaledCardText(
                AppTextStyles.body(context).copyWith(
                  color: AppColors.textMuted,
                  height: 1.45,
                ),
                scale,
                baseFontSize: 13.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
