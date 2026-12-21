import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rdx_admin/core/theme/app_colors.dart';
import 'package:rdx_admin/core/theme/text_styles.dart';
import 'package:rdx_admin/core/utils/responsive_size.dart';
import 'package:rdx_admin/models/order_model.dart';
import 'package:rdx_admin/providers/order_providers.dart';
import 'package:rdx_admin/services/razorpay_checkout_result.dart';
import 'package:rdx_admin/services/razorpay_payment_service.dart';
import 'package:rdx_admin/widgets/dialogs/rdx_notice_dialog.dart';
import '../../core/errors/error_handler.dart';
import '../../core/errors/network_exception_handler.dart';
import 'package:rdx_admin/widgets/buttons/rdx_action_button.dart';
import 'package:rdx_admin/widgets/reusable_widgets/rdx_header.dart';
import 'widgets/payment_method_selector.dart';

// =============================================================================
// DATA (public API — keep stable for callers)
// =============================================================================

class BillSettlementData {
  final String orderNumber;
  final String restaurantName;
  final String orderType;
  final String? tableNumber;
  final String billingMode;
  final String cashier;
  final String server;
  final String kitchenName;
  final int? sequence;
  final int covers;
  final List<BillItemData> items;
  final String? paymentMethod;
  final String? cardLastFour;
  final double subtotal;
  final double discount;
  final double deliveryFee;
  final double? totalAmount;
  final double? paidAmount;
  final bool paymentCompleted;
  final String? discountLabel;
  final double taxPercentage;
  final double lateNightFee;
  final double longDistanceFee;
  final String guestName;
  final String phoneNumber;
  final String deliveryAddress;
  final String? kitchenNotes;
  final bool sendDigitalReceipt;
  final String invoiceReference;
  final DateTime receiptDateTime;
  final bool isAppOrder;

  BillSettlementData({
    required this.orderNumber,
    required this.restaurantName,
    required this.orderType,
    this.tableNumber,
    required this.billingMode,
    required this.cashier,
    required this.server,
    required this.kitchenName,
    this.sequence,
    required this.covers,
    required this.items,
    this.paymentMethod,
    this.cardLastFour,
    required this.subtotal,
    this.discount = 0,
    this.deliveryFee = 0,
    this.totalAmount,
    this.paidAmount,
    this.paymentCompleted = false,
    this.discountLabel,
    required this.taxPercentage,
    this.lateNightFee = 0,
    this.longDistanceFee = 0,
    required this.guestName,
    required this.phoneNumber,
    this.deliveryAddress = '',
    this.kitchenNotes,
    required this.sendDigitalReceipt,
    required this.invoiceReference,
    required this.receiptDateTime,
    this.isAppOrder = false,
  });

  factory BillSettlementData.fromOrder(OrderModel order) {
    final orderType = switch (order.orderType) {
      OrderType.dineIn => 'Eat in',
      OrderType.delivery => 'Delivery',
      OrderType.takeaway => 'To go',
    };
    final subtotal = order.itemTotal > 0
        ? order.itemTotal
        : order.items
            .fold<double>(0, (sum, item) => sum + item.price * item.quantity);

    return BillSettlementData(
      orderNumber: order.id,
      restaurantName: 'RDX Fast Food',
      orderType: orderType,
      tableNumber: order.tableNumber,
      billingMode: orderType,
      cashier: 'Admin',
      server: 'Admin',
      kitchenName: 'Main Kitchen',
      sequence: null,
      covers: 1,
      items: [
        for (final item in order.items)
          BillItemData(
            name: item.name,
            quantity: item.quantity,
            amount: item.price * item.quantity,
            modifiers: [
              if (item.size != null && item.size!.trim().isNotEmpty)
                'Size: ${item.size}',
              if (item.spiceLevel != null && item.spiceLevel!.trim().isNotEmpty)
                item.spiceLevel!,
              ...item.addOns,
              if (item.notes != null && item.notes!.trim().isNotEmpty)
                'Notes: ${item.notes!.trim()}',
            ],
          ),
      ],
      paymentMethod: order.paymentMethod?.label,
      cardLastFour: null,
      subtotal: subtotal,
      discount: order.couponDiscount,
      discountLabel: 'Promotion',
      taxPercentage: order.gstPercent,
      deliveryFee: order.deliveryFee,
      totalAmount: order.total,
      paymentCompleted: order.isPaid,
      lateNightFee: order.lateNightFee,
      longDistanceFee: order.longDistanceFee,
      guestName: order.customerName.trim().isNotEmpty
          ? order.customerName
          : 'Walk-in Customer',
      phoneNumber: order.customerPhone,
      deliveryAddress: order.deliveryAddress,
      kitchenNotes: order.notes,
      sendDigitalReceipt: false,
      invoiceReference: order.id,
      receiptDateTime: order.createdAt,
      isAppOrder: order.orderSource == OrderSource.app,
    );
  }

