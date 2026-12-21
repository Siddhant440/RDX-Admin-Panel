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

function resolveMinimumPoints(storedConfiguration, fallback = 1) {
  const storedValue = storedConfiguration?.redemption?.minimumPoints;
  const storedMinimum = Number(storedValue);
  if (
    storedValue != null &&
    Number.isSafeInteger(storedMinimum) &&
    storedMinimum >= 0
  ) {
    return storedMinimum;
  }

  const fallbackMinimum = Number(fallback);
  return Number.isSafeInteger(fallbackMinimum) && fallbackMinimum >= 0
    ? fallbackMinimum
    : 1;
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

module.exports = {
  resolveMaxPointsPerOrder,
  resolveMinimumPoints,
  resolveRupeesPerPoint,
};
