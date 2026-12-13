"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const { calculatePromotionDiscount } = require("./promotionPricing");

test("caps the percentage calculation base at the maximum order value", () => {
  assert.equal(
    calculatePromotionDiscount({
      discountType: "percentage",
      discountValue: 50,
      maxOrderValue: 300,
      eligibleSubtotal: 400,
    }),
    150
  );
});

test("applies the maximum discount after capping the order calculation base", () => {
  assert.equal(
    calculatePromotionDiscount({
      discountType: "percentage",
      discountValue: 50,
      maxOrderValue: 300,
      maxDiscount: 120,
      eligibleSubtotal: 400,
    }),
    120
  );
});

test("keeps a flat discount capped by the eligible subtotal", () => {
  assert.equal(
    calculatePromotionDiscount({
      discountType: "flat",
      discountValue: 500,
      maxOrderValue: 300,
      eligibleSubtotal: 400,
    }),
    400
  );
});
