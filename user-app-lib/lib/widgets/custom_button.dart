import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/text_styles.dart';
import '../core/utils/responsive.dart';

enum CustomButtonType { primary, secondary, tertiary }

class CustomButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final CustomButtonType type;
  final IconData? trailingIcon;
  final Widget? labelChild;
  final bool isLoading;
  final bool isEnabled;
  final Color? color;
  final Color? textColor;
  final Color? disabledTextColor;
  final Color? disabledBackgroundColor;
  final EdgeInsetsGeometry? padding;
  final double? fontSize;

  const CustomButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.type = CustomButtonType.primary,
    this.trailingIcon,
    this.labelChild,
    this.isLoading = false,
    this.isEnabled = true,
    this.color,
    this.textColor,
    this.disabledTextColor,
    this.disabledBackgroundColor,
    this.padding,
    this.fontSize,
  });

  @override
  Widget build(BuildContext context) {
    final buttonColor = color ?? AppColors.primaryRedDark;
    final isPrimary = type == CustomButtonType.primary;
    final isTertiary = type == CustomButtonType.tertiary;
    final isDisabled = isLoading || !isEnabled || onPressed == null;

    return SizedBox(
      width: double.infinity,
      height: context.h(56),
      child: isPrimary
          ? ElevatedButton(
              onPressed: isDisabled ? null : onPressed,
              style: ElevatedButton.styleFrom(
                backgroundColor: buttonColor,
                disabledBackgroundColor: disabledBackgroundColor ??
                    buttonColor.withValues(alpha: 0.5),
                padding: padding,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(context.w(50)),
                ),
                elevation: 0,
              ),
              child: _content(
                context,
                labelChild: labelChild,
                textColor: isDisabled
                    ? disabledTextColor ?? AppColors.textPrimary
                    : textColor ?? AppColors.textPrimary,
              ),
            )
          : OutlinedButton(
              onPressed: isDisabled ? null : onPressed,
              style: OutlinedButton.styleFrom(
                padding: padding,
                side: BorderSide(
                  color: isTertiary ? buttonColor : AppColors.border,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(context.w(50)),
                ),
              ),
              child: _content(
                context,
                labelChild: labelChild,
                textColor: isDisabled
                    ? disabledTextColor ??
                        (isTertiary ? buttonColor : AppColors.textPrimary)
                    : textColor ??
                        (isTertiary ? buttonColor : AppColors.textPrimary),
              ),
            ),
    );
  }

  Widget _content(
    BuildContext context, {
    required Color textColor,
    Widget? labelChild,
  }) {
    if (isLoading) {
      return SizedBox(
        height: context.h(30),
        width: context.h(30),
        child: const CircularProgressIndicator(
          strokeWidth: 2.4,
          color: AppColors.textPrimary,
        ),
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        labelChild ??
            Text(
              label,
              style: AppTextStyles.bodySemi(context).copyWith(color: textColor),
            ),
        if (trailingIcon != null) ...[
          SizedBox(width: context.w(20)),
          Icon(trailingIcon, color: textColor, size: context.w(20)),
        ],
      ],
    );
  }
}
