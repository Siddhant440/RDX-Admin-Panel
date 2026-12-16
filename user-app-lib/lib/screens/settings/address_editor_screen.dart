import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/error_handler.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/responsive.dart';
import '../../models/address_model.dart';
import '../../providers/address_provider.dart';
import '../../widgets/app_back_button.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/confirmation_dialog.dart';
import '../../widgets/filter_chip.dart';

class AddressEditorScreen extends ConsumerStatefulWidget {
  final AddressModel? address;

  const AddressEditorScreen({super.key, this.address});

  @override
  ConsumerState<AddressEditorScreen> createState() =>
      _AddressEditorScreenState();
}

class _AddressEditorScreenState extends ConsumerState<AddressEditorScreen> {
  late final TextEditingController _labelController;
  late final TextEditingController _tagController;
  late final TextEditingController _addressController;
  late String _labelType;
  late String _initialLabelType;
  late String _initialLabel;
  late String _initialTag;
  late String _initialAddress;
  bool _isSaving = false;
  bool _isDeleting = false;

  bool get _isEditing => widget.address != null;

  @override
  void initState() {
    super.initState();
    final address = widget.address;
    _labelType = address?.labelType ?? 'home';
    _initialLabelType = _labelType;
    _initialLabel = _labelType == 'other' ? address?.label ?? '' : '';
    _initialTag = address?.tag ?? '';
    _initialAddress = address?.addressLine ?? '';
    _labelController = TextEditingController(
      text: _initialLabel,
    );
    _tagController = TextEditingController(text: _initialTag);
    _addressController = TextEditingController(text: _initialAddress);
  }

