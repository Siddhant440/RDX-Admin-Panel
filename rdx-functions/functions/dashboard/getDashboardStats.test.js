"use strict";

const assert = require("node:assert/strict");
const test = require("node:test");
const {
  buildAttention,
  resolveCustomWindows,
  resolveWindows,
} = require("./getDashboardStats");

const NOW = new Date("2026-12-01T04:00:00.000Z");

test("resolves an inclusive custom date range and matching previous window", () => {
  const windows = resolveCustomWindows("2026-11-28", "2026-11-30", NOW);

  assert.equal(windows.label, "28 Nov 2026 - 30 Nov 2026");
  assert.equal(windows.periodStart.toISOString(), "2026-11-27T18:30:00.000Z");
  assert.equal(windows.periodEnd.toISOString(), "2026-11-30T18:30:00.000Z");
  assert.equal(windows.previousStart.toISOString(), "2026-11-24T18:30:00.000Z");
  assert.equal(windows.previousEnd.toISOString(), "2026-11-27T18:30:00.000Z");
});

test("a start date without an end date resolves to that single day", () => {
  const windows = resolveCustomWindows("2026-11-30", undefined, NOW);

  assert.equal(windows.label, "30 Nov 2026");
  assert.equal(windows.periodEnd.getTime() - windows.periodStart.getTime(), 86400000);
});

test("last 30 days uses inclusive current and previous windows", () => {
  const windows = resolveWindows("last_30_days", NOW);

  assert.equal(windows.label, "Last 30 days");
  assert.equal(windows.periodEnd.getTime() - windows.periodStart.getTime(), 30 * 86400000);
  assert.equal(windows.previousEnd.getTime(), windows.periodStart.getTime());
  assert.equal(windows.periodStart.toISOString(), "2026-11-01T18:30:00.000Z");
  assert.equal(windows.trendStart.getTime(), windows.previousStart.getTime());
});

test("last 90 days uses inclusive current and previous windows", () => {
  const windows = resolveWindows("last_90_days", NOW);

  assert.equal(windows.label, "Last 90 days");
  assert.equal(windows.periodEnd.getTime() - windows.periodStart.getTime(), 90 * 86400000);
  assert.equal(windows.previousEnd.getTime(), windows.periodStart.getTime());
  assert.equal(windows.periodStart.toISOString(), "2026-09-02T18:30:00.000Z");
  assert.equal(windows.trendStart.getTime(), windows.previousStart.getTime());
});

test("rejects invalid, reversed, and future custom dates", () => {
  for (const [start, end] of [
    ["2026-02-30", "2026-02-30"],
    ["2026-11-30", "2026-11-29"],
    ["2026-12-02", "2026-12-02"],
    ["2026-11-30", "2026-12-02"],
  ]) {
    assert.throws(
      () => resolveCustomWindows(start, end, NOW),
      (error) => error.code === "invalid-argument",
    );
  }
});

test("attention summaries show three names and the accurate remaining count", () => {
  const [critical] = buildAttention({
    criticalStockCount: 8,
    lowStockCount: 0,
    pendingPaymentCount: 0,
    criticalItemNames: ["Paneer", "Chicken", "Yogurt", "Cheese", "Butter"],
    lowStockItemNames: [],
    expiringCouponCodes: [],
    expiringCouponCount: 0,
  });

  assert.equal(critical.subtitle, "Paneer, Chicken, Yogurt, 5 more");
});
