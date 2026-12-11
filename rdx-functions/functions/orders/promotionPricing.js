"use strict";

function calculatePromotionDiscount({
  discountType,
  discountValue,
  maxDiscount,
  maxOrderValue,
  eligibleSubtotal,
}) {
  const subtotal = Number(eligibleSubtotal);
  const value = Number(discountValue);
  if (!Number.isFinite(subtotal) || subtotal <= 0) return 0;
  if (!Number.isFinite(value) || value < 0) return 0;

  const type = String(discountType || "flat").toLowerCase();
  let discount;
  if (type === "percentage" || type.includes("percent")) {
    const orderCap = optionalCap(maxOrderValue);
    if (orderCap === null && maxOrderValue != null && maxOrderValue !== "") {
      return 0;
    }
    const discountBase = orderCap === null
      ? subtotal
      : Math.min(subtotal, orderCap);
    discount = (discountBase * value) / 100;

    const discountCap = optionalCap(maxDiscount);
    if (
      discountCap === null &&
      maxDiscount != null &&
      maxDiscount !== ""
    ) {
      return 0;
    }
    if (discountCap !== null) discount = Math.min(discount, discountCap);
  } else {
    discount = value;
  }

  return Math.min(Math.max(discount, 0), subtotal);
}

function optionalCap(value) {
  if (value == null || value === "") return null;
  const cap = Number(value);
  return Number.isFinite(cap) && cap >= 0 ? cap : null;
}

module.exports = { calculatePromotionDiscount };
