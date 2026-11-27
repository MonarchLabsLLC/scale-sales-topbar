// Scale Sales for Windows: a system tray app that shows the Scale.gg
// dashboard's Sales Overview. Click the tray icon for the pop-up; right-click
// for the menu. It also runs on macOS and Linux for development.
"use strict";

const path = require("node:path");
const fs = require("node:fs");
const {
  app, BrowserWindow, Tray, Menu, nativeImage, nativeTheme, ipcMain, session, shell, screen,
} = require("electron");
const { SOURCES, buildCombined, todayRevenue, isSignedInLanding } = require("./stats");

const BASE_URL = process.env.SCALE_BASE_URL || "https://app.scaleplus.gg";
const HOST = new URL(BASE_URL).host;
const PARTITION = "persist:scale-sales";
const POPUP_WIDTH = 620;
const POPUP_HEIGHT = 700;
const BROWSER_UA =
  "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Safari/537.36";
const SNAPSHOT = process.argv.includes("--snapshot");

let tray = null;
let popup = null;
let signInWindow = null;
let refreshTimer = null;

// ---------- settings ----------

const settingsFile = () => path.join(app.getPath("userData"), "settings.json");
const defaults = { source: "groove", refreshMinutes: 5, revenueInTooltip: true };
let settings = { ...defaults };

function loadSettings() {
  try {
    settings = { ...defaults, ...JSON.parse(fs.readFileSync(settingsFile(), "utf8")) };
  } catch {
    settings = { ...defaults };
  }
  if (!SOURCES[settings.source]) settings.source = "groove";
}

function saveSettings(patch) {
  settings = { ...settings, ...patch };
  if (!SOURCES[settings.source]) settings.source = "groove";
  try {
    fs.mkdirSync(path.dirname(settingsFile()), { recursive: true });
    fs.writeFileSync(settingsFile(), JSON.stringify(settings, null, 2));
  } catch (error) {
    console.error("Could not save settings", error);
  }
  scheduleRefresh();
  updateTrayMenu();
  broadcast();
}

// ---------- state ----------

const state = {
  auth: "unknown", // unknown | signedOut | signingIn | signedIn
  feeds: { scalegg: { status: "idle" }, groove: { status: "idle" } },
  projections: { status: "idle" },
  lastUpdated: null,
};

function ses() {
  return session.fromPartition(PARTITION);
}

function publicState() {
  const source = settings.source;
  const feeds = source === "combined" ? ["scalegg", "groove"] : [source];
  let widgets = { status: "loading" };
  if (source !== "combined") {
    widgets = state.feeds[source];
  } else {
    const [a, b] = feeds.map((f) => state.feeds[f]);
    const pending = (s) => s.status === "idle" || s.status === "loading";
    if (pending(a) || pending(b)) widgets = { status: "loading" };
    else if (a.status === "error" && b.status === "error") widgets = { status: "error", error: a.error || b.error };
    else {
      widgets = {
        status: "ready",
        widgets: buildCombined(a.status === "ready" ? a.widgets : null, b.status === "ready" ? b.widgets : null),
        missing: feeds.filter((f) => state.feeds[f].status === "error").map((f) => SOURCES[f].label),
      };
    }
  }
  return {
    auth: state.auth,
    settings,
    sources: SOURCES,
    widgets,
    projections: state.projections,
    lastUpdated: state.lastUpdated,
    loginAtStartup: app.getLoginItemSettings().openAtLogin,
    baseUrl: BASE_URL,
  };
}

function broadcast() {
  if (popup && !popup.isDestroyed()) popup.webContents.send("state", publicState());
  updateTooltip();
}

// ---------- auth ----------

async function hasSessionCookie() {
  const cookies = await ses().cookies.get({ url: BASE_URL });
  return cookies.length > 0;
}

function attachLandingWatcher(win, onLanding) {
  const check = (event, url) => {
    if (isSignedInLanding(url, HOST)) {
      if (event && event.preventDefault) event.preventDefault();
      onLanding();
    }
  };
  win.webContents.on("will-redirect", (event, url) => check(event, url));
  win.webContents.on("will-navigate", (event, url) => check(event, url));
  win.webContents.on("did-navigate", (_event, url) => check(null, url));
}

