import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:rdx_admin/core/theme/app_colors.dart';
import 'package:rdx_admin/core/theme/text_styles.dart';
import 'package:rdx_admin/core/utils/responsive_size.dart';
import 'package:rdx_admin/widgets/buttons/rdx_action_button.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_dropdown.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_text_field.dart';

/// Shared entry dialog for Category / Preparation / Regionality / Tag.
///
/// When subcategory-related params are provided, the dialog shows a single
/// subcategory text field plus a circular + button. Subcategories are
/// collected into a chip list with no hard upper limit.
///
/// When subcategory params are omitted the dialog is a simple name form
/// (used for preparation, regionality, and tags).
class CategoryEntryDialog<T> extends StatefulWidget {
  final String title;
  final String? editTitle;
  final String nameLabel;
  final String nameHint;
  final int nameMaxLength;
  final String? description;
  final String? initialName;
  final List<String> initialSubItems;
  final int? maxSubItems;
  final String? subItemsLabel;
  final String Function(int index)? subItemHintBuilder;
  final String? selectionLabel;
  final List<String> selectionOptions;
  final String? initialSelection;
  final ValueChanged<String>? onSelectionChanged;

  /// Optional label for the primary action button (defaults to "Save").
  final String? saveButtonLabel;
  final String? Function(String name)? validateName;
  final Future<T> Function(String name, List<String> subNames) onSave;

  const CategoryEntryDialog({
    super.key,
    required this.title,
    this.editTitle,
    required this.nameLabel,
    required this.nameHint,
    this.nameMaxLength = 20,
    this.description,
    this.initialName,
    this.initialSubItems = const [],
    this.maxSubItems,
    this.subItemsLabel,
    this.subItemHintBuilder,
    this.selectionLabel,
    this.selectionOptions = const [],
    this.initialSelection,
    this.onSelectionChanged,
    this.saveButtonLabel,
    this.validateName,
    required this.onSave,
  });

  /// Convenience launcher. Returns the value produced by [onSave], or
  /// `null` if the user cancelled.
  static Future<T?> show<T>(
    BuildContext context, {
    required String title,
    String? editTitle,
    required String nameLabel,
    required String nameHint,
    int nameMaxLength = 20,
    String? description,
    String? initialName,
    List<String> initialSubItems = const [],
    int? maxSubItems,
    String? subItemsLabel,
    String Function(int index)? subItemHintBuilder,
    String? selectionLabel,
    List<String> selectionOptions = const [],
    String? initialSelection,
    ValueChanged<String>? onSelectionChanged,
    String? saveButtonLabel,
    String? Function(String name)? validateName,
    required Future<T> Function(String name, List<String> subNames) onSave,
  }) {
    return showDialog<T>(
      context: context,
      barrierDismissible: false,
      builder: (_) => CategoryEntryDialog<T>(
        title: title,
        editTitle: editTitle,
        nameLabel: nameLabel,
        nameHint: nameHint,
        nameMaxLength: nameMaxLength,
        description: description,
        initialName: initialName,
        initialSubItems: initialSubItems,
        maxSubItems: maxSubItems,
        subItemsLabel: subItemsLabel,
        subItemHintBuilder: subItemHintBuilder,
        selectionLabel: selectionLabel,
        selectionOptions: selectionOptions,
        initialSelection: initialSelection,
        onSelectionChanged: onSelectionChanged,
        saveButtonLabel: saveButtonLabel,
        validateName: validateName,
        onSave: onSave,
      ),
    );
  }

  @override
  State<CategoryEntryDialog<T>> createState() => _CategoryEntryDialogState<T>();
}

class _CategoryEntryDialogState<T> extends State<CategoryEntryDialog<T>> {
  late final TextEditingController _nameController;
  final TextEditingController _subItemController = TextEditingController();
  final ScrollController _subItemsScrollController = ScrollController();
  late final List<String> _subItems;
  String? _selection;
  String? _nameError;
  bool _saving = false;

  /// True when this dialog is being used for categories (sub-items UI).
  /// Driven by whether any subcategory-related param was passed so callers
  /// that only need a name field stay unaffected.
  bool get _showSubItems =>
      widget.subItemsLabel != null ||
      widget.subItemHintBuilder != null ||
      widget.initialSubItems.isNotEmpty ||
      widget.maxSubItems != null;

  bool get _showSelection =>
      widget.selectionLabel != null && widget.selectionOptions.isNotEmpty;

  bool get _isEditing =>
      widget.initialName != null && widget.initialName!.trim().isNotEmpty;

