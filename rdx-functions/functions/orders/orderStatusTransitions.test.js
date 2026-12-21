"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const { getOrderStatusTransitionError } = require("./orderStatusTransitions");

test("live orders can move from preparing to served before payment", () => {
  assert.equal(
    getOrderStatusTransitionError("preparing", "delivered", "unpaid", "staff"),
    null
  );
});

test("live orders no longer move through the ready state", () => {
  assert.match(
    getOrderStatusTransitionError("preparing", "ready", "unpaid", "staff"),
    /Cannot change order status/
  );
});

test("app order transitions and delivery payment requirement remain unchanged", () => {
  assert.equal(
    getOrderStatusTransitionError("preparing", "ready", "unpaid", "app"),
    null
  );
  assert.match(
    getOrderStatusTransitionError("ready", "delivered", "unpaid", "app"),
    /Payment must be completed/
  );
});
