"use strict";
const test = require("node:test");
const assert = require("node:assert/strict");
const { parseAmount, buildCombined, todayRevenue, isSignInComplete, endsSignIn, validPass } = require("../src/stats");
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

test("sign-in completion is only the dashboard's own address", () => {
  const base = "https://app.scaleplus.gg";
  assert.ok(isSignInComplete(`${base}/auth/desktop/complete?code=abc`, base));
  assert.ok(!isSignInComplete("http://app.scaleplus.gg/auth/desktop/complete?code=abc", base));
  assert.ok(!isSignInComplete("https://sso.example.com/auth/desktop/complete?code=abc", base));
  assert.ok(!isSignInComplete(`${base}/`, base));
  assert.ok(!isSignInComplete("not a url", base));
});

test("only the dashboard's JSON 401 ends the sign-in", () => {
  assert.ok(endsSignIn(401, "application/json; charset=utf-8"));
  assert.ok(!endsSignIn(401, "text/html"));
  assert.ok(!endsSignIn(403, "application/json"));
  assert.ok(!endsSignIn(503, "application/json"));
});

test("a pass is used only until it ends", () => {
  assert.ok(validPass({ token: "t", expiresAt: "2099-01-01T00:00:00.000Z" }));
  assert.ok(!validPass({ token: "t", expiresAt: "2020-01-01T00:00:00.000Z" }));
  assert.ok(!validPass({ token: "t", expiresAt: "nonsense" }));
  assert.ok(!validPass(null));
});