  /// Typed subcategories must be added or cleared before the entry can save.
  bool get _canSubmit {
    final nameFilled = _nameController.text.trim().isNotEmpty;
    return nameFilled &&
        _nameError == null &&
        _subItemController.text.trim().isEmpty &&
        (!_showSelection || widget.selectionOptions.contains(_selection));
  }

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName ?? '');
    _subItems = List<String>.from(
      widget.initialSubItems.map((s) => s.trim()).where((s) => s.isNotEmpty),
    );
    _selection = widget.selectionOptions.contains(widget.initialSelection)
        ? widget.initialSelection
        : null;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _subItemController.dispose();
    _subItemsScrollController.dispose();
    super.dispose();
  }

  void _handleSubItemsPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || !_subItemsScrollController.hasClients) {
      return;
    }

    final position = _subItemsScrollController.position;
    final delta =
        event.scrollDelta.dx != 0 ? event.scrollDelta.dx : event.scrollDelta.dy;
    final offset = (position.pixels + delta).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    _subItemsScrollController.jumpTo(offset);
  }

  void _addSubItem() {
    final value = _subItemController.text.trim();
    if (value.isEmpty) return;

    if (widget.maxSubItems != null && _subItems.length >= widget.maxSubItems!) {
      return;
    }

    if (_subItems.any((s) => s.toLowerCase() == value.toLowerCase())) {
      setState(_subItemController.clear);
      return;
    }

    setState(() {
      _subItems.add(value);
      _subItemController.clear();
    });
  }

  void _removeSubItem(String name) {
    setState(() {
      _subItems.remove(name);
    });
  }

  Future<void> _editSubItem(String currentName) async {
    final updatedName = await CategoryEntryDialog.show<String>(
      context,
      title: 'Edit Subcategory',
      editTitle: 'Edit Subcategory',
      nameLabel: 'Subcategory Name *',
      nameHint: 'e.g. Noodles',
      initialName: currentName,
      validateName: (name) {
        if (name.isNotEmpty &&
            name.toLowerCase() != currentName.toLowerCase() &&
            _subItems.any((item) => item.toLowerCase() == name.toLowerCase())) {
          return 'This subcategory already exists.';
        }
        return null;
      },
      onSave: (name, _) async => name.trim(),
    );

    if (updatedName == null || !mounted) return;
    final index = _subItems.indexOf(currentName);
    if (index == -1) return;
    setState(() => _subItems[index] = updatedName);
  }

  Future<void> _submit() async {
    if (!_canSubmit || _saving) return;

    final name = _nameController.text.trim();

    setState(() => _saving = true);

    try {
      final result = await widget.onSave(name, List<String>.from(_subItems));
      if (!mounted) return;
      Navigator.of(context).pop(result);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final dialogTitle =
        _isEditing ? (widget.editTitle ?? widget.title) : widget.title;

    return Dialog(
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(context.h(12)),
      ),
      insetPadding: EdgeInsets.symmetric(
        horizontal: context.w(24),
        vertical: context.h(24),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: context.w(560)),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            context.w(20),
            context.h(18),
            context.w(20),
            context.h(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                dialogTitle,
                style: AppTextStyles.bodyLargeSemi(context)
                    .copyWith(color: colors.textPrimary),
              ),
              if (widget.description != null &&
                  widget.description!.trim().isNotEmpty) ...[
                SizedBox(height: context.h(6)),
                Text(
                  widget.description!,
                  style: AppTextStyles.bodySmall(context)
                      .copyWith(color: colors.textSecondary),
                ),
              ],
              SizedBox(height: context.h(16)),
              if (_showSelection) ...[
                RdxDropdown<String>(
                  label: widget.selectionLabel!,
                  items: widget.selectionOptions,
                  value: _selection,
                  labelBuilder: (value) => value,
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() => _selection = value);
                    widget.onSelectionChanged?.call(value);
                  },
                ),
                SizedBox(height: context.h(16)),
              ],
              RdxTextField(
                controller: _nameController,
                maxLength: widget.nameMaxLength,
                label: widget.nameLabel,
                hint: widget.nameHint,
                onChanged: (value) => setState(
                  () => _nameError = widget.validateName?.call(value.trim()),
                ),
              ),
              if (_nameError != null) ...[
                SizedBox(height: context.h(4)),
                Text(
                  _nameError!,
                  style: AppTextStyles.bodySmall(context)
                      .copyWith(color: AppColors.danger),
                ),
              ],
              if (_showSubItems) ...[
                SizedBox(height: context.h(16)),
                Text(
                  widget.subItemsLabel ?? 'Subcategories (optional)',
                  style: AppTextStyles.body(context)
                      .copyWith(color: colors.textMuted),
                ),
                SizedBox(height: context.h(8)),
                Row(
                  children: [
                    Expanded(
                      child: RdxTextField(
                        controller: _subItemController,
                        maxLength: 20,
                        hint: widget.subItemHintBuilder != null
                            ? widget.subItemHintBuilder!(_subItems.length)
                            : 'Add a subcategory and press +',
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) => _addSubItem(),
                      ),
                    ),
                    SizedBox(width: context.w(8)),
                    IconButton(
                      tooltip: 'Add subcategory',
                      onPressed: _subItemController.text.trim().isEmpty ||
                              (widget.maxSubItems != null &&
                                  _subItems.length >= widget.maxSubItems!)
                          ? null
                          : _addSubItem,
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.white,
                        disabledBackgroundColor: colors.surfaceVariant,
                        disabledForegroundColor: colors.textMuted,
                        fixedSize: Size.square(context.h(40).clamp(32.0, 40.0)),
                        shape: const CircleBorder(),
                        padding: EdgeInsets.zero,
                      ),
                      icon: Icon(
                        Icons.add,
                        size: context.h(20).clamp(16.0, 20.0),
                      ),
                    ),
                  ],
                ),
                if (_subItems.isNotEmpty) ...[
                  SizedBox(height: context.h(10)),
                  SizedBox(
                    height: context.h(52),
                    child: Listener(
                      onPointerSignal: _handleSubItemsPointerSignal,
                      child: ScrollConfiguration(
                        behavior: const _SubItemsScrollBehavior(),
                        child: SingleChildScrollView(
                          controller: _subItemsScrollController,
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          child: Row(
                            children: [
                              for (final name in _subItems)
                                Padding(
                                  padding: EdgeInsets.only(right: context.w(8)),
                                  child: _SubItemChip(
                                    label: name,
                                    onEdited: () => _editSubItem(name),
                                    onDeleted: () => _removeSubItem(name),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
              SizedBox(height: context.h(18)),
              Row(
                children: [
                  Expanded(
                    child: RdxActionButton(
                      label: 'Cancel',
                      isPrimary: false,
                      onPressed:
                          _saving ? null : () => Navigator.of(context).pop(),
                    ),
                  ),
                  SizedBox(width: context.w(10)),
                  Expanded(
                    child: widget.saveButtonLabel != null
                        ? RdxActionButton(
                            label: widget.saveButtonLabel!,
                            requiresInternet: true,
                            isPrimary: true,
                            isLoading: _saving,
                            onPressed: !_canSubmit || _saving ? null : _submit,
                          )
                        : RdxActionButton.save(
                            isLoading: _saving,
                            onPressed: !_canSubmit || _saving ? null : _submit,
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SubItemsScrollBehavior extends MaterialScrollBehavior {
  const _SubItemsScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.stylus,
        PointerDeviceKind.trackpad,
      };
}

class _SubItemChip extends StatelessWidget {
  final String label;
  final VoidCallback onEdited;
  final VoidCallback onDeleted;

  const _SubItemChip({
    required this.label,
    required this.onEdited,
    required this.onDeleted,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: EdgeInsets.only(
        left: context.w(10),
        right: context.w(8),
        top: context.h(8),
        bottom: context.h(8),
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(context.h(20)),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: AppTextStyles.bodySemi(context)
                .copyWith(color: colors.textSecondary),
          ),
          SizedBox(width: context.w(8).clamp(8.0, 12.0)),
          IconButton(
            tooltip: 'Edit $label',
            onPressed: onEdited,
            visualDensity: VisualDensity.compact,
            constraints: BoxConstraints.tightFor(
              width: context.h(32),
              height: context.h(32),
            ),
            padding: EdgeInsets.zero,
            icon: Icon(
              Icons.edit_outlined,
              size: context.h(16),
              color: colors.textMuted,
            ),
          ),
          SizedBox(width: context.w(8).clamp(8.0, 12.0)),
          IconButton(
            tooltip: 'Remove $label',
            onPressed: onDeleted,
            visualDensity: VisualDensity.compact,
            constraints: BoxConstraints.tightFor(
              width: context.h(32),
              height: context.h(32),
            ),
            padding: EdgeInsets.zero,
            icon: Icon(
              Icons.close_rounded,
              size: context.h(16),
              color: colors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}
