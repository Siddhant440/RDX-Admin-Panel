import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rdx_admin/core/theme/app_colors.dart';
import 'package:rdx_admin/core/theme/text_styles.dart';
import 'package:rdx_admin/core/utils/responsive_size.dart';
import 'package:rdx_admin/models/managed_user_model.dart';
import 'package:rdx_admin/providers/auth_provider.dart';
import 'package:rdx_admin/providers/user_management_provider.dart';
import 'package:rdx_admin/widgets/buttons/rdx_action_button.dart';
import 'package:rdx_admin/widgets/dialogs/admin_otp_dialog.dart';
import 'package:rdx_admin/widgets/dialogs/rdx_delete_dialog.dart';
import 'package:rdx_admin/widgets/dialogs/rdx_notice_dialog.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_dropdown.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_header.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_text_field.dart';

/// Create a user or change their Auth role claim.
///
/// Role is applied only by Cloud Functions (`createManagedUser` / `setUserRole`).
/// This screen never talks to the Admin SDK and never writes custom claims.
class AddUserScreen extends ConsumerStatefulWidget {
  final ManagedUserModel? existing;

  const AddUserScreen({super.key, this.existing});

  @override
  ConsumerState<AddUserScreen> createState() => _AddUserScreenState();
}

class _AddUserScreenState extends ConsumerState<AddUserScreen> {
  final _phoneCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();

  /// Claim value only: "admin" | "staff" (staff = worker role, not a group name).
  String? _role;
  bool _saving = false;
  bool _deleting = false;

  bool get isEdit => widget.existing != null && widget.existing!.uid.isNotEmpty;

