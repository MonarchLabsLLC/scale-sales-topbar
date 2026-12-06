"use strict";
const { contextBridge, ipcRenderer } = require("electron");

// The only bridge between the pop-up page and the app. No Node access.
contextBridge.exposeInMainWorld("scale", {
  getMessages: () => ipcRenderer.invoke("interface-messages"),
  getState: () => ipcRenderer.invoke("get-state"),
  onState: (callback) => ipcRenderer.on("state", (_event, state) => callback(state)),
  signIn: () => ipcRenderer.invoke("sign-in"),
  signOut: () => ipcRenderer.invoke("sign-out"),
  refresh: (includeForecast) => ipcRenderer.invoke("refresh", Boolean(includeForecast)),
  loadForecast: () => ipcRenderer.invoke("load-forecast"),
  setSettings: (patch) => ipcRenderer.invoke("set-settings", patch),
  openExternal: (url) => ipcRenderer.invoke("open-external", url),
  quit: () => ipcRenderer.invoke("quit"),
});
