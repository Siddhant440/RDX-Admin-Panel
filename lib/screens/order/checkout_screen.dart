import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rdx_admin/screens/order/bill_settlement_screen.dart';
import 'package:rdx_admin/widgets/dialogs/rdx_notice_dialog.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/responsive_size.dart';
import '../../models/order_model.dart';
import '../../models/coupon_model.dart';
import '../../models/offer_model.dart';
import '../../providers/cart_provider.dart';
import '../../providers/checkout_draft_provider.dart';
import '../../providers/offer_provider.dart';
import '../../providers/order_providers.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/buttons/rdx_action_button.dart';
import '../../widgets/reusable_widgets/rdx_header.dart';
import '../../widgets/reusable_widgets/rdx_dropdown.dart';
import '../../widgets/reusable_widgets/rdx_text_field.dart';
import 'widgets/order_summary_widgets.dart';

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _customerName;
  late final TextEditingController _customerPhone;
  late final TextEditingController _deliveryAddress;
  late final TextEditingController _orderNotes;
  late final TextEditingController _tableNumber;

  /// Local mirror of draft.orderType so dropdown updates immediately.
  late OrderType _orderType;

  bool _hydrated = false;
  String? _selectedFreebieOfferId;

  @override
  void initState() {
    super.initState();
    final draft = ref.read(checkoutDraftProvider);
    _customerName = TextEditingController(text: draft.customerName);
    _customerPhone = TextEditingController(text: draft.customerPhone);
    _deliveryAddress = TextEditingController(text: draft.deliveryAddress);
    _orderNotes = TextEditingController(text: draft.orderNotes);
    _tableNumber = TextEditingController(text: draft.tableNumber);
    _orderType = draft.orderType;
    _hydrated = true;
    Future.microtask(() {
      if (mounted) ref.read(offerProvider).load();
    });

    _customerName.addListener(_persistName);
    _customerPhone.addListener(_persistPhone);
    _deliveryAddress.addListener(_persistAddress);
    _orderNotes.addListener(_persistNotes);
    _tableNumber.addListener(_persistTable);
  }

  void _persistName() {
    if (!_hydrated) return;
    ref.read(checkoutDraftProvider.notifier).setCustomerName(_customerName.text);
  }

  void _persistPhone() {
    if (!_hydrated) return;
    ref
        .read(checkoutDraftProvider.notifier)
        .setCustomerPhone(_customerPhone.text);
  }

  void _persistAddress() {
    if (!_hydrated) return;
    ref
        .read(checkoutDraftProvider.notifier)
        .setDeliveryAddress(_deliveryAddress.text);
  }

  void _persistNotes() {
    if (!_hydrated) return;
    ref.read(checkoutDraftProvider.notifier).setOrderNotes(_orderNotes.text);
  }

  void _persistTable() {
    if (!_hydrated) return;
    ref.read(checkoutDraftProvider.notifier).setTableNumber(_tableNumber.text);
  }

  @override
  void dispose() {
    _customerName.removeListener(_persistName);
    _customerPhone.removeListener(_persistPhone);
    _deliveryAddress.removeListener(_persistAddress);
    _orderNotes.removeListener(_persistNotes);
    _tableNumber.removeListener(_persistTable);
    _customerName.dispose();
    _customerPhone.dispose();
    _deliveryAddress.dispose();
    _orderNotes.dispose();
    _tableNumber.dispose();
    super.dispose();
  }

  // ===========================================================================
  // PLACE ORDER
  // ===========================================================================

  Future<void> _placeOrder() async {
    // Validation only — no client-side money calculation.
    // All prices, taxes and fees are computed by createStaffOrder Cloud Function.
    final cart = ref.read(cartProvider);

    if (cart.isEmpty) {
      await _showNotice('Your order is empty. Please add items first.');
      return;
    }

    if (_orderType == OrderType.dineIn) {
      final table = int.tryParse(_tableNumber.text.trim());
      if (table == null || table < 1) {
        await _showNotice('Please enter a valid table number.');
        return;
      }
    }

    if (_orderType == OrderType.delivery &&
        _deliveryAddress.text.trim().isEmpty) {
      await _showNotice('Please enter a delivery address.');
      return;
    }

    // Map cart → clean payload (no prices).
    final cleanItems = <Map<String, dynamic>>[
      for (final line in cart)
        {
          'product_id': line.menuItem.id,
          'quantity': line.quantity,
          'size': line.size,
          'notes': line.notes,
          'spice_level': line.spiceLevel,
          'add_ons': line.addOns.map((a) => a.name).toList(),
        },
    ];

    final guestName = _customerName.text.trim().isEmpty
        ? 'Walk-in Customer'
        : _customerName.text.trim();
    final phoneNumber = _customerPhone.text.trim();
    final tableNumber = _orderType == OrderType.dineIn
        ? int.parse(_tableNumber.text.trim()).toString()
        : null;
    final deliveryAddress =
        _orderType == OrderType.delivery ? _deliveryAddress.text.trim() : '';
    final orderNotes =
        _orderNotes.text.trim().isEmpty ? null : _orderNotes.text.trim();

    // Drive the Place Order button spinner via the existing controller.
    final controller = ref.read(placeOrderControllerProvider.notifier);
    final draft = ref.read(checkoutDraftProvider);
    final editingOrderId = draft.editingOrderId?.trim();
    final isEditing =
        editingOrderId != null && editingOrderId.isNotEmpty;

    try {
      final orderService = ref.read(orderServiceProvider);
      controller.state = const AsyncLoading();

      // Staff edit path only (app orders never set editingOrderId).
      if (isEditing) {
        final updated = await orderService.updateStaffOrder(
          orderId: editingOrderId,
          items: cleanItems,
          orderType: _orderType.name,
          tableNumber: tableNumber,
          customerName: guestName,
          customerPhone: phoneNumber,
          deliveryAddress: deliveryAddress,
          notes: orderNotes ?? '',
        );
        controller.state = AsyncData(updated.id);
        ref.read(cartProvider.notifier).clear();
        ref.read(checkoutDraftProvider.notifier).clear();
        if (!mounted) return;
        Navigator.of(context).pop(true); // Checkout
        Navigator.of(context).pop(true); // PlaceOrderScreen
        return;
      }

      final created = await orderService.createStaffOrder(
        items: cleanItems,
        orderType: _orderType.name, // dineIn | takeaway | delivery
        freebieOfferId: _eligibleFreebies(
          cart,
          ref.read(offerProvider).offers,
        ).any((offer) => offer.id == _selectedFreebieOfferId)
            ? _selectedFreebieOfferId
            : null,
        tableNumber: tableNumber,
        customerName: guestName,
        customerPhone: phoneNumber,
        deliveryAddress: deliveryAddress,
        notes: orderNotes,
        // paymentMethod left null → order stays unpaid until settleOrder
      );

      controller.state = AsyncData(created.id);

      if (!mounted) return;

      if (created.id.isEmpty) {
        await _showNotice('Failed to place order. Please try again.');
        return;
      }

      // Prefer server-side item prices for the bill when available.
      final billItems = <BillItemData>[
        if (created.items.isNotEmpty)
          for (final item in created.items)
            BillItemData(
              name: item.name,
              quantity: item.quantity,
              amount: item.price * item.quantity,
              modifiers: [
                if (item.size != null && item.size!.trim().isNotEmpty)
                  'Size: ${item.size}',
                if (item.spiceLevel != null &&
                    item.spiceLevel!.trim().isNotEmpty)
                  'Spice: ${item.spiceLevel}',
                ...item.addOns,
                if (item.notes != null && item.notes!.trim().isNotEmpty)
                  'Note: ${item.notes}',
              ],
            )
        else
          // Fallback to cart display if CF returned empty items (shouldn't happen).
          for (final line in cart)
            BillItemData(
              name: line.menuItem.name,
              quantity: line.quantity,
              amount: line.subtotal,
              modifiers: [
                if (line.size != null && line.size!.trim().isNotEmpty)
                  'Size: ${line.size}',
                if (line.spiceLevel != null &&
                    line.spiceLevel!.trim().isNotEmpty)
                  'Spice: ${line.spiceLevel}',
                ...line.addOns.map((a) => a.displayLabel),
                if (line.notes != null && line.notes!.trim().isNotEmpty)
                  'Note: ${line.notes}',
              ],
            ),
      ];

      // Subtotal from server item lines (authoritative).
      final serverSubtotal =
          billItems.fold<double>(0, (sum, b) => sum + b.amount);

      final feeSettings = ref.read(settingsProvider);

      // Session complete — clear cart + checkout draft together.
      ref.read(cartProvider.notifier).clear();
      ref.read(checkoutDraftProvider.notifier).clear();

      if (!mounted) return;

      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => BillSettlementScreen(
            bill: BillSettlementData(
              orderNumber: created.id,
              restaurantName: 'RDX Fast Food',
              orderType: _orderType.label,
              tableNumber: tableNumber,
              billingMode: _orderType.label,
              cashier: 'Staff',
              server: 'Staff',
              kitchenName: 'Main Kitchen',
              sequence: null,
              covers: 1,
              items: billItems,
              paymentMethod: null,
              cardLastFour: null,
              subtotal: serverSubtotal,
              // GST is always applied — never gated by orderFeesEnabled.
              taxPercentage: feeSettings.gstPercent,
              guestName: guestName,
              phoneNumber: phoneNumber,
              deliveryAddress: deliveryAddress,
              sendDigitalReceipt: false,
              invoiceReference: created.id,
              receiptDateTime: DateTime.now(),
            ),
          ),
        ),
      );
    } catch (e) {
      controller.state = AsyncError(e, StackTrace.current);
      if (!mounted) return;
      final message = e.toString().replaceFirst('Exception: ', '');
      await _showNotice(
        message.isNotEmpty
            ? message
            : 'Failed to place order. Please try again.',
      );
    }
  }

  List<OfferModel> _eligibleFreebies(
    List<CartLineItem> cart,
    List<OfferModel> offers,
  ) {
    final now = DateTime.now();
    return offers.where((offer) {
      if (!offer.isFreebie ||
          !offer.isActive ||
          offer.status != CouponStatus.active ||
          offer.audience != PromotionAudience.pos ||
          offer.qualifyingItemId == null ||
          offer.freeItemIds.isEmpty ||
          (offer.usageLimit != null &&
              offer.usageLimit! > 0 &&
              offer.usageCount >= offer.usageLimit!)) {
        return false;
      }
      if (offer.startDate != null && now.isBefore(offer.startDate!)) {
        return false;
      }
      if (offer.endDate != null && now.isAfter(offer.endDate!)) {
        return false;
      }
      final quantity = cart
          .where((line) => line.menuItem.id == offer.qualifyingItemId)
          .fold<int>(0, (sum, line) => sum + line.quantity);
      return offer.qualifyingItemQuantity > 0 &&
          quantity >= offer.qualifyingItemQuantity;
    }).toList(growable: false);
  }

  Widget _freebieClaimPanel(
    BuildContext context,
    AppColorScheme colors,
    List<OfferModel> offers,
    List<CartLineItem> cart,
  ) {
    return _panel(
      context,
      colors,
      title: 'Freebie bundles available',
      icon: Icons.card_giftcard_outlined,
      children: [
        Text(
          'Claiming a Freebie adds all of its selected gifts together.',
          style: AppTextStyles.bodySmall(context)
              .copyWith(color: colors.textSecondary),
        ),
        SizedBox(height: context.h(8)),
        for (var index = 0; index < offers.length; index++) ...[
          if (index > 0)
            Divider(
              height: context.h(16),
              color: colors.divider,
            ),
          _freebieClaimRow(context, colors, offers[index], cart),
        ],
      ],
    );
  }

  Widget _freebieClaimRow(
    BuildContext context,
    AppColorScheme colors,
    OfferModel offer,
    List<CartLineItem> cart,
  ) {
    final itemName = cart
        .firstWhere((line) => line.menuItem.id == offer.qualifyingItemId)
        .menuItem
        .name;
    final isClaimed = _selectedFreebieOfferId == offer.id;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                offer.title,
                style: AppTextStyles.bodySemi(context)
                    .copyWith(color: colors.textPrimary),
              ),
              SizedBox(height: context.h(3)),
              Text(
                'Buy ${offer.qualifyingItemQuantity} × $itemName to '
                'claim all ${offer.freeItemIds.length} gift '
                '${offer.freeItemIds.length == 1 ? 'item' : 'items'} together.',
                style: AppTextStyles.bodySmall(context)
                    .copyWith(color: colors.textMuted),
              ),
            ],
          ),
        ),
        SizedBox(width: context.w(8)),
        RdxActionButton(
          label: isClaimed ? 'Claimed' : 'Claim',
          isPrimary: isClaimed,
          onPressed: () {
            setState(() {
              _selectedFreebieOfferId = isClaimed ? null : offer.id;
            });
          },
        ),
      ],
    );
  }

  /// Same notice-dialog pattern as [CreateCouponScreen].
  Future<void> _showNotice(String message) async {
    if (!mounted) return;
    await RdxNoticeDialog.show(context, message: message);
  }

  // ===========================================================================
  // BUILD
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final cart = ref.watch(cartProvider);
    final offerState = ref.watch(offerProvider);
    final eligibleFreebies = _eligibleFreebies(cart, offerState.offers);
    final draft = ref.watch(checkoutDraftProvider);
    final isEditingOrder = draft.editingOrderId?.trim().isNotEmpty == true;
    final subtotal = ref.watch(cartTotalProvider);
    final totalItems =
        cart.fold<int>(0, (count, line) => count + line.quantity);
    final settings = ref.watch(settingsProvider);
    // Preview only — authoritative totals come from createStaffOrder CF.
    // Late-night / long-distance fees are added later on the bill screen.
    final gstPercent = settings.gstPercent;
    final tax = subtotal * (gstPercent / 100);
    final deliveryFeePreview = _orderType == OrderType.delivery
        ? (settings.freeDeliveryAbove > 0 &&
                subtotal >= settings.freeDeliveryAbove
            ? 0.0
            : settings.deliveryFee)
        : 0.0;
    final total = subtotal + tax + deliveryFeePreview;
    final placing = ref.watch(placeOrderControllerProvider).isLoading;
    final isNarrow = MediaQuery.sizeOf(context).width < 900;

    final emptyOrderMessage = Text(
      'No items in the order.',
      style: AppTextStyles.body(context).copyWith(
        color: colors.textSecondary,
      ),
    );
    final orderItems = LayoutBuilder(
      builder: (context, constraints) {
        final spacing = context.w(10);
        final maxCardWidth = context.w(280);
        final columns =
            (constraints.maxWidth / (maxCardWidth + spacing)).floor().clamp(
                  1,
                  3,
                );
        final cardWidth =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        final cards = Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final line in cart)
              SizedBox(
                width: cardWidth,
                child: OrderSummaryItemCard(line: line),
              ),
          ],
        );
        final scrollView = SingleChildScrollView(child: cards);

        if (!isNarrow) return scrollView;
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: context.h(360)),
          child: scrollView,
        );
      },
    );

    final orderSummary = OrderSummaryPanel(
      title: 'Order Summary',
      icon: Icons.receipt_long_outlined,
      itemCount: cart.length,
      expandedContent: isNarrow
          ? null
          : cart.isEmpty
              ? emptyOrderMessage
              : orderItems,
      children: [
        if (isNarrow) cart.isEmpty ? emptyOrderMessage : orderItems,
        if (!isEditingOrder && eligibleFreebies.isNotEmpty) ...[
          SizedBox(height: context.h(12)),
          _freebieClaimPanel(context, colors, eligibleFreebies, cart),
        ],
        if (!isEditingOrder && offerState.errorMessage != null) ...[
          SizedBox(height: context.h(12)),
          Text(
            'Could not load Freebies: ${offerState.errorMessage}',
            style: AppTextStyles.bodySmall(context)
                .copyWith(color: AppColors.danger),
          ),
        ],
        Divider(
          color: colors.divider,
          height: context.h(20),
        ),
        Row(
          children: [
            Expanded(
              child: Text(
                'Total items',
                style: AppTextStyles.body(context)
                    .copyWith(color: colors.textSecondary),
              ),
            ),
            Text(
              '$totalItems',
              style: AppTextStyles.body(context)
                  .copyWith(color: colors.textPrimary),
            ),
          ],
        ),
        SizedBox(height: context.h(6)),
        _summaryAmountRow(context, colors, 'Subtotal', subtotal),
        SizedBox(height: context.h(6)),
        _summaryAmountRow(
          context,
          colors,
          'GST (${gstPercent.toStringAsFixed(0)}%)',
          tax,
        ),
        if (deliveryFeePreview > 0) ...[
          SizedBox(height: context.h(6)),
          _summaryAmountRow(
            context,
            colors,
            'Delivery fee',
            deliveryFeePreview,
          ),
        ],
        SizedBox(height: context.h(10)),
        Row(
          children: [
            Text(
              'Total',
              style: AppTextStyles.bodyLargeSemi(context).copyWith(
                color: colors.textPrimary,
              ),
            ),
            const Spacer(),
            Text(
              '₹${total.toStringAsFixed(2)}',
              style: AppTextStyles.bodyLargeSemi(context).copyWith(
                color: AppColors.primary,
              ),
            ),
          ],
        ),
      ],
    );

    final detailPanels = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _panel(
          context,
          colors,
          title: 'Customer Details',
          icon: Icons.person_outline_rounded,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final stack = constraints.maxWidth < 400;
                final nameField = RdxTextField(
                  controller: _customerName,
                  maxLength: 20,
                  label: 'Customer Name',
                  hint: 'Enter customer name',
                );
                final phoneField = RdxTextField(
                  controller: _customerPhone,
                  maxLength: 10,
                  label: 'Phone Number',
                  hint: 'Enter phone number',
                  keyboardType: TextInputType.phone,
                );
                if (stack) {
                  return Column(
                    children: [
                      nameField,
                      SizedBox(height: context.h(14)),
                      phoneField,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: nameField),
                    SizedBox(width: context.w(14)),
                    Expanded(child: phoneField),
                  ],
                );
              },
            ),
          ],
        ),
        SizedBox(height: context.h(16)),
        _panel(
          context,
          colors,
          title: 'Order Type',
          icon: Icons.room_service_outlined,
          children: [
            RdxDropdown<OrderType>(
              label: 'Order Type *',
              value: _orderType,
              items: OrderType.values,
              labelBuilder: (type) => type.label,
              hint: 'Select order type',
              onChanged: (value) {
                if (value == null) return;
                setState(() {
                  _orderType = value;
                  if (value != OrderType.dineIn) {
                    _tableNumber.clear();
                  }
                  if (value != OrderType.delivery) {
                    _deliveryAddress.clear();
                  }
                });
                ref.read(checkoutDraftProvider.notifier).setOrderType(value);
              },
            ),
            if (_orderType == OrderType.dineIn) ...[
              SizedBox(height: context.h(14)),
              RdxTextField(
                controller: _tableNumber,
                label: 'Table Number *',
                hint: 'Enter table number',
                maxLength: 3,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              ),
            ],
            if (_orderType == OrderType.delivery) ...[
              SizedBox(height: context.h(14)),
              RdxTextField(
                controller: _deliveryAddress,
                maxLength: 200,
                label: 'Delivery Address *',
                hint: 'Enter delivery address',
                maxLines: 3,
              ),
            ],
          ],
        ),
        SizedBox(height: context.h(16)),
        _panel(
          context,
          colors,
          title: 'Order Notes',
          icon: Icons.sticky_note_2_outlined,
          children: [
            RdxTextField(
              controller: _orderNotes,
              maxLength: 40,
              label: 'Kitchen Notes',
              hint: 'Write any special instructions for your order',
              maxLines: 3,
            ),
          ],
        ),
      ],
    );

    return Scaffold(
      backgroundColor: colors.background,
      body: Column(
        children: [
          const RdxHeader(
            title: 'Checkout',
            showBackButton: true,
          ),
          Expanded(
            child: Form(
              key: _formKey,
              child: isNarrow
                  ? SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        context.w(20),
                        context.h(16),
                        context.w(20),
                        context.h(28),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          orderSummary,
                          SizedBox(height: context.h(16)),
                          detailPanels,
                        ],
                      ),
                    )
                  : Padding(
                      padding: EdgeInsets.fromLTRB(
                        context.w(20),
                        context.h(16),
                        context.w(20),
                        context.h(24),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: SingleChildScrollView(
                              padding: EdgeInsets.only(right: context.w(20)),
                              child: detailPanels,
                            ),
                          ),
                          VerticalDivider(
                            width: context.w(1),
                            thickness: context.h(1),
                            color: colors.border,
                          ),
                          SizedBox(width: context.w(20)),
                          SizedBox(
                            width: context.w(360).clamp(320.0, 400.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(child: orderSummary),
                                SizedBox(height: context.h(16)),
                                _actionButtons(
                                  context,
                                  cart.isNotEmpty,
                                  placing,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
          if (isNarrow)
            SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  context.w(20),
                  context.h(10),
                  context.w(20),
                  context.h(14),
                ),
                child: _actionButtons(context, cart.isNotEmpty, placing),
              ),
            ),
        ],
      ),
    );
  }

  Widget _actionButtons(BuildContext context, bool hasItems, bool placing) {
    return Row(
      children: [
        Expanded(
          child: RdxActionButton.discard(
            enabled: !placing,
            onPressed: () => Navigator.pop(context),
          ),
        ),
        SizedBox(width: context.w(10)),
        Expanded(
          child: RdxActionButton.save(
            isLoading: placing,
            enabled: hasItems,
            onPressed: _placeOrder,
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // SUMMARY AMOUNTS
  // ===========================================================================

  Widget _summaryAmountRow(
    BuildContext context,
    AppColorScheme colors,
    String label,
    double amount,
  ) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: AppTextStyles.body(context).copyWith(
              color: colors.textSecondary,
            ),
          ),
        ),
        Text(
          '₹${amount.toStringAsFixed(2)}',
          style: AppTextStyles.body(context).copyWith(
            color: colors.textPrimary,
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // PANEL
  // ===========================================================================

  Widget _panel(
    BuildContext context,
    AppColorScheme colors, {
    required String title,
    required IconData icon,
    required List<Widget> children,
    Widget? headerTrailing,
    Widget? expandedContent,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(context.h(14)),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(context.h(8)),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: context.h(18), color: AppColors.primary),
              SizedBox(width: context.w(8)),
              Expanded(
                child: Text(
                  title,
                  style: AppTextStyles.bodyLargeSemi(context).copyWith(
                    color: colors.textPrimary,
                  ),
                ),
              ),
              if (headerTrailing != null) headerTrailing,
            ],
          ),
          SizedBox(height: context.h(16)),
          if (expandedContent != null) Expanded(child: expandedContent),
          ...children,
        ],
      ),
    );
  }
}
