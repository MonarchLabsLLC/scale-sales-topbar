// Scale Sales for Windows: a system tray app that shows the Scale.gg
// dashboard's Sales Overview. Click the tray icon for the pop-up; right-click
// for the menu. It also runs on macOS and Linux for development.
"use strict";

const path = require("node:path");
const crypto = require("node:crypto");
const fs = require("node:fs");
const {
  app, BrowserWindow, Tray, Menu, nativeImage, nativeTheme, ipcMain, net, safeStorage, session, shell, screen,
} = require("electron");
const { SOURCES, buildCombined, todayRevenue, isSignInComplete, endsSignIn, validPass } = require("./stats");

const BASE_URL = process.env.SCALE_BASE_URL || "https://app.scaleplus.gg";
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

const catalogFile = app.isPackaged ? path.join(process.resourcesPath, "sales-messages.json")
  : path.join(__dirname, "../../Sources/ScaleSalesTopbar/Resources/sales-messages.json");
const interfaceMessages = JSON.parse(fs.readFileSync(catalogFile, "utf8"));
function label(message, values = {}) {
  const language = settings.interfaceLanguage && settings.interfaceLanguage !== "profile" ? settings.interfaceLanguage : profileLanguage;
  const localized = interfaceMessages[language]?.[message] ?? message;
  return localized.replace(/\{(\w+)\}/g, (original, key) => Object.hasOwn(values, key) ? values[key] : original);
}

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

let profileLanguage;
let previousProfileToken;
let lastProfileCheck = 0;
async function readProfileLanguage() {
  const token = pass?.token;
  if (!validPass(pass)) return;
  if (token === previousProfileToken && Date.now() - lastProfileCheck < 60_000) return;
  previousProfileToken = token;
  lastProfileCheck = Date.now();
  try {
    const response = await api("/api/desktop/v1/me", {
      headers: { Accept: "application/json", Authorization: `Bearer ${token}` },
      signal: AbortSignal.timeout(5_000),
      redirect: "error",
    });
    const data = response.ok ? await response.json() : null;
    if (pass?.token !== token || !["en", "fr-FR", "es-ES", "de-DE", "it-IT"].includes(data?.uiLocale)) return;
    profileLanguage = data.uiLocale;
    updateTrayMenu();
    updateTooltip();
    broadcast();
  } catch { /* The local choice and sales stay available offline. */ }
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
    uiLocale: state.auth === "signedIn" ? profileLanguage : undefined,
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

// The dashboard gives this computer a 30-day pass. Windows encrypts it for the
// signed-in Windows user; it stays in place when the app is updated.
let pass = null;
const passFile = () => path.join(app.getPath("userData"), "pass.bin");

function loadPass() {
  try {
    const stored = JSON.parse(safeStorage.decryptString(fs.readFileSync(passFile())));
    pass = validPass(stored) ? stored : null;
  } catch {
    pass = null;
  }
}

function savePass(next) {
  if (!safeStorage.isEncryptionAvailable()) throw new Error("Secure storage is not available.");
  fs.mkdirSync(path.dirname(passFile()), { recursive: true });
  const temporary = `${passFile()}.tmp`;
  fs.writeFileSync(temporary, safeStorage.encryptString(JSON.stringify(next)), { mode: 0o600 });
  fs.renameSync(temporary, passFile());
  pass = next;
}

function clearPass() {
  pass = null;
  fs.rmSync(passFile(), { force: true });
}

/** The dashboard refused this pass, or its 30 days are over. A newer pass is left alone. */
function forgetPass(token) {
  if (pass?.token !== token) return;
  profileLanguage = undefined;
  previousProfileToken = undefined;
  clearPass();
  if (state.auth !== "signingIn") state.auth = "signedOut";
  broadcast();
}

function api(pathname, options = {}) {
  return net.fetch(`${BASE_URL}${pathname}`, { ...options, credentials: "omit", cache: "no-store" });
}

async function endPass(token) {
  try {
    await api("/api/desktop/v1/logout", {
      method: "POST",
      headers: { Authorization: `Bearer ${token}` },
      signal: AbortSignal.timeout(8_000),
    });
  } catch {
    // Best effort: the pass is gone from this computer either way.
  }
}

async function exchange(code, verifier) {
  const response = await api("/api/desktop/v1/exchange", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ code, verifier }),
    signal: AbortSignal.timeout(30_000),
  });
  const reply = await response.json().catch(() => null);
  if (!response.ok || !validPass(reply)) throw new Error("Sign-in did not finish.");
  return { token: reply.token, expiresAt: reply.expiresAt };
}

async function finishSignIn(url, verifier) {
  let next = null;
  try {
    const code = new URL(url).searchParams.get("code");
    if (!code) throw new Error("Sign-in did not finish.");
    next = await exchange(code, verifier);
    // Signed out, or a new sign-in started, while the code was redeemed.
    if (state.auth !== "signingIn" || signInWindow) {
      await endPass(next.token);
      return;
    }
    savePass(next);
  } catch (error) {
    console.error("Sign-in failed:", error.message);
    if (next) await endPass(next.token);
    if (!signInWindow) state.auth = pass ? "signedIn" : "signedOut";
    broadcast();
    return;
  }
  state.auth = "signedIn";
  profileLanguage = undefined;
  previousProfileToken = undefined;
  void readProfileLanguage();
  refreshAll(true);
  updateTrayMenu();
  showPopup();
  // The pass replaces the web sign-in, so keep no website cookies.
  await ses().clearStorageData();
}

