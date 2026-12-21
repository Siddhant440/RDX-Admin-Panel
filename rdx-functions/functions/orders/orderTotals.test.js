const test = require("node:test");
const assert = require("node:assert/strict");

const { calculateOrderTotals } = require("./orderTotals");

test("calculates GST before subtracting discounts", () => {
  assert.deepEqual(
    calculateOrderTotals({
      itemTotal: 100,
      gstPercent: 5,
      couponDiscount: 20,
      rewardDiscount: 10,
    }),
    { taxes: 5, total: 75 }
  );
});

test("includes fees after GST and discount deductions", () => {
  assert.deepEqual(
    calculateOrderTotals({
      itemTotal: 200,
      gstPercent: 5,
      couponDiscount: 30,
      deliveryFee: 20,
      lateNightFee: 10,
      longDistanceFee: 15,
    }),
    { taxes: 10, total: 225 }
  );
});
