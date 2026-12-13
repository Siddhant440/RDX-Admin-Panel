import 'package:flutter/material.dart';
import 'package:rdx_admin/core/theme/app_colors.dart';
import 'package:rdx_admin/core/theme/text_styles.dart';
import 'package:rdx_admin/core/web/recaptcha_badge_visibility.dart';

class RecaptchaDisclosure extends StatelessWidget {
  const RecaptchaDisclosure({super.key});

  static final _privacyPolicyUri =
      Uri.parse('https://policies.google.com/privacy');
  static final _termsOfServiceUri =
      Uri.parse('https://policies.google.com/terms');

  @override
  Widget build(BuildContext context) {
    final textStyle = AppTextStyles.bodySmallSemi(context)
        .copyWith(color: AppColors.textMuted);
    final linkStyle = textStyle.copyWith(decoration: TextDecoration.underline);

    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 3,
      children: [
        Text(
          'This site is protected by reCAPTCHA and the Google',
          style: textStyle,
        ),
        _policyLink(
          _privacyPolicyUri,
          'Privacy Policy',
          linkStyle,
        ),
        Text('and', style: textStyle),
        _policyLink(
          _termsOfServiceUri,
          'Terms of Service',
          linkStyle,
        ),
        Text('apply.', style: textStyle),
      ],
    );
  }

  Widget _policyLink(Uri uri, String label, TextStyle style) {
    return InkWell(
      onTap: () => openExternalUrl(uri),
      child: Text(label, style: style),
    );
  }
}