  @override
  void dispose() {
    _labelController.dispose();
    _tagController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  bool get _hasRequiredFields =>
      _addressController.text.trim().isNotEmpty &&
      (_labelType != 'other' || _labelController.text.trim().isNotEmpty);

  bool get _hasChanges =>
      !_isEditing ||
      _labelType != _initialLabelType ||
      _labelController.text.trim() != _initialLabel.trim() ||
      _tagController.text.trim() != _initialTag.trim() ||
      _addressController.text.trim() != _initialAddress.trim();

  Future<void> _save() async {
    if (!_hasRequiredFields) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _addressController.text.trim().isEmpty
                ? 'Enter a delivery address.'
                : 'Enter a label for this address.',
          ),
        ),
      );
      return;
    }

    final addressLine = _addressController.text.trim();
    final label = switch (_labelType) {
      'home' => 'Home',
      'work' => 'Work',
      _ => _labelController.text.trim(),
    };
    setState(() => _isSaving = true);
    final address = AddressModel(
      id: widget.address?.id ?? '',
      label: label,
      labelType: _labelType,
      tag: _tagController.text.trim(),
      addressLine: addressLine,
      imageUrl: widget.address?.imageUrl ?? '',
      badge: widget.address?.badge ?? '',
    );
    AddressModel savedAddress = address;

    try {
      if (_isEditing) {
        await ref
            .read(addressControllerProvider.notifier)
            .updateAddressDetails(address);
        if (!mounted) return;
        savedAddress = await ref
            .read(addressControllerProvider.notifier)
            .setDefaultAddress(address);
      } else {
        final addedAddress = await ref
            .read(addressControllerProvider.notifier)
            .addAddress(address);
        if (!mounted) return;
        savedAddress = await ref
            .read(addressControllerProvider.notifier)
            .setDefaultAddress(addedAddress);
      }
      if (!mounted) return;
      ref.read(selectedAddressProvider.notifier).state = savedAddress;
      if (mounted) context.pop(savedAddress);
    } catch (error, stackTrace) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      final exception = ErrorHandler.handle(
        error,
        stackTrace: stackTrace,
        context: 'Saved addresses',
        operation: _isEditing ? 'update address' : 'add address',
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(exception.message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final gutter = context.screenGutter;
    final canSave =
        _hasRequiredFields && _hasChanges && !_isSaving && !_isDeleting;

    return Scaffold(
      backgroundColor: AppColors.background,
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        centerTitle: true,
        leading: Padding(
          padding: EdgeInsets.only(left: gutter),
          child: const AppBackButton(),
        ),
        title: Text(
          _isEditing ? 'Edit Address' : 'Add Address',
          style: AppTextStyles.h3(context),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: context.defaultScreenPadding(
            top: context.h(16),
            bottom: context.h(24),
          ),
          children: [
            Text('Delivery details', style: AppTextStyles.h2(context)),
            SizedBox(height: context.h(8)),
            Text(
              'Save this location for faster checkout next time.',
              style: AppTextStyles.body(context)
                  .copyWith(color: AppColors.textMuted),
            ),
            SizedBox(height: context.h(28)),
            Text(
              'Address label',
              style: AppTextStyles.bodySemi(context),
            ),
            SizedBox(height: context.h(10)),
            Wrap(
              spacing: context.w(8),
              runSpacing: context.h(8),
              children: [
                for (final option in const [
                  ('home', 'Home'),
                  ('work', 'Work'),
                  ('other', 'Other'),
                ])
                  AppFilterChip(
                    label: option.$2,
                    isSelected: _labelType == option.$1,
                    horizontalPadding: 18,
                    onTap: () => setState(() => _labelType = option.$1),
                  ),
              ],
            ),
            if (_labelType == 'other') ...[
              SizedBox(height: context.h(16)),
              _field(
                context,
                label: 'Custom address label',
                controller: _labelController,
                hint: 'Enter a label',
                maxLength: 40,
                onChanged: (_) => setState(() {}),
              ),
            ],
            SizedBox(height: context.h(20)),
            _field(
              context,
              label: 'Building or area (optional)',
              controller: _tagController,
              hint: 'Apartment, floor, landmark…',
              onChanged: (_) => setState(() {}),
            ),
            SizedBox(height: context.h(20)),
            _field(
              context,
              label: 'Full delivery address',
              controller: _addressController,
              hint: 'Street, city, pincode…',
              maxLines: 4,
              onChanged: (_) => setState(() {}),
            ),
            SizedBox(height: context.h(32)),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: gutter),
              child: Column(
                children: [
                  CustomButton(
                    label: _isSaving ? 'Saving...' : 'Save Address',
                    isLoading: _isSaving,
                    isEnabled: canSave,
                    disabledBackgroundColor: AppColors.surfaceElevated,
                    disabledTextColor: AppColors.textSecondary,
                    onPressed: _save,
                  ),
                  if (_isEditing) ...[
                    SizedBox(height: context.h(12)),
                    CustomButton(
                      label: _isDeleting ? 'Deleting...' : 'Delete Address',
                      isLoading: _isDeleting,
                      color: AppColors.surfaceLight,
                      textColor: AppColors.textSecondary,
                      onPressed: _isSaving || _isDeleting ? null : _delete,
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(height: context.h(16)),
          ],
        ),
      ),
    );
  }

  Future<void> _delete() async {
    final address = widget.address;
    if (address == null) return;

    final confirmed = await showConfirmationDialog(
      context,
      title: 'Delete address?',
      message: 'Are you sure you want to delete this saved address?',
      confirmLabel: 'Delete',
    );
    if (!confirmed || !mounted) return;

    setState(() => _isDeleting = true);
    try {
      await ref.read(addressControllerProvider.notifier).deleteAddress(
            address.id,
          );
      if (!mounted) return;
      if (ref.read(selectedAddressProvider)?.id == address.id) {
        ref.read(selectedAddressProvider.notifier).state = null;
      }
      context.pop();
    } catch (error, stackTrace) {
      if (!mounted) return;
      setState(() => _isDeleting = false);
      final exception = ErrorHandler.handle(
        error,
        stackTrace: stackTrace,
        context: 'Saved addresses',
        operation: 'delete address',
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(exception.message)),
      );
    }
  }

  Widget _field(
    BuildContext context, {
    required String label,
    required TextEditingController controller,
    String? hint,
    int maxLines = 1,
    int? maxLength,
    ValueChanged<String>? onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyles.bodySemi(context),
        ),
        SizedBox(height: context.h(10)),
        TextField(
          controller: controller,
          onChanged: onChanged,
          maxLines: maxLines,
          maxLength: maxLength,
          textCapitalization: TextCapitalization.sentences,
          style: AppTextStyles.bodyLarge(context),
          decoration: InputDecoration(
            hintText: hint,
            counterText: maxLength == null ? null : '',
            hintStyle: AppTextStyles.bodyLarge(context)
                .copyWith(color: AppColors.textMuted),
            filled: true,
            fillColor: AppColors.surfaceLight,
            contentPadding: EdgeInsets.symmetric(
              horizontal: context.w(16),
              vertical: context.h(14),
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(context.w(12)),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ],
    );
  }
}
