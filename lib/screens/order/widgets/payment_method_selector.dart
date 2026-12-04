import 'package:flutter/material.dart';
import 'package:rdx_admin/core/theme/app_colors.dart';
import 'package:rdx_admin/core/theme/text_styles.dart';
import 'package:rdx_admin/core/utils/responsive_size.dart';

class PaymentMethodOption<T> {
  const PaymentMethodOption({
    required this.value,
    required this.label,
    required this.icon,
  });

  final T value;
  final String label;
  final IconData icon;
}

class PaymentMethodSelector<T> extends StatelessWidget {
  const PaymentMethodSelector({
    required this.options,
    required this.selected,
    required this.onSelected,
    this.enabled = true,
    super.key,
  });

  final List<PaymentMethodOption<T>> options;
  final T? selected;
  final ValueChanged<T> onSelected;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(context.h(14)),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(context.h(10)),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.payment_outlined,
                size: context.h(18),
                color: AppColors.primary,
              ),
              SizedBox(width: context.w(8)),
              Text(
                'Payment method',
                style: AppTextStyles.bodyLargeSemi(context)
                    .copyWith(color: colors.textPrimary),
              ),
            ],
          ),
          SizedBox(height: context.h(12)),
          Wrap(
            spacing: context.w(8).clamp(6.0, 10.0),
            runSpacing: context.h(8).clamp(6.0, 10.0),
            children: [
              for (final option in options)
                _PaymentMethodTag<T>(
                  option: option,
                  selected: selected == option.value,
                  enabled: enabled,
                  onSelected: onSelected,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PaymentMethodTag<T> extends StatelessWidget {
  const _PaymentMethodTag({
    required this.option,
    required this.selected,
    required this.enabled,
    required this.onSelected,
  });

  final PaymentMethodOption<T> option;
  final bool selected;
  final bool enabled;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final horizontalPadding = context.w(10).clamp(8.0, 12.0);
    final verticalPadding = context.h(8).clamp(6.0, 10.0);

    return Material(
      color:
          selected ? AppColors.primary.withValues(alpha: 0.15) : colors.surface,
      borderRadius: BorderRadius.circular(context.h(10)),
      child: InkWell(
        onTap: enabled ? () => onSelected(option.value) : null,
        borderRadius: BorderRadius.circular(context.h(10)),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: verticalPadding,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(context.h(10)),
            border: Border.all(
              color: selected ? AppColors.primary : colors.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                option.icon,
                size: context.h(16).clamp(14.0, 18.0),
                color: selected ? AppColors.primary : colors.textSecondary,
              ),
              SizedBox(width: context.w(6).clamp(4.0, 8.0)),
              Text(
                option.label,
                style: AppTextStyles.bodySemi(context).copyWith(
                  color: selected ? colors.primary : colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
