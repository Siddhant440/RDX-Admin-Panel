"use strict";

function getFreebieRewardPlan(lines, offer, { countAllCartItems = false } = {}) {
  const qualifyingItemId = String(
    offer?.qualifying_item_id || offer?.qualifyingItemId || ""
  ).trim();
  const qualifyingItemQuantity = Number(
    offer?.qualifying_item_quantity ?? offer?.qualifyingItemQuantity
  );
  const freeItemIds = offer?.free_item_ids ?? offer?.freeItemIds;

  if (
    !qualifyingItemId ||
    !Number.isInteger(qualifyingItemQuantity) ||
    qualifyingItemQuantity < 1 ||
    qualifyingItemQuantity > 99 ||
    !Array.isArray(freeItemIds) ||
    freeItemIds.length < 1 ||
    freeItemIds.length > 3
  ) {
    return {
      valid: false,
      qualifyingQuantity: 0,
      rewardCount: 0,
      freeItemIds: [],
    };
  }

  const normalizedFreeItemIds = freeItemIds.map((id) =>
    typeof id === "string" ? id.trim() : ""
  );
  if (
    normalizedFreeItemIds.some((id) => !id || id.includes("/")) ||
    new Set(normalizedFreeItemIds).size !== normalizedFreeItemIds.length
  ) {
    return {
      valid: false,
      qualifyingQuantity: 0,
      rewardCount: 0,
      freeItemIds: [],
    };
  }

  const qualifyingQuantity = lines.reduce((sum, line) => {
    const productId = String(line?.product_id || line?.productId || "").trim();
    const quantity = Number(line?.quantity);
    return (countAllCartItems || productId === qualifyingItemId) &&
        Number.isInteger(quantity) &&
        quantity > 0
      ? sum + quantity
      : sum;
  }, 0);

  return {
    valid: true,
    qualifyingQuantity,
    rewardCount: Math.floor(qualifyingQuantity / qualifyingItemQuantity),
    qualifyingItemId,
    qualifyingItemQuantity,
    freeItemIds: normalizedFreeItemIds,
  };
}

module.exports = { getFreebieRewardPlan };
