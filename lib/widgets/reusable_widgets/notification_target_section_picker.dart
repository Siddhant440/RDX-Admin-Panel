import 'package:flutter/material.dart';
import 'package:rdx_admin/core/theme/text_styles.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_category_tabs.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/responsive_size.dart';
import '../../models/notification_model.dart';

class NotificationTargetSectionPicker extends StatelessWidget {
  const NotificationTargetSectionPicker({
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final NotificationTargetSection? selected;
  final ValueChanged<NotificationTargetSection> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Related section *',
          style: AppTextStyles.body(context).copyWith(color: colors.textMuted),
        ),
        SizedBox(height: context.h(8)),
        RdxCategoryTabs(
          labels: NotificationTargetSection.values
              .map((section) => section.label)
              .toList(growable: false),
          selectedLabel: selected?.label ?? '',
          onSelected: (label) {
            final section = NotificationTargetSection.values
                .firstWhere((section) => section.label == label);
            onSelected(section);
          },
          expand: false,
        ),
      ],
    );
  }
}
