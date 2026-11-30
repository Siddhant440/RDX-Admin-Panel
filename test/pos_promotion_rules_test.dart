import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/models/cart_item_model.dart';
import 'package:rdx_admin/models/coupon_model.dart';
import 'package:rdx_admin/models/menu_item_model.dart';
import 'package:rdx_admin/models/offer_model.dart';
import 'package:rdx_admin/screens/order/bill_settlement_screen.dart';
import 'package:rdx_admin/services/pos_promotion_rules.dart';

void main() {
  final cart = [
    CartLineItem(
      id: 'burger-line',
      menuItem: MenuItemModel(
        id: 'burger',
        name: 'Burger',
        description: '',
        primaryCategoryId: 'mains',
        category: 'Mains',
        subCategoryId: 'grill',
        subCategory: 'Grill',
        price: 125,
      ),
      quantity: 2,
    ),
    CartLineItem(
      id: 'drink-line',
      menuItem: MenuItemModel(
        id: 'drink',
        name: 'Drink',
        description: '',
        primaryCategoryId: 'drinks',
        category: 'Drinks',
        price: 50,
      ),
      quantity: 1,
    ),
  ];

  test('applies coupon scope, minimum order, and maximum discount', () {
    final coupon = CouponModel(
      id: 'pos-coupon',
      code: 'MAINS10',
      description: '',
      discountType: DiscountType.percentage,
      discountValue: 10,
      minOrderValue: 200,
      maxDiscount: 20,
      status: CouponStatus.active,
      audience: PromotionAudience.pos,
      applicableCategories: const ['mains'],
    );

    expect(PosPromotionRules.couponBlockReason(coupon, cart), isNull);
    expect(PosPromotionRules.couponEligibleSubtotal(coupon, cart), 250);
    expect(PosPromotionRules.calculateCouponDiscount(coupon, cart), 20);
  });

  test('explains when a coupon scope does not match the cart', () {
    final coupon = CouponModel(
      id: 'drink-coupon',
      code: 'DRINKS',
      description: '',
      discountType: DiscountType.flat,
      discountValue: 10,
      status: CouponStatus.active,
      audience: PromotionAudience.pos,
      applicableItemId: 'dessert',
    );

    expect(
      PosPromotionRules.couponBlockReason(coupon, cart),
      'Add matching items to use this coupon.',
    );
  });

  test('reads legacy category and item scope aliases for POS eligibility', () {
    final coupon = CouponModel.fromJson({
      'id': 'legacy-coupon',
      'code': 'LEGACY',
      'discountType': 'flat',
      'discountValue': 10,
      'applicableCategories': [
        {'id': 'mains', 'name': 'Mains'},
      ],
      'applicableItemId': 'burger',
      'audience': 'pos',
      'status': 'active',
    });

    expect(PosPromotionRules.couponEligibleSubtotal(coupon, cart), 250);
    expect(PosPromotionRules.couponBlockReason(coupon, cart), isNull);
  });

  test('checks offer item scope and minimum eligible subtotal', () {
    final offer = OfferModel(
      id: 'burger-offer',
      title: 'Burger deal',
      discountType: DiscountType.flat,
      discountValue: 30,
      minOrderValue: 300,
      status: CouponStatus.active,
      audience: PromotionAudience.pos,
      applicableItemId: 'burger',
    );

    expect(PosPromotionRules.offerEligibleSubtotal(offer, cart), 250);
    expect(
      PosPromotionRules.offerBlockReason(offer, cart),
      'Add ₹50 more in eligible items',
    );
  });

  test('rejects promotions outside their active window or usage limit', () {
    final now = DateTime(2026, 11, 30);
    expect(
      PosPromotionRules.isCurrentlyUsable(
        isActive: true,
        status: CouponStatus.active,
        usageLimit: 1,
        usageCount: 1,
        startDate: now.subtract(const Duration(days: 1)),
        endDate: now.add(const Duration(days: 1)),
        now: now,
      ),
      isFalse,
    );
    expect(
      PosPromotionRules.isCurrentlyUsable(
        isActive: true,
        status: CouponStatus.active,
        usageLimit: null,
        usageCount: 0,
        startDate: now.add(const Duration(days: 1)),
        endDate: null,
        now: now,
      ),
      isFalse,
    );
  });

  test('bill totals and tax are based on the discounted subtotal', () {
    final bill = BillSettlementData(
      orderNumber: 'order-1',
      restaurantName: 'Restaurant',
      orderType: 'Takeaway',
      billingMode: 'Takeaway',
      cashier: 'Staff',
      server: 'Staff',
      kitchenName: 'Kitchen',
      covers: 1,
      items: const [],
      subtotal: 300,
      discount: 30,
      discountLabel: 'SAVE10',
      taxPercentage: 5,
      guestName: 'Guest',
      phoneNumber: '',
      sendDigitalReceipt: false,
      invoiceReference: 'order-1',
      receiptDateTime: DateTime(2026, 11, 30),
    );

    expect(bill.discountedSubtotal, 270);
    expect(bill.taxAmount, 13.5);
    expect(bill.total, 283.5);
  });
}
