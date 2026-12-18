import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/responsive_size.dart';

class RdxTwoOptionToggle extends StatelessWidget {
  const RdxTwoOptionToggle({
    super.key,
    required this.width,
    required this.height,
    required this.keyPrefix,
    required this.firstLabel,
    required this.secondLabel,
    required this.firstSelected,
    required this.onChanged,
  });

  final double width;
  final double height;
  final String keyPrefix;
  final String firstLabel;
  final String secondLabel;
  final bool firstSelected;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final radius = context.h(8).clamp(6.0, 8.0).toDouble();

    Widget option(String label, bool isFirst, bool selected) {
      return Expanded(
        child: Material(
          key: ValueKey('$keyPrefix-${label.toLowerCase()}'),
          color: selected ? colors.primary : colors.surface,
          borderRadius: BorderRadius.circular(radius),
          child: InkWell(
            onTap: () => onChanged(isFirst),
            borderRadius: BorderRadius.circular(radius),
            child: Center(
              child: Text(
                label,
                style: AppTextStyles.bodySemi(context).copyWith(
                  color: selected ? AppColors.white : colors.textSecondary,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      width: width,
      height: height,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: context.w(3).clamp(2.0, 3.0).toDouble(),
        ),
        decoration: BoxDecoration(
          color: colors.surfaceVariant,
          borderRadius: BorderRadius.circular(radius),
        ),
        foregroundDecoration: BoxDecoration(
          border: Border.all(color: colors.border),
          borderRadius: BorderRadius.circular(radius),
        ),
        child: Row(
          children: [
            option(firstLabel, true, firstSelected),
            option(secondLabel, false, !firstSelected),
          ],
        ),
      ),
    );
  }
}
