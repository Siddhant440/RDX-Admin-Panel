"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const {
  resolveMaxPointsPerOrder,
  resolveMinimumPoints,
  resolveRupeesPerPoint,
} = require("./redemptionPolicy");

test("stored redemption limit overrides the legacy default", () => {
  assert.equal(
    resolveMaxPointsPerOrder({ redemption: { maxPointsPerOrder: 240 } }),
    240
  );
});

test("zero is a valid configured redemption limit", () => {
  assert.equal(
    resolveMaxPointsPerOrder({ redemption: { maxPointsPerOrder: 0 } }),
    0
  );
});

test("missing and invalid limits use the configured fallback", () => {
  assert.equal(resolveMaxPointsPerOrder({}, 80), 80);
  assert.equal(
    resolveMaxPointsPerOrder(
      { redemption: { maxPointsPerOrder: -1 } },
      80
    ),
    80
  );
});

test("stored minimum redemption points override the legacy default", () => {
  assert.equal(
    resolveMinimumPoints({ redemption: { minimumPoints: 25 } }),
    25
  );
  assert.equal(
    resolveMinimumPoints({ redemption: { minimumPoints: 0 } }),
    0
  );
  assert.equal(resolveMinimumPoints({}, 5), 5);
});

test("stored reward point value supports two decimal places", () => {
  assert.equal(
    resolveRupeesPerPoint({ redemption: { rupeesPerPoint: 0.75 } }),
    0.75
  );
});

test("invalid reward point values use the legacy fallback", () => {
  assert.equal(resolveRupeesPerPoint({}, 1), 1);
  assert.equal(
    resolveRupeesPerPoint(
      { redemption: { rupeesPerPoint: 0.123 } },
      1
    ),
    1
  );
});
