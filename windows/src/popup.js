// The tray pop-up. Renders the same cards as the dashboard's Sales Overview.
// All server text is inserted with textContent, never as HTML.
"use strict";

const ui = window.scaleInterface;
const text = ui.text;

const RANGES = [
  ["today", "Today"],
  ["yesterday", "Yesterday"],
  ["7d", "Last 7 days"],
  ["14d", "Last 14 days"],
  ["30d", "Last 30 days"],
];
const CATEGORIES = [
  ["monthly", "Monthly", "#2f421e"],
  ["quarterly", "Quarterly", "#4b7a2b"],
  ["annual", "Annual", "#629637"],
  ["payment_plan", "Payment plans", "#a5c96f"],
  ["other", "Other", "#dceeb1"],
];

let state = null;
let tab = "sales"; // sales | forecast | settings
const widgetRanges = {}; // widget id → selected range
let forecastDays = 30;
let forecastExpected = false;
let refreshing = false;

// ---------- tiny DOM helper ----------

function el(tag, attrs = {}, children = []) {
  const node = document.createElement(tag);
  for (const [key, value] of Object.entries(attrs)) {
    if (value === undefined || value === null || value === false) continue;
    if (key === "class") node.className = value;
    else if (key === "text") node.textContent = value;
    else if (key.startsWith("on")) node.addEventListener(key.slice(2), value);
    else node.setAttribute(key, value === true ? "" : value);
  }
  for (const child of [].concat(children)) {
    if (child === null || child === undefined || child === false) continue;
    node.append(child instanceof Node ? child : document.createTextNode(String(child)));
  }
  return node;
}

const SVG_NS = "http://www.w3.org/2000/svg";
function svg(tag, attrs = {}, children = []) {
  const node = document.createElementNS(SVG_NS, tag);
  for (const [key, value] of Object.entries(attrs)) {
    if (key === "text") node.textContent = value;
    else node.setAttribute(key, value);
  }
  for (const child of children) node.append(child);
  return node;
}

function icon(paths) {
  return svg("svg", { viewBox: "0 0 24 24", fill: "none", stroke: "currentColor", "stroke-width": "2", "stroke-linecap": "round", "stroke-linejoin": "round" },
    paths.map((d) => svg("path", { d })));
}

function money(value, currency = "USD") {
  try {
    return new Intl.NumberFormat(document.documentElement.lang || "en-US", { style: "currency", currency }).format(Number.isFinite(value) ? value : 0);
  } catch {
    return `${currency} ${Number(value || 0).toFixed(2)}`;
  }
}

// ---------- pieces ----------

function header() {
  const source = state.settings.source;
  const hasForecast = source !== "scalegg";
  const select = el("select", {
    class: "source",
    "aria-label": text("Sales source"),
    onchange: (e) => window.scale.setSettings({ source: e.target.value }),
  }, Object.entries(state.sources).map(([id, s]) => el("option", { value: id, selected: id === source, text: text(s.picker) })));

  const tabs = hasForecast
    ? el("div", { class: "tabs", role: "tablist" }, [
        el("button", { class: tab === "sales" ? "active" : "", text: text("Sales"), onclick: () => setTab("sales") }),
        el("button", { class: tab === "forecast" ? "active" : "", text: text("Forecast"), onclick: () => setTab("forecast") }),
      ])
    : el("strong", { text: text("Sales"), style: "font-size:13px" });

  return el("div", { class: "header" }, [
    el("span", { class: "chart-icon" }, icon(["M3 3v18h18", "M8 17V9", "M13 17V5", "M18 17v-3"])),
    tabs,
    el("div", { class: "spacer" }),
    select,
    el("button", {
      class: "icon-button" + (refreshing ? " spinning" : ""), title: text("Refresh"),
      onclick: async () => {
        refreshing = true; render();
        await window.scale.refresh(tab === "forecast");
        refreshing = false; render();
      },
    }, icon(["M21 12a9 9 0 1 1-3-6.7L21 8", "M21 3v5h-5"])),
    el("button", {
      class: "icon-button", title: text("Settings"),
      onclick: () => setTab(tab === "settings" ? "sales" : "settings"),
    }, icon(["M12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6Z", "M19.4 15a1.7 1.7 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.7 1.7 0 0 0-1.8-.3 1.7 1.7 0 0 0-1 1.5V21a2 2 0 1 1-4 0v-.1a1.7 1.7 0 0 0-1.1-1.5 1.7 1.7 0 0 0-1.8.3l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1a1.7 1.7 0 0 0 .3-1.8 1.7 1.7 0 0 0-1.5-1H3a2 2 0 1 1 0-4h.1a1.7 1.7 0 0 0 1.5-1.1 1.7 1.7 0 0 0-.3-1.8l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1a1.7 1.7 0 0 0 1.8.3H9a1.7 1.7 0 0 0 1-1.5V3a2 2 0 1 1 4 0v.1a1.7 1.7 0 0 0 1 1.5 1.7 1.7 0 0 0 1.8-.3l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.7 1.7 0 0 0-.3 1.8V9a1.7 1.7 0 0 0 1.5 1H21a2 2 0 1 1 0 4h-.1a1.7 1.7 0 0 0-1.5 1Z"])),
  ]);
}

