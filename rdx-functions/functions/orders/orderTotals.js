function round2(value) {
  return Math.round((Number(value) + Number.EPSILON) * 100) / 100;
}

function calculateOrderTotals({
  itemTotal,
  gstPercent,
  couponDiscount = 0,
  rewardDiscount = 0,
  deliveryFee = 0,
  lateNightFee = 0,
  longDistanceFee = 0,
}) {
  const subtotal = Math.max(0, Number(itemTotal) || 0);
  const gst = Math.max(0, Number(gstPercent) || 0);
  const coupon = Math.max(0, Number(couponDiscount) || 0);
  const reward = Math.max(0, Number(rewardDiscount) || 0);
  const delivery = Math.max(0, Number(deliveryFee) || 0);
  const lateNight = Math.max(0, Number(lateNightFee) || 0);
  const longDistance = Math.max(0, Number(longDistanceFee) || 0);

  const taxes = round2((subtotal * gst) / 100);
  const total = round2(
    Math.max(
      subtotal + taxes - coupon - reward + delivery + lateNight + longDistance,
      0
    )
  );

  return { taxes, total };
}

module.exports = {
  calculateOrderTotals,
  round2,
};
