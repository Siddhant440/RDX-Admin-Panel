"use strict";

const assert = require("node:assert/strict");
const test = require("node:test");
const { resolveCustomWindows } = require("./getDashboardStats");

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
