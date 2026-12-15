"use strict";

const appTransitions = {
  pending: ["preparing", "cancelled"],
  preparing: ["ready", "cancelled"],
  ready: ["delivered", "cancelled"],
};
const liveTransitions = {
  pending: ["preparing", "cancelled"],
  preparing: ["delivered", "cancelled"],
  ready: ["delivered", "cancelled"],
};

/**
 * Returns an error message if the transition is not allowed, otherwise null.
 * Status and payment values are normalized to lowercase so mixed-case
 * documents from older clients still advance correctly.
 */
function getOrderStatusTransitionError(
  currentStatus,
  newStatus,
  paymentStatus,
  orderSource = "app"
) {
  const current = String(currentStatus || "")
    .trim()
    .toLowerCase();
  const next = String(newStatus || "")
    .trim()
    .toLowerCase();
  const payment = String(paymentStatus || "unpaid")
    .trim()
    .toLowerCase();
  const source = String(orderSource || "app")
    .trim()
    .toLowerCase();
  const isLive = source === "staff";

  const allowedStatuses = Object.prototype.hasOwnProperty.call(
    isLive ? liveTransitions : appTransitions,
    current
  )
    ? (isLive ? liveTransitions : appTransitions)[current]
    : null;

  if (!allowedStatuses || !allowedStatuses.includes(next)) {
    return `Cannot change order status from ${current || "(empty)"} to ${next || "(empty)"}.`;
  }

  // App delivery requires payment first; live orders may be served unpaid.
  if (next === "delivered" && payment !== "paid" && !isLive) {
    return "Payment must be completed before an order can be delivered.";
  }

  return null;
}

module.exports = { getOrderStatusTransitionError };
