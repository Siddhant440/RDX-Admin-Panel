import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/responsive.dart';
import '../../widgets/app_back_button.dart';

class LanguageSettingsScreen extends StatefulWidget {
  const LanguageSettingsScreen({super.key});

  @override
  State<LanguageSettingsScreen> createState() => _LanguageSettingsScreenState();
}

class _LanguageSettingsScreenState extends State<LanguageSettingsScreen> {
  String _selectedLanguage = 'en';

  @override
  Widget build(BuildContext context) {
    final gutter = context.screenGutter;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        centerTitle: true,
        leading: Padding(
          padding: EdgeInsets.only(left: gutter),
          child: const AppBackButton(),
        ),
        title: Text('Language', style: AppTextStyles.h3(context)),
      ),
      body: ListView(
        padding: context.defaultScreenPadding(
          top: context.h(16),
          bottom: context.h(24),
        ),
        children: [
          _SettingOption(
            icon: Icons.language_rounded,
            title: 'English',
            isSelected: _selectedLanguage == 'en',
            onTap: () => setState(() => _selectedLanguage = 'en'),
          ),
          SizedBox(height: context.h(12)),
          Text(
            'More languages will be available soon.',
            style: AppTextStyles.bodySmall(context)
                .copyWith(color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}

class _SettingOption extends StatelessWidget {
  final IconData icon;
  final String title;
  final bool isSelected;
  final VoidCallback onTap;

  const _SettingOption({
    required this.icon,
    required this.title,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(context.w(12)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(context.w(12)),
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: context.w(14),
            vertical: context.h(14),
          ),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.primaryRedDark.withValues(alpha: 0.12)
                : AppColors.surface,
            borderRadius: BorderRadius.circular(context.w(12)),
            border: Border.all(
              color: isSelected ? AppColors.primaryRedDark : AppColors.border,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                color: isSelected
                    ? AppColors.primaryRedDark
                    : AppColors.textSecondary,
                size: context.w(22),
              ),
              SizedBox(width: context.w(12)),
              Expanded(
                child: Text(
                  title,
                  style: isSelected
                      ? AppTextStyles.bodyLargeSemi(context)
                          .copyWith(color: AppColors.textPrimary)
                      : AppTextStyles.bodyLarge(context)
                          .copyWith(color: AppColors.textPrimary),
                ),
              ),
              Icon(
                isSelected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color:
                    isSelected ? AppColors.primaryRedDark : AppColors.textMuted,
                size: context.w(20),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