  static const _roleValues = ['admin', 'staff'];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      final digits = e.phoneNumber.replaceAll(RegExp(r'\D'), '');
      _phoneCtrl.text = digits.startsWith('91') && digits.length == 12
          ? digits.substring(2)
          : digits;
      _nameCtrl.text = e.displayName ?? '';
      _role = e.role == 'admin' || e.role == 'staff' ? e.role : 'staff';
    } else {
      _role = 'staff';
    }
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  String _roleLabel(String value) {
    switch (value) {
      case 'admin':
        return 'Admin';
      case 'staff':
        return 'Staff';
      default:
        return value;
    }
  }

  Future<void> _showNotice(String message) async {
    if (!mounted) return;
    await RdxNoticeDialog.show(context, message: message);
  }

  Future<void> _save() async {
    final auth = ref.read(authProvider);
    if (!auth.permissions.canManageUsers) {
      await _showNotice('Admin access required.');
      return;
    }

    final mobileNumber = _phoneCtrl.text.trim();
    final phoneNumber = '+91$mobileNumber';
    final role = (_role ?? '').trim().toLowerCase();
    final displayName = _nameCtrl.text.trim();

    if (!RegExp(r'^\d{10}$').hasMatch(mobileNumber)) {
      await _showNotice('Enter a valid 10-digit mobile number.');
      return;
    }
    if (role != 'admin' && role != 'staff') {
      await _showNotice('Select a role.');
      return;
    }

    if (isEdit && auth.user?.uid == widget.existing!.uid && role != 'admin') {
      await _showNotice('You cannot remove your own admin role.');
      return;
    }

    setState(() => _saving = true);
    try {
      final confirmed = await AdminOtpDialog.show(
        context,
        title: 'Confirm user change',
        message: 'Verify your admin mobile number to continue.',
      );
      if (confirmed != true || !mounted) return;

      final provider = ref.read(userManagementProvider);
      if (isEdit) {
        await provider.updateUser(
          uid: widget.existing!.uid,
          phoneNumber: phoneNumber,
          displayName: displayName,
          role: role,
        );
        if (auth.user?.uid == widget.existing!.uid) {
          try {
            await auth.refreshRole();
          } catch (error) {
            debugPrint(
                'Failed to refresh the edited admin session (${error.runtimeType}).');
            await _showNotice(
                'Your account was updated, but this session could not be refreshed. Sign out and sign in again.');
          }
        }
      } else {
        await provider.createUser(
          phoneNumber: phoneNumber,
          role: role,
          displayName: displayName.isEmpty ? null : displayName,
        );
      }
      if (!mounted) return;
      if (!isEdit) {
        Navigator.of(context).pop();
      }
    } on FirebaseFunctionsException catch (error) {
      await _showNotice(error.message ?? 'Unable to save the user.');
    } catch (error) {
      debugPrint('Failed to save user (${error.runtimeType}).');
      await _showNotice('Unable to save the user. Please try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteUser() async {
    final existing = widget.existing;
    if (existing == null) return;

    final auth = ref.read(authProvider);
    if (auth.user?.uid == existing.uid) {
      await _showNotice('You cannot delete your own account.');
      return;
    }
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (_) => RdxDeleteDialog(
            title: 'Delete User',
            itemName: existing.phoneNumber.isEmpty
                ? existing.email
                : existing.phoneNumber,
            deleteButtonLabel: 'Delete user',
            warningTitle: 'ACCOUNT WILL BE PERMANENTLY DELETED',
            warningMessage:
                'This removes the sign-in account and user profile from User Management. Orders and historical records are retained.'));
    if (confirmed != true || !mounted) return;

    setState(() => _deleting = true);
    try {
      final otpConfirmed = await AdminOtpDialog.show(
        context,
        title: 'Confirm account deletion',
        message: '',
      );
      if (otpConfirmed != true || !mounted) return;
      await ref.read(userManagementProvider).deleteUser(uid: existing.uid);
      if (!mounted) return;
      Navigator.of(context).pop();
    } on FirebaseFunctionsException catch (error) {
      if (!mounted) return;
      await _showNotice(error.message ?? 'Unable to delete the user.');
    } catch (error) {
      debugPrint('Unable to delete user (${error.runtimeType}).');
      if (!mounted) return;
      await _showNotice('Unable to delete the user. Please try again.');
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final auth = ref.watch(authProvider);

    if (!auth.permissions.canManageUsers) {
      return Scaffold(
          backgroundColor: colors.background,
          body: Column(children: [
            RdxHeader(
                title: isEdit ? 'User Details' : 'Add User',
                showBackButton: true),
            const Expanded(
                child: Center(child: Text('Admin access required.'))),
          ]));
    }

    return Scaffold(
        backgroundColor: colors.background,
        body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          RdxHeader(
              title: isEdit ? 'Edit User' : 'Add User',
              subtitle: isEdit
                  ? 'Update this account’s details and access role.'
                  : 'Create an Admin or Staff account. Staff is the worker role.',
              showBackButton: true),
          Expanded(
              child: SingleChildScrollView(
                  padding: Responsive.pagePadding(context,
                      top: context.h(16), bottom: context.h(32)),
                  child: Column(children: [
                    _SectionCard(
                        title: 'Account',
                        icon: Icons.person_outline_rounded,
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              RdxTextField(
                                  controller: _phoneCtrl,
                                  maxLength: 10,
                                  label: 'Mobile number *',
                                  hint: 'Enter Mobile Number',
                                  prefixIcon: SizedBox(
                                      width: context.w(48),
                                      child: Center(
                                          child: Text(
                                        '+91',
                                        style: AppTextStyles.body(context)
                                            .copyWith(
                                                fontSize:
                                                    RdxTextField.textFontSize(
                                                        context)),
                                      ))),
                                  keyboardType: TextInputType.phone,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(10),
                                  ]),
                              SizedBox(height: context.h(16)),
                              RdxTextField(
                                  controller: _nameCtrl,
                                  maxLength: 40,
                                  label: 'Display name',
                                  hint: 'Optional'),
                              Text(
                                  'The user signs in with this mobile number and an OTP.',
                                  style: AppTextStyles.bodySmallSemi(context)
                                      .copyWith(color: colors.textMuted)),
                              SizedBox(height: context.h(16)),
                              RdxDropdown<String>(
                                  label: 'Role *',
                                  value: _role,
                                  items: _roleValues,
                                  labelBuilder: _roleLabel,
                                  hint: 'Select role',
                                  onChanged: (v) {
                                    if (v != null) setState(() => _role = v);
                                  }),
                              SizedBox(height: context.h(6)),
                              Text(
                                  'Admin: full access, including user management.\n'
                                  'Staff: dashboard and orders, with read-only inventory and settings.',
                                  style: AppTextStyles.bodySmallSemi(context)
                                      .copyWith(color: colors.textMuted)),
                            ])),
                    if (isEdit) ...[
                      SizedBox(height: context.h(16)),
                      _UserActionsSection(
                          enabled: !_saving && !_deleting,
                          saving: _saving,
                          deleting: _deleting,
                          onSave: _save,
                          onDelete: _deleteUser),
                    ] else ...[
                      SizedBox(height: context.h(16)),
                      Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                        RdxActionButton.discard(
                            label: 'Discard',
                            minWidth: context.w(140),
                            onPressed: _saving
                                ? null
                                : () => Navigator.of(context).pop()),
                        SizedBox(width: context.w(10)),
                        RdxActionButton.save(
                            label: 'Create user',
                            minWidth: context.w(140),
                            onPressed: _save,
                            isLoading: _saving),
                      ]),
                    ],
                  ]))),
        ]));
  }
}

class _UserActionsSection extends StatelessWidget {
  final bool enabled;
  final bool saving;
  final bool deleting;
  final VoidCallback onSave;
  final VoidCallback onDelete;

  const _UserActionsSection({
    required this.enabled,
    required this.saving,
    required this.deleting,
    required this.onSave,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return _SectionCard(
        title: 'Actions',
        icon: Icons.tune_rounded,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
              'Save account changes or permanently delete this account. Orders and history are retained.',
              style: AppTextStyles.body(context)
                  .copyWith(color: colors.textSecondary)),
          SizedBox(height: context.h(14)),
          Wrap(spacing: context.w(10), runSpacing: context.h(10), children: [
            RdxActionButton.save(
                label: 'Save',
                minWidth: context.w(140),
                onPressed: enabled ? onSave : null,
                isLoading: saving),
            RdxActionButton.discard(
                label: 'Delete',
                minWidth: context.w(140),
                onPressed: enabled ? onDelete : null,
                isLoading: deleting),
          ]),
        ]));
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;

  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
        padding: EdgeInsets.all(context.h(20)),
        decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(context.h(12)),
            border: Border.all(color: colors.border)),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(icon, size: context.h(18), color: AppColors.primary),
            SizedBox(width: context.w(8)),
            Text(title, style: AppTextStyles.bodyLargeSemi(context)),
          ]),
          SizedBox(height: context.h(16)),
          child,
        ]));
  }
}
