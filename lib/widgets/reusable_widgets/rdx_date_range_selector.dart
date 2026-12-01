import 'package:flutter/material.dart';
import 'package:rdx_admin/core/theme/app_colors.dart';
import 'package:rdx_admin/core/theme/text_styles.dart';
import 'package:rdx_admin/core/utils/formatters.dart';
import 'package:rdx_admin/core/utils/responsive_size.dart';

class RdxDateRangeSelector extends StatefulWidget {
  const RdxDateRangeSelector({
    required this.keyPrefix,
    required this.startDate,
    required this.endDate,
    required this.onStartDateChanged,
    required this.onEndDateChanged,
    required this.onClearStartDate,
    required this.onClearEndDate,
    this.width,
    this.firstDate,
    this.lastDate,
    super.key,
  });

  final String keyPrefix;
  final DateTime? startDate;
  final DateTime? endDate;
  final Future<void> Function(DateTime date) onStartDateChanged;
  final Future<void> Function(DateTime date) onEndDateChanged;
  final Future<void> Function() onClearStartDate;
  final Future<void> Function() onClearEndDate;
  final double? width;
  final DateTime? firstDate;
  final DateTime? lastDate;

  @override
  State<RdxDateRangeSelector> createState() => _RdxDateRangeSelectorState();
}

class _RdxDateRangeSelectorState extends State<RdxDateRangeSelector> {
  bool _isOpen = false;
  bool _isDatePickerOpen = false;
  final GlobalKey _buttonKey = GlobalKey();
  OverlayEntry? _overlay;