function signIn() {
  if (signInWindow && !signInWindow.isDestroyed()) {
    signInWindow.show();
    signInWindow.focus();
    return;
  }
  state.auth = "signingIn";
  broadcast();
  signInWindow = new BrowserWindow({
    width: 520,
    height: 760,
    title: "Sign in to Scale.gg",
    icon: appIcon(),
    autoHideMenuBar: true,
    webPreferences: { partition: PARTITION, contextIsolation: true, sandbox: true },
  });
  signInWindow.webContents.setUserAgent(BROWSER_UA);
  // Links that open new windows (help, sign up) go to the real browser.
  signInWindow.webContents.setWindowOpenHandler(({ url }) => {
    shell.openExternal(url);
    return { action: "deny" };
  });
  let done = false;
  attachLandingWatcher(signInWindow, () => {
    if (done) return;
    done = true;
    state.auth = "signedIn";
    const win = signInWindow;
    signInWindow = null;
    if (win && !win.isDestroyed()) win.close();
    refreshAll(true);
    showPopup();
  });
  signInWindow.on("closed", async () => {
    signInWindow = null;
    if (!done) {
      state.auth = (await hasSessionCookie()) ? "signedIn" : "signedOut";
      broadcast();
    }
  });
  signInWindow.loadURL(`${BASE_URL}/login?returnTo=%2F`);
}

let renewal = null;

/** Gets a fresh dashboard session from the Keycloak SSO cookie, with no UI. */
function renewSilently() {
  if (renewal) return renewal;
  renewal = new Promise((resolve) => {
    const win = new BrowserWindow({
      show: false,
      webPreferences: { partition: PARTITION, contextIsolation: true, sandbox: true },
    });
    win.webContents.setUserAgent(BROWSER_UA);
    let settled = false;
    const finish = (ok) => {
      if (settled) return;
      settled = true;
      clearTimeout(timer);
      if (!win.isDestroyed()) win.destroy();
      resolve(ok);
    };
    const timer = setTimeout(() => finish(false), 25_000);
    attachLandingWatcher(win, () => finish(true));
    win.webContents.on("did-finish-load", () => {
      const url = win.webContents.getURL();
      if (isSignedInLanding(url, HOST)) finish(true);
      else if (!url.includes(HOST)) finish(false); // identity provider wants a password
    });
    win.webContents.on("did-fail-load", (_e, code) => {
      if (code !== -3) finish(false); // -3 = aborted on purpose
    });
    win.loadURL(`${BASE_URL}/login?returnTo=%2F`);
  }).then((ok) => {
    renewal = null;
    if (!ok) {
      state.auth = "signedOut";
      broadcast();
    }
    return ok;
  });
  return renewal;
}

async function signOut() {
  try {
    await ses().fetch(`${BASE_URL}/logout`, { redirect: "manual" });
  } catch {
    // Best effort: the local data is cleared below either way.
  }
  await ses().clearStorageData();
  state.auth = "signedOut";
  state.feeds = { scalegg: { status: "idle" }, groove: { status: "idle" } };
  state.projections = { status: "idle" };
  state.lastUpdated = null;
  broadcast();
  updateTrayMenu();
}

// ---------- data ----------

class SignedOut extends Error {}

async function getJSON(pathname, retried = false) {
  let response;
  try {
    response = await ses().fetch(`${BASE_URL}${pathname}`, {
      headers: { Accept: "application/json" },
      cache: "no-store",
    });
  } catch {
    throw new Error("Could not reach Scale.gg. Check your connection.");
  }
  const type = response.headers.get("content-type") || "";
  if (response.status === 401 || response.status === 403 || !type.includes("json")) {
    if (!retried && (await renewSilently())) return getJSON(pathname, true);
    throw new SignedOut();
  }
  const payload = await response.json().catch(() => null);
  if (!response.ok) throw new Error(payload?.error || "");
  return payload;
}

async function loadFeed(feed) {
  const label = SOURCES[feed].label;
  if (state.feeds[feed].status !== "ready") state.feeds[feed] = { status: "loading" };
  broadcast();
  const zone = Intl.DateTimeFormat().resolvedOptions().timeZone || "UTC";
  const query = feed === "scalegg" ? `?timeZone=${encodeURIComponent(zone)}` : "";
  try {
    const payload = await getJSON(`/api/stats/${feed}${query}`);
    if (!Array.isArray(payload?.widgets)) throw new Error(payload?.error || "");
    state.feeds[feed] = { status: "ready", widgets: payload.widgets };
    state.lastUpdated = Date.now();
  } catch (error) {
    state.feeds[feed] =
      error instanceof SignedOut
        ? { status: "idle" }
        : { status: "error", error: error.message || `${label} sales reporting is temporarily unavailable.` };
  }
  broadcast();
}

async function loadProjections() {
  const fallback = "The Groove.cm forecast is temporarily unavailable.";
  if (state.projections.status !== "ready") state.projections = { status: "loading" };
  broadcast();
  try {
    const payload = await getJSON("/api/stats/groove/projections");
    if (!payload?.projections || !Array.isArray(payload.projections.windows)) throw new Error(payload?.error || fallback);
    state.projections = { status: "ready", projections: payload.projections };
  } catch (error) {
    state.projections =
      error instanceof SignedOut ? { status: "idle" } : { status: "error", error: error.message || fallback };
  }
  broadcast();
}

