"use strict";

function resolveMaxPointsPerOrder(storedConfiguration, fallback = 100) {
  const storedValue =
    storedConfiguration?.redemption?.maxPointsPerOrder;
  const storedLimit = Number(storedValue);
  if (
    storedValue != null &&
    Number.isSafeInteger(storedLimit) &&
    storedLimit >= 0
  ) {
    return storedLimit;
  }

  const fallbackLimit = Number(fallback);
  return Number.isSafeInteger(fallbackLimit) && fallbackLimit >= 0
    ? fallbackLimit
    : 100;
}

function resolveRupeesPerPoint(storedConfiguration, fallback = 1) {
  const storedValue = storedConfiguration?.redemption?.rupeesPerPoint;
  const storedRate = Number(storedValue);
  if (
    storedValue != null &&
    Number.isFinite(storedRate) &&
    storedRate > 0 &&
    Math.abs(storedRate * 100 - Math.round(storedRate * 100)) < 1e-8
  ) {
    return Math.round(storedRate * 100) / 100;
  }

  const fallbackRate = Number(fallback);
  return Number.isFinite(fallbackRate) && fallbackRate > 0
    ? fallbackRate
    : 1;
}

module.exports = { resolveMaxPointsPerOrder, resolveRupeesPerPoint };