  BillSettlementData withFees({
    required double lateNightFee,
    required double longDistanceFee,
  }) {
    return BillSettlementData(
        orderNumber: orderNumber,
        restaurantName: restaurantName,
        orderType: orderType,
        tableNumber: tableNumber,
        billingMode: billingMode,
        cashier: cashier,
        server: server,
        kitchenName: kitchenName,
        sequence: sequence,
        covers: covers,
        items: items,
        paymentMethod: paymentMethod,
        cardLastFour: cardLastFour,
        subtotal: subtotal,
        discount: discount,
        deliveryFee: deliveryFee,
        totalAmount: totalAmount,
        paidAmount: paidAmount,
        paymentCompleted: paymentCompleted,
        discountLabel: discountLabel,
        taxPercentage: taxPercentage,
        lateNightFee: lateNightFee,
        longDistanceFee: longDistanceFee,
        guestName: guestName,
        phoneNumber: phoneNumber,
        deliveryAddress: deliveryAddress,
        kitchenNotes: kitchenNotes,
        sendDigitalReceipt: sendDigitalReceipt,
        invoiceReference: invoiceReference,
        receiptDateTime: receiptDateTime,
        isAppOrder: isAppOrder);
  }

  double get taxAmount => subtotal * taxPercentage / 100;

  double get total =>
      totalAmount ??
      paidAmount ??
      (subtotal +
          taxAmount -
          discount +
          deliveryFee +
          lateNightFee +
          longDistanceFee);

  int get totalQuantity => items.fold(0, (sum, item) => sum + item.quantity);
}

class BillItemData {
  final String name;
  final int quantity;
  final double amount;
  final List<String> modifiers;

  const BillItemData({
    required this.name,
    required this.quantity,
    required this.amount,
    this.modifiers = const [],
  });
}

// =============================================================================
// SCREEN
// =============================================================================

class BillSettlementScreen extends ConsumerStatefulWidget {
  final BillSettlementData bill;
  final OrderModel? order;
  final bool readOnly;
  final VoidCallback? onClose;
  final VoidCallback? onReadOnlyAction;
  final VoidCallback? onEditOrder;
  final VoidCallback? onTerminateOrder;
  final Future<void> Function()? onOrderUpdated;
  final ValueChanged<OrderModel>? onSettled;

  const BillSettlementScreen({
    super.key,
    required this.bill,
    this.order,
    this.readOnly = false,
    this.onClose,
    this.onReadOnlyAction,
    this.onEditOrder,
    this.onTerminateOrder,
    this.onOrderUpdated,
    this.onSettled,
  });

  @override
  ConsumerState<BillSettlementScreen> createState() =>
      _BillSettlementScreenState();
}