function card(title, badge, appName, body) {
  return el("section", { class: "card" }, [
    el("header", { class: "card-header" }, [
      el("span", { class: "card-title", text: title }),
      badge ? el("span", { class: "badge", text: badge }) : null,
      el("span", { class: "card-app", text: appName || "" }),
    ]),
    el("div", { class: "card-body" }, body),
  ]);
}

function pills(options, value, onChange) {
  return el("div", { class: "pills" }, options.map(([v, label]) =>
    el("button", { class: v === value ? "active" : "", text: text(label), onclick: () => onChange(v) })));
}

function summary(items) {
  return el("dl", { class: "summary", style: "margin:0" }, items.map((item) => {
    let value = item.value;
    // Dashboard feeds compute these four first-party summary fields in USD.
    if (["Revenue", "Net / Profit", "Profit", "Your Net"].includes(item.label)) {
      const amount = Number(value.replace(/[$,]/g, ""));
      if (Number.isFinite(amount)) value = money(amount, "USD");
    }
    return el("div", {}, [
      el("dd", { class: "value", style: "margin:0", text: value, title: value }),
      el("dt", { class: "label", text: text(item.label) }),
    ]);
  }));
}

/** A bar chart; `stacks` lets the forecast draw one colored segment per category. */
function barChart(points, { seriesLabel = "Revenue", stacks = null, currency = "USD" } = {}) {
  const wrap = el("div", { class: "chart" });
  const width = 560;
  const height = 180;
  const bottom = 22;
  const plot = height - bottom;
  const totals = points.map((p) => (stacks ? stacks.reduce((t, [key]) => t + (p.values[key] || 0), 0) : p.value));
  const max = Math.max(0, ...totals);
  const chart = svg("svg", { viewBox: `0 0 ${width} ${height}`, preserveAspectRatio: "none" });
  for (let i = 0; i <= 3; i++) {
    const y = (plot * i) / 3;
    chart.append(svg("line", { class: "grid", x1: 0, x2: width, y1: y, y2: y }));
  }
  const slot = points.length ? width / points.length : width;
  const barWidth = Math.min(64, slot * 0.7);
  const tooltip = el("div", { class: "tooltip", style: "display:none" });
  points.forEach((point, index) => {
    const x = slot * index + (slot - barWidth) / 2;
    let y = plot;
    const segments = stacks ? stacks.map(([key, , color]) => [point.values[key] || 0, color]) : [[point.value, "var(--pink)"]];
    segments.forEach(([value, color], segmentIndex) => {
      if (!max || value <= 0) return;
      const h = (value / max) * (plot - 6);
      y -= h;
      const isTop = segments.slice(segmentIndex + 1).every(([v]) => !v);
      const rect = svg("rect", { class: "bar", x, y, width: barWidth, height: h, rx: isTop ? 4 : 0, style: `fill:${color}` });
      rect.addEventListener("mouseenter", () => {
        tooltip.textContent = `${point.label} · ${seriesLabel}: ${money(totals[index], currency)}`;
        tooltip.style.display = "block";
        tooltip.style.left = `${((x + barWidth / 2) / width) * 100}%`;
        tooltip.style.top = `${(y / height) * 100}%`;
      });
      rect.addEventListener("mouseleave", () => { tooltip.style.display = "none"; });
      chart.append(rect);
    });
    // Thin labels out when there are many bars.
    const every = Math.ceil(points.length / 10);
    if (index % every === 0) {
      chart.append(svg("text", { class: "axis-label", x: slot * index + slot / 2, y: height - 4, text: point.label }));
    }
  });
  wrap.append(chart, tooltip);
  if (!points.length || !max) wrap.append(el("div", { class: "empty", text: points.length ? "" : text("No sales in this period.") }));
  return wrap;
}