async function refreshAll(force = false, includeForecast = false) {
  if (state.auth !== "signedIn") return;
  const feeds = settings.source === "combined" ? ["scalegg", "groove"] : [settings.source];
  const jobs = feeds
    .filter((f) => force || state.feeds[f].status === "idle")
    .map((f) => loadFeed(f));
  if (includeForecast) jobs.push(loadProjections());
  await Promise.all(jobs);
}

function scheduleRefresh() {
  clearInterval(refreshTimer);
  const minutes = Number(settings.refreshMinutes) || 0;
  if (minutes > 0) refreshTimer = setInterval(() => refreshAll(true), minutes * 60_000);
}

// ---------- tray and pop-up ----------

function assetPath(name) {
  return path.join(__dirname, "..", "assets", name);
}

function appIcon() {
  return nativeImage.createFromPath(assetPath("app-icon.png"));
}

function trayIcon() {
  if (process.platform === "darwin") {
    const image = nativeImage.createFromPath(assetPath("tray-black-16.png"));
    image.addRepresentation({ scaleFactor: 2, buffer: fs.readFileSync(assetPath("tray-black-32.png")) });
    image.setTemplateImage(true);
    return image;
  }
  // Windows: white on a dark taskbar, black on a light one.
  const color = nativeTheme.shouldUseDarkColors ? "white" : "black";
  const image = nativeImage.createFromPath(assetPath(`tray-${color}-16.png`));
  image.addRepresentation({ scaleFactor: 2, buffer: fs.readFileSync(assetPath(`tray-${color}-32.png`)) });
  return image;
}

function updateTooltip() {
  if (!tray) return;
  let text = "Scale Sales";
  if (state.auth === "signedIn" && settings.revenueInTooltip) {
    const view = publicState().widgets;
    const revenue = view.status === "ready" ? todayRevenue(view.widgets) : null;
    if (revenue) text = `Scale Sales — ${SOURCES[settings.source].label} today: ${revenue}`;
  } else if (state.auth !== "signedIn") {
    text = "Scale Sales — click to sign in";
  }
  tray.setToolTip(text);
}

function updateTrayMenu() {
  if (!tray) return;
  const signedIn = state.auth === "signedIn";
  const menu = Menu.buildFromTemplate([
    { label: "Show Sales", click: () => showPopup() },
    { type: "separator" },
    ...Object.entries(SOURCES).map(([id, source]) => ({
      label: source.picker,
      type: "radio",
      checked: settings.source === id,
      click: () => {
        saveSettings({ source: id });
        refreshAll(false);
      },
    })),
    { type: "separator" },
    {
      label: "Open Scale Sales when I sign in to Windows",
      type: "checkbox",
      checked: app.getLoginItemSettings().openAtLogin,
      click: (item) => app.setLoginItemSettings({ openAtLogin: item.checked }),
    },
    { label: "Open Scale.gg Dashboard", click: () => shell.openExternal(BASE_URL) },
    signedIn
      ? { label: "Sign Out", click: () => signOut() }
      : { label: "Sign In…", click: () => signIn() },
    { type: "separator" },
    { label: "Quit Scale Sales", click: () => app.quit() },
  ]);
  tray.removeAllListeners("right-click");
  tray.on("right-click", () => tray.popUpContextMenu(menu));
}

function createPopup() {
  popup = new BrowserWindow({
    width: POPUP_WIDTH,
    height: POPUP_HEIGHT,
    show: false,
    frame: false,
    resizable: false,
    movable: false,
    minimizable: false,
    maximizable: false,
    fullscreenable: false,
    skipTaskbar: true,
    alwaysOnTop: true,
    transparent: false,
    backgroundColor: "#f7f7f3",
    webPreferences: {
      preload: path.join(__dirname, "preload.js"),
      contextIsolation: true,
      sandbox: true,
    },
  });
  popup.loadFile(path.join(__dirname, "popup.html"));
  popup.on("blur", () => {
    if (!SNAPSHOT && popup && !popup.webContents.isDevToolsOpened()) popup.hide();
  });
  popup.webContents.setWindowOpenHandler(({ url }) => {
    shell.openExternal(url);
    return { action: "deny" };
  });
}

function positionPopup() {
  const trayBounds = tray.getBounds();
  const display = screen.getDisplayNearestPoint({ x: trayBounds.x, y: trayBounds.y });
  const area = display.workArea;
  let x = Math.round(trayBounds.x + trayBounds.width / 2 - POPUP_WIDTH / 2);
  // Taskbar at the bottom (Windows default) → open upward; menu bar at top → downward.
  let y = trayBounds.y > area.y + area.height / 2
    ? Math.round(trayBounds.y - POPUP_HEIGHT - 8)
    : Math.round(trayBounds.y + trayBounds.height + 6);
  if (!trayBounds.width) {
    // Some Linux trays report no bounds: use the bottom-right corner.
    x = area.x + area.width - POPUP_WIDTH - 12;
    y = area.y + area.height - POPUP_HEIGHT - 12;
  }
  x = Math.min(Math.max(x, area.x + 8), area.x + area.width - POPUP_WIDTH - 8);
  y = Math.min(Math.max(y, area.y + 8), area.y + area.height - POPUP_HEIGHT - 8);
  popup.setPosition(x, y, false);
}