class _BillSettlementScreenState extends ConsumerState<BillSettlementScreen> {
  String? _selectedPayment;
  bool _isSettling = false;
  bool _isAdvancingOrder = false;
  bool get _isPaymentCompleted => widget.bill.paymentCompleted;
  bool get _hasPayment =>
      _isPaymentCompleted ||
      !widget.readOnly &&
          !widget.bill.isAppOrder &&
          _selectedPayment != null &&
          _selectedPayment!.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (_isPaymentCompleted) {
      final method = widget.bill.paymentMethod?.trim().toLowerCase();
      _selectedPayment = switch (method) {
        'cash' => 'Cash',
        'online' || 'card' || 'upi' => 'UPI / Card',
        _ => null,
      };
    }
  }

  void _close() {
    if (widget.onClose != null) {
      widget.onClose!();
      return;
    }
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _showNotice(String message) async {
    if (!mounted) return;
    await RdxNoticeDialog.show(context, message: message);
  }

  void _printBill() {}

  Future<void> _markPaidAndComplete() async {
    if (_isSettling || widget.readOnly) return;
    if (_isPaymentCompleted) {
      _close();
      return;
    }

    final selected = _selectedPayment;
    if (selected == null || selected.trim().isEmpty) {
      await _showNotice('Please select a payment method.');
      return;
    }

    setState(() => _isSettling = true);
    try {
      await NetworkExceptionHandler.ensureInternetAvailable();
      final settledOrder = selected == 'UPI / Card'
          ? await ref
              .read(razorpayPaymentServiceProvider)
              .payForExistingStaffOrder(
                orderId: widget.bill.orderNumber,
                customerName: widget.bill.guestName,
                customerPhone: widget.bill.phoneNumber,
              )
          : await ref.read(orderServiceProvider).settleOrder(
                orderId: widget.bill.orderNumber,
                paymentMethod: 'cash',
              );
      widget.onSettled?.call(settledOrder);

      if (!mounted) return;
      _close();
    } on RazorpayPaymentCancelledException {
      // Keep the settlement screen ready so payment can be retried.
    } catch (error, stackTrace) {
      final mappedError = ErrorHandler.handle(
        error,
        stackTrace: stackTrace,
        context: 'BillSettlementScreen',
        operation: 'completePayment',
      );
      await _showNotice(mappedError.message);
    } finally {
      if (mounted) setState(() => _isSettling = false);
    }
  }

  Future<void> _advanceOrderStatus() async {
    final order = widget.order;
    final nextStatus = order?.status.nextStatus;
    if (order == null ||
        nextStatus == null ||
        widget.readOnly ||
        _isAdvancingOrder) {
      return;
    }

    setState(() => _isAdvancingOrder = true);
    try {
      await NetworkExceptionHandler.ensureInternetAvailable();
      await ref.read(orderServiceProvider).updateOrderStatus(
            orderId: order.id,
            newStatus: nextStatus,
          );
      await widget.onOrderUpdated?.call();
    } catch (error, stackTrace) {
      if (!mounted) return;
      final mappedError = ErrorHandler.handle(
        error,
        stackTrace: stackTrace,
        context: 'BillSettlementScreen',
        operation: 'advanceOrderStatus',
      );
      await _showNotice(mappedError.message);
    } finally {
      if (mounted) setState(() => _isAdvancingOrder = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final bill = widget.bill;
    final narrow = MediaQuery.sizeOf(context).width < 900;

    return Scaffold(
        backgroundColor: colors.background,
        body: Column(children: [
          const RdxHeader(
              title: 'Order and Billing Details', showBackButton: true),
          Expanded(
              child: narrow
                  ? SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(context.w(20), context.h(12),
                          context.w(20), context.h(24)),
                      child: Column(children: [
                        _ServiceCustomerPanel(bill: bill),
                        if (widget.order != null) ...[
                          SizedBox(height: context.h(14)),
                          _orderFlowPanel(context),
                        ],
                        if (bill.kitchenNotes?.trim().isNotEmpty == true) ...[
                          SizedBox(height: context.h(14)),
                          _KitchenNotesPanel(
                            title: bill.isAppOrder
                                ? 'Order instructions'
                                : 'Kitchen notes',
                            notes: bill.kitchenNotes!.trim(),
                          ),
                        ],
                        SizedBox(height: context.h(14)),
                        _BillingPanel(bill: bill),
                        SizedBox(height: context.h(14)),
                        SizedBox(
                            height: context.h(420),
                            child: _ReceiptPanel(
                              bill: bill,
                              selectedPayment: _selectedPayment,
                              canPrint: _hasPayment,
                              onPrint: _printBill,
                            )),
                        if (!widget.readOnly &&
                            !bill.isAppOrder &&
                            !_isPaymentCompleted) ...[
                          SizedBox(height: context.h(14)),
                          _paymentMethodPanel(),
                        ],
                        SizedBox(height: context.h(14)),
                        _actionButtons(context),
                      ]))
                  : Padding(
                      padding: EdgeInsets.fromLTRB(context.w(20), context.h(12),
                          context.w(20), context.h(16)),
                      child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                                child: SingleChildScrollView(
                                    padding:
                                        EdgeInsets.only(right: context.w(18)),
                                    child: Column(children: [
                                      _ServiceCustomerPanel(bill: bill),
                                      if (widget.order != null) ...[
                                        SizedBox(height: context.h(14)),
                                        _orderFlowPanel(context),
                                      ],
                                      if (bill.kitchenNotes
                                              ?.trim()
                                              .isNotEmpty ==
                                          true) ...[
                                        SizedBox(height: context.h(14)),
                                        _KitchenNotesPanel(
                                          title: bill.isAppOrder
                                              ? 'Order instructions'
                                              : 'Kitchen notes',
                                          notes: bill.kitchenNotes!.trim(),
                                        ),
                                      ],
                                      SizedBox(height: context.h(14)),
                                      _BillingPanel(bill: bill),
                                    ]))),
                            VerticalDivider(
                                width: context.w(1),
                                thickness: 1,
                                color: colors.border),
                            // Right column — receipt + actions (like create menu preview)
                            SizedBox(
                                width: context.w(340),
                                child: Padding(
                                    padding:
                                        EdgeInsets.only(left: context.w(18)),
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Expanded(
                                              child: _ReceiptPanel(
                                            bill: bill,
                                            selectedPayment: _selectedPayment,
                                            canPrint: _hasPayment,
                                            onPrint: _printBill,
                                          )),
                                          if (!widget.readOnly &&
                                              !bill.isAppOrder &&
                                              !_isPaymentCompleted) ...[
                                            SizedBox(height: context.h(12)),
                                            _paymentMethodPanel(),
                                          ],
                                          SizedBox(height: context.h(12)),
                                          _actionButtons(context),
                                        ]))),
                          ]))),
        ]));
  }

  /// Stacked under the receipt (desktop right column / mobile below receipt).
  Widget _paymentMethodPanel() => PaymentMethodSelector<String>(
        selected: _selectedPayment,
        enabled: !_isSettling,
        onSelected: (value) => setState(() => _selectedPayment = value),
        options: const [
          PaymentMethodOption(
            value: 'Cash',
            label: 'Cash',
            icon: Icons.payments_outlined,
          ),
          PaymentMethodOption(
            value: 'UPI / Card',
            label: 'UPI / Card',
            icon: Icons.credit_card_outlined,
          ),
        ],
      );

  Widget _orderFlowPanel(BuildContext context) => _OrderFlowPanel(
        order: widget.order!,
        readOnly: widget.readOnly,
        isAdvancing: _isAdvancingOrder,
        error: null,
        onAdvance: _advanceOrderStatus,
        onEdit: widget.onEditOrder,
        onTerminate: widget.onTerminateOrder,
      );

  Widget _actionButtons(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (widget.readOnly)
        RdxActionButton(
          key: const ValueKey('open-live-orders'),
          label: 'Go to Live Orders',
          isPrimary: true,
          trailingIcon: Icons.arrow_forward_rounded,
          onPressed: widget.onReadOnlyAction,
        )
      else if (!widget.bill.isAppOrder && !_isPaymentCompleted)
        RdxActionButton(
            label: 'Pay',
            isPrimary: true,
            isLoading: _isSettling,
            enabled: !_isSettling && _hasPayment,
            onPressed: _markPaidAndComplete),
      SizedBox(height: context.h(10)),
      RdxActionButton(
          label: 'Close',
          isPrimary: false,
          enabled: !_isSettling,
          onPressed: _close),
    ]);
  }
}

