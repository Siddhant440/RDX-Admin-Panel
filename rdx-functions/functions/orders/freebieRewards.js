"use strict";

function getFreebieRewardPlan(lines, offer, { countAllCartItems = false } = {}) {
  const rawQualifyingItemIds =
    offer?.qualifying_item_ids ?? offer?.qualifyingItemIds;
  const qualifyingItemIds = Array.isArray(rawQualifyingItemIds) &&
    rawQualifyingItemIds.length > 0
    ? rawQualifyingItemIds
        .map((id) => (typeof id === "string" ? id.trim() : ""))
        .filter(Boolean)
    : [
        String(
          offer?.qualifying_item_id || offer?.qualifyingItemId || ""
        ).trim(),
      ].filter(Boolean);
  const qualifyingItemQuantity = Number(
    offer?.qualifying_item_quantity ?? offer?.qualifyingItemQuantity
  );
  const rawQualifyingItemSizes =
    offer?.qualifying_item_sizes ?? offer?.qualifyingItemSizes;
  const freeItemIds = offer?.free_item_ids ?? offer?.freeItemIds;
  const rawFreeItemSizes =
    offer?.free_item_sizes ?? offer?.freeItemSizes;

  if (
    qualifyingItemIds.length < 1 ||
    qualifyingItemIds.length > 5 ||
    !Number.isInteger(qualifyingItemQuantity) ||
    qualifyingItemQuantity < 1 ||
    qualifyingItemQuantity > 99 ||
    !Array.isArray(freeItemIds) ||
    freeItemIds.length < 1 ||
    freeItemIds.length > 5
  ) {
    return {
      valid: false,
      qualifyingQuantity: 0,
      rewardCount: 0,
      freeItemIds: [],
    };
  }

  if (new Set(qualifyingItemIds).size !== qualifyingItemIds.length) {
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
  const normalizedQualifyingItemSizes =
    Array.isArray(rawQualifyingItemSizes) &&
    rawQualifyingItemSizes.length === qualifyingItemIds.length
      ? qualifyingItemIds.map((_, index) =>
          typeof rawQualifyingItemSizes[index] === "string"
            ? rawQualifyingItemSizes[index].trim()
            : ""
        )
      : null;
  const normalizedFreeItemSizes = Array.isArray(rawFreeItemSizes)
    ? normalizedFreeItemIds.map((_, index) =>
        typeof rawFreeItemSizes[index] === "string"
          ? rawFreeItemSizes[index].trim()
          : ""
      )
    : normalizedFreeItemIds.map(() => "");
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
    if (line?.is_freebie === true) return sum;
    const productId = String(line?.product_id || line?.productId || "").trim();
    const selectedSize = String(line?.size || line?.selected_size || "").trim();
    const quantity = Number(line?.quantity);
    const criteriaIndex = qualifyingItemIds.indexOf(productId);
    const sizeMatches =
      normalizedQualifyingItemSizes == null ||
      (criteriaIndex >= 0 &&
        normalizedQualifyingItemSizes[criteriaIndex] === selectedSize);
    return (
      countAllCartItems ||
      (criteriaIndex >= 0 && sizeMatches)
    ) &&
        Number.isInteger(quantity) &&
        quantity > 0
      ? sum + quantity
      : sum;
  }, 0);

  return {
    valid: true,
    qualifyingQuantity,
    rewardCount: qualifyingQuantity >= qualifyingItemQuantity ? 1 : 0,
    qualifyingItemId: qualifyingItemIds[0],
    qualifyingItemIds,
    qualifyingItemSizes: normalizedQualifyingItemSizes,
    qualifyingItemQuantity,
    freeItemIds: normalizedFreeItemIds,
    freeItemSizes: normalizedFreeItemSizes,
  };
}

module.exports = { getFreebieRewardPlan };
