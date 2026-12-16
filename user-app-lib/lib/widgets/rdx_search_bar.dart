import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/text_styles.dart';
import '../core/utils/responsive.dart';

class RdxSearchBar extends StatelessWidget {
  const RdxSearchBar({
    super.key,
    required this.onChanged,
    this.controller,
    this.hintText = 'Search your meal ...',
    this.onSubmitted,
    this.onSearch,
    this.onClear,
    this.showClearButton = false,
  });

  final ValueChanged<String> onChanged;
  final TextEditingController? controller;
  final String hintText;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onSearch;
  final VoidCallback? onClear;
  final bool showClearButton;

  @override
  Widget build(BuildContext context) {
    final hasSearchText = controller?.text.trim().isNotEmpty ?? false;
    final searchIconColor =
        hasSearchText ? AppColors.primaryRedDark : AppColors.textPrimary;

    return Container(
      height: context.h(48),
      padding: EdgeInsets.symmetric(horizontal: context.w(16)),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(context.w(24)),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          SizedBox(width: context.w(8)),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              onSubmitted: onSubmitted,
              textCapitalization: TextCapitalization.sentences,
              textInputAction:
                  onSubmitted == null ? null : TextInputAction.done,
              style: AppTextStyles.bodyLarge(context),
              decoration: InputDecoration(
                border: InputBorder.none,
                isCollapsed: true,
                hintText: hintText,
                hintStyle: AppTextStyles.bodyLarge(context)
                    .copyWith(color: AppColors.textMuted),
              ),
            ),
          ),
          if (showClearButton && (controller?.text.isNotEmpty ?? false)) ...[
            SizedBox(width: context.w(8)),
            IconButton(
              onPressed: () {
                controller?.clear();
                onChanged('');
                onClear?.call();
              },
              tooltip: 'Clear search',
              visualDensity: VisualDensity.compact,
              constraints:
                  BoxConstraints.tightFor(width: context.w(36), height: 36),
              padding: EdgeInsets.zero,
              icon: Icon(
                Icons.close_rounded,
                color: AppColors.textMuted,
                size: context.w(26),
              ),
            ),
          ],
          SizedBox(
            width: context.w(
              showClearButton && (controller?.text.isNotEmpty ?? false) ? 0 : 8,
            ),
          ),
          if (onSearch == null)
            Icon(
              Icons.search,
              color: searchIconColor,
              size: 30,
            )
          else
            IconButton(
              onPressed: onSearch,
              tooltip: 'Search',
              visualDensity: VisualDensity.compact,
              constraints:
                  BoxConstraints.tightFor(width: context.w(36), height: 36),
              padding: EdgeInsets.zero,
              icon: Icon(
                Icons.search,
                color: searchIconColor,
                size: context.w(34),
              ),
            ),
        ],
      ),
    );
  }
}
