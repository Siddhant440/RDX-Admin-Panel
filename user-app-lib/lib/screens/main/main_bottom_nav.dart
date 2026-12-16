// import 'package:flutter/material.dart';

// import '../core/theme/app_colors.dart';
// import '../core/theme/text_styles.dart';
// import '../core/utils/responsive.dart';

// class MainBottomNav extends StatelessWidget {
//   final int selectedIndex;
//   final ValueChanged<int> onTap;

//   const MainBottomNav({
//     super.key,
//     required this.selectedIndex,
//     required this.onTap,
//   });

//   static const _items = [
//     {
//       'icon': Icons.home_rounded,
//       'label': 'Home',
//     },
//     {
//       'icon': Icons.restaurant_menu_rounded,
//       'label': 'Menu',
//     },
//     {
//       'icon': Icons.receipt_long_outlined,
//       'label': 'Orders',
//     },
//     {
//       'icon': Icons.person_outline,
//       'label': 'Account',
//     },
//   ];

// @override
// Widget build(BuildContext context) {
//   return Container(
//     padding: EdgeInsets.symmetric(
//       vertical: context.h(5),
//     ),
//     decoration: const BoxDecoration(
//       color: AppColors.background,
//       border: Border(
//         top: BorderSide(
//           color: AppColors.border,
//         ),
//       ),
//     ),
//     child: SafeArea(
//       top: false,
//       child: Row(
//         mainAxisAlignment: MainAxisAlignment.spaceEvenly,
//         children: List.generate(
//           _items.length,
//           (index) {
//             final isSelected = selectedIndex == index;

//             final color = isSelected
//                 ? AppColors.primaryRedDark
//                 : AppColors.textMuted;

//             return Expanded(
//               child: InkWell(
//                 onTap: () => onTap(index),
//                 child: Padding(
//                   padding: EdgeInsets.symmetric(
//                     vertical: context.h(2.5),
//                   ),
//                   child: Column(
//                     mainAxisSize: MainAxisSize.min,
//                     children: [
//                       Icon(
//                         _items[index]['icon'] as IconData,
//                         color: color,
//                         size: context.w(26),
//                       ),
//                       SizedBox(
//                         height: context.h(4),
//                       ),
//                       Text(
//                         _items[index]['label'] as String,
//                         style: AppTextStyles.bodySmall(//                           context,
//).copyWith(//                           color: color, //                           fontWeight: isSelected //                               ? FontWeight.w600 //                               : FontWeight.w400, //),
//                       ),
//                     ],
//                   ),
//                 ),
//               ),
//             );
//           },
//         ),
//       ),
//     ),
//   );
// }
// }
import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/responsive.dart';

class MainBottomNav extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onTap;
  final String? profileInitial;

  static double contentClearance(BuildContext context) => context.h(90);

  const MainBottomNav({
    super.key,
    required this.selectedIndex,
    required this.onTap,
    this.profileInitial,
  });

  static const _items = [
    {
      'index': 0,
      'icon': Icons.home_rounded,
      'label': 'Home',
    },
    {
      'index': 1,
      'icon': Icons.restaurant_menu_rounded,
      'label': 'Menu',
    },
    {
      'index': 2,
      'icon': Icons.receipt_long_outlined,
      'label': 'Orders',
    },
    {
      'index': 3,
      'icon': Icons.shopping_cart_outlined,
      'label': 'Cart',
    },
    {
      'index': 4,
      'label': 'Profile',
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: context.screenGutter,
        right: context.screenGutter,
        bottom: context.h(12),
      ),
      child: Container(
        padding: EdgeInsets.symmetric(
          vertical: context.h(5),
        ),
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(context.w(100)),
          border: Border.all(
            color: AppColors.borderStrong,
          ),
          boxShadow: [
            BoxShadow(
              blurRadius: context.h(10),
              offset: Offset(
                0,
                context.h(3),
              ),
              color: Colors.black.withValues(alpha: 0.15),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          bottom: false,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(
              _items.length,
              (index) {
                final item = _items[index];
                final branchIndex = item['index'] as int;
                final isSelected = selectedIndex == branchIndex;

                final color = isSelected
                    ? AppColors.primaryRedDark
                    : AppColors.textOnDark;
                final isProfile = branchIndex == 4;

                return Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(context.w(100)),
                    onTap: () => onTap(branchIndex),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        vertical: context.h(2),
                      ),
                      child: Semantics(
                        button: true,
                        selected: isSelected,
                        label: item['label'] as String,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isProfile) ...[
                              Container(
                                key: const Key('profile-nav-avatar'),
                                height: context.h(24),
                                width: context.h(24),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceLight,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.primaryRedDark
                                        : AppColors.borderStrong,
                                  ),
                                ),
                                child: Center(
                                  child: profileInitial == null
                                      ? Icon(
                                          Icons.person,
                                          size: context.h(14),
                                          color: isSelected
                                              ? AppColors.primaryRedDark
                                              : AppColors.textPrimary,
                                        )
                                      : Text(
                                          profileInitial!,
                                          style: TextStyle(
                                            color: isSelected
                                                ? AppColors.primaryRedDark
                                                : AppColors.textPrimary,
                                            fontSize: context.w(12),
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                ),
                              ),
                              SizedBox(height: context.h(2)),
                              Text(
                                item['label'] as String,
                                style: isSelected
                                    ? AppTextStyles.bodySmallSemi(context)
                                        .copyWith(color: color)
                                    : AppTextStyles.bodySmall(context)
                                        .copyWith(color: color),
                              ),
                            ] else ...[
                              Icon(
                                item['icon'] as IconData,
                                color: color,
                                size: context.h(20),
                              ),
                              SizedBox(height: context.h(4)),
                              Text(
                                item['label'] as String,
                                style: isSelected
                                    ? AppTextStyles.bodySmallSemi(context)
                                        .copyWith(color: color)
                                    : AppTextStyles.bodySmall(context)
                                        .copyWith(color: color),
                              ),
                            ],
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
      ),
    );
  }
}
