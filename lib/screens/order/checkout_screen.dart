import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rdx_admin/screens/order/bill_settlement_screen.dart';
import 'package:rdx_admin/widgets/dialogs/rdx_notice_dialog.dart';
import '../../core/errors/error_handler.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/responsive_size.dart';
import '../../models/order_model.dart';
import '../../models/coupon_model.dart';
import '../../models/offer_model.dart';
import '../../providers/cart_provider.dart';
import '../../providers/checkout_draft_provider.dart';
import '../../providers/coupon_provider.dart';
import '../../providers/menu_provider.dart';
import '../../providers/offer_provider.dart';
import '../../providers/order_providers.dart';
import '../../providers/settings_provider.dart';
import '../../services/pos_promotion_rules.dart';
import '../../services/razorpay_checkout_result.dart';
import '../../services/razorpay_payment_service.dart';
import '../../widgets/buttons/rdx_action_button.dart';
import '../../widgets/reusable_widgets/rdx_header.dart';
import '../../widgets/reusable_widgets/rdx_dropdown.dart';
import '../../widgets/reusable_widgets/rdx_text_field.dart';
import 'widgets/payment_method_selector.dart';
import 'widgets/order_summary_widgets.dart';

enum _CheckoutPaymentChoice { cash, razorpay, payLater }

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
  late final TextEditingController _couponCode;

  /// Local mirror of draft.orderType so dropdown updates immediately.
  late OrderType _orderType;

  bool _hydrated = false;
  _CheckoutPaymentChoice? _paymentChoice;
  String? _selectedFreebieOfferId;
  String? _appliedCouponCode;
  String? _selectedDiscountOfferId;
  String? _promotionMessage;
  bool _showAllPromotions = false;

  @override
  void initState() {
    super.initState();
    final draft = ref.read(checkoutDraftProvider);
    _customerName = TextEditingController(text: draft.customerName);
    _customerPhone = TextEditingController(text: draft.customerPhone);
    _deliveryAddress = TextEditingController(text: draft.deliveryAddress);
    _orderNotes = TextEditingController(text: draft.orderNotes);
    _tableNumber = TextEditingController(text: draft.tableNumber);
    _couponCode = TextEditingController();
    _orderType = draft.orderType;
    _hydrated = true;
    Future.microtask(() {
      if (!mounted) return;
      ref.read(offerProvider).load();
      ref.read(couponProvider).load();
    });

    _customerName.addListener(_persistName);
    _customerPhone.addListener(_persistPhone);
    _deliveryAddress.addListener(_persistAddress);
    _orderNotes.addListener(_persistNotes);
    _tableNumber.addListener(_persistTable);
  }

  void _persistName() {
    if (!_hydrated) return;
    ref
        .read(checkoutDraftProvider.notifier)
        .setCustomerName(_customerName.text);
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
    _couponCode.dispose();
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

    if (_appliedCouponCode != null && _currentlyAppliedCoupon(cart) == null) {
      return;
    }
    if (_selectedDiscountOfferId != null &&
        _currentlyAppliedDiscountOffer(cart) == null) {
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
    final isEditing = editingOrderId != null && editingOrderId.isNotEmpty;

    try {
      final orderService = ref.read(orderServiceProvider);
      controller.beginSubmission();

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
        controller.completeSubmission(updated.id);
        ref.read(cartProvider.notifier).clear();
        ref.read(checkoutDraftProvider.notifier).clear();
        if (!mounted) return;
        Navigator.of(context).pop(true); // Checkout
        Navigator.of(context).pop(true); // PlaceOrderScreen
        return;
      }

      final couponCode = _currentlyAppliedCoupon(cart)?.code;
      final offerId = _currentlyAppliedDiscountOffer(cart)?.id;
      final freebieOfferId = _availableFreebies(
        ref.read(offerProvider).offers,
      ).any((offer) =>
              offer.id == _selectedFreebieOfferId &&
              _canClaimFreebie(offer, cart))
          ? _selectedFreebieOfferId
          : null;
      final paymentChoice = _paymentChoice;
      if (paymentChoice == null) {
        await _showNotice('Select Cash, UPI / Card, or Pay Later.');
        return;
      }

      late final OrderModel created;
      if (paymentChoice == _CheckoutPaymentChoice.razorpay) {
        created =
            await ref.read(razorpayPaymentServiceProvider).payForStaffOrder(
                  items: cleanItems,
                  orderType: _orderType.name,
                  couponCode: couponCode,
                  offerId: offerId,
                  freebieOfferId: freebieOfferId,
                  tableNumber: tableNumber,
                  customerName: guestName,
                  customerPhone: phoneNumber,
                  deliveryAddress: deliveryAddress,
                  notes: orderNotes,
                );
      } else {
        created = await orderService.createStaffOrder(
          items: cleanItems,
          orderType: _orderType.name,
          couponCode: couponCode,
          offerId: offerId,
          freebieOfferId: freebieOfferId,
          tableNumber: tableNumber,
          customerName: guestName,
          customerPhone: phoneNumber,
          deliveryAddress: deliveryAddress,
          notes: orderNotes,
          paymentMethod:
              paymentChoice == _CheckoutPaymentChoice.cash ? 'cash' : null,
        );
      }

      controller.completeSubmission(created.id);

      if (!mounted) return;

      if (created.id.isEmpty) {
        return;
      }

      if (paymentChoice == _CheckoutPaymentChoice.payLater) {
        ref.read(cartProvider.notifier).clear();
        ref.read(checkoutDraftProvider.notifier).clear();
        if (!mounted) return;
        Navigator.of(context).pop(true);
        Navigator.of(context).pop(true);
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
              paymentMethod: switch (created.paymentMethod) {
                PaymentMethod.cash => 'Cash',
                PaymentMethod.online => 'UPI / Card',
                _ => null,
              },
              cardLastFour: null,
              subtotal: serverSubtotal,
              // GST is always applied — never gated by orderFeesEnabled.
              taxPercentage: created.gstPercent,
              deliveryFee: created.deliveryFee,
              totalAmount: created.total,
              paymentCompleted: created.isPaid,
              lateNightFee: created.lateNightFee,
              longDistanceFee: created.longDistanceFee,
              discount: created.couponDiscount,
              discountLabel: _appliedCouponCode ??
                  _selectedDiscountOffer(
                    ref.read(offerProvider).offers,
                  )?.title,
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
    } on RazorpayPaymentCancelledException {
      controller.reset();
    } catch (error, stackTrace) {
      final mappedError = ErrorHandler.handle(
        error,
        stackTrace: stackTrace,
        context: 'CheckoutScreen',
        operation: 'placeOrder',
      );
      controller.failSubmission(mappedError, stackTrace);
      await _showNotice(
        mappedError.message,
        title: 'Unable to place order',
      );
    }
  }

  List<OfferModel> _availableFreebies(List<OfferModel> offers) {
    final now = DateTime.now();
    return offers.where((offer) {
      if (!offer.isFreebie ||
          !offer.isActive ||
          offer.status != CouponStatus.active ||
          offer.audience != PromotionAudience.pos ||
          offer.effectiveQualifyingItemIds.isEmpty ||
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
      return offer.effectiveQualifyingItemIds.isNotEmpty &&
          offer.qualifyingItemQuantity > 0;
    }).toList(growable: false);
  }

  int _criteriaQuantity(OfferModel offer, List<CartLineItem> cart) {
    final itemIds = offer.effectiveQualifyingItemIds;
    final itemSizes = offer.qualifyingItemSizes;
    final hasAlignedSizes = itemSizes.length == itemIds.length;
    return cart.fold<int>(0, (total, line) {
      final index = itemIds.indexOf(line.menuItem.id);
      if (index < 0) return total;
      if (hasAlignedSizes) {
        final requiredSize = itemSizes[index]?.trim();
        final selectedSize = line.size?.trim();
        if (requiredSize != selectedSize) return total;
      }
      return total + line.quantity;
    });
  }

  bool _canClaimFreebie(OfferModel offer, List<CartLineItem> cart) {
    if (offer.effectiveQualifyingItemIds.isEmpty) return false;
    final quantity = _criteriaQuantity(offer, cart);
    final subtotal =
        cart.fold<double>(0, (total, line) => total + line.subtotal);
    return quantity >= offer.qualifyingItemQuantity &&
        (offer.minOrderValue == null || subtotal >= offer.minOrderValue!);
  }

  OfferModel? _selectedDiscountOffer(List<OfferModel> offers) {
    final id = _selectedDiscountOfferId;
    if (id == null) return null;
    for (final offer in offers) {
      if (offer.id == id) return offer;
    }
    return null;
  }

  CouponModel? _currentlyAppliedCoupon(List<CartLineItem> cart) {
    final code = _appliedCouponCode;
    if (code == null) return null;
    for (final coupon in ref.read(couponProvider).coupons) {
      if (coupon.code == code &&
          coupon.audience == PromotionAudience.pos &&
          PosPromotionRules.couponBlockReason(coupon, cart) == null) {
        return coupon;
      }
    }
    return null;
  }

  OfferModel? _currentlyAppliedDiscountOffer(List<CartLineItem> cart) {
    final offer = _selectedDiscountOffer(ref.read(offerProvider).offers);
    if (offer == null ||
        offer.audience != PromotionAudience.pos ||
        PosPromotionRules.offerBlockReason(offer, cart) != null) {
      return null;
    }
    return offer;
  }

  Future<void> _applyCouponCode() async {
    final code = _couponCode.text.trim().toUpperCase();
    if (code.isEmpty) {
      setState(() => _promotionMessage = 'Enter a coupon code.');
      return;
    }
    final coupons = ref.read(couponProvider).coupons;
    CouponModel? coupon;
    for (final candidate in coupons) {
      if (candidate.code == code) {
        coupon = candidate;
        break;
      }
    }
    if (coupon == null || coupon.audience != PromotionAudience.pos) {
      setState(() {
        _appliedCouponCode = null;
        _promotionMessage = 'No Live Coupon matches that code.';
      });
      return;
    }
    final reason = PosPromotionRules.couponBlockReason(
      coupon,
      ref.read(cartProvider),
    );
    if (reason != null) {
      setState(() {
        _appliedCouponCode = null;
        _promotionMessage = reason;
      });
      return;
    }
    setState(() {
      _appliedCouponCode = coupon!.code;
      _selectedDiscountOfferId = null;
      _promotionMessage = null;
    });
  }

  Widget _promotionsPanel(
    BuildContext context,
    AppColorScheme colors,
    List<CartLineItem> cart,
    List<CouponModel> coupons,
    List<OfferModel> offers,
    List<OfferModel> freebies,
    bool isLoading,
  ) {
    final usableCoupons = coupons.where((coupon) {
      return coupon.audience == PromotionAudience.pos &&
          PosPromotionRules.isCurrentlyUsable(
            isActive: coupon.isActive,
            status: coupon.status,
            usageLimit: coupon.usageLimit,
            usageCount: coupon.usageCount,
            startDate: coupon.startDate,
            endDate: coupon.endDate,
          );
    }).toList();
    final usableOffers = offers.where((offer) {
      return !offer.isFreebie &&
          offer.audience == PromotionAudience.pos &&
          PosPromotionRules.isCurrentlyUsable(
            isActive: offer.isActive,
            status: offer.status,
            usageLimit: offer.usageLimit,
            usageCount: offer.usageCount,
            startDate: offer.startDate,
            endDate: offer.endDate,
          );
    }).toList();

    final progressLines = _promotionProgressLines(
      cart,
      usableCoupons,
      usableOffers,
      freebies,
    );
    final promotionRows = <Widget>[
      for (final coupon in usableCoupons)
        _couponPromotionRow(context, colors, coupon, cart),
      for (final offer in usableOffers)
        _offerPromotionRow(context, colors, offer, cart),
      for (final offer in freebies)
        _freebieClaimRow(context, colors, offer, cart),
    ];
    final hasCouponLoadError = ref.watch(
      couponProvider.select((provider) => provider.errorMessage != null),
    );
    final hasOfferLoadError = ref.watch(
      offerProvider.select((provider) => provider.errorMessage != null),
    );
    final hasPromotionLoadError = hasCouponLoadError || hasOfferLoadError;
    final showPromotionList = promotionRows.isNotEmpty;

    return _panel(
      context,
      colors,
      title: 'Apply Coupons & Offers',
      icon: Icons.local_offer_outlined,
      children: [
        Text(
          'Coupon code',
          style: AppTextStyles.body(context).copyWith(color: colors.textMuted),
        ),
        SizedBox(height: context.h(6).clamp(4.0, 6.0)),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: RdxTextField(
                controller: _couponCode,
                textCapitalization: TextCapitalization.characters,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9_-]')),
                  _UpperCaseTextFormatter(),
                ],
                hint: 'Enter code',
                onSubmitted: (_) => _applyCouponCode(),
              ),
            ),
            SizedBox(width: context.w(8)),
            RdxActionButton(
              label: 'Apply',
              isPrimary: true,
              onPressed: _applyCouponCode,
            ),
          ],
        ),
        SizedBox(height: context.h(8)),
        if (progressLines.isEmpty)
          Text(
            isLoading
                ? 'Loading Live POS promotions…'
                : 'No active POS promotions are available currently.',
            style: AppTextStyles.bodySmall(context)
                .copyWith(color: colors.textSecondary),
          )
        else ...[
          SizedBox(height: context.h(4)),
          Text(
            progressLines.first +
                (progressLines.length > 1
                    ? '  + ${progressLines.length - 1} more'
                    : ''),
            style: AppTextStyles.bodySmallSemi(context).copyWith(
              color: progressLines.first.startsWith('Eligible')
                  ? AppColors.success
                  : colors.textSecondary,
            ),
          ),
        ],
        if (_promotionMessage != null) ...[
          SizedBox(height: context.h(6)),
          Text(
            _promotionMessage!,
            style: AppTextStyles.bodySmall(context)
                .copyWith(color: AppColors.danger),
          ),
        ],
        if (hasPromotionLoadError) ...[
          SizedBox(height: context.h(6)),
          Text(
            'Some promotions could not be loaded. Please retry checkout.',
            style: AppTextStyles.bodySmall(context)
                .copyWith(color: AppColors.danger),
          ),
        ],
        if (showPromotionList) ...[
          SizedBox(height: context.h(8)),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () {
                setState(() => _showAllPromotions = !_showAllPromotions);
              },
              icon: Icon(
                _showAllPromotions
                    ? Icons.expand_less_rounded
                    : Icons.expand_more_rounded,
              ),
              label: Text(
                _showAllPromotions
                    ? 'Hide POS promotions'
                    : 'See all POS offers, coupons & freebies',
              ),
            ),
          ),
        ],
        if (showPromotionList && _showAllPromotions) ...[
          // SizedBox(height: context.h(6)),
          // Text(
          //   'Apply one coupon or discount offer per order. Freebies can be claimed separately.',
          //   style: AppTextStyles.bodySmall(context)
          //       .copyWith(color: colors.textSecondary),
          // ),
          if (isLoading) ...[
            SizedBox(height: context.h(10)),
            Text(
              'Loading Live POS promotions…',
              style: AppTextStyles.bodySmall(context)
                  .copyWith(color: colors.textMuted),
            ),
          ],
          SizedBox(height: context.h(4)),
          if (promotionRows.isEmpty && !isLoading && !hasPromotionLoadError)
            _noPromotionsText(context, colors, 'No active POS promotions.')
          else if (promotionRows.isNotEmpty)
            ...promotionRows,
        ],
      ],
    );
  }

  List<String> _promotionProgressLines(
    List<CartLineItem> cart,
    List<CouponModel> coupons,
    List<OfferModel> offers,
    List<OfferModel> freebies,
  ) {
    final couponLines = <String>[];
    final offerLines = <String>[];
    final freebieLines = <String>[];
    final appliedCoupon = _currentlyAppliedCoupon(cart);
    if (appliedCoupon != null) {
      final discount =
          PosPromotionRules.calculateCouponDiscount(appliedCoupon, cart);
      couponLines.add(
        'Eligible — ${appliedCoupon.code} applied; save ₹${discount.toStringAsFixed(2)}.',
      );
    }

    final appliedOffer = _currentlyAppliedDiscountOffer(cart);
    if (appliedOffer != null) {
      final discount =
          PosPromotionRules.calculateOfferDiscount(appliedOffer, cart);
      offerLines.add(
        'Eligible — ${appliedOffer.title} applied; save ₹${discount.toStringAsFixed(2)}.',
      );
    }

    for (final coupon in coupons) {
      if (coupon.code == _appliedCouponCode) continue;
      final reason = PosPromotionRules.couponBlockReason(coupon, cart);
      if (reason == null) {
        final discount =
            PosPromotionRules.calculateCouponDiscount(coupon, cart);
        couponLines.add(
          'Eligible for coupon ${coupon.code} — save ₹${discount.toStringAsFixed(2)}.',
        );
      } else if (reason.startsWith('Add ₹')) {
        couponLines.add('$reason to use coupon ${coupon.code}.');
      } else if (reason.startsWith('Add matching')) {
        couponLines.add('Add matching items to use coupon ${coupon.code}.');
      }
    }

    for (final offer in offers) {
      if (offer.id == _selectedDiscountOfferId) continue;
      final reason = PosPromotionRules.offerBlockReason(offer, cart);
      if (reason == null) {
        final discount = PosPromotionRules.calculateOfferDiscount(offer, cart);
        offerLines.add(
          'Eligible for ${offer.title} — save ₹${discount.toStringAsFixed(2)}.',
        );
      } else if (reason.startsWith('Add ₹')) {
        offerLines.add('$reason to unlock ${offer.title}.');
      } else if (reason.startsWith('Add matching')) {
        offerLines.add('Add matching items to unlock ${offer.title}.');
      }
    }

    for (final offer in freebies) {
      final quantity = _criteriaQuantity(offer, cart);
      final missingQuantity =
          (offer.qualifyingItemQuantity - quantity).clamp(0, 999);
      final subtotal =
          cart.fold<double>(0, (total, line) => total + line.subtotal);
      final missingOrderValue = offer.minOrderValue == null
          ? 0.0
          : (offer.minOrderValue! - subtotal).clamp(0.0, double.infinity);
      if (missingQuantity == 0 && missingOrderValue == 0) {
        final isClaimed = offer.id == _selectedFreebieOfferId;
        freebieLines.add(isClaimed
            ? 'Eligible — Freebie ${offer.title} claimed; gifts added to the order.'
            : 'Eligible for Freebie ${offer.title} — claim it to add the gifts.');
      } else {
        final requirements = [
          if (missingQuantity > 0)
            '$missingQuantity more qualifying ${missingQuantity == 1 ? 'item' : 'items'}',
          if (missingOrderValue > 0)
            '₹${missingOrderValue.toStringAsFixed(0)} more to the order',
        ];
        freebieLines
            .add('Add ${requirements.join(' and ')} to unlock ${offer.title}.');
      }
    }
    return [...couponLines, ...offerLines, ...freebieLines];
  }

  Widget _couponPromotionRow(
    BuildContext context,
    AppColorScheme colors,
    CouponModel coupon,
    List<CartLineItem> cart,
  ) {
    final reason = PosPromotionRules.couponBlockReason(coupon, cart);
    final isApplied = _appliedCouponCode == coupon.code;
    final eligibleSubtotal =
        PosPromotionRules.couponEligibleSubtotal(coupon, cart);
    final discount = reason == null
        ? PosPromotionRules.calculateCouponDiscount(coupon, cart)
        : 0.0;
    final discountLabel = coupon.discountType == DiscountType.percentage
        ? '${coupon.discountValue.toStringAsFixed(0)}% off'
        : '₹${coupon.discountValue.toStringAsFixed(0)} off';
    final subtitle = [
      discountLabel,
      if (coupon.description.trim().isNotEmpty) coupon.description.trim(),
    ].join(' · ');
    final detail = [
      _couponCriteria(coupon),
      reason ??
          'Eligible items: ₹${eligibleSubtotal.toStringAsFixed(2)} · Save ₹${discount.toStringAsFixed(2)}',
    ].where((part) => part.isNotEmpty).join(' · ');
    return _promotionRow(
      context,
      colors,
      promotionKey: 'coupon:${coupon.code}',
      title: 'Use Code ${coupon.code}',
      subtitle: subtitle,
      detail: detail,
      isUnavailable: reason != null,
      isApplied: isApplied,
      onPressed: reason != null && !isApplied
          ? null
          : () {
              setState(() {
                if (isApplied) {
                  _appliedCouponCode = null;
                  _promotionMessage = null;
                  _couponCode.clear();
                } else {
                  _appliedCouponCode = coupon.code;
                  _selectedDiscountOfferId = null;
                  _couponCode.text = coupon.code;
                  _promotionMessage = null;
                }
              });
            },
    );
  }

  Widget _offerPromotionRow(
    BuildContext context,
    AppColorScheme colors,
    OfferModel offer,
    List<CartLineItem> cart,
  ) {
    final reason = PosPromotionRules.offerBlockReason(offer, cart);
    final isApplied = _selectedDiscountOfferId == offer.id;
    final eligibleSubtotal = PosPromotionRules.offerEligibleSubtotal(
      offer,
      cart,
    );
    final discount = reason == null
        ? PosPromotionRules.calculateOfferDiscount(offer, cart)
        : 0.0;
    final subtitle = [
      offer.discountLabel,
      if (offer.description.trim().isNotEmpty) offer.description.trim(),
    ].join(' · ');
    final detail = [
      _offerCriteria(offer),
      reason ??
          'Eligible items: ₹${eligibleSubtotal.toStringAsFixed(2)} · Save ₹${discount.toStringAsFixed(2)}',
    ].where((part) => part.isNotEmpty).join(' · ');
    return _promotionRow(
      context,
      colors,
      promotionKey: 'offer:${offer.id}',
      title: offer.title,
      subtitle: subtitle,
      detail: detail,
      isUnavailable: reason != null,
      isApplied: isApplied,
      onPressed: reason != null && !isApplied
          ? null
          : () {
              setState(() {
                if (isApplied) {
                  _selectedDiscountOfferId = null;
                  _promotionMessage = null;
                } else {
                  _selectedDiscountOfferId = offer.id;
                  _appliedCouponCode = null;
                  _couponCode.clear();
                  _promotionMessage = null;
                }
              });
            },
    );
  }

  String _couponCriteria(CouponModel coupon) {
    final scope = _promotionScope(
      categories: coupon.applicableCategories,
      subcategories: [
        ...coupon.applicableSubCategories,
        if (coupon.applicableSubCategoryId?.trim().isNotEmpty ?? false)
          coupon.applicableSubCategoryId!.trim(),
      ],
      itemIds: coupon.applicableItemIds,
      itemId: coupon.applicableItemId,
    );
    return [
      if (scope != null) scope,
      if (coupon.minOrderValue != null)
        'Minimum eligible spend ₹${coupon.minOrderValue!.toStringAsFixed(0)}',
      if (coupon.maxDiscount != null)
        'Maximum saving ₹${coupon.maxDiscount!.toStringAsFixed(0)}',
    ].join(' · ');
  }

  String _offerCriteria(OfferModel offer) {
    final scope = _promotionScope(
      categories: offer.applicableCategories,
      subcategories: [
        ...offer.applicableSubCategories,
        if (offer.applicableSubCategoryId?.trim().isNotEmpty ?? false)
          offer.applicableSubCategoryId!.trim(),
      ],
      itemIds: offer.applicableItemIds,
      itemId: offer.applicableItemId,
    );
    return [
      if (scope != null) scope,
      if (offer.minOrderValue != null)
        'Minimum eligible spend ₹${offer.minOrderValue!.toStringAsFixed(0)}',
      if (offer.maxOrderValue != null)
        'Discount applies up to ₹${offer.maxOrderValue!.toStringAsFixed(0)} spend',
      if (offer.maxDiscount != null)
        'Maximum saving ₹${offer.maxDiscount!.toStringAsFixed(0)}',
    ].join(' · ');
  }

  String? _promotionScope({
    List<String> categories = const [],
    List<String> subcategories = const [],
    List<String> itemIds = const [],
    String? itemId,
  }) {
    final menuItems = ref.read(menuProvider).items;
    final scopes = <String>[];

    for (final category in categories) {
      var label = category;
      for (final item in menuItems) {
        if (item.primaryCategoryId == category ||
            item.category.toLowerCase() == category.toLowerCase()) {
          label = item.category;
          break;
        }
      }
      if (!scopes.contains(label)) scopes.add(label);
    }

    for (final subcategory in subcategories) {
      var label = subcategory;
      for (final item in menuItems) {
        if (item.subCategoryId == subcategory ||
            item.subCategory.toLowerCase() == subcategory.toLowerCase()) {
          label = item.subCategory;
          break;
        }
      }
      if (!scopes.contains(label)) scopes.add(label);
    }

    final normalizedItemIds = {
      ...itemIds.map((id) => id.trim()).where((id) => id.isNotEmpty),
      if (itemId?.trim().isNotEmpty ?? false) itemId!.trim(),
    };
    for (final normalizedItemId in normalizedItemIds) {
      var label = 'selected menu item';
      for (final item in menuItems) {
        if (item.id == normalizedItemId) {
          label = item.name;
          break;
        }
      }
      if (!scopes.contains(label)) scopes.add(label);
    }

    return scopes.isEmpty ? null : 'Applies to ${scopes.join(', ')}';
  }

  Widget _promotionRow(
    BuildContext context,
    AppColorScheme colors, {
    required String promotionKey,
    required String title,
    required String subtitle,
    required String detail,
    required bool isUnavailable,
    required bool isApplied,
    required VoidCallback? onPressed,
  }) {
    final icon = switch (promotionKey.split(':').first) {
      'coupon' => Icons.local_offer_outlined,
      'offer' => Icons.sell_outlined,
      _ => Icons.card_giftcard_outlined,
    };
    return Padding(
      padding: EdgeInsets.only(top: context.h(8)),
      child: Container(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(context.h(12)),
          border: Border.all(color: colors.border),
        ),
        child: Padding(
          padding: EdgeInsets.all(context.h(12)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: context.h(36),
                    height: context.h(36),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(context.h(10)),
                    ),
                    child: Icon(
                      icon,
                      size: context.h(19),
                      color: AppColors.primary,
                    ),
                  ),
                  SizedBox(width: context.w(10)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: context.w(6),
                          runSpacing: context.h(4),
                          children: [
                            if (isApplied)
                              _promotionTag(context, 'APPLIED', isStatus: true),
                          ],
                        ),
                        SizedBox(height: context.h(5)),
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.bodySemi(context)
                              .copyWith(color: colors.textPrimary),
                        ),
                        if (subtitle.isNotEmpty) ...[
                          SizedBox(height: context.h(2)),
                          Text(
                            subtitle,
                            style: AppTextStyles.bodySmall(context)
                                .copyWith(color: colors.textSecondary),
                          ),
                        ],
                      ],
                    ),
                  ),
                  SizedBox(width: context.w(8)),
                  RdxActionButton(
                    label: isApplied ? 'Remove' : 'Apply',
                    onPressed: onPressed,
                    isPrimary: !isApplied,
                    compact: true,
                    height: context.h(34),
                    minWidth: context.w(76),
                  ),
                ],
              ),
              if (detail.isNotEmpty) ...[
                SizedBox(height: context.h(10)),
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(
                    horizontal: context.w(10),
                    vertical: context.h(8),
                  ),
                  decoration: BoxDecoration(
                    color: colors.background,
                    borderRadius: BorderRadius.circular(context.h(8)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        isUnavailable
                            ? Icons.info_outline_rounded
                            : Icons.check_circle_outline_rounded,
                        size: context.h(16),
                        color: isUnavailable
                            ? AppColors.warning
                            : AppColors.success,
                      ),
                      SizedBox(width: context.w(6)),
                      Expanded(
                        child: Text(
                          detail,
                          style: AppTextStyles.bodySmall(context).copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _promotionTag(
    BuildContext context,
    String label, {
    bool isStatus = false,
  }) {
    final color = isStatus ? AppColors.success : AppColors.primary;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: context.w(7),
        vertical: context.h(2),
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(context.h(20)),
      ),
      child: Text(
        label,
        style: AppTextStyles.bodySmallSemi(context).copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _noPromotionsText(
    BuildContext context,
    AppColorScheme colors,
    String message,
  ) {
    return Padding(
      padding: EdgeInsets.only(top: context.h(6)),
      child: Text(
        message,
        style:
            AppTextStyles.bodySmall(context).copyWith(color: colors.textMuted),
      ),
    );
  }

  Widget _freebieClaimRow(
    BuildContext context,
    AppColorScheme colors,
    OfferModel offer,
    List<CartLineItem> cart,
  ) {
    final itemIds = offer.effectiveQualifyingItemIds;
    final catalogItems = ref.read(menuProvider).items;
    final itemNames = itemIds
        .asMap()
        .entries
        .map((entry) {
          final matches =
              catalogItems.where((item) => item.id == entry.value).toList();
          final item = matches.isEmpty ? null : matches.first;
          final name = item?.name.trim() ?? '';
          final size = entry.key < offer.qualifyingItemSizes.length
              ? offer.qualifyingItemSizes[entry.key]?.trim()
              : null;
          return name.isEmpty
              ? ''
              : size == null || size.isEmpty
                  ? name
                  : '$name ($size)';
        })
        .where((name) => name.isNotEmpty)
        .toList(growable: false);
    final itemName =
        itemNames.isEmpty ? 'qualifying item' : itemNames.join(' or ');
    final qualifyingQuantity = _criteriaQuantity(offer, cart);
    final missingQuantity =
        (offer.qualifyingItemQuantity - qualifyingQuantity).clamp(0, 999);
    final subtotal =
        cart.fold<double>(0, (total, line) => total + line.subtotal);
    final missingOrderValue = offer.minOrderValue == null
        ? 0.0
        : (offer.minOrderValue! - subtotal).clamp(0.0, double.infinity);
    final canClaim = _canClaimFreebie(offer, cart);
    final isClaimed = _selectedFreebieOfferId == offer.id;
    final requirements = [
      if (missingQuantity > 0) 'Add $missingQuantity more $itemName.',
      if (missingOrderValue > 0)
        'Add ₹${missingOrderValue.toStringAsFixed(0)} more to the order.',
    ];
    final menuItems = ref.read(menuProvider).items;
    final giftCounts = <String, int>{};
    for (final entry in offer.freeItemIds.asMap().entries) {
      final giftItemId = entry.value;
      var name = 'Free item';
      for (final item in menuItems) {
        if (item.id == giftItemId) {
          name = item.name;
          break;
        }
      }
      final size = entry.key < offer.freeItemSizes.length
          ? offer.freeItemSizes[entry.key]?.trim()
          : null;
      if (size != null && size.isNotEmpty) {
        name = '$name ($size)';
      }
      giftCounts.update(name, (count) => count + 1, ifAbsent: () => 1);
    }
    final giftSummary = giftCounts.entries
        .map((entry) => entry.value == 1
            ? '1 × ${entry.key}'
            : '${entry.value} × ${entry.key}')
        .join(', ');
    final freebieSubtitle = [
      'Buy ${offer.qualifyingItemQuantity} × $itemName',
      if (giftSummary.isNotEmpty) 'Get $giftSummary free',
    ].join(' · ');
    final detail = canClaim
        ? isClaimed
            ? 'Freebie is applied to this order.'
            : 'Eligible to claim all ${offer.freeItemIds.length} gift '
                '${offer.freeItemIds.length == 1 ? 'item' : 'items'}.'
        : requirements.join(' ');
    return _promotionRow(
      context,
      colors,
      promotionKey: 'freebie:${offer.id}',
      title: offer.title,
      subtitle: freebieSubtitle,
      detail: detail,
      isUnavailable: !canClaim,
      isApplied: isClaimed,
      onPressed: !canClaim && !isClaimed
          ? null
          : () {
              setState(() {
                _selectedFreebieOfferId = isClaimed ? null : offer.id;
              });
            },
    );
  }

  /// Same notice-dialog pattern as [CreateCouponScreen].
  Future<void> _showNotice(
    String message, {
    String title = 'Notice',
  }) async {
    if (!mounted) return;
    await RdxNoticeDialog.show(context, title: title, message: message);
  }

  // ===========================================================================
  // BUILD
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final cart = ref.watch(cartProvider);
    final offerState = ref.watch(offerProvider);
    final couponState = ref.watch(couponProvider);
    final availableFreebies = _availableFreebies(offerState.offers);
    final draft = ref.watch(checkoutDraftProvider);
    final isEditingOrder = draft.editingOrderId?.trim().isNotEmpty == true;
    final subtotal = ref.watch(cartTotalProvider);
    final totalItems =
        cart.fold<int>(0, (count, line) => count + line.quantity);
    final settings = ref.watch(settingsProvider);
    // Preview only — authoritative totals come from createStaffOrder CF.
    // Late-night / long-distance fees are added later on the bill screen.
    final gstPercent = settings.gstPercent;
    final appliedCoupon = _currentlyAppliedCoupon(cart);
    final appliedOffer = _currentlyAppliedDiscountOffer(cart);
    final promotionDiscount = isEditingOrder
        ? 0.0
        : appliedCoupon != null
            ? PosPromotionRules.calculateCouponDiscount(appliedCoupon, cart)
            : appliedOffer != null
                ? PosPromotionRules.calculateOfferDiscount(appliedOffer, cart)
                : 0.0;
    final tax = subtotal * (gstPercent / 100);
    final deliveryFeePreview = _orderType == OrderType.delivery
        ? (settings.freeDeliveryAbove > 0 &&
                subtotal >= settings.freeDeliveryAbove
            ? 0.0
            : settings.deliveryFee)
        : 0.0;
    final total = (subtotal + tax - promotionDiscount + deliveryFeePreview)
        .clamp(0, double.infinity);
    final placing = ref.watch(
      placeOrderControllerProvider.select((controller) => controller.isLoading),
    );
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
        if (promotionDiscount > 0) ...[
          SizedBox(height: context.h(6)),
          _summaryAmountRow(
            context,
            colors,
            'Promotion discount',
            -promotionDiscount,
          ),
        ],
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
      ],
    );

    final orderNotesPanel = _panel(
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
    );
    final promotionsPanel = isEditingOrder
        ? const SizedBox.shrink()
        : _promotionsPanel(
            context,
            colors,
            cart,
            couponState.coupons,
            offerState.offers,
            availableFreebies,
            couponState.isLoading || offerState.isLoading,
          );
    final checkoutDetails = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        detailPanels,
        SizedBox(height: context.h(16)),
        orderNotesPanel,
        if (!isEditingOrder) ...[
          SizedBox(height: context.h(8)),
          promotionsPanel,
        ],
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
                          checkoutDetails,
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
                              child: checkoutDetails,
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
                                SizedBox(height: context.h(10)),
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
    final draft = ref.read(checkoutDraftProvider);
    final isEditing = draft.editingOrderId?.trim().isNotEmpty ?? false;

    return Row(
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!isEditing) ...[
                PaymentMethodSelector<_CheckoutPaymentChoice>(
                  selected: _paymentChoice,
                  enabled: !placing,
                  onSelected: (choice) =>
                      setState(() => _paymentChoice = choice),
                  options: const [
                    PaymentMethodOption(
                      value: _CheckoutPaymentChoice.cash,
                      label: 'Cash',
                      icon: Icons.payments_outlined,
                    ),
                    PaymentMethodOption(
                      value: _CheckoutPaymentChoice.razorpay,
                      label: 'UPI / Card',
                      icon: Icons.credit_card_outlined,
                    ),
                    PaymentMethodOption(
                      value: _CheckoutPaymentChoice.payLater,
                      label: 'Pay Later',
                      icon: Icons.schedule_outlined,
                    ),
                  ],
                ),
                SizedBox(height: context.h(10)),
              ],
              Row(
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
                      label: isEditing ? 'Done' : 'Place order',
                      isLoading: placing,
                      enabled:
                          hasItems && (isEditing || _paymentChoice != null),
                      onPressed: _placeOrder,
                    ),
                  ),
                ],
              ),
            ],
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

class _UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return newValue.copyWith(
      text: newValue.text.toUpperCase(),
      selection: newValue.selection,
      composing: TextRange.empty,
    );
  }
}