class _OrderFlowPanel extends StatelessWidget {
  const _OrderFlowPanel({
    required this.order,
    required this.readOnly,
    required this.isAdvancing,
    required this.onAdvance,
    required this.onEdit,
    required this.onTerminate,
    this.error,
  });

  final OrderModel order;
  final bool readOnly;
  final bool isAdvancing;
  final Future<void> Function() onAdvance;
  final VoidCallback? onEdit;
  final VoidCallback? onTerminate;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final nextStatus = order.status.nextStatus;
    final canEdit = order.orderSource != OrderSource.app &&
        order.status == OrderStatus.pending &&
        !order.isPaid;
    final showDisabledEdit = order.orderSource != OrderSource.app &&
        order.status != OrderStatus.pending &&
        order.status != OrderStatus.cancelled &&
        order.status != OrderStatus.delivered;
    final canTerminate = order.status != OrderStatus.cancelled &&
        order.status != OrderStatus.delivered;
    final canAdvance = !readOnly && nextStatus != null;
    final actions = <Widget>[
      if (!readOnly && canTerminate)
        RdxActionButton(
          label: 'Terminate',
          isPrimary: false,
          compact: true,
          textColor: AppColors.danger,
          enabled: !isAdvancing,
          onPressed: isAdvancing ? null : onTerminate,
        ),
      if (!readOnly && (canEdit || showDisabledEdit))
        RdxActionButton(
          label: 'Edit',
          isPrimary: false,
          compact: true,
          enabled: canEdit && !isAdvancing,
          onPressed: canEdit && !isAdvancing ? onEdit : null,
        ),
      if (canAdvance)
        RdxActionButton(
          label: isAdvancing
              ? 'Updating…'
              : switch (order.status) {
                  OrderStatus.paymentPending => 'Awaiting payment',
                  OrderStatus.pending => 'Move to preparing',
                  OrderStatus.preparing => 'Mark ready',
                  OrderStatus.ready => order.orderSource == OrderSource.app
                      ? 'Mark delivered'
                      : 'Mark served',
                  OrderStatus.delivered => 'Delivered',
                  OrderStatus.cancelled => 'Cancelled',
                },
          trailingIcon: Icons.arrow_forward_outlined,
          isLoading: isAdvancing,
          isPrimary: true,
          compact: true,
          enabled: !isAdvancing,
          onPressed: onAdvance,
        ),
    ];

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(context.h(14)),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(context.h(10)),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.sync_alt_outlined,
                size: context.h(18),
                color: AppColors.primary,
              ),
              SizedBox(width: context.w(8)),
              Text(
                'Order actions',
                style: AppTextStyles.bodyLargeSemi(context)
                    .copyWith(color: colors.textPrimary),
              ),
            ],
          ),
          SizedBox(height: context.h(16)),
          if (order.status == OrderStatus.cancelled)
            SizedBox(
              key: const ValueKey('cancelled-order-status'),
              width: double.infinity,
              height: context.h(48),
              child: Center(
                child: Text(
                  order.cancellationStatusMessage,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodyLargeSemi(context)
                      .copyWith(color: AppColors.danger),
                ),
              ),
            )
          else
            _OrderStatusSteps(order: order),
          if (error != null) ...[
            SizedBox(height: context.h(10)),
            Text(
              error!,
              style:
                  AppTextStyles.body(context).copyWith(color: AppColors.danger),
            ),
          ],
          if (actions.isNotEmpty) ...[
            SizedBox(height: context.h(14)),
            LayoutBuilder(
              builder: (context, constraints) {
                final gap = context.w(8).clamp(6.0, 10.0);
                final buttonWidth =
                    ((constraints.maxWidth - gap * (actions.length - 1)) /
                            actions.length)
                        .clamp(72.0, 140.0)
                        .toDouble();
                return Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var index = 0; index < actions.length; index++) ...[
                        if (index > 0) SizedBox(width: gap),
                        SizedBox(
                          width: buttonWidth,
                          child: actions[index],
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _OrderStatusSteps extends StatelessWidget {
  const _OrderStatusSteps({required this.order});

  final OrderModel order;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    const steps = [
      OrderStatus.pending,
      OrderStatus.preparing,
      OrderStatus.ready,
      OrderStatus.delivered,
    ];
    final currentIndex = steps.indexOf(order.status);

    return Row(
      children: [
        for (var index = 0; index < steps.length; index++) ...[
          Expanded(
            child: Column(
              children: [
                Container(
                  width: context.h(28),
                  height: context.h(28),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: index <= currentIndex
                        ? AppColors.primary
                        : colors.surfaceVariant,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: index <= currentIndex
                          ? AppColors.primary
                          : colors.border,
                    ),
                  ),
                  child: index <= currentIndex
                      ? Icon(Icons.check,
                          size: context.h(14), color: AppColors.white)
                      : Text(
                          '${index + 1}',
                          style: AppTextStyles.bodySmallSemi(context).copyWith(
                            color: colors.textMuted,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
                SizedBox(height: context.h(6)),
                Text(
                  _statusLabel(steps[index], order.orderSource),
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodySmallSemi(context).copyWith(
                    color: index <= currentIndex
                        ? colors.textPrimary
                        : colors.textMuted,
                    fontWeight: index == currentIndex
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          if (index < steps.length - 1)
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: context.h(18)),
                child: Container(
                  height: 2,
                  color:
                      index < currentIndex ? AppColors.primary : colors.border,
                ),
              ),
            ),
        ],
      ],
    );
  }

  String _statusLabel(OrderStatus status, OrderSource source) {
    if (source == OrderSource.app) {
      return switch (status) {
        OrderStatus.paymentPending => 'Awaiting payment',
        OrderStatus.pending => 'Live',
        OrderStatus.preparing => 'Preparing',
        OrderStatus.ready => 'Out for delivery',
        OrderStatus.delivered => 'Delivered',
        OrderStatus.cancelled => 'Cancelled',
      };
    }

    return switch (status) {
      OrderStatus.paymentPending => 'Awaiting payment',
      OrderStatus.pending => 'Live',
      OrderStatus.preparing => 'Preparing',
      OrderStatus.ready => 'Ready',
      OrderStatus.delivered => 'Served',
      OrderStatus.cancelled => 'Cancelled',
    };
  }
}

class _KitchenNotesPanel extends StatelessWidget {
  const _KitchenNotesPanel({
    required this.title,
    required this.notes,
  });

  final String title;
  final String notes;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(context.h(14)),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(context.h(10)),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.notes_outlined,
                size: context.h(18),
                color: AppColors.primary,
              ),
              SizedBox(width: context.w(8)),
              Text(
                title,
                style: AppTextStyles.bodyLargeSemi(context)
                    .copyWith(color: colors.textPrimary),
              ),
            ],
          ),
          SizedBox(height: context.h(10)),
          Text(
            notes,
            style: AppTextStyles.body(context)
                .copyWith(color: colors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _ServiceCustomerPanel extends StatelessWidget {
  final BillSettlementData bill;

  const _ServiceCustomerPanel({required this.bill});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final customerName = bill.guestName.trim().isEmpty
        ? 'Walk-in customer'
        : bill.guestName.trim();
    final isDineIn = bill.orderType.toLowerCase().contains('dine') ||
        bill.orderType.toLowerCase().contains('eat');
    final hasTable = bill.tableNumber?.trim().isNotEmpty ?? false;
    final hasPhone = bill.phoneNumber.trim().isNotEmpty;
    final hasAddress = bill.deliveryAddress.trim().isNotEmpty;

    return Container(
        width: double.infinity,
        padding: EdgeInsets.all(context.h(14)),
        decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(context.h(8)),
            border: Border.all(color: colors.border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.receipt_long_outlined,
                size: context.h(18), color: AppColors.primary),
            SizedBox(width: context.w(8)),
            Text('Service & customer',
                style: AppTextStyles.bodyLargeSemi(context)
                    .copyWith(color: colors.textPrimary)),
          ]),
          SizedBox(height: context.h(16)),
          _serviceInfoField(context, colors, 'Order ID', bill.orderNumber),
          SizedBox(height: context.h(14)),
          _serviceInfoField(context, colors, 'Customer', customerName),
          if (hasPhone) ...[
            SizedBox(height: context.h(14)),
            _serviceInfoField(
                context, colors, 'Mobile number', bill.phoneNumber.trim()),
          ],
          if (hasAddress) ...[
            SizedBox(height: context.h(14)),
            _serviceInfoField(context, colors, 'Delivery address',
                bill.deliveryAddress.trim()),
          ],
          SizedBox(height: context.h(14)),
          _serviceInfoField(context, colors, 'Order Time',
              _formatOrderTime(bill.receiptDateTime)),
          SizedBox(height: context.h(14)),
          _serviceInfoField(context, colors, 'Service option',
              _capitalizeFirst(bill.orderType)),
          if (isDineIn) ...[
            SizedBox(height: context.h(14)),
            _serviceInfoField(
                context,
                colors,
                'Table',
                hasTable
                    ? 'Table ${bill.tableNumber!.trim()}'
                    : 'No table / counter'),
          ],
        ]));
  }

  String _capitalizeFirst(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return trimmed;
    return '${trimmed[0].toUpperCase()}${trimmed.substring(1)}';
  }

  Widget _serviceInfoField(
      BuildContext context, AppColorScheme colors, String label, String value) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label,
          style: AppTextStyles.body(context).copyWith(color: colors.textMuted)),
      SizedBox(height: context.h(6)),
      Text(value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.body(context).copyWith(
              color: colors.textPrimary, fontWeight: FontWeight.w500)),
    ]);
  }

  String _formatOrderTime(DateTime dateTime) {
    final day = dateTime.day.toString().padLeft(2, '0');
    final year = (dateTime.year % 100).toString().padLeft(2, '0');
    final hour = (dateTime.hour % 12 == 0 ? 12 : dateTime.hour % 12)
        .toString()
        .padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    final period = dateTime.hour >= 12 ? 'PM' : 'AM';
    return '$day ${_monthName(dateTime.month)} $year · $hour:$minute $period';
  }

  String _monthName(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return months[month - 1];
  }
}

