"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const { getFreebieRewardPlan } = require("./freebieRewards");

test("grants only one complete gift bundle regardless of extra qualifying quantity", () => {
  const plan = getFreebieRewardPlan(
    [
      { product_id: "pizza", quantity: 3 },
      { product_id: "pizza", quantity: 1 },
      { product_id: "drink", quantity: 8 },
    ],
    {
      qualifying_item_id: "pizza",
      qualifying_item_quantity: 2,
      free_item_ids: ["pizza", "sauce"],
    }
  );

  assert.equal(plan.valid, true);
  assert.equal(plan.qualifyingQuantity, 4);
  assert.equal(plan.rewardCount, 1);
  assert.deepEqual(plan.freeItemIds, ["pizza", "sauce"]);
});

test("does not unlock a bundle before the qualifying quantity is reached", () => {
  const plan = getFreebieRewardPlan(
    [{ product_id: "pizza", quantity: 1 }],
    {
      qualifying_item_id: "pizza",
      qualifying_item_quantity: 2,
      free_item_ids: ["pizza"],
    }
  );

  assert.equal(plan.rewardCount, 0);
});

test("freebie criteria can count quantity across selected cart products", () => {
  const plan = getFreebieRewardPlan(
    [
      { product_id: "samosa", quantity: 1 },
      { product_id: "veg-momo", quantity: 1 },
    ],
    {
      qualifying_item_ids: ["samosa", "veg-momo"],
      qualifying_item_quantity: 2,
      free_item_ids: ["dessert"],
    }
  );

  assert.equal(plan.qualifyingQuantity, 2);
  assert.equal(plan.rewardCount, 1);
});

test("freebie ignores cart products outside the selected criteria", () => {
  const plan = getFreebieRewardPlan(
    [
      { product_id: "samosa", quantity: 1 },
      { product_id: "drink", quantity: 1 },
    ],
    {
      qualifying_item_ids: ["samosa", "veg-momo"],
      qualifying_item_quantity: 2,
      free_item_ids: ["dessert"],
    }
  );

  assert.equal(plan.qualifyingQuantity, 1);
  assert.equal(plan.rewardCount, 0);
});

test("freebie criteria can contain up to five item ids", () => {
  const plan = getFreebieRewardPlan(
    [
      { product_id: "pizza", quantity: 1 },
      { product_id: "drink", quantity: 1 },
    ],
    {
      qualifying_item_ids: ["pizza", "drink", "sauce", "dessert", "fries"],
      qualifying_item_quantity: 2,
      free_item_ids: ["pizza", "drink", "sauce", "dessert", "fries"],
    }
  );

  assert.equal(plan.valid, true);
  assert.equal(plan.qualifyingQuantity, 2);
  assert.equal(plan.rewardCount, 1);
});

test("freebie criteria and rewards can include selected sizes", () => {
  const plan = getFreebieRewardPlan(
    [
      { product_id: "pizza", size: "Large", quantity: 1 },
      { product_id: "pizza", size: "Small", quantity: 1 },
    ],
    {
      qualifying_item_ids: ["pizza"],
      qualifying_item_sizes: ["Large"],
      qualifying_item_quantity: 1,
      free_item_ids: ["drink"],
      free_item_sizes: ["Medium"],
    }
  );

  assert.equal(plan.valid, true);
  assert.equal(plan.qualifyingQuantity, 1);
  assert.deepEqual(plan.qualifyingItemSizes, ["Large"]);
  assert.deepEqual(plan.freeItemSizes, ["Medium"]);
});

test("rejects malformed freebie rules and duplicate reward items", () => {
  for (const offer of [
    {
      qualifying_item_id: "pizza",
      qualifying_item_quantity: 0,
      free_item_ids: ["pizza"],
    },
    {
      qualifying_item_id: "pizza",
      qualifying_item_quantity: 2,
      free_item_ids: ["pizza", "pizza"],
    },
    {
      qualifying_item_id: "pizza",
      qualifying_item_quantity: 2,
      free_item_ids: [
        "pizza",
        "sauce",
        "drink",
        "dessert",
        "fries",
        "salad",
      ],
    },
  ]) {
    assert.equal(getFreebieRewardPlan([], offer).valid, false);
  }
});
