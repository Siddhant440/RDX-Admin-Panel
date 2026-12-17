import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rdx_admin/core/theme/app_colors.dart';
import 'package:rdx_admin/core/theme/text_styles.dart';
import 'package:rdx_admin/core/utils/responsive_size.dart';
import 'package:rdx_admin/models/managed_user_model.dart';
import 'package:rdx_admin/providers/auth_provider.dart';
import 'package:rdx_admin/providers/user_management_provider.dart';
import 'package:rdx_admin/widgets/buttons/rdx_action_button.dart';
import 'package:rdx_admin/widgets/buttons/rdx_header_action_button.dart';
import 'package:rdx_admin/widgets/dialogs/admin_otp_dialog.dart';
import 'package:rdx_admin/widgets/reusable_widgets/empty_state.dart';
import 'package:rdx_admin/widgets/reusable_widgets/loading_indicator.dart';
import 'package:rdx_admin/widgets/dialogs/rdx_delete_dialog.dart';
import 'package:rdx_admin/widgets/dialogs/rdx_notice_dialog.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_header.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_search_bar.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_table.dart';

import 'add_user_screen.dart';

/// Admin-only account directory.
/// All role writes go through Cloud Functions; local UI checks are not trusted.
class UserManagementScreen extends ConsumerStatefulWidget {
  final VoidCallback? onBack;

  const UserManagementScreen({super.key, this.onBack});

  @override
  ConsumerState<UserManagementScreen> createState() =>
      _UserManagementScreenState();
}