// =============================================================================
// BILLING
// =============================================================================

class _BillingPanel extends StatelessWidget {
  final BillSettlementData bill;

  const _BillingPanel({required this.bill});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return Container(
        width: double.infinity,
        padding: EdgeInsets.all(context.h(14)),
        decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(context.h(10)),
            border: Border.all(color: colors.border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.calculate_outlined,
                size: context.h(18), color: AppColors.primary),
            SizedBox(width: context.w(8)),
            Text('Billing summary',
                style: AppTextStyles.bodyLargeSemi(context)
                    .copyWith(color: colors.textPrimary)),
          ]),
          SizedBox(height: context.h(14)),
          // Items list
          for (final item in bill.items) ...[
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text('${item.quantity}× ${item.name}',
                        style: AppTextStyles.body(context).copyWith(
                            color: colors.textPrimary,
                            fontWeight: FontWeight.w500)),
                    if (item.modifiers.isNotEmpty)
                      Padding(
                          padding: EdgeInsets.only(top: context.h(2)),
                          child: Text(item.modifiers.join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.bodySmallSemi(context)
                                  .copyWith(color: colors.textSecondary))),
                  ])),
              Text('₹${item.amount.toStringAsFixed(2)}',
                  style: AppTextStyles.body(context).copyWith(
                      color: colors.textPrimary, fontWeight: FontWeight.w600)),
            ]),
            SizedBox(height: context.h(10)),
          ],
          Divider(height: 1, color: colors.divider),
          SizedBox(height: context.h(10)),
          _amountRow(context, colors, 'Subtotal (${bill.items.length} items)',
              bill.subtotal),
          SizedBox(height: context.h(6)),
          _amountRow(
              context,
              colors,
              'GST (${bill.taxPercentage.toStringAsFixed(0)}%)',
              bill.taxAmount),
          if (bill.discount > 0) ...[
            SizedBox(height: context.h(6)),
            _amountRow(
              context,
              colors,
              'Discount${bill.discountLabel == null ? '' : ' (${bill.discountLabel})'}',
              -bill.discount,
            ),
          ],
          if (bill.deliveryFee > 0) ...[
            SizedBox(height: context.h(6)),
            _amountRow(context, colors, 'Delivery fee', bill.deliveryFee),
          ],
          if (bill.lateNightFee > 0) ...[
            SizedBox(height: context.h(6)),
            _amountRow(
                context, colors, 'Late Night Delivery', bill.lateNightFee),
          ],
          if (bill.longDistanceFee > 0) ...[
            SizedBox(height: context.h(6)),
            _amountRow(
                context, colors, 'Long Distance Fee', bill.longDistanceFee),
          ],
          SizedBox(height: context.h(12)),
          Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(
                  horizontal: context.w(12), vertical: context.h(12)),
              decoration: BoxDecoration(
                  color: (bill.paymentCompleted
                          ? AppColors.success
                          : AppColors.primary)
                      .withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(context.h(8))),
              child: Row(children: [
                if (bill.paymentCompleted) ...[
                  Icon(
                    Icons.check_circle,
                    color: AppColors.success,
                    size: context.h(18),
                  ),
                  SizedBox(width: context.w(8)),
                  Text(
                    'Payment completed',
                    style: AppTextStyles.bodyLargeSemi(context)
                        .copyWith(color: AppColors.success),
                  ),
                ] else
                  Text(
                    'Total due',
                    style: AppTextStyles.bodyLargeSemi(context)
                        .copyWith(color: colors.textPrimary),
                  ),
                const Spacer(),
                Text('₹${bill.total.toStringAsFixed(2)}',
                    style: AppTextStyles.bodyLargeSemi(context).copyWith(
                        color: bill.paymentCompleted
                            ? AppColors.success
                            : AppColors.primary)),
              ])),
        ]));
  }

  Widget _amountRow(BuildContext context, AppColorScheme colors, String label,
      double amount) {
    return Row(children: [
      Expanded(
          child: Text(label,
              style: AppTextStyles.body(context)
                  .copyWith(color: colors.textSecondary))),
      Text('₹${amount.toStringAsFixed(2)}',
          style:
              AppTextStyles.body(context).copyWith(color: colors.textPrimary)),
    ]);
  }
}