function transactionDate(table, row) {
  if (table.primaryHeader !== "When") return row.name;
  if (!(row.sortKey > 0)) return row.name === "Date unavailable" ? text(row.name) : row.name;
  const date = new Date(row.sortKey);
  if (!Number.isFinite(date.getTime())) return row.name;
  return date.toLocaleString(document.documentElement.lang, {year:"numeric", month:"short", day:"numeric", hour:"numeric", minute:"2-digit", timeZoneName:"short"});
}

function transactionsTable(table) {
  const head = el("tr", {}, [el("th", { text: text(table.primaryHeader) }), ...table.headers.map((h) => el("th", { text: text(h) }))]);
  const rows = table.rows.length
    ? table.rows.map((row) => el("tr", { class: row.tone ? `tone-${row.tone}` : "" }, [
        el("td", { text: transactionDate(table, row), title: transactionDate(table, row) }),
        ...row.cells.map((cell, i) => {
          let value = cell;
          if (["Status", "Type"].includes(table.headers[i])) value = cell.split(" · ").map(part => text(part)).join(" · ");
          if (table.headers[i] === "Amount") value = cell.replace(/^(Plan amount|Attempted amount):/, (_, label) => text(label) + ":");
          return el("td", { text: value, title: value });
        }),
      ]))
    : [el("tr", {}, [el("td", { class: "empty", colspan: table.headers.length + 1, text: text(table.emptyLabel) })])];
  return el("table", {}, [el("thead", {}, head), el("tbody", {}, rows)]);
}

function widgetCard(widget) {
  const range = widgetRanges[widget.id] || "today";
  const data = widget.ranges[range] || Object.values(widget.ranges)[0] || { summary: [], series: [] };
  const body = [];
  if (widget.showRangeControls !== false) {
    body.push(pills(RANGES, range, (v) => { widgetRanges[widget.id] = v; render(); }));
  }
  if (widget.showSummary !== false && data.summary?.length) body.push(summary(data.summary));
  if (widget.kind === "table") {
    if (data.table) body.push(transactionsTable(data.table));
  } else {
    body.push(barChart(data.series || [], { seriesLabel: text(widget.seriesLabel) }));
  }
  return card(text(widget.title), text(widget.sourceLabel), widget.appName, body);
}

function loading(label) {
  return el("div", { class: "card state" }, [el("div", { class: "loader" }), el("div", { class: "message", text: text(label) })]);
}

function errorCard(title, message, retry, open) {
  return el("div", { class: "card state" }, [
    el("div", { class: "title", text: title }),
    el("div", { class: "message", text: message }),
    el("div", { style: "display:flex;gap:8px" }, [
      el("button", { class: "primary", text: text("Retry"), onclick: retry }),
      open ? el("button", { class: "secondary", text: open.label, onclick: () => window.scale.openExternal(open.href) }) : null,
    ]),
  ]);
}

function salesView() {
  const source = state.settings.source;
  const meta = state.sources[source];
  const view = state.widgets;
  if (!view || view.status === "idle" || view.status === "loading") return [loading(text("Loading {source} sales", {source: text(meta.label)}))];
  if (view.status === "error") {
    return [errorCard(text("Could not load sales from {source}.", {source: text(meta.label)}), text(view.error || ""), () => window.scale.refresh(false),
      meta.href ? { label: text("Open {source}", {source: text(meta.label)}), href: meta.href } : null)];
  }
  const out = [];
  if (view.missing?.length) {
    out.push(el("div", { class: "notice", text: text("Totals exclude unavailable sales from {source}.", {source: new Intl.ListFormat(document.documentElement.lang).format(view.missing)}) }));
  }
  for (const widget of view.widgets || []) out.push(widgetCard(widget));
  return out;
}

