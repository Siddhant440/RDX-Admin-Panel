import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rdx_admin/core/theme/app_colors.dart';
import 'package:rdx_admin/core/theme/text_styles.dart';
import 'package:rdx_admin/core/utils/responsive_size.dart';
import 'package:rdx_admin/providers/auth_provider.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_text_field.dart';
import 'package:rdx_admin/widgets/reusable_widgets/recaptcha_disclosure.dart';

class AdminOtpDialog extends ConsumerStatefulWidget {
  const AdminOtpDialog({
    required this.title,
    required this.message,
    super.key,
  });

  final String title;
  final String message;

  static Future<bool?> show(
    BuildContext context, {
    required String title,
    required String message,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (_) => AdminOtpDialog(title: title, message: message),
    );
  }

  @override
  ConsumerState<AdminOtpDialog> createState() => _AdminOtpDialogState();
}

class _AdminOtpDialogState extends ConsumerState<AdminOtpDialog> {
  final _otpController = TextEditingController();
  Timer? _timer;
  int _secondsLeft = 30;
  bool _sending = false;
  bool _verifying = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _sendOtp());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _otpController.dispose();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _secondsLeft = 30);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsLeft <= 1) {
        timer.cancel();
        setState(() => _secondsLeft = 0);
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  Future<void> _sendOtp() async {
    if (_sending || _verifying) return;
    setState(() {
      _sending = true;
      _errorMessage = null;
      _otpController.clear();
    });

    try {
      await ref.read(authProvider).sendReauthenticationOtp();
      if (!mounted) return;
      final auth = ref.read(authProvider);
      if (auth.reauthenticationVerified) {
        Navigator.of(context).pop(true);
      } else {
        _startTimer();
      }
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = error.message ?? 'Unable to send OTP.');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error is StateError
            ? error.message
            : 'Unable to send OTP. Please try again.';
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _confirm() async {
    if (_verifying || _otpController.text.length != 6) return;
    setState(() {
      _verifying = true;
      _errorMessage = null;
    });

    try {
      await ref
          .read(authProvider)
          .reauthenticateCurrentUserWithOtp(_otpController.text);
      if (mounted) Navigator.of(context).pop(true);
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = switch (error.code) {
          'invalid-verification-code' => 'The OTP is incorrect. Try again.',
          'session-expired' => 'The OTP expired. Request a new code.',
          _ => error.message ?? 'Unable to verify the OTP.',
        };
        _otpController.clear();
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Unable to verify the OTP. Please try again.';
      });
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  String _maskedPhone(String? phoneNumber) {
    if (phoneNumber == null || phoneNumber.isEmpty) return 'your mobile number';
    if (phoneNumber.length <= 4) return phoneNumber;
    return '${phoneNumber.substring(0, phoneNumber.length - 4)}****';
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final auth = ref.watch(authProvider);
    final isBusy = _sending || _verifying;
    final phoneMessage = 'A verification code will be sent to '
        '${_maskedPhone(auth.reauthenticationPhoneNumber)}.';
    final message = widget.message.trim().isEmpty
        ? phoneMessage
        : '${widget.message.trim()}\n\n$phoneMessage';

    return AlertDialog(
      backgroundColor: colors.surface,
      title: Text(
        widget.title,
        style: AppTextStyles.bodyLargeSemi(context)
            .copyWith(color: colors.textPrimary),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            message,
            style: AppTextStyles.body(context)
                .copyWith(color: colors.textSecondary),
          ),
          if (kIsWeb) ...[
            SizedBox(height: context.h(8)),
            const RecaptchaDisclosure(),
          ],
          SizedBox(height: context.h(16)),
          RdxTextField(
            controller: _otpController,
            label: '6-digit OTP *',
            hint: 'Enter verification code',
            keyboardType: TextInputType.number,
            maxLength: 6,
            enabled: auth.reauthenticationOtpSent && !_sending && !_verifying,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            onChanged: (_) => setState(() => _errorMessage = null),
          ),
          if (_errorMessage != null) ...[
            SizedBox(height: context.h(8)),
            Text(
              _errorMessage!,
              style: AppTextStyles.bodySmallSemi(context)
                  .copyWith(color: AppColors.danger),
            ),
          ],
          SizedBox(height: context.h(8)),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _secondsLeft == 0 && !isBusy ? _sendOtp : null,
              child: Text(
                _secondsLeft == 0
                    ? 'Resend OTP'
                    : 'Resend in 00:${_secondsLeft.toString().padLeft(2, '0')}',
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: isBusy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed:
              isBusy || _otpController.text.length != 6 ? null : _confirm,
          child: _verifying
              ? SizedBox(
                  height: context.h(16),
                  width: context.h(16),
                  child: const CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Confirm'),
        ),
      ],
    );
  }
}
