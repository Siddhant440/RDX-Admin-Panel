import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/models/cart_item_model.dart';
import 'package:rdx_admin/models/coupon_model.dart';
import 'package:rdx_admin/models/menu_item_model.dart';
import 'package:rdx_admin/models/offer_model.dart';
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

  test('coupon eligibility supports multiple categories, subcategories, items',
      () {
    final coupon = CouponModel(
      id: 'multi-coupon',
      code: 'MULTI',
      description: '',
      discountType: DiscountType.flat,
      discountValue: 20,
      status: CouponStatus.active,
      applicableCategories: const ['mains', 'drinks'],
      applicableSubCategories: const ['grill'],
      applicableItemIds: const ['burger', 'drink'],
    );

    expect(PosPromotionRules.couponEligibleSubtotal(coupon, cart), 250);
    expect(coupon.toJson()['applicable_item_ids'], ['burger', 'drink']);
  });

  test('offer eligibility supports multiple categories and item ids', () {
    final offer = OfferModel(
      id: 'multi-offer',
      title: 'Selected items',
      discountType: DiscountType.flat,
      discountValue: 20,
      status: CouponStatus.active,
      applicableCategories: const ['mains', 'drinks'],
      applicableItemIds: const ['burger', 'drink'],
    );

    expect(PosPromotionRules.offerEligibleSubtotal(offer, cart), 300);
    expect(offer.toJson()['applicable_item_ids'], ['burger', 'drink']);
  });

  test('reads saved multi-select applicability lists', () {
    final coupon = CouponModel.fromJson({
      'id': 'coupon',
      'code': 'MULTI',
      'discount_type': 'flat',
      'discount_value': 10,
      'status': 'active',
      'applicable_categories': ['mains', 'drinks'],
      'applicable_sub_categories': ['grill'],
      'applicable_item_ids': ['burger', 'drink'],
    });
    final offer = OfferModel.fromJson({
      'id': 'offer',
      'title': 'Multi',
      'discount_type': 'flat',
      'discount_value': 10,
      'status': 'active',
      'applicable_categories': ['mains', 'drinks'],
      'applicable_sub_categories': ['grill'],
      'applicable_item_ids': ['burger', 'drink'],
    });

    expect(coupon.applicableCategories, ['mains', 'drinks']);
    expect(coupon.applicableSubCategories, ['grill']);
    expect(coupon.applicableItemIds, ['burger', 'drink']);
    expect(offer.applicableCategories, ['mains', 'drinks']);
    expect(offer.applicableSubCategories, ['grill']);
    expect(offer.applicableItemIds, ['burger', 'drink']);
  });
}
