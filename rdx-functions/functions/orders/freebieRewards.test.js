"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const { getFreebieRewardPlan } = require("./freebieRewards");

test("grants one complete gift bundle for each qualifying quantity threshold", () => {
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
  assert.equal(plan.rewardCount, 2);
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

test("customer app freebie counts quantity across different cart products", () => {
  const plan = getFreebieRewardPlan(
    [
      { product_id: "samosa", quantity: 1 },
      { product_id: "veg-momo", quantity: 1 },
    ],
    {
      qualifying_item_id: "samosa",
      qualifying_item_quantity: 2,
      free_item_ids: ["dessert"],
    },
    { countAllCartItems: true }
  );

  assert.equal(plan.qualifyingQuantity, 2);
  assert.equal(plan.rewardCount, 1);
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
      free_item_ids: ["pizza", "sauce", "drink", "dessert"],
    },
  ]) {
    assert.equal(getFreebieRewardPlan([], offer).valid, false);
  }
});
