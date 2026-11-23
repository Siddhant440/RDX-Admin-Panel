import 'package:flutter/material.dart';
import 'package:rdx_admin/core/theme/text_styles.dart';
import 'package:rdx_admin/widgets/buttons/app_back_button.dart';
import '../../core/utils/responsive_size.dart';

/// Shared inline page heading used throughout the admin screens.
class RdxHeader extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final String? subtitle;
  final bool showBackButton;
  final List<Widget>? actions;

  /// Optional override for the back button.
  /// When null, defaults to [Navigator.maybePop].
  final VoidCallback? onBack;

  const RdxHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.showBackButton = false,
    this.actions,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 700;
    final mobile = Responsive.isMobile(context);

    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          maxLines: mobile ? 1 : 2,
          overflow: TextOverflow.ellipsis,
          style: mobile
              ? AppTextStyles.heading(context).copyWith(
                  fontSize: context.h(20).clamp(18.0, 21.0),
                )
              : AppTextStyles.heading(context),
        ),
        // Hide subtitle when the back button is shown.
        if (subtitle != null && !showBackButton && !mobile) ...[
          SizedBox(height: context.h(4)),
          Text(subtitle!, style: AppTextStyles.bodySecondary(context)),
        ] else if (subtitle != null && !showBackButton) ...[
          SizedBox(height: context.h(1)),
          Text(
            subtitle!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.caption(context),
          ),
        ],
      ],
    );

    // Gap between the back arrow and the title. Larger on small screens.
    final back = showBackButton
        ? Padding(
            padding: EdgeInsets.only(
              right: mobile ? 16 : context.w(12),
            ),
            child: AppBackButton(
              onPressed: onBack ?? () => Navigator.of(context).maybePop(),
            ),
          )
        : null;

    final trailing = actions ?? const <Widget>[];

    if (mobile) {
      return Padding(
        padding: EdgeInsets.fromLTRB(
          Responsive.pageHorizontal(context),
          context.h(8),
          Responsive.pageHorizontal(context),
          context.h(4),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (back != null) back,
            Expanded(child: titleBlock),
            if (trailing.isNotEmpty) ...[
              SizedBox(width: context.w(8)),
              ...trailing,
            ],
          ],
        ),
      );
    }

    // Center title with back button when it's shown; otherwise top-align.
    final titleCrossAxis =
        showBackButton ? CrossAxisAlignment.center : CrossAxisAlignment.start;

    if (narrow && trailing.isNotEmpty) {
      return Container(
        padding: EdgeInsets.fromLTRB(
          Responsive.pageHorizontal(context),
          context.h(16),
          Responsive.pageHorizontal(context),
          context.h(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: titleCrossAxis,
              children: [
                if (back != null) back,
                Expanded(child: titleBlock),
              ],
            ),
            SizedBox(height: context.h(12)),
            Wrap(
              spacing: context.w(10),
              runSpacing: context.h(8),
              alignment: WrapAlignment.end,
              children: trailing,
            ),
          ],
        ),
      );
    }

    return Container(
      padding: EdgeInsets.fromLTRB(
        Responsive.pageHorizontal(context),
        context.h(16),
        Responsive.pageHorizontal(context),
        context.h(8),
      ),
      child: Row(
        crossAxisAlignment: titleCrossAxis,
        children: [
          if (back != null) back,
          Expanded(child: titleBlock),
          if (trailing.isNotEmpty) ...[
            SizedBox(width: context.w(12)),
            ...trailing,
          ],
        ],
      ),
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(76);
}