class _UserManagementScreenState extends ConsumerState<UserManagementScreen> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final auth = ref.read(authProvider);
      if (!auth.permissions.canManageUsers) return;
      ref.read(userManagementProvider).load();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openAdd({ManagedUserModel? existing}) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => AddUserScreen(existing: existing)));
    if (mounted) await ref.read(userManagementProvider).load();
  }

  Future<void> _toggleUserStatus(ManagedUserModel user) async {
    final auth = ref.read(authProvider);
    if (auth.user?.uid == user.uid) {
      return;
    }

    final enabling = user.disabled;
    final action = enabling ? 'Enable' : 'Disable';
    final itemName = user.phoneNumber.isEmpty ? user.email : user.phoneNumber;
    final confirmed = enabling
        ? await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Enable user'),
              content: Text('Allow $itemName to sign in again?'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('Enable'),
                ),
              ],
            ),
          )
        : await showDialog<bool>(
            context: context,
            builder: (_) => RdxDeleteDialog(
                title: 'Disable user',
                itemName: itemName,
                deleteButtonLabel: 'Disable',
                warningMessage:
                    'This disables sign-in for this account. Role history is kept.'));
    if (confirmed != true || !mounted) return;

    final otpConfirmed = await AdminOtpDialog.show(
      context,
      title: 'Confirm account ${action.toLowerCase()}',
      message:
          'Verify your admin mobile number to ${action.toLowerCase()} this user.',
    );
    if (otpConfirmed != true || !mounted) return;

    try {
      final provider = ref.read(userManagementProvider);
      if (enabling) {
        await provider.enableUser(uid: user.uid);
      } else {
        await provider.disableUser(uid: user.uid);
      }
    } on FirebaseFunctionsException catch (error) {
      if (!mounted) return;
      await RdxNoticeDialog.show(
        context,
        message: error.message ?? 'Unable to $action this user.',
      );
    } catch (error) {
      debugPrint('Unable to $action user (${error.runtimeType}).');
      if (!mounted) return;
      await RdxNoticeDialog.show(
        context,
        message: 'Unable to $action this user. Please try again.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final auth = ref.watch(authProvider);
    final provider = ref.watch(userManagementProvider);
    final isNarrow = Responsive.isNarrow(context);
    final horizontal = Responsive.pageHorizontal(context);

    if (!auth.permissions.canManageUsers) {
      return Scaffold(
          backgroundColor: colors.background,
          body: Column(children: [
            RdxHeader(
                title: 'User Management',
                showBackButton: true,
                onBack: widget.onBack),
            const Expanded(
                child: EmptyState(
                    message: 'Admin access required to manage users.')),
          ]));
    }

    return Scaffold(
        backgroundColor: colors.background,
        body: Column(children: [
          RdxHeader(
              title: 'User Management',
              showBackButton: true,
              onBack: widget.onBack),
          SizedBox(height: context.h(isNarrow ? 10 : 14)),
          Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontal),
              child: isNarrow
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                          RdxSearchBar(
                              controller: _searchController,
                              hintText: 'Search mobile number or role',
                              height: RdxSearchBar.standardHeight(context),
                              submitOnSearch: true,
                              onSubmitted: provider.setSearch,
                              onClear: () => provider.setSearch('')),
                          SizedBox(height: context.h(10)),
                          Align(
                              alignment: Alignment.centerRight,
                              child: RdxHeaderActionButton(
                                  label: 'Add user',
                                  onPressed: () => _openAdd())),
                        ])
                  : Row(children: [
                      Expanded(
                          child: RdxSearchBar(
                              controller: _searchController,
                              hintText: 'Search mobile number or role',
                              height: RdxSearchBar.standardHeight(context),
                              submitOnSearch: true,
                              onSubmitted: provider.setSearch,
                              onClear: () => provider.setSearch(''))),
                      SizedBox(width: context.w(12)),
                      RdxHeaderActionButton(
                          label: 'Add user', onPressed: () => _openAdd()),
                    ])),
          SizedBox(height: context.h(12)),
          Expanded(
              child: provider.isLoading
                  ? const LoadingIndicator()
                  : provider.errorMessage != null
                      ? Center(
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                          RdxActionButton(
                              label: 'Retry',
                              requiresInternet: true,
                              isPrimary: true,
                              onPressed: () => provider.load()),
                        ]))
                      : Padding(
                          padding: EdgeInsets.fromLTRB(horizontal, context.h(0),
                              horizontal, context.h(20)),
                          child: _buildBody(context, provider.filteredUsers))),
        ]));
  }

  Widget _buildBody(BuildContext context, List<ManagedUserModel> users) {
    if (users.isEmpty) {
      return EmptyState(
          message: ref.read(userManagementProvider).search.trim().isEmpty
              ? 'No users yet.'
              : 'No users match your search.');
    }

    return RdxTable(
        showFooter: false,
        columns: [
          RdxTableColumn(title: 'MOBILE NUMBER', minWidth: 220, flex: 2.2),
          RdxTableColumn(title: 'ROLE', minWidth: 100, flex: 1),
          RdxTableColumn(title: 'STATUS', minWidth: 100, flex: 1),
          RdxTableColumn(
              title: 'ACTIONS',
              minWidth: 110,
              alignment: Alignment.centerRight),
        ],
        rows: [
          for (final u in users)
            [
              Text(u.phoneNumber.isEmpty ? u.email : u.phoneNumber,
                  style: AppTextStyles.body(context)
                      .copyWith(fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
              Text(u.roleLabel, style: AppTextStyles.body(context)),
              _statusBadge(context, u),
              _actions(u),
            ],
        ],
        onRowTap: (index) => _openAdd(existing: users[index]));
  }

  Widget _statusBadge(BuildContext context, ManagedUserModel user) {
    final color = user.disabled ? AppColors.danger : AppColors.success;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: context.w(8),
          vertical: context.h(4),
        ),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          user.disabled ? 'Inactive' : 'Active',
          style: AppTextStyles.bodySmallSemi(context).copyWith(
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _actions(ManagedUserModel user) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      RdxTableActionButton(
          icon: Icons.edit_outlined,
          tooltip: 'Edit role',
          onPressed: user.disabled ? null : () => _openAdd(existing: user)),
      RdxTableActionButton(
          icon:
              user.disabled ? Icons.person_off_outlined : Icons.person_outline,
          tooltip: user.disabled ? 'Enable' : 'Disable',
          onPressed: () => _toggleUserStatus(user)),
    ]);
  }
}