function showPopup() {
  if (!popup || popup.isDestroyed()) createPopup();
  positionPopup();
  popup.show();
  popup.focus();
  broadcast();
  const stale = !state.lastUpdated || Date.now() - state.lastUpdated > 60_000;
  refreshAll(stale);
}

function togglePopup() {
  if (popup && popup.isVisible()) popup.hide();
  else showPopup();
}

// ---------- IPC from the pop-up ----------

ipcMain.handle("get-state", () => publicState());
ipcMain.handle("sign-in", () => signIn());
ipcMain.handle("sign-out", () => signOut());
ipcMain.handle("refresh", (_e, includeForecast) => refreshAll(true, includeForecast));
ipcMain.handle("load-forecast", () => {
  if (state.projections.status === "idle" || state.projections.status === "error") return loadProjections();
  return null;
});
ipcMain.handle("set-settings", (_e, patch) => {
  const allowed = {};
  if (patch && SOURCES[patch.source]) allowed.source = patch.source;
  if (patch && [0, 1, 5, 15, 30].includes(Number(patch.refreshMinutes))) allowed.refreshMinutes = Number(patch.refreshMinutes);
  if (patch && typeof patch.revenueInTooltip === "boolean") allowed.revenueInTooltip = patch.revenueInTooltip;
  if (patch && typeof patch.loginAtStartup === "boolean") app.setLoginItemSettings({ openAtLogin: patch.loginAtStartup });
  saveSettings(allowed);
  refreshAll(false);
});
ipcMain.handle("open-external", (_e, url) => {
  const allowed = [BASE_URL, ...Object.values(SOURCES).map((s) => s.href).filter(Boolean)];
  if (allowed.some((prefix) => String(url).startsWith(prefix))) shell.openExternal(url);
});
ipcMain.handle("quit", () => app.quit());

// ---------- developer snapshot ----------

async function snapshot() {
  const sample = require("./sample-data.json");
  state.auth = "signedIn";
  state.feeds.groove = { status: "ready", widgets: sample.groove.widgets };
  state.feeds.scalegg = { status: "ready", widgets: sample.scalegg.widgets };
  state.projections = { status: "ready", projections: sample.projections.projections };
  state.lastUpdated = Date.now();
  const outDir = process.env.SNAPSHOT_DIR || path.join(__dirname, "..", "snapshots");
  fs.mkdirSync(outDir, { recursive: true });
  createPopup();
  popup.setPosition(40, 40);
  popup.showInactive();
  await new Promise((r) => popup.webContents.once("did-finish-load", r));
  for (const [source, tab] of [["groove", "sales"], ["combined", "sales"], ["groove", "forecast"], ["scalegg", "sales"]]) {
    settings.source = source;
    broadcast();
    await popup.webContents.executeJavaScript(`window.__setTab && window.__setTab(${JSON.stringify(tab)})`);
    await new Promise((r) => setTimeout(r, 400));
    const image = await popup.webContents.capturePage();
    fs.writeFileSync(path.join(outDir, `${source}-${tab}.png`), image.toPNG());
  }
  state.auth = "signedOut";
  broadcast();
  await new Promise((r) => setTimeout(r, 300));
  fs.writeFileSync(path.join(outDir, "signed-out.png"), (await popup.webContents.capturePage()).toPNG());
  app.quit();
}

// ---------- start ----------

if (!SNAPSHOT && !app.requestSingleInstanceLock()) {
  app.quit();
} else {
  app.on("second-instance", () => showPopup());
  if (process.platform === "darwin") app.dock?.hide();
  app.setAppUserModelId("gg.scale.salestray");

  app.whenReady().then(async () => {
    loadSettings();
    if (SNAPSHOT) return snapshot();

    tray = new Tray(trayIcon());
    tray.on("click", () => togglePopup());
    nativeTheme.on("updated", () => tray.setImage(trayIcon()));
    updateTrayMenu();
    updateTooltip();
    createPopup();

    state.auth = (await hasSessionCookie()) ? "signedIn" : "signedOut";
    updateTrayMenu();
    broadcast();
    scheduleRefresh();
    if (state.auth === "signedIn") refreshAll(true);
    else showPopup(); // First run: show the sign-in prompt right away.
  });

  // A tray app keeps running with no windows open.
  app.on("window-all-closed", (event) => event.preventDefault?.());
}
