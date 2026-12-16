import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/router/app_router.dart';
import '../../core/utils/error_utils.dart';
import '../../core/errors/error_handler.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/responsive.dart';
import '../../models/user_profile_model.dart';
import '../../providers/profile_provider.dart';
import '../../services/first_login_setup_service.dart';
import '../../widgets/app_back_button.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/rdx_header.dart';

class PersonalInfoScreen extends ConsumerStatefulWidget {
  final bool isFirstLogin;

  const PersonalInfoScreen({
    super.key,
    this.isFirstLogin = false,
  });

  @override
  ConsumerState<PersonalInfoScreen> createState() => _PersonalInfoScreenState();
}

class _PersonalInfoScreenState extends ConsumerState<PersonalInfoScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;
  bool _isSaving = false;
  bool _hasUserEdits = false;
  bool _syncingProfile = false;
  late String _baselineName;
  late String _baselineEmail;
  late String _baselinePhone;

  @override
  void initState() {
    super.initState();
    final profile = ref.read(profileControllerProvider).valueOrNull;
    _baselineName = profile?.fullName ?? '';
    _baselineEmail = profile?.email ?? '';
    _baselinePhone = profile?.phone ?? '';
    _nameController = TextEditingController(text: _baselineName);
    _emailController = TextEditingController(text: _baselineEmail);
    _phoneController = TextEditingController(text: _baselinePhone);
    _nameController.addListener(_markProfileEdited);
    _emailController.addListener(_markProfileEdited);
    _phoneController.addListener(_markProfileEdited);
  }

  void _markProfileEdited() {
    if (_syncingProfile) return;
    _hasUserEdits = true;
    if (mounted) setState(() {});
  }

  void _syncProfile(UserProfileModel profile) {
    _syncingProfile = true;
    _baselineName = profile.fullName;
    _baselineEmail = profile.email;
    _baselinePhone = profile.phone;
    _nameController.text = profile.fullName;
    _emailController.text = profile.email;
    _phoneController.text = profile.phone;
    _syncingProfile = false;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  bool _validateProfileRequirements() =>
      _nameController.text.trim().isNotEmpty &&
      _emailController.text.trim().isNotEmpty &&
      _phoneController.text.trim().isNotEmpty;

  bool get _hasProfileChanges =>
      _nameController.text.trim() != _baselineName.trim() ||
      _emailController.text.trim() != _baselineEmail.trim() ||
      _phoneController.text.trim() != _baselinePhone.trim();

  Future<void> _saveChanges() async {
    if (!_validateProfileRequirements()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter your full name, email, and phone number.'),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      await ref.read(profileControllerProvider.notifier).updateProfile(
            fullName: _nameController.text.trim(),
            email: _emailController.text.trim(),
            phone: _phoneController.text.trim(),
          );
      if (widget.isFirstLogin) {
        await FirstLoginSetupService.markProfileSetupCompleted();
        if (!mounted) return;
        // Theme selection screen disabled for first-time login
        // context.go(AppRoutes.firstLoginTheme);
        context.go(AppRoutes.home);
        return;
      }
      if (!mounted) return;
      context.pop();
    } catch (error, stackTrace) {
      if (!mounted) return;
      final exception = ErrorHandler.handle(
        error,
        stackTrace: stackTrace,
        context: 'Profile',
        operation: 'update profile',
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(exception.message)),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(profileControllerProvider, (_, next) {
      final latestProfile = next.valueOrNull;
      if (latestProfile != null && !_hasUserEdits && !_isSaving) {
        _syncProfile(latestProfile);
      }
    });

    final profileAsync = ref.watch(profileControllerProvider);
    if (profileAsync.isScreenError) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: screenErrorView(
          profileAsync.error!,
          stackTrace: profileAsync.stackTrace,
          onRetry: () => ref.read(profileControllerProvider.notifier).load(),
          onBack: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.profile),
        ),
      );
    }
    final profile = profileAsync.valueOrNull;
    final gutter = context.screenGutter;
    final avatarSize = context.h(96);
    final initial = RdxHeader.accountInitial(_nameController.text);
    final canSave =
        _validateProfileRequirements() && _hasProfileChanges && !_isSaving;

    return Scaffold(
      backgroundColor: AppColors.background,
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        centerTitle: true,
        automaticallyImplyLeading: !widget.isFirstLogin,
        leading: widget.isFirstLogin
            ? null
            : Padding(
                padding: EdgeInsets.only(left: gutter),
                child: const AppBackButton(),
              ),
        title: Text(
          widget.isFirstLogin ? 'Complete your profile' : 'Personal Info',
          style: AppTextStyles.h3(context),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: context.defaultScreenPadding(
            top: context.h(16),
            bottom: context.h(16),
          ),
          children: [
            Center(
              child: Container(
                height: avatarSize,
                width: avatarSize,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.surfaceLight,
                ),
                alignment: Alignment.center,
                child: initial == null
                    ? Icon(
                        Icons.person,
                        color: AppColors.textPrimary,
                        size: avatarSize * 0.5,
                      )
                    : Text(
                        initial,
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: avatarSize * 0.46,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
            SizedBox(height: context.h(14)),
            Center(
              child: Text(
                profile?.fullName ?? '',
                style: AppTextStyles.h3(context),
              ),
            ),
            SizedBox(height: context.h(28)),
            _fieldLabel(context, 'FULL NAME'),
            SizedBox(height: context.h(10)),
            _inputField(
              context,
              controller: _nameController,
              icon: Icons.person_outline,
              hintText: 'Enter your name',
            ),
            SizedBox(height: context.h(20)),
            _fieldLabel(context, 'EMAIL ADDRESS'),
            SizedBox(height: context.h(10)),
            _inputField(
              context,
              controller: _emailController,
              icon: Icons.mail_outline,
              hintText: 'Enter your email address',
              keyboardType: TextInputType.emailAddress,
            ),
            SizedBox(height: context.h(20)),
            _fieldLabel(context, 'PHONE NUMBER'),
            SizedBox(height: context.h(10)),
            _inputField(
              context,
              controller: _phoneController,
              icon: Icons.call_outlined,
              hintText: 'Enter your phone number',
              keyboardType: TextInputType.phone,
            ),
            SizedBox(height: context.h(24)),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: gutter),
              child: CustomButton(
                label:
                    widget.isFirstLogin ? 'Save and continue' : 'Save Changes',
                isLoading: _isSaving,
                isEnabled: canSave,
                disabledBackgroundColor: AppColors.surfaceElevated,
                disabledTextColor: AppColors.textSecondary,
                onPressed: _saveChanges,
              ),
            ),
            SizedBox(height: context.h(16)),
          ],
        ),
      ),
    );
  }

  Widget _fieldLabel(BuildContext context, String text) {
    return Text(
      text,
      style: AppTextStyles.bodySmallSemi(context).copyWith(letterSpacing: 0.6),
    );
  }

  Widget _inputField(
    BuildContext context, {
    required TextEditingController controller,
    required IconData icon,
    required String hintText,
    TextInputType keyboardType = TextInputType.text,
    TextCapitalization textCapitalization = TextCapitalization.sentences,
  }) {
    return Container(
      height: context.h(52),
      padding: EdgeInsets.symmetric(horizontal: context.w(14)),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(context.w(12)),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.textMuted, size: context.w(24)),
          SizedBox(width: context.w(12)),
          Expanded(
            child: TextField(
              controller: controller,
              keyboardType: keyboardType,
              textCapitalization: textCapitalization,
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
        ],
      ),
    );
  }
}