function forecastView() {
  const p = state.projections;
  const out = [];
  if (state.settings.source === "combined") {
    out.push(el("div", { class: "muted", text: text("The forecast covers GrooveSell subscriptions and payment plans. ScalePay does not have a forecast yet.") }));
  }
  if (!p || p.status === "idle" || p.status === "loading") return [...out, loading(text("Loading Groove.cm forecast"))];
  if (p.status === "error") return [...out, errorCard(text("The Groove.cm forecast could not be loaded"), text(p.error || ""), () => window.scale.loadForecast())];
  const projections = p.projections;
  const window_ = projections.windows.find((w) => w.days === forecastDays) || projections.windows[0];
  if (!projections.hasUsed || !window_) {
    return [...out, card(text("Revenue Forecast"), text("GrooveSell recurring"), "Groove.cm",
      [el("div", { class: "state", style: "min-height:120px" }, [el("div", { class: "message", text: text("No subscriptions or payment plans are scheduled in GrooveSell yet.") })])])];
  }
  const mode = forecastExpected ? "expected" : "scheduled";
  const body = [
    pills(projections.windows.map((w) => [w.days, text("Next {count} days", {count:w.days})]), window_.days, (v) => { forecastDays = v; render(); }),
    el("div", { class: "forecast-stats" }, [
      stat(money(window_.totals.scheduled, projections.currency), "Scheduled"),
      stat(money(window_.totals.expected, projections.currency), "Expected"),
      stat(Number(window_.totals.charges).toLocaleString(document.documentElement.lang), "Charges"),
    ]),
    pills([[false, "Scheduled"], [true, "Expected"]], forecastExpected, (v) => { forecastExpected = v; render(); }),
    barChart(window_.bars.map((bar) => ({ label: bar.label, values: bar[mode] || {} })), {
      seriesLabel: text(forecastExpected ? "Expected" : "Scheduled"), stacks: CATEGORIES, currency: projections.currency,
    }),
    el("div", { class: "legend" }, CATEGORIES.map(([, label, color]) => el("span", {}, [el("i", { style: `background:${color}` }), text(label)]))),
  ];
  if (window_.products?.length) {
    body.push(el("div", { class: "products" }, [
      el("strong", { text: text("Top products"), style: "font-size:12.5px" }),
      ...window_.products.slice(0, 5).map((product) => el("div", { class: "row" }, [
        el("span", { text: product.name, title: product.name }),
        el("strong", { text: money(forecastExpected ? product.expected : product.scheduled, projections.currency) }),
      ])),
    ]));
  }
  if (projections.pastDueSubscriptions > 0) {
    const n = projections.pastDueSubscriptions;
    body.push(el("div", { class: "muted", text: text("Excluded overdue subscriptions: {count}", {count:n}) }));
  }
  out.push(card(text("Revenue Forecast"), text("GrooveSell recurring"), "Groove.cm", body));
  return out;
}

function stat(value, label) {
  return el("div", {}, [el("div", { class: "value", style: "font-size:19px;font-weight:700", text: value }), el("div", { class: "muted", text: text(label) })]);
}

function languagePicker() {
  return el("label", {}, [
    text("Language"),
    el("select", { onchange: event => {
      state.settings.interfaceLanguage = event.target.value;
      ui.changeLanguage(event.target.value);
      render();
      document.getElementById("ui-language")?.focus();
    }, id: "ui-language" }, ui.options().map(([tag, name]) =>
      el("option", { value: tag, lang: tag, selected: ui.selection() === tag, text: name }))),
  ]);
}

