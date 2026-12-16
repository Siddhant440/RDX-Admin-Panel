import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';
import 'package:go_router/go_router.dart';
import '../core/utils/responsive.dart';

class AppBackButton extends StatelessWidget {
  final VoidCallback? onTap;
  const AppBackButton({super.key, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withOpacity(0.35),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap ??
            () {
              if (context.canPop()) {
                context.pop();
              }
            },
        child: SizedBox(
          width: context.w(50),
          height: context.w(50),
          child: Icon(
            Icons.arrow_back,
            color: AppColors.textPrimary,
            size: context.w(30),
          ),
        ),
      ),
    );
  }
}
