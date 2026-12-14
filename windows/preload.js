const { contextBridge, ipcRenderer } = require("electron");

contextBridge.exposeInMainWorld("petpalAPI", {
  platform: process.platform,

  // Persistent data & settings
  loadBootstrap: () => ipcRenderer.invoke("petpal:load-bootstrap"),
  saveStore: (data) => ipcRenderer.invoke("petpal:save-store", data),
  saveSettings: (patch) => ipcRenderer.invoke("petpal:save-settings", patch),
  getKeys: () => ipcRenderer.invoke("petpal:get-keys"),
  setKey: (provider, value) => ipcRenderer.invoke("petpal:set-key", { provider, value }),
  savePetImage: (dataUrl) => ipcRenderer.invoke("petpal:save-pet-image", dataUrl),
  clearPetImage: (presetEmoji) => ipcRenderer.invoke("petpal:clear-pet-image", presetEmoji),

  // Window & Pet controls
  openPanel: (tab) => ipcRenderer.send("petpal:open-panel", tab),
  openQuickCapture: () => ipcRenderer.send("petpal:open-quick-capture"),
  closeQuickCapture: () => ipcRenderer.send("petpal:close-quick-capture"),
  setPetIgnoreMouse: (ignore) => ipcRenderer.send("petpal:pet-ignore-mouse", ignore),
  movePetBy: (dx, dy) => ipcRenderer.send("petpal:move-pet-by", { dx, dy }),
  getPetBounds: () => ipcRenderer.invoke("petpal:get-pet-bounds"),
  setPetPosition: (x, y) => ipcRenderer.send("petpal:set-pet-pos", { x, y }),
  showPetContextMenu: () => ipcRenderer.send("petpal:show-pet-context-menu"),
  togglePetVisible: () => ipcRenderer.send("petpal:toggle-pet-visible"),
  hidePetForMinutes: (minutes) => ipcRenderer.send("petpal:hide-pet-minutes", minutes),
  setReminderTopmost: (active) => ipcRenderer.send("petpal:set-reminder-topmost", active),
  notifySystem: (title, body) => ipcRenderer.send("petpal:notify", { title, body }),

  // Cross-window real-time broadcast (pet <-> panel <-> quick-capture)
  broadcastEvent: (type, payload) => ipcRenderer.send("petpal:broadcast", { type, payload }),
  recordLocalKeystroke: () => ipcRenderer.send("petpal:local-keystroke"),

  // CORS-free HTTP/HTTPS request & file export/open
  httpRequest: (opts) => ipcRenderer.invoke("petpal:http-request", opts),
  fetchImageAsDataUrl: (url) => ipcRenderer.invoke("petpal:fetch-image-dataurl", url),
  exportMarkdownFile: (defaultName, content) => ipcRenderer.invoke("petpal:export-markdown", { defaultName, content }),
  pickIcsFile: () => ipcRenderer.invoke("petpal:pick-ics-file"),
  openExternalUrl: (url) => ipcRenderer.send("petpal:open-external", url),

  // Event listeners from Main process
  onBroadcast: (cb) => {
    const handler = (_e, msg) => cb(msg);
    ipcRenderer.on("petpal:event", handler);
    return () => ipcRenderer.removeListener("petpal:event", handler);
  },
  onGlobalKeystroke: (cb) => {
    const handler = () => cb();
    ipcRenderer.on("petpal:keystroke", handler);
    return () => ipcRenderer.removeListener("petpal:keystroke", handler);
  },
  onActiveAppTick: (cb) => {
    const handler = (_e, info) => cb(info);
    ipcRenderer.on("petpal:active-app", handler);
    return () => ipcRenderer.removeListener("petpal:active-app", handler);
  }
});