  @override
  void didUpdateWidget(covariant RdxDateRangeSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.startDate != widget.startDate ||
        oldWidget.endDate != widget.endDate) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _overlay?.markNeedsBuild();
      });
    }
  }

  @override
  void dispose() {
    _overlay?.remove();
    _overlay = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isActive = widget.startDate != null;

    return SizedBox(
      width: widget.width ?? double.infinity,
      height: context.h(40),
      child: InkWell(
        key: _buttonKey,
        onTap: _togglePicker,
        borderRadius: BorderRadius.circular(context.h(8)),
        child: Container(
          key: ValueKey('${widget.keyPrefix}-date-range-button'),
          padding: EdgeInsets.symmetric(horizontal: context.w(10)),
          decoration: BoxDecoration(
            color: _isOpen || isActive
                ? AppColors.primary.withValues(alpha: 0.08)
                : colors.surface,
            borderRadius: BorderRadius.circular(context.h(8)),
            border: Border.all(
              color: _isOpen || isActive ? AppColors.primary : colors.border,
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.calendar_month_outlined,
                size: context.h(17),
                color: AppColors.primary,
              ),
              SizedBox(width: context.w(6)),
              Expanded(
                child: Text(
                  _rangeLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodySemi(context).copyWith(
                    color: isActive ? AppColors.primary : colors.textSecondary,
                  ),
                ),
              ),
              Icon(
                _isOpen
                    ? Icons.keyboard_arrow_up_rounded
                    : Icons.keyboard_arrow_down_rounded,
                size: context.h(19),
                color: colors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String get _rangeLabel {
    final start = widget.startDate;
    if (start == null) return 'Date range';
    final formattedStart = Formatters.date(start);
    final end = widget.endDate;
    return end == null
        ? formattedStart
        : '$formattedStart - ${Formatters.date(end)}';
  }

  void _togglePicker() {
    if (_isOpen) {
      _closePicker();
      return;
    }

    final renderObject = _buttonKey.currentContext?.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return;

    final buttonOffset = renderObject.localToGlobal(Offset.zero);
    final buttonSize = renderObject.size;
    final media = MediaQuery.of(context);
    final screenSize = media.size;
    final margin = context.w(16);
    final gap = context.h(8);
    final desiredPanelWidth =
        buttonSize.width > context.w(360) ? buttonSize.width : context.w(360);
    final panelWidth =
        desiredPanelWidth.clamp(0.0, screenSize.width - margin * 2).toDouble();
    final maxPanelHeight = (screenSize.height -
            media.padding.top -
            media.padding.bottom -
            margin * 2)
        .clamp(0.0, screenSize.height)
        .toDouble();
    final panelHeight = context.h(228).clamp(0.0, maxPanelHeight).toDouble();
    final availableBelow = screenSize.height -
        (buttonOffset.dy + buttonSize.height) -
        media.padding.bottom -
        margin;
    final availableAbove = buttonOffset.dy - media.padding.top - margin;
    final showBelow =
        availableBelow >= panelHeight || availableBelow >= availableAbove;
    final minTop = media.padding.top + margin;
    final maxTop =
        screenSize.height - media.padding.bottom - margin - panelHeight;
    final desiredTop = showBelow
        ? buttonOffset.dy + buttonSize.height + gap
        : buttonOffset.dy - panelHeight - gap;
    final top = desiredTop.clamp(minTop, maxTop).toDouble();
    final minLeft = margin;
    final maxLeft = screenSize.width - margin - panelWidth;
    final left = (buttonOffset.dx + buttonSize.width - panelWidth)
        .clamp(minLeft, maxLeft)
        .toDouble();

    _overlay = OverlayEntry(
      builder: (context) {
        if (_isDatePickerOpen) return const SizedBox.shrink();
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _closePicker,
                child: const SizedBox.expand(),
              ),
            ),
            Positioned(
              left: left,
              top: top,
              width: panelWidth,
              child: Material(
                color: Colors.transparent,
                child: _pickerPanel(
                  AppColors.of(context),
                  panelHeight: panelHeight,
                ),
              ),
            ),
          ],
        );
      },
    );

    Overlay.of(context, rootOverlay: true).insert(_overlay!);
    setState(() => _isOpen = true);
  }

  void _closePicker() {
    final overlay = _overlay;
    _overlay = null;
    overlay?.remove();

    if (!mounted) return;
    setState(() => _isOpen = false);
  }

  Widget _pickerPanel(
    AppColorScheme colors, {
    required double panelHeight,
  }) {
    final firstDate = _dateOnly(widget.firstDate ?? DateTime(1970));

    return Container(
      height: panelHeight,
      padding: EdgeInsets.fromLTRB(
        context.w(12),
        context.h(11),
        context.w(12),
        context.h(10),
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(context.h(12)),
        border: Border.all(color: colors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withValues(alpha: 0.1),
            blurRadius: context.h(18),
            offset: Offset(0, context.h(7)),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Select date range',
            style: AppTextStyles.bodyLargeSemi(context)
                .copyWith(color: colors.textPrimary),
          ),
          SizedBox(height: context.h(4)),
          Text(
            'Choose a start date and optional end date.',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.caption(context)
                .copyWith(color: colors.textSecondary),
          ),
          SizedBox(height: context.h(8)),
          _datePickerField(
            label: 'Start date',
            date: widget.startDate,
            enabled: true,
            firstDate: firstDate,
            onPicked: widget.onStartDateChanged,
            onClear: widget.onClearStartDate,
            closeOnPick: false,
          ),
          SizedBox(height: context.h(9)),
          _datePickerField(
            label: 'End date',
            date: widget.endDate,
            enabled: widget.startDate != null,
            firstDate: widget.startDate == null
                ? firstDate
                : _dateOnly(widget.startDate!),
            onPicked: widget.onEndDateChanged,
            onClear: widget.onClearEndDate,
            closeOnPick: true,
          ),
        ],
      ),
    );
  }

  Widget _datePickerField({
    required String label,
    required DateTime? date,
    required bool enabled,
    required DateTime firstDate,
    required Future<void> Function(DateTime date) onPicked,
    required Future<void> Function() onClear,
    required bool closeOnPick,
  }) {
    final colors = AppColors.of(context);
    final lastDate = _dateOnly(widget.lastDate ?? DateTime.now());
    final initialDate = date == null
        ? (label == 'End date' ? firstDate : lastDate)
        : _dateOnly(date);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: context.w(4),
            vertical: context.h(1),
          ),
          child: Text(
            label,
            style: AppTextStyles.caption(context)
                .copyWith(color: colors.textSecondary),
          ),
        ),
        SizedBox(height: context.h(5)),
        Tooltip(
          message: enabled ? label : 'Choose a start date first',
          child: InkWell(
            key: ValueKey(
              '${widget.keyPrefix}-${label.toLowerCase().replaceAll(' ', '-')}-picker',
            ),
            onTap: enabled
                ? () => _showDatePicker(
                      initialDate: initialDate,
                      firstDate: firstDate,
                      lastDate: lastDate,
                      onPicked: onPicked,
                      closeOnPick: closeOnPick,
                    )
                : null,
            borderRadius: BorderRadius.circular(context.h(8)),
            child: Container(
              height: context.h(44),
              padding: EdgeInsets.symmetric(horizontal: context.w(10)),
              decoration: BoxDecoration(
                color: colors.surfaceVariant,
                borderRadius: BorderRadius.circular(context.h(8)),
                border: Border.all(color: colors.border),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.calendar_today_outlined,
                    size: context.h(15),
                    color: enabled
                        ? colors.textMuted
                        : colors.textMuted.withValues(alpha: 0.55),
                  ),
                  SizedBox(width: context.w(7)),
                  Expanded(
                    child: Text(
                      date == null
                          ? (enabled ? 'Select date' : 'Select start first')
                          : Formatters.date(date),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySemi(context).copyWith(
                        color: enabled ? colors.textPrimary : colors.textMuted,
                      ),
                    ),
                  ),
                  if (date != null)
                    SizedBox(
                      width: context.w(24),
                      child: IconButton(
                        key: ValueKey(
                          '${widget.keyPrefix}-clear-${label.toLowerCase().replaceAll(' ', '-')}',
                        ),
                        tooltip: 'Clear $label',
                        onPressed: () => _clearDate(onClear),
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          Icons.close_rounded,
                          size: context.h(14),
                          color: colors.textMuted,
                        ),
                      ),
                    ),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: context.h(19),
                    color: colors.textMuted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _showDatePicker({
    required DateTime initialDate,
    required DateTime firstDate,
    required DateTime lastDate,
    required Future<void> Function(DateTime date) onPicked,
    required bool closeOnPick,
  }) async {
    _isDatePickerOpen = true;
    _overlay?.markNeedsBuild();
    final colors = AppColors.of(context);
    DateTime? picked;
    try {
      picked = await showDatePicker(
        context: context,
        initialDate: initialDate,
        firstDate: firstDate,
        lastDate: lastDate,
        initialEntryMode: DatePickerEntryMode.calendarOnly,
        builder: (context, child) {
          final theme = Theme.of(context);
          return Theme(
            data: theme.copyWith(
              colorScheme: theme.colorScheme.copyWith(
                primary: colors.primary,
                onPrimary: AppColors.white,
                surface: colors.surface,
                onSurface: colors.textPrimary,
              ),
              datePickerTheme: DatePickerThemeData(
                backgroundColor: colors.surface,
                surfaceTintColor: Colors.transparent,
                headerBackgroundColor: colors.primary,
                headerForegroundColor: AppColors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(context.h(16)),
                ),
              ),
            ),
            child: child!,
          );
        },
      );
    } finally {
      if (mounted) {
        _isDatePickerOpen = false;
        _overlay?.markNeedsBuild();
      }
    }

    if (picked == null) return;
    await onPicked(_dateOnly(picked));
    if (closeOnPick && mounted) _closePicker();
  }

  Future<void> _clearDate(Future<void> Function() clear) async {
    await clear();
    _overlay?.markNeedsBuild();
  }

  static DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);
}
