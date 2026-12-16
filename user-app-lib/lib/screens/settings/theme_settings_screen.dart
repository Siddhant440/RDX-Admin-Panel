// Theme settings screen temporarily disabled.
// Prefer ThemeSettingsScreen from app_settings_screens.dart (redirect stub).
//
// import 'package:flutter/material.dart';
//
// import '../../core/theme/app_colors.dart';
// import '../../core/theme/text_styles.dart';
// import '../../core/utils/responsive.dart';
// import '../../widgets/app_back_button.dart';
//
// class ThemeSettingsScreen extends StatefulWidget {
//   const ThemeSettingsScreen({super.key});
//
//   @override
//   State<ThemeSettingsScreen> createState() => _ThemeSettingsScreenState();
// }
//
// class _ThemeSettingsScreenState extends State<ThemeSettingsScreen> {
//   String _selectedMode = 'dark';
//
//   @override
//   Widget build(BuildContext context) {
//     final gutter = context.screenGutter;
//
//     return Scaffold(
//       backgroundColor: AppColors.background,
//       appBar: AppBar(
//         backgroundColor: AppColors.background,
//         elevation: 0,
//         centerTitle: true,
//         leading: Padding(
//           padding: EdgeInsets.only(left: gutter),
//           child: const AppBackButton(),
//         ),
//         title: Text('Theme', style: AppTextStyles.h3(context)),
//       ),
//       body: ListView(
//         padding: context.defaultScreenPadding(
//           top: context.h(16),
//           bottom: context.h(24),
//         ),
//         children: [
//           _SettingOption(
//             icon: Icons.light_mode_outlined,
//             title: 'Light mode',
//             isSelected: _selectedMode == 'light',
//             onTap: () => setState(() => _selectedMode = 'light'),
//           ),
//           SizedBox(height: context.h(10)),
//           _SettingOption(
//             icon: Icons.dark_mode_outlined,
//             title: 'Dark mode',
//             isSelected: _selectedMode == 'dark',
//             onTap: () => setState(() => _selectedMode = 'dark'),
//           ),
//           SizedBox(height: context.h(12)),
//           Text(
//             'This selection is for display only. Theme switching is not available yet.',
//             style: AppTextStyles.bodySmall(context).copyWith(color: AppColors.textMuted),
//           ),
//         ],
//       ),
//     );
//   }
// }
//
// class _SettingOption extends StatelessWidget {
//   final IconData icon;
//   final String title;
//   final bool isSelected;
//   final VoidCallback onTap;
//
//   const _SettingOption({
//     required this.icon,
//     required this.title,
//     required this.isSelected,
//     required this.onTap,
//   });
//
//   @override
//   Widget build(BuildContext context) {
//     return Material(
//       color: Colors.transparent,
//       borderRadius: BorderRadius.circular(context.w(12)),
//       child: InkWell(
//         onTap: onTap,
//         borderRadius: BorderRadius.circular(context.w(12)),
//         child: Container(
//           width: double.infinity,
//           padding: EdgeInsets.symmetric(
//             horizontal: context.w(14),
//             vertical: context.h(14),
//           ),
//           decoration: BoxDecoration(
//             color: isSelected
//                 ? AppColors.primaryRedDark.withValues(alpha: 0.12)
//                 : AppColors.surface,
//             borderRadius: BorderRadius.circular(context.w(12)),
//             border: Border.all(
//               color: isSelected ? AppColors.primaryRedDark : AppColors.border,
//             ),
//           ),
//           child: Row(
//             children: [
//               Icon(
//                 icon,
//                 color:
//                     isSelected ? AppColors.primaryRedDark : AppColors.textSecondary,
//                 size: context.w(22),
//               ),
//               SizedBox(width: context.w(12)),
//               Expanded(
//                 child: Text(
//                   title,
//                   style: isSelected
//                     ? AppTextStyles.bodyLargeSemi(context).copyWith(color: AppColors.textPrimary)
//                     : AppTextStyles.bodyLarge(context).copyWith(color: AppColors.textPrimary),
//                 ),
//               ),
//               Icon(
//                 isSelected
//                     ? Icons.radio_button_checked
//                     : Icons.radio_button_unchecked,
//                 color: isSelected ? AppColors.primaryRedDark : AppColors.textMuted,
//                 size: context.w(20),
//               ),
//             ],
//           ),
//         ),
//       ),
//     );
//   }
// }
