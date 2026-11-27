"use strict";
const test = require("node:test");
const assert = require("node:assert/strict");
const { parseAmount, buildCombined, todayRevenue, isSignedInLanding } = require("../src/stats");
const sample = require("../src/sample-data.json");

test("parses money and sales + rebills", () => {
  assert.equal(parseAmount("$1,234.50"), 1234.5);
  assert.equal(parseAmount("12+3"), 15);
  assert.equal(parseAmount(undefined), 0);
});

test("combined totals add both sources like the dashboard", () => {
  const combined = buildCombined(sample.scalegg.widgets, sample.groove.widgets);
  const today = combined[0].ranges.today;
  assert.equal(today.summary.find((s) => s.label === "Revenue").value, "$6,910.00");
  assert.equal(today.summary.find((s) => s.label === "Orders").value, "24");
  const rows = combined[1].ranges.today.table.rows;
  assert.equal(rows.length, 3);
  assert.equal(rows[0].cells[0], "Groove.cm");
  assert.equal(combined[0].appName, "ScalePay + Groove.cm");
});

test("combined with one source keeps its series", () => {
  const combined = buildCombined(null, sample.groove.widgets);
  assert.equal(combined[0].ranges.today.series.length, 10);
  assert.equal(combined[0].appName, "Groove.cm");
});

test("today revenue for the tooltip", () => {
  assert.equal(todayRevenue(sample.groove.widgets), "$5,670.00");
});

test("sign-in landing detection", () => {
  const host = "app.scaleplus.gg";
  assert.ok(isSignedInLanding("https://app.scaleplus.gg/", host));
  assert.ok(!isSignedInLanding("https://app.scaleplus.gg/login?returnTo=%2F", host));
  assert.ok(!isSignedInLanding("https://app.scaleplus.gg/auth/callback?code=x", host));
  assert.ok(!isSignedInLanding("https://sso.example.com/realms/x", host));
});
