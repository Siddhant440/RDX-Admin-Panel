import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/errors/error_handler.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/error_utils.dart';
import '../../core/utils/responsive.dart';
import '../../core/router/app_router.dart';
import '../../models/address_model.dart';
import '../../providers/address_provider.dart';
import '../../widgets/app_back_button.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/empty_state_message.dart';
import '../../widgets/screen_loading_shimmers.dart';

class SavedAddressesScreen extends ConsumerStatefulWidget {
  final bool selectionMode;

  const SavedAddressesScreen({super.key, this.selectionMode = false});

  @override
  ConsumerState<SavedAddressesScreen> createState() =>
      _SavedAddressesScreenState();
}

class _SavedAddressesScreenState extends ConsumerState<SavedAddressesScreen> {
  AddressModel? _pendingSelectedAddress;

  @override
  void initState() {
    super.initState();
    if (widget.selectionMode) {
      _pendingSelectedAddress = ref.read(selectedAddressProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final addressesAsync = ref.watch(addressControllerProvider);
    if (addressesAsync.isScreenError) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: screenErrorView(
          addressesAsync.error!,
          stackTrace: addressesAsync.stackTrace,
          onRetry: () => ref.read(addressControllerProvider.notifier).load(),
          onBack: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.profile),
        ),
      );
    }
    final addresses = addressesAsync.valueOrNull ?? [];
    final hasReachedAddressLimit = addresses.length >= maxSavedAddresses;
    final selectedAddress = ref.watch(selectedAddressProvider);
    final defaultAddress = addresses.where((address) => address.isDefault);
    final initialSelection = selectedAddress ??
        (_pendingSelectedAddress == null && defaultAddress.isNotEmpty
            ? defaultAddress.first
            : null);
    final currentSelection = _pendingSelectedAddress ?? initialSelection;
    final hasSelectionChanged = currentSelection?.id != initialSelection?.id;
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
        title: Text('Saved Addresses', style: AppTextStyles.h3(context)),
      ),
      body: Column(
        children: [
          Expanded(
            child: addressesAsync.isLoading && !addressesAsync.hasValue
                ? const SavedAddressesLoadingShimmer()
                : Stack(
                    children: [
                      ListView(
                        padding: context.defaultScreenPadding(
                            top: context.h(12), bottom: context.h(16)),
                        children: [
                          // Add new
                          InkWell(
                            onTap: hasReachedAddressLimit
                                ? null
                                : () => context.push(AppRoutes.addressEditor),
                            borderRadius: BorderRadius.circular(context.w(14)),
                            child: Container(
                              padding: EdgeInsets.all(context.w(14)),
                              decoration: BoxDecoration(
                                color: hasReachedAddressLimit
                                    ? AppColors.surface
                                    : AppColors.primaryRedDark.withValues(
                                        alpha: 0.12,
                                      ),
                                borderRadius:
                                    BorderRadius.circular(context.w(14)),
                                border: Border.all(
                                  color: hasReachedAddressLimit
                                      ? AppColors.border
                                      : AppColors.primaryRedDark.withValues(
                                          alpha: 0.3,
                                        ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  if (!hasReachedAddressLimit) ...[
                                    SizedBox(
                                      height: context.h(40),
                                      width: context.h(40),
                                      child: Center(
                                        child: Icon(
                                          Icons.add,
                                          color: AppColors.primaryRedDark,
                                          size: context.w(26),
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: context.w(12)),
                                  ],
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          hasReachedAddressLimit
                                              ? '$maxSavedAddresses addresses filled'
                                              : 'Add New Address',
                                          style: AppTextStyles.bodyLargeSemi(
                                                  context)
                                              .copyWith(
                                                  color: hasReachedAddressLimit
                                                      ? AppColors.textMuted
                                                      : null),
                                        ),
                                        SizedBox(height: context.h(2)),
                                        Text(
                                          hasReachedAddressLimit
                                              ? 'You can save up to $maxSavedAddresses addresses'
                                              : 'Pin a new delivery location',
                                          style:
                                              AppTextStyles.bodySmall(context)
                                                  .copyWith(
                                                      color:
                                                          AppColors.textMuted),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (!hasReachedAddressLimit)
                                    Icon(
                                      Icons.chevron_right,
                                      color: AppColors.primaryRedDark,
                                      size: context.w(22),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          SizedBox(height: context.h(24)),
                          Text(
                            widget.selectionMode
                                ? 'CHOOSE DELIVERY ADDRESS'
                                : 'PINNED LOCATIONS',
                            style: AppTextStyles.bodySmallSemi(context)
                                .copyWith(letterSpacing: 0.8),
                          ),
                          SizedBox(height: context.h(12)),
                          ...addresses.map(
                            (address) {
                              final currentSelection = widget.selectionMode
                                  ? _pendingSelectedAddress ?? initialSelection
                                  : selectedAddress;
                              final isSelected =
                                  currentSelection?.id == address.id;
                              final label = address.label.trim();
                              final tag = address.tag.trim();
                              final addressLine = address.addressLine.trim();
                              final title = label.isNotEmpty
                                  ? label
                                  : tag.isNotEmpty
                                      ? tag
                                      : addressLine;
                              return Padding(
                                padding: EdgeInsets.only(bottom: context.h(12)),
                                child: InkWell(
                                  onTap: widget.selectionMode
                                      ? () {
                                          setState(() {
                                            _pendingSelectedAddress = address;
                                          });
                                        }
                                      : () => context.push(
                                            AppRoutes.addressEditor,
                                            extra: address,
                                          ),
                                  borderRadius:
                                      BorderRadius.circular(context.w(14)),
                                  child: Container(
                                    padding: EdgeInsets.all(context.w(14)),
                                    decoration: BoxDecoration(
                                      color: AppColors.surface,
                                      borderRadius:
                                          BorderRadius.circular(context.w(14)),
                                      border: Border.all(
                                        color:
                                            widget.selectionMode && isSelected
                                                ? AppColors.primaryRedDark
                                                : Colors.transparent,
                                      ),
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        if (widget.selectionMode) ...[
                                          Padding(
                                            padding: EdgeInsets.only(
                                                right: context.w(24)),
                                            child: Container(
                                              height: context.h(24),
                                              width: context.h(24),
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: isSelected
                                                    ? AppColors.primaryRedDark
                                                    : Colors.transparent,
                                                border: Border.all(
                                                  color: isSelected
                                                      ? AppColors.primaryRedDark
                                                      : AppColors.border,
                                                ),
                                              ),
                                              child: isSelected
                                                  ? Icon(
                                                      Icons.check,
                                                      color:
                                                          AppColors.textPrimary,
                                                      size: context.w(16),
                                                    )
                                                  : null,
                                            ),
                                          ),
                                        ],
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              if (title.isNotEmpty)
                                                Text(
                                                  title,
                                                  style: (label.isEmpty &&
                                                              tag.isEmpty
                                                          ? AppTextStyles
                                                              .bodySmall(
                                                              context,
                                                            )
                                                          : label.isEmpty
                                                              ? AppTextStyles
                                                                  .body(
                                                                  context,
                                                                )
                                                              : AppTextStyles
                                                                  .bodyLarge(
                                                                  context,
                                                                ))
                                                      .copyWith(
                                                    color: label.isNotEmpty
                                                        ? AppColors.textPrimary
                                                        : tag.isNotEmpty
                                                            ? AppColors
                                                                .primaryRedDark
                                                            : AppColors
                                                                .textSecondary,
                                                  ),
                                                  maxLines: label.isEmpty &&
                                                          tag.isEmpty
                                                      ? null
                                                      : 1,
                                                  overflow: label.isEmpty &&
                                                          tag.isEmpty
                                                      ? null
                                                      : TextOverflow.ellipsis,
                                                ),
                                              if (label.isNotEmpty &&
                                                  tag.isNotEmpty) ...[
                                                SizedBox(height: context.h(2)),
                                                Text(
                                                  tag,
                                                  style: AppTextStyles
                                                          .bodySmall(context)
                                                      .copyWith(
                                                          color: AppColors
                                                              .primaryRedDark),
                                                ),
                                              ],
                                              if (addressLine.isNotEmpty &&
                                                  (label.isNotEmpty ||
                                                      tag.isNotEmpty)) ...[
                                                SizedBox(height: context.h(6)),
                                                Text(
                                                  addressLine,
                                                  style: AppTextStyles
                                                          .bodySmall(context)
                                                      .copyWith(
                                                          color: AppColors
                                                              .textSecondary),
                                                ),
                                              ],
                                              if (address.badge.isNotEmpty) ...[
                                                SizedBox(height: context.h(8)),
                                                Container(
                                                  padding: EdgeInsets.symmetric(
                                                    horizontal: context.w(8),
                                                    vertical: context.h(4),
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color:
                                                        AppColors.surfaceLight,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            context.w(6)),
                                                  ),
                                                  child: Text(
                                                    address.badge,
                                                    style:
                                                        AppTextStyles.bodySmall(
                                                            context),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                        if (!widget.selectionMode) ...[
                                          SizedBox(width: context.w(8)),
                                          Icon(
                                            Icons.chevron_right,
                                            color: AppColors.textMuted,
                                            size: context.w(22),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                          // ),
                          // SizedBox(height: context.h(12)),
                          // Center(
                          //   child: Text(
                          //     'Addresses are used for quick checkout and personalized recommendations.',
                          //     style: AppTextStyles.bodySmall(context).copyWith(//       color: AppColors.textMuted, //),
                          //     textAlign: TextAlign.center,
                          //   ),
                          // ),
                        ],
                      ),
                      if (addresses.isEmpty)
                        const Positioned.fill(
                          child: IgnorePointer(
                            child: Center(
                              child: EmptyStateMessage(
                                message: 'No saved addresses yet',
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
          if (widget.selectionMode)
            SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  gutter,
                  context.h(8),
                  gutter,
                  context.h(16),
                ),
                child: CustomButton(
                  label: 'Done',
                  onPressed: currentSelection == null || !hasSelectionChanged
                      ? null
                      : () => _saveSelectedAddress(currentSelection),
                  disabledBackgroundColor: AppColors.surfaceElevated,
                  disabledTextColor: AppColors.textSecondary,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _saveSelectedAddress(AddressModel address) async {
    try {
      final savedAddress = await ref
          .read(addressControllerProvider.notifier)
          .setDefaultAddress(address);
      if (!mounted) return;
      ref.read(selectedAddressProvider.notifier).state = savedAddress;
      context.pop<AddressModel>(savedAddress);
    } catch (error, stackTrace) {
      if (!mounted) return;
      final exception = ErrorHandler.handle(
        error,
        stackTrace: stackTrace,
        context: 'Saved addresses',
        operation: 'set default address',
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(exception.message)),
      );
    }
  }
}
