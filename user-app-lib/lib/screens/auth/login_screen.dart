import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/errors/app_exception.dart';
import '../../core/errors/error_handler.dart';
import '../../core/errors/error_type.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/responsive.dart';
import '../../core/utils/error_utils.dart';
import '../../core/router/app_router.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/custom_button.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _phoneController = TextEditingController();
  final _phoneFocus = FocusNode();
  bool _isRequestingOtp = false;
  bool _showError = false;
  String? _requestError;
  AppException? _screenException;

  @override
  void initState() {
    super.initState();
    _phoneFocus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _phoneFocus.dispose();
    super.dispose();
  }

  bool _validatePhoneRequirements() =>
      RegExp(r'^\d{10}$').hasMatch(_phoneController.text);

  Future<void> _continueWithPhone() async {
    if (!_validatePhoneRequirements()) {
      HapticFeedback.lightImpact();
      setState(() => _showError = true);
      return;
    }
    FocusScope.of(context).unfocus();
    final fullPhone = '+91${_phoneController.text}';
    setState(() {
      _isRequestingOtp = true;
      _requestError = null;
      _screenException = null;
    });
    try {
      await ref.read(otpControllerProvider.notifier).sendOtp(fullPhone);
      if (!mounted) return;
      final exception = ref.read(otpControllerProvider).exception;
      if (exception != null) {
        setState(() {
          if (exception.type == ErrorType.validation) {
            _requestError = exception.message;
          } else {
            _screenException = exception;
          }
        });
        return;
      }
      context.push(AppRoutes.otp, extra: fullPhone);
    } catch (error, stackTrace) {
      if (!mounted) return;
      setState(() {
        _screenException = ErrorHandler.handle(
          error,
          stackTrace: stackTrace,
          context: 'Authentication',
          operation: 'request OTP',
        );
      });
    } finally {
      if (mounted) setState(() => _isRequestingOtp = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final otpState = ref.watch(otpControllerProvider);
    final screenException = _screenException;
    if (screenException != null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: screenErrorView(
            screenException,
            onRetry: _continueWithPhone,
            onBack: context.canPop() ? () => context.pop() : null,
          ),
        ),
      );
    }

    final busy = otpState.isLoading || _isRequestingOtp;
    final isValid = _validatePhoneRequirements();
    final canContinue = isValid && !busy;
    final focused = _phoneFocus.hasFocus;

    final borderColor = _showError && !isValid
        ? AppColors.primaryRedDark
        : focused
            ? AppColors.primaryRedDark
            : AppColors.border;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return _FadeSlide(
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: context.defaultScreenPadding(
                      top: context.h(40), bottom: context.h(14)),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight - context.h(54),
                    ),
                    child: IntrinsicHeight(
                      child: Column(
                        children: [
                          SizedBox(height: context.h(30)),

                          // ─── Logo with soft red glow ───
                          Column(
                            children: [
                              Container(
                                padding: EdgeInsets.fromLTRB(
                                  context.w(28),
                                  context.w(28),
                                  context.w(28),
                                  context.h(2),
                                ),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [
                                      AppColors.primaryRedDark.withAlpha(50),
                                      AppColors.primaryRedDark.withAlpha(0),
                                    ],
                                  ),
                                ),
                                child: Image.asset(
                                  'assets/images/logo/rdx_icon.png',
                                  height: context.h(80),
                                  fit: BoxFit.contain,
                                ),
                              ),
                              Text(
                                'We Serve Passion',
                                style: AppTextStyles.bodySmallSemi(context),
                              ),
                            ],
                          ),
                          SizedBox(height: context.h(40)),

                          // ─── Login card ───
                          Container(
                            width: double.infinity,
                            padding: EdgeInsets.all(context.w(22)),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius:
                                  BorderRadius.circular(context.w(30)),
                              border: Border.all(
                                  color: AppColors.border.withAlpha(120)),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withAlpha(90),
                                  blurRadius: 30,
                                  offset: const Offset(0, 14),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Welcome back',
                                    style: AppTextStyles.h2(context)),
                                SizedBox(height: context.h(8)),
                                Text(
                                  'Enter your mobile number to continue.',
                                  style: AppTextStyles.bodySmall(context),
                                ),
                                SizedBox(height: context.h(28)),

                                // ─── Phone field ───
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  height: context.h(70),
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceLight,
                                    borderRadius:
                                        BorderRadius.circular(context.w(20)),
                                    border: Border.all(
                                        color: borderColor, width: 1.4),
                                  ),
                                  child: Row(
                                    children: [
                                      Padding(
                                        padding: EdgeInsets.symmetric(
                                            horizontal: context.w(24)),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text('🇮🇳',
                                                style: TextStyle(
                                                    fontSize: context.w(20))),
                                            SizedBox(width: context.w(8)),
                                            Text('+91',
                                                style: AppTextStyles.body(
                                                    context)),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        width: context.w(1),
                                        height: context.h(32),
                                        color: AppColors.border,
                                      ),
                                      Expanded(
                                        child: Padding(
                                          padding: EdgeInsets.only(
                                              left: context.w(20),
                                              right: context.w(12)),
                                          child: TextField(
                                            controller: _phoneController,
                                            focusNode: _phoneFocus,
                                            keyboardType: TextInputType.phone,
                                            textInputAction:
                                                TextInputAction.done,
                                            autofillHints: const [
                                              AutofillHints
                                                  .telephoneNumberNational
                                            ],
                                            cursorColor:
                                                AppColors.primaryRedDark,
                                            maxLength: 10,
                                            inputFormatters: [
                                              FilteringTextInputFormatter
                                                  .digitsOnly,
                                              LengthLimitingTextInputFormatter(
                                                  10),
                                            ],
                                            onChanged: (_) => setState(() {
                                              _requestError = null;
                                              if (_validatePhoneRequirements()) {
                                                _showError = false;
                                              }
                                            }),
                                            onSubmitted: (_) =>
                                                _continueWithPhone(),
                                            style: AppTextStyles.body(context)
                                                .copyWith(letterSpacing: 1.2),
                                            decoration: InputDecoration(
                                              counterText: '',
                                              border: InputBorder.none,
                                              hintText: 'Mobile number',
                                              hintStyle:
                                                  AppTextStyles.body(context)
                                                      .copyWith(
                                                          color: AppColors
                                                              .textMuted),
                                            ),
                                          ),
                                        ),
                                      ),
                                      AnimatedSwitcher(
                                        duration:
                                            const Duration(milliseconds: 200),
                                        child: isValid
                                            ? Padding(
                                                key: const ValueKey('ok'),
                                                padding: EdgeInsets.only(
                                                    right: context.w(16)),
                                                child: Icon(
                                                  Icons.check_circle_rounded,
                                                  color:
                                                      AppColors.primaryRedDark,
                                                  size: context.w(22),
                                                ),
                                              )
                                            : const SizedBox.shrink(
                                                key: ValueKey('no')),
                                      ),
                                    ],
                                  ),
                                ),

                                // ─── Inline error ───
                                AnimatedSize(
                                  duration: const Duration(milliseconds: 200),
                                  alignment: Alignment.topLeft,
                                  child: (_showError && !isValid) ||
                                          _requestError != null
                                      ? Padding(
                                          padding: EdgeInsets.only(
                                              top: context.h(8),
                                              left: context.w(6)),
                                          child: Text(
                                            _requestError ??
                                                'Enter a valid 10-digit mobile number',
                                            style:
                                                AppTextStyles.overline(context)
                                                    .copyWith(
                                                        color: AppColors
                                                            .primaryRedDark),
                                          ),
                                        )
                                      : const SizedBox(width: double.infinity),
                                ),
                                SizedBox(height: context.h(20)),

                                CustomButton(
                                  label: 'Continue',
                                  isLoading: busy,
                                  isEnabled: canContinue,
                                  disabledBackgroundColor:
                                      AppColors.surfaceElevated,
                                  disabledTextColor: AppColors.textSecondary,
                                  onPressed: _continueWithPhone,
                                ),
                              ],
                            ),
                          ),

                          const Spacer(),
                          SizedBox(height: context.h(20)),

                          Padding(
                            padding: EdgeInsets.only(bottom: context.h(4)),
                            child: Text.rich(
                              TextSpan(
                                text: 'By continuing, you agree to our ',
                                style: AppTextStyles.overline(context),
                                children: [
                                  TextSpan(
                                    text: 'Terms of Service',
                                    style: AppTextStyles.overline(context)
                                        .copyWith(
                                            color: AppColors.primaryRedDark),
                                  ),
                                  const TextSpan(text: ' and '),
                                  TextSpan(
                                    text: 'Privacy Policy',
                                    style: AppTextStyles.overline(context)
                                        .copyWith(
                                            color: AppColors.primaryRedDark),
                                  ),
                                ],
                              ),
                              textAlign: TextAlign.center,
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
      ),
    );
  }
}

/// Subtle fade + upward slide on first build.
class _FadeSlide extends StatelessWidget {
  const _FadeSlide({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child:
            Transform.translate(offset: Offset(0, 24 * (1 - t)), child: child),
      ),
      child: child,
    );
  }
}