function settingsView() {
  const s = state.settings;
  return [card(text("Preferences"), null, "Scale Sales", [
    el("fieldset", { class: "settings" }, [
      el("legend", { text: text("Show sales from") }),
      ...[["groove", "Groove.cm — GrooveSell"], ["scalegg", "ScalePay — Affiliate Marketplace"], ["combined", "Both — Combined ScalePay + Groove.cm"]].map(([id, label]) =>
        el("label", {}, [el("input", { type: "radio", name: "source", checked: s.source === id, onchange: () => window.scale.setSettings({ source: id }) }), text(label)])),
    ]),
    el("fieldset", { class: "settings" }, [
      el("legend", { text: text("Tray icon") }),
      el("label", {}, [el("input", { type: "checkbox", checked: s.revenueInTooltip, onchange: (e) => window.scale.setSettings({ revenueInTooltip: e.target.checked })  }), text("Show today's revenue when I point at the icon")]),
      el("label", {}, [text("Refresh sales every") + " ",
        el("select", { onchange: (e) => window.scale.setSettings({ refreshMinutes: Number(e.target.value) }) },
          [[1, "1 minute"], [5, "5 minutes"], [15, "15 minutes"], [30, "30 minutes"], [0, "Only when I open it"]].map(([v, label]) =>
            el("option", { value: v, selected: Number(s.refreshMinutes) === v, text: text(label) })))]),
    ]),
    el("fieldset", { class: "settings" }, [
      el("legend", { text: text("General") }),
      languagePicker(),
      el("label", {}, [el("input", { type: "checkbox", checked: state.loginAtStartup, onchange: (e) => window.scale.setSettings({ loginAtStartup: e.target.checked }) }), text("Open Scale Sales when I sign in to my computer")]),
    ]),
    el("div", { style: "display:flex;gap:8px;align-items:center" }, [
      el("span", { class: "muted", style: "flex:1", text: state.auth === "signedIn" ? text("Signed in to Scale.gg") : text("Not signed in") }),
      state.auth === "signedIn"
        ? el("button", { class: "secondary", text: text("Sign out"), onclick: () => window.scale.signOut() })
        : el("button", { class: "primary", text: text("Sign in"), onclick: () => window.scale.signIn() }),
      el("button", { class: "secondary", text: text("Quit"), onclick: () => window.scale.quit() }),
    ]),
  ])];
}

function signedOutView() {
  return el("div", { class: "signed-out" }, [
    el("img", { src: "../assets/tray-black-64.png", alt: "" }),
    el("h1", { text: text("Scale Sales") }),
    el("p", { text: text("Sign in with your Scale.gg account to see your GrooveSell and ScalePay sales from the system tray.") }),
    el("button", {
      class: "primary",
      text: state.auth === "signingIn" ? text("Finish signing in…") : text("Sign in to Scale.gg"),
      onclick: () => window.scale.signIn(),
    }),
    el("p", { class: "muted", text: text("You stay signed in for 30 days.") }),
    languagePicker(),
    el("button", { class: "link", text: text("Quit"), onclick: () => window.scale.quit() }),
  ]);
}

function footer() {
  const updated = state.lastUpdated
    ? text("Updated {time}", {time: new Date(state.lastUpdated).toLocaleTimeString(document.documentElement.lang, { hour: "numeric", minute: "2-digit" })})
    : text("Live from Scale.gg");
  return el("div", { class: "footer" }, [
    el("span", { text: updated }),
    el("button", { class: "link", text: text("Open dashboard"), onclick: () => window.scale.openExternal(state.baseUrl) }),
  ]);
}

// ---------- render ----------

function setTab(next) {
  tab = next;
  if (tab === "forecast") window.scale.loadForecast();
  render();
}
window.__setTab = setTab;

function render() {
  const app = document.getElementById("app");
  if (!state) return;
  ui.setProfileLanguage(state.auth === "signedIn" ? state.uiLocale : undefined, state.settings.interfaceLanguage);
  const scrollTop = app.querySelector(".body")?.scrollTop ?? 0;
  app.replaceChildren();
  if (state.auth !== "signedIn") {
    app.append(signedOutView());
    return;
  }
  if (tab === "forecast" && state.settings.source === "scalegg") tab = "sales";
  const body = el("div", { class: "body" },
    tab === "settings" ? settingsView() : tab === "forecast" ? forecastView() : salesView());
  app.append(header(), body, footer());
  body.scrollTop = scrollTop;
}

window.scale.getMessages().then(messages => {
  ui.setCatalog(messages);
  let receivedUpdate = false;
  window.scale.onState(next => { receivedUpdate = true; state = next; render(); });
  window.scale.getState().then(next => {
    if (!receivedUpdate) { state = next; render(); }
  });
});
document.addEventListener("keydown", (e) => { if (e.key === "Escape") window.close(); });