// =============================================================================
// RECEIPT PREVIEW
// =============================================================================

class _ReceiptPanel extends StatelessWidget {
  final BillSettlementData bill;
  final String? selectedPayment;
  final bool canPrint;
  final VoidCallback onPrint;

  const _ReceiptPanel({
    required this.bill,
    required this.selectedPayment,
    required this.canPrint,
    required this.onPrint,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return Container(
        decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(context.h(10)),
            border: Border.all(color: colors.border)),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
              padding: EdgeInsets.fromLTRB(
                  context.w(14), context.h(12), context.w(14), context.h(10)),
              child: Row(children: [
                Expanded(
                  child: Text(
                    'Receipt',
                    style: AppTextStyles.bodyLargeSemi(context)
                        .copyWith(color: colors.textPrimary),
                  ),
                ),
                IconButton(
                  tooltip: 'Print receipt',
                  onPressed: canPrint ? onPrint : null,
                  visualDensity: VisualDensity.compact,
                  color: colors.warning,
                  icon: Icon(Icons.print_outlined, size: context.h(20)),
                ),
              ])),
          Divider(height: 1, color: colors.divider),
          Expanded(
              child: SingleChildScrollView(
                  padding: EdgeInsets.all(context.w(16)),
                  child: Column(children: [
                    // Restaurant header
                    Image.asset(
                      'assets/images/logo/rdx_receipt_logo.png',
                      key: const ValueKey('receipt-logo'),
                      width: context.w(72),
                      height: context.h(40),
                      fit: BoxFit.contain,
                      color: Colors.black,
                      colorBlendMode: BlendMode.srcIn,
                    ),
                    SizedBox(height: context.h(8)),
                    Text(bill.restaurantName,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodyLargeSemi(context)
                            .copyWith(color: colors.textPrimary)),
                    SizedBox(height: context.h(4)),
                    Text(_formatFullDate(bill.receiptDateTime),
                        style: AppTextStyles.bodySmallSemi(context)
                            .copyWith(color: colors.textSecondary)),
                    SizedBox(height: context.h(14)),
                    Divider(height: 1, color: colors.border),
                    SizedBox(height: context.h(10)),
                    _receiptInfoRow(
                        context, colors, 'Order ID', bill.orderNumber),
                    if (!bill.isAppOrder)
                      _receiptInfoRow(
                          context,
                          colors,
                          'Table No.',
                          bill.tableNumber?.trim().isNotEmpty == true
                              ? bill.tableNumber!
                              : '—'),
                    if (bill.guestName.trim().isNotEmpty &&
                        bill.guestName.trim().toLowerCase() !=
                            'walk-in customer')
                      _receiptInfoRow(
                          context, colors, 'Customer Name', bill.guestName),
                    SizedBox(height: context.h(10)),
                    Divider(height: 1, color: colors.border),
                    SizedBox(height: context.h(10)),
                    Row(children: [
                      Expanded(
                          child: Text('Item',
                              style: AppTextStyles.bodySemi(context)
                                  .copyWith(color: colors.textMuted))),
                      Text('Amount',
                          style: AppTextStyles.bodySemi(context)
                              .copyWith(color: colors.textMuted)),
                    ]),
                    SizedBox(height: context.h(8)),
                    for (final item in bill.items) ...[
                      Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                                child: Text('${item.quantity}× ${item.name}',
                                    style: AppTextStyles.body(context).copyWith(
                                        color: colors.textPrimary,
                                        fontWeight: FontWeight.w600))),
                            Text('₹${item.amount.toStringAsFixed(2)}',
                                style: AppTextStyles.body(context).copyWith(
                                    color: colors.textPrimary,
                                    fontWeight: FontWeight.w600)),
                          ]),
                      if (item.modifiers.isNotEmpty)
                        Padding(
                            padding: EdgeInsets.only(
                                top: context.h(2), left: context.w(12)),
                            child: Text(item.modifiers.join(', '),
                                style: AppTextStyles.bodySmallSemi(context)
                                    .copyWith(color: colors.textSecondary))),
                      SizedBox(height: context.h(8)),
                    ],
                    Divider(height: 1, color: colors.border),
                    SizedBox(height: context.h(8)),
                    _receiptMoneyRow(
                        context, colors, 'Subtotal', bill.subtotal),
                    SizedBox(height: context.h(4)),
                    _receiptMoneyRow(
                        context,
                        colors,
                        'GST (${bill.taxPercentage.toStringAsFixed(0)}%)',
                        bill.taxAmount),
                    if (bill.discount > 0) ...[
                      SizedBox(height: context.h(4)),
                      _receiptMoneyRow(
                        context,
                        colors,
                        'Discount${bill.discountLabel == null ? '' : ' (${bill.discountLabel})'}',
                        -bill.discount,
                      ),
                    ],
                    if (bill.lateNightFee > 0) ...[
                      SizedBox(height: context.h(4)),
                      _receiptMoneyRow(context, colors, 'Late Night Delivery',
                          bill.lateNightFee),
                    ],
                    if (bill.longDistanceFee > 0) ...[
                      SizedBox(height: context.h(4)),
                      _receiptMoneyRow(context, colors, 'Long Distance Fee',
                          bill.longDistanceFee),
                    ],
                    SizedBox(height: context.h(10)),
                    Container(
                        width: double.infinity,
                        padding: EdgeInsets.symmetric(
                            horizontal: context.w(10), vertical: context.h(10)),
                        decoration: BoxDecoration(
                            color: colors.surfaceVariant,
                            borderRadius: BorderRadius.circular(context.h(8))),
                        child: Row(children: [
                          Text('Total',
                              style: AppTextStyles.bodySemi(context)
                                  .copyWith(color: colors.textPrimary)),
                          const Spacer(),
                          Text('₹${bill.total.toStringAsFixed(2)}',
                              style: AppTextStyles.bodyLargeSemi(context)
                                  .copyWith(color: colors.textPrimary)),
                        ])),
                    SizedBox(height: context.h(12)),
                    Container(
                        width: double.infinity,
                        padding: EdgeInsets.all(context.h(10)),
                        decoration: BoxDecoration(
                            color: colors.surfaceVariant,
                            borderRadius: BorderRadius.circular(context.h(8))),
                        child: Text(
                            'Payment: ${(selectedPayment ?? 'Not selected')}',
                            style: AppTextStyles.bodySemi(context)
                                .copyWith(color: colors.textPrimary))),
                    SizedBox(height: context.h(16)),
                    Text('Thank you for dining with us!',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodySemi(context)
                            .copyWith(color: colors.textPrimary)),
                    SizedBox(height: context.h(4)),
                    Text('Please visit again soon.',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodySemi(context)
                            .copyWith(color: colors.textSecondary)),
                  ]))),
        ]));
  }

  Widget _receiptInfoRow(
      BuildContext context, AppColorScheme colors, String label, String value) {
    return Row(children: [
      Expanded(
          child: Text(label,
              style: AppTextStyles.bodySemi(context)
                  .copyWith(color: colors.textSecondary))),
      Text(value,
          style: AppTextStyles.body(context).copyWith(
              color: colors.textPrimary, fontWeight: FontWeight.w600)),
    ]);
  }

  Widget _receiptMoneyRow(BuildContext context, AppColorScheme colors,
      String label, double amount) {
    return Row(children: [
      Expanded(
          child: Text(label,
              style: AppTextStyles.bodySemi(context)
                  .copyWith(color: colors.textSecondary))),
      Text('₹${amount.toStringAsFixed(2)}',
          style: AppTextStyles.body(context).copyWith(
              color: colors.textPrimary, fontWeight: FontWeight.w600)),
    ]);
  }

  String _formatFullDate(DateTime dt) {
    final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final m = dt.minute.toString().padLeft(2, '0');
    final p = dt.hour >= 12 ? 'PM' : 'AM';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}, $h:$m $p';
  }
}