function signIn() {
  if (signInWindow && !signInWindow.isDestroyed()) {
    signInWindow.show();
    signInWindow.focus();
    return;
  }
  state.auth = "signingIn";
  broadcast();
  const verifier = crypto.randomBytes(32).toString("base64url");
  const challenge = crypto.createHash("sha256").update(verifier).digest("base64url");
  const win = new BrowserWindow({
    width: 520,
    height: 760,
    title: "Sign in to Scale.gg",
    icon: appIcon(),
    autoHideMenuBar: true,
    webPreferences: { partition: PARTITION, contextIsolation: true, sandbox: true },
  });
  signInWindow = win;
  win.webContents.setUserAgent(BROWSER_UA);
  // Links that open new windows (help, sign up) go to the real browser.
  win.webContents.setWindowOpenHandler(({ url }) => {
    shell.openExternal(url);
    return { action: "deny" };
  });
  let done = false;
  const check = (event, url) => {
    if (done || !isSignInComplete(url, BASE_URL)) return;
    done = true;
    event?.preventDefault?.();
    signInWindow = null;
    setImmediate(() => { if (!win.isDestroyed()) win.close(); });
    finishSignIn(url, verifier);
  };
  win.webContents.on("will-redirect", check);
  win.webContents.on("will-navigate", check);
  win.webContents.on("did-navigate", (_event, url) => check(null, url));
  win.on("closed", () => {
    if (done) return;
    signInWindow = null;
    state.auth = pass ? "signedIn" : "signedOut";
    broadcast();
  });
  win.loadURL(`${BASE_URL}/auth/desktop?challenge=${challenge}`).catch(() => {});
}

async function signOut() {
  const token = pass?.token;
  clearPass();
  state.auth = "signedOut";
  profileLanguage = undefined;
  previousProfileToken = undefined;
  state.feeds = { scalegg: { status: "idle" }, groove: { status: "idle" } };
  state.projections = { status: "idle" };
  state.lastUpdated = null;
  broadcast();
  updateTrayMenu();
  if (token) await endPass(token);
  await ses().clearStorageData();
}

// ---------- data ----------

class SignedOut extends Error {}

let lastRequest = Promise.resolve();

/** One request at a time, so two reports never renew the sign-in at once. */
function getJSON(pathname) {
  const result = lastRequest.then(() => fetchJSON(pathname));
  lastRequest = result.catch(() => {});
  return result;
}

async function fetchJSON(pathname) {
  const token = pass?.token;
  if (!token) throw new SignedOut();
  if (!validPass(pass)) {
    forgetPass(token);
    throw new SignedOut();
  }
  let response;
  try {
    response = await api(pathname, {
      headers: { Accept: "application/json", Authorization: `Bearer ${token}` },
      signal: AbortSignal.timeout(45_000),
    });
  } catch {
    throw new Error("Could not reach Scale.gg. Check your connection.");
  }
  if (endsSignIn(response.status, response.headers.get("content-type"))) {
    forgetPass(token);
    throw new SignedOut();
  }
  const payload = await response.json().catch(() => null);
  if (!response.ok || !payload) throw new Error(payload?.error || "");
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
    if (revenue) text = "Scale Sales — " + label("{source} today: {amount}", {source: label(SOURCES[settings.source].label), amount: revenue});
  } else if (state.auth !== "signedIn") {
    text = "Scale Sales — click to sign in";
  }
  tray.setToolTip(text);
}

function updateTrayMenu() {
  if (!tray) return;
  const signedIn = state.auth === "signedIn";
  const menu = Menu.buildFromTemplate([
    { label: label("Show Sales"), click: () => showPopup() },
    { type: "separator" },
    ...Object.entries(SOURCES).map(([id, source]) => ({
      label: label(source.picker),
      type: "radio",
      checked: settings.source === id,
      click: () => {
        saveSettings({ source: id });
        refreshAll(false);
      },
    })),
    { type: "separator" },
    {
      label: label("Open Scale Sales when I sign in to Windows"),
      type: "checkbox",
      checked: app.getLoginItemSettings().openAtLogin,
      click: (item) => app.setLoginItemSettings({ openAtLogin: item.checked }),
    },
    { label: label("Open Scale.gg Dashboard"), click: () => shell.openExternal(BASE_URL) },
    signedIn
      ? { label: label("Sign Out"), click: () => signOut() }
      : { label: label("Sign In…"), click: () => signIn() },
    { type: "separator" },
    { label: label("Quit Scale Sales"), click: () => app.quit() },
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
  if (state.auth === "signedIn" && !SNAPSHOT) void readProfileLanguage();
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

ipcMain.handle("interface-messages", () => interfaceMessages);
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
  if (patch && (["en", "profile"].includes(patch.interfaceLanguage) || Object.hasOwn(interfaceMessages, patch.interfaceLanguage))) {
    allowed.interfaceLanguage = patch.interfaceLanguage;
  }
  if (patch && SOURCES[patch.source]) allowed.source = patch.source;
  if (patch && [0, 1, 5, 15, 30].includes(Number(patch.refreshMinutes))) allowed.refreshMinutes = Number(patch.refreshMinutes);
  if (patch && typeof patch.revenueInTooltip === "boolean") allowed.revenueInTooltip = patch.revenueInTooltip;
  if (patch && typeof patch.loginAtStartup === "boolean") app.setLoginItemSettings({ openAtLogin: patch.loginAtStartup });
  saveSettings(allowed);
  if (Object.keys(allowed).some(key => key !== "interfaceLanguage")) refreshAll(false);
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

    loadPass();
    state.auth = pass ? "signedIn" : "signedOut";
    updateTrayMenu();
    broadcast();
    scheduleRefresh();
    if (state.auth === "signedIn") {
      void readProfileLanguage();
      refreshAll(true);
    }
    else showPopup(); // First run: show the sign-in prompt right away.
  });

  // A tray app keeps running with no windows open.
  app.on("window-all-closed", (event) => event.preventDefault?.());
}
