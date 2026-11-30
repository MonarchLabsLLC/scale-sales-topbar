// Shared sales helpers for the Windows tray app. A port of the dashboard's
// src/lib/data/combined-stats-model.ts so "Combined" totals match exactly.
"use strict";

const RANGES = [
  { value: "today", label: "Today" },
  { value: "yesterday", label: "Yesterday" },
  { value: "7d", label: "Last 7 days" },
  { value: "14d", label: "Last 14 days" },
  { value: "30d", label: "Last 30 days" },
];

const SOURCES = {
  scalegg: {
    label: "ScalePay",
    picker: "ScalePay — Affiliate Marketplace",
    href: "https://scalepay.gg/vendor/dashboard",
  },
  groove: {
    label: "Groove.cm",
    picker: "Groove.cm — GrooveSell",
    href: "https://app.groove.cm/#/",
  },
  combined: {
    label: "Combined",
    picker: "Combined — ScalePay + Groove.cm",
    href: "",
  },
};

const SCALEGG = "ScalePay";
const GROOVE = "Groove.cm";
const COMBINED_TRANSACTION_LIMIT = 12;

function money(value) {
  return new Intl.NumberFormat("en-US", { style: "currency", currency: "USD" }).format(value || 0);
}

function count(value) {
  return value.toLocaleString("en-US");
}

/** "$1,234.50" → 1234.5; "12+3" (sales + rebills) → 15. */
function parseAmount(value) {
  if (!value) return 0;
  return String(value)
    .split("+")
    .map((part) => Number(part.replace(/[^0-9.-]/g, "")))
    .reduce((total, part) => total + (Number.isFinite(part) ? part : 0), 0);
}

function summaryValue(data, label) {
  return parseAmount(data?.summary?.find((item) => item.label === label)?.value);
}

function scaleGgTotals(data) {
  return {
    revenue: summaryValue(data, "Revenue"),
    orders: summaryValue(data, "Orders"),
    net: summaryValue(data, "Your Net"),
    refunds: summaryValue(data, "Refunds"),
  };
}

function grooveTotals(data) {
  return {
    revenue: summaryValue(data, "Revenue"),
    orders: summaryValue(data, "Sales + Rebills"),
    net: summaryValue(data, "Profit"),
    refunds: summaryValue(data, "Refunds"),
  };
}

function combinedSeries(scaleGg, groove, totals) {
  const left = scaleGg?.series ?? [];
  const right = groove?.series ?? [];
  if (scaleGg && !groove) return left.map(({ label, value }) => ({ label, value }));
  if (groove && !scaleGg) return right.map(({ label, value }) => ({ label, value }));
  if (left.length > 1 && left.length === right.length) {
    return left.map((point, index) => ({ label: point.label, value: point.value + right[index].value }));
  }
  return [
    { label: SCALEGG, value: totals.scaleGg.revenue },
    { label: GROOVE, value: totals.groove.revenue },
  ];
}

function transactionRows(source, rows, cells) {
  return rows.map((row) => ({ ...row, id: `${source}:${row.id}`, cells: [source, ...cells(row)] }));
}

function buildCombined(scaleGgWidgets, grooveWidgets) {
  const scaleGgSales = scaleGgWidgets?.find((w) => w.id === "scalegg-sales");
  const grooveSales = grooveWidgets?.find((w) => w.id === "groove-sales");
  const scaleGgLatest = scaleGgWidgets?.find((w) => w.id === "scalegg-latest-sales");
  const grooveRecent = grooveWidgets?.find((w) => w.id === "groove-recent-transactions");
  const included = [scaleGgWidgets ? SCALEGG : null, grooveWidgets ? GROOVE : null].filter(Boolean).join(" + ");

  const salesRanges = {};
  for (const { value: range } of RANGES) {
    const scaleGg = scaleGgSales?.ranges?.[range];
    const groove = grooveSales?.ranges?.[range];
    const totals = { scaleGg: scaleGgTotals(scaleGg), groove: grooveTotals(groove) };
    const sum = (key) => totals.scaleGg[key] + totals.groove[key];
    salesRanges[range] = {
      summary: [
        { label: "Revenue", value: money(sum("revenue")), positive: true },
        { label: "Orders", value: count(sum("orders")) },
        { label: "Net / Profit", value: money(sum("net")), positive: true },
        { label: "Refunds", value: count(sum("refunds")) },
      ],
      series: combinedSeries(scaleGgWidgets ? scaleGg ?? {} : undefined, grooveWidgets ? groove ?? {} : undefined, totals),
    };
  }

  const transactions = [
    ...transactionRows(SCALEGG, scaleGgLatest?.ranges?.["30d"]?.table?.rows ?? [], (row) => [
      row.cells[0], row.cells[1], row.cells[2], row.cells[4],
    ]),
    ...transactionRows(GROOVE, grooveRecent?.ranges?.["30d"]?.table?.rows ?? [], (row) => row.cells.slice(0, 4)),
  ]
    .sort((a, b) => (b.sortKey ?? 0) - (a.sortKey ?? 0))
    .slice(0, COMBINED_TRANSACTION_LIMIT);
  const transactionData = {
    summary: [],
    series: [],
    table: {
      primaryHeader: "When",
      headers: ["Source", "Customer", "Product", "Amount", "Status"],
      emptyLabel: "No transactions in the past 30 days.",
      rows: transactions,
    },
  };

  return [
    {
      id: "combined-sales", title: "Combined Sales", appName: included, sourceLabel: "Live sales",
      kind: "bar", seriesLabel: "Revenue", ranges: salesRanges,
    },
    {
      id: "combined-transactions", title: "Combined Transactions", appName: included, sourceLabel: "Past 30 days",
      kind: "table", seriesLabel: "Transactions", showRangeControls: false, showSummary: false,
      ranges: Object.fromEntries(RANGES.map(({ value }) => [value, transactionData])),
    },
  ];
}

function todayRevenue(widgets) {
  const sales = widgets?.find((w) => w.kind !== "table" && w.showSummary !== false);
  return sales?.ranges?.today?.summary?.find((s) => s.label === "Revenue")?.value ?? null;
}

/** True when the dashboard has finished the sign-in, well or badly. */
function isSignInComplete(rawUrl, baseUrl) {
  try {
    const url = new URL(rawUrl);
    return url.origin === new URL(baseUrl).origin && url.pathname === "/auth/desktop/complete";
  } catch {
    return false;
  }
}

/** The dashboard's own JSON 401 ends the sign-in; nothing else does. */
function endsSignIn(status, contentType) {
  return status === 401 && String(contentType || "").includes("json");
}

function validPass(pass, now = Date.now()) {
  return Boolean(pass && typeof pass.token === "string" && pass.token && Date.parse(pass.expiresAt) > now);
}

module.exports = { RANGES, SOURCES, money, count, parseAmount, buildCombined, todayRevenue, isSignInComplete, endsSignIn, validPass };
