import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:rdx_admin/core/theme/text_styles.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/responsive_size.dart';

class RdxCategoryTabs extends StatefulWidget {
  final List<String> labels;
  final String selectedLabel;
  final ValueChanged<String> onSelected;
  final String? allLabel;
  final bool expand;
  final int? pageSize;
  final VoidCallback? onLoadMore;

  const RdxCategoryTabs({
    super.key,
    required this.labels,
    required this.selectedLabel,
    required this.onSelected,
    this.allLabel,
    this.expand = true,
    this.pageSize,
    this.onLoadMore,
  });

  static double chipHeight(BuildContext context) {
    final style = AppTextStyles.bodySemi(context);
    final textHeight =
        (style.fontSize ?? context.h(13.5)) * (style.height ?? 1);
    return textHeight.ceilToDouble() + context.h(18) + 2;
  }

  static double compactControlHeight(BuildContext context) =>
      chipHeight(context) + context.h(1);

  @override
  State<RdxCategoryTabs> createState() => _RdxCategoryTabsState();
}

class _RdxCategoryTabsState extends State<RdxCategoryTabs> {
  final ScrollController _scrollController = ScrollController();
  late List<GlobalKey> _chipKeys;
  int _visibleLabelCount = 10;

  List<String> get _labels => [
        if (widget.allLabel != null) widget.allLabel!,
        ...(widget.pageSize == null
            ? widget.labels
            : widget.labels.take(_visibleLabelCount)),
      ];

  @override
  void initState() {
    super.initState();
    _visibleLabelCount = widget.pageSize ?? 10;
    _scrollController.addListener(_loadNearEnd);
    _syncChipKeys();
    _ensureSelectedChipVisible();
  }

  @override
  void didUpdateWidget(covariant RdxCategoryTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    final labelsChanged = oldWidget.allLabel != widget.allLabel ||
        oldWidget.labels.length != widget.labels.length ||
        !listEquals(oldWidget.labels, widget.labels);
    if (labelsChanged) _syncChipKeys();
    if (oldWidget.pageSize != widget.pageSize) {
      _visibleLabelCount = widget.pageSize ?? widget.labels.length;
    }
    if (labelsChanged || oldWidget.selectedLabel != widget.selectedLabel) {
      _ensureSelectedChipVisible();
    }
  }

  void _syncChipKeys() {
    _chipKeys = List.generate(_labels.length, (_) => GlobalKey());
  }

  void _ensureSelectedChipVisible() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final selectedIndex = _labels.indexOf(widget.selectedLabel);
      if (selectedIndex < 0 || selectedIndex >= _chipKeys.length) return;
      final chipContext = _chipKeys[selectedIndex].currentContext;
      if (chipContext == null) return;
      Scrollable.ensureVisible(
        chipContext,
        alignment: 0.5,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void dispose() {
    _scrollController.removeListener(_loadNearEnd);
    _scrollController.dispose();
    super.dispose();
  }

  void _loadNearEnd() {
    if (widget.pageSize == null ||
        !_scrollController.hasClients ||
        _scrollController.position.extentAfter >= 120 ||
        _visibleLabelCount >= widget.labels.length) {
      return;
    }
    final nextCount = (_visibleLabelCount + widget.pageSize!).clamp(
      0,
      widget.labels.length,
    );
    setState(() {
      _visibleLabelCount = nextCount.toInt();
    });
    widget.onLoadMore?.call();
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || !_scrollController.hasClients) return;

    final position = _scrollController.position;
    final offset = (position.pixels + event.scrollDelta.dy).clamp(
      0.0,
      position.maxScrollExtent,
    );
    _scrollController.jumpTo(offset);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final tabs = Listener(
      onPointerSignal: _handlePointerSignal,
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(
          dragDevices: {
            PointerDeviceKind.mouse,
            PointerDeviceKind.touch,
            PointerDeviceKind.stylus,
          },
        ),
        child: ClipRect(
          child: SingleChildScrollView(
            controller: _scrollController,
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var index = 0; index < _labels.length; index++) ...[
                  if (index > 0) SizedBox(width: context.w(8)),
                  _CategoryTabChip(
                    key: _chipKeys[index],
                    label: _labels[index],
                    selected: widget.selectedLabel == _labels[index],
                    colors: colors,
                    onTap: () => widget.onSelected(_labels[index]),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );

    return widget.expand ? Expanded(child: tabs) : tabs;
  }
}

class _CategoryTabChip extends StatelessWidget {
  final String label;
  final bool selected;
  final AppColorScheme colors;
  final VoidCallback onTap;

  const _CategoryTabChip({
    super.key,
    required this.label,
    required this.selected,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(context.h(20)),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: EdgeInsets.symmetric(
          horizontal: context.w(16),
          vertical: context.h(9),
        ),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : colors.surface,
          borderRadius: BorderRadius.circular(context.h(20)),
          border: Border.all(
            color: selected ? AppColors.primary : colors.border,
          ),
        ),
        child: Text(
          label,
          style: selected
              ? AppTextStyles.bodySemi(context).copyWith(color: AppColors.white)
              : AppTextStyles.bodySemi(context)
                  .copyWith(color: colors.textSecondary),
        ),
      ),
    );
  }
}
