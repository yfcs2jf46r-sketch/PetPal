// PetPal Mobile Storage & Host Bridge (iPhone iOS Safari / PWA / Android APK WebView)
// Implements the exact same `window.petpalAPI` contract as Windows/macOS using IndexedDB + localStorage.

const DB_NAME = "PetPalMobileDB";
const DB_STORE = "kv";

function openDB() {
  return new Promise((resolve, reject) => {
    const req = indexedDB.open(DB_NAME, 1);
    req.onupgradeneeded = () => {
      if (!req.result.objectStoreNames.contains(DB_STORE)) {
        req.result.createObjectStore(DB_STORE);
      }
    };
    req.onsuccess = () => resolve(req.result);
    req.onerror = () => reject(req.error);
  });
}

async function idbGet(key) {
  try {
    const db = await openDB();
    return await new Promise((resolve, reject) => {
      const tx = db.transaction(DB_STORE, "readonly");
      const r = tx.objectStore(DB_STORE).get(key);
      r.onsuccess = () => resolve(r.result ?? null);
      r.onerror = () => reject(r.error);
    });
  } catch (_e) {
    const raw = localStorage.getItem("petpal_fb_" + key);
    return raw ? JSON.parse(raw) : null;
  }
}

async function idbSet(key, val) {
  try {
    const db = await openDB();
    await new Promise((resolve, reject) => {
      const tx = db.transaction(DB_STORE, "readwrite");
      tx.objectStore(DB_STORE).put(val, key);
      tx.oncomplete = () => resolve(true);
      tx.onerror = () => reject(tx.error);
    });
  } catch (_e) {
    try {
      localStorage.setItem("petpal_fb_" + key, JSON.stringify(val));
    } catch (_e2) {}
  }
}

async function idbDel(key) {
  try {
    const db = await openDB();
    await new Promise((resolve) => {
      const tx = db.transaction(DB_STORE, "readwrite");
      tx.objectStore(DB_STORE).delete(key);
      tx.oncomplete = () => resolve(true);
    });
  } catch (_e) {
    localStorage.removeItem("petpal_fb_" + key);
  }
}

const DEFAULT_MOBILE_SETTINGS = {
  appLanguage: "system",
  petSize: 92,
  petEmoji: "🐱",
  walkEnabled: true,
  chatterEnabled: true,
  notifyEnabled: true,
  reminderMinutes: 45,
  timelineIndependentScroll: false,
  sysCalendarEnabled: false,
  sysCalendarIcsUrl: "",
  sysCalendarIcsContent: "",
  vfxTheme: "fire",
  vfxSensitivity: 0.7, // Slightly easier overdrive threshold for mobile touch keyboards
  vfxWoodenFishSound: true,
  vfxMushroomIdle: true,
  vfxNightLamp: true,
  vfxConfetti: true,
  vfxTodayMerit: 0,
  vfxTodayKeys: 0,
  vfxMeritDay: "",
  aiImageProvider: "zhipu",
  aiChatProvider: "zhipu",
  zhipuImageModel: "cogview-3-flash",
  siliconImageModel: "Kwai-Kolors/Kolors",
  openAIImageModel: "dall-e-3",
  openAIBaseURL: "https://api.openai.com/v1",
  geminiImageModel: "imagen-3.0-generate-002",
  zhipuChatModel: "glm-4-flash",
  siliconChatModel: "Qwen/Qwen2.5-7B-Instruct",
  openAIChatModel: "gpt-4o-mini",
  geminiChatModel: "gemini-2.5-flash",
  showFloatingPet: true,
  hasGlobalInputAccess: true
};

let cachedSettings = null;
const bus = new EventTarget();
const activeListeners = new Set();
const keyListeners = new Set();

function loadLocalSettings() {
  if (cachedSettings) return cachedSettings;
  try {
    const raw = localStorage.getItem("petpal_mobile_settings");
    cachedSettings = { ...DEFAULT_MOBILE_SETTINGS, ...(raw ? JSON.parse(raw) : {}) };
  } catch (_e) {
    cachedSettings = { ...DEFAULT_MOBILE_SETTINGS };
  }
  return cachedSettings;
}

function saveLocalSettings(patch) {
  cachedSettings = { ...loadLocalSettings(), ...patch };
  try {
    localStorage.setItem("petpal_mobile_settings", JSON.stringify(cachedSettings));
  } catch (_e) {}
  return cachedSettings;
}

function emitBus(type, payload) {
  bus.dispatchEvent(new CustomEvent("msg", { detail: { type, payload } }));
}

const ua = navigator.userAgent || "";
const isIOS = /iPhone|iPad|iPod/i.test(ua) || (navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1);
const isAndroid = /Android/i.test(ua);

window.petpalAPI = {
  platform: isIOS ? "ios" : isAndroid ? "android" : "mobile-web",
  isIOS,
  isAndroid,
  isStandalone: Boolean(window.matchMedia?.("(display-mode: standalone)")?.matches || window.navigator.standalone),

  async loadBootstrap() {
    const settings = loadLocalSettings();
    const storeData = await idbGet("planner-v2");
    const petImageDataUrl = await idbGet("pet-png");
    return {
      settings,
      storeData,
      petImageDataUrl,
      workArea: { x: 0, y: 0, width: window.innerWidth, height: window.innerHeight }
    };
  },

  async saveStore(data) {
    await idbSet("planner-v2", JSON.parse(JSON.stringify(data)));
    return true;
  },

  async saveSettings(patch) {
    const next = saveLocalSettings(patch);
    emitBus("settings-updated", next);
    return next;
  },

  async getKeys() {
    try {
      const raw = localStorage.getItem("petpal_mobile_keys");
      return raw ? JSON.parse(raw) : {};
    } catch (_e) {
      return {};
    }
  },

  async setKey(provider, value) {
    const keys = await this.getKeys();
    if (!value) delete keys[provider];
    else keys[provider] = value;
    localStorage.setItem("petpal_mobile_keys", JSON.stringify(keys));
    return true;
  },

  async savePetImage(dataUrl) {
    await idbSet("pet-png", dataUrl);
    emitBus("pet-image-updated", { petImageDataUrl: dataUrl, presetEmoji: loadLocalSettings().petEmoji });
    return true;
  },

  async clearPetImage(presetEmoji) {
    await idbDel("pet-png");
    if (presetEmoji) saveLocalSettings({ petEmoji: presetEmoji });
    emitBus("pet-image-updated", { petImageDataUrl: null, presetEmoji: loadLocalSettings().petEmoji });
    return true;
  },

  openPanel(tab) {
    emitBus("switch-tab", tab);
  },
  openQuickCapture() {
    emitBus("open-qc-sheet", null);
  },
  closeQuickCapture() {
    emitBus("close-qc-sheet", null);
  },
  setPetIgnoreMouse() {},
  movePetBy() {},
  async getPetBounds() {
    return { x: 0, y: 0, workArea: { x: 0, y: 0, width: window.innerWidth, height: window.innerHeight } };
  },
  setPetPosition() {},
  showPetContextMenu() {
    emitBus("open-pet-sheet", null);
  },
  togglePetVisible() {
    const next = !loadLocalSettings().showFloatingPet;
    this.saveSettings({ showFloatingPet: next });
  },
  hidePetForMinutes(minutes) {
    this.saveSettings({ showFloatingPet: false });
    setTimeout(() => this.saveSettings({ showFloatingPet: true }), (minutes || 30) * 60000);
  },
  setReminderTopmost() {},

  notifySystem(title, body) {
    if (!loadLocalSettings().notifyEnabled) return;
    try {
      if ("Notification" in window && Notification.permission === "granted") {
        new Notification(title || "PetPal", { body: body || "", icon: "./icons/icon-192.png" });
      }
    } catch (_e) {}
  },

  broadcastEvent(type, payload) {
    emitBus(type, payload);
  },

  recordLocalKeystroke() {
    keyListeners.forEach((cb) => cb());
  },

  async httpRequest({ url, method = "GET", headers = {}, body = null }) {
    const res = await fetch(url, {
      method,
      headers,
      body: body ? (typeof body === "string" ? body : JSON.stringify(body)) : undefined
    });
    const text = await res.text();
    if (!res.ok) throw new Error(`HTTP ${res.status}: ${text.slice(0, 220)}`);
    return text;
  },

  async fetchImageAsDataUrl(url) {
    const res = await fetch(url);
    const blob = await res.blob();
    return await new Promise((resolve, reject) => {
      const reader = new FileReader();
      reader.onload = () => resolve(reader.result);
      reader.onerror = reject;
      reader.readAsDataURL(blob);
    });
  },

  async exportMarkdownFile(defaultName, content) {
    const blob = new Blob([content], { type: "text/markdown;charset=utf-8" });
    const file = new File([blob], defaultName || "PetPal.md", { type: "text/markdown" });
    if (navigator.canShare && navigator.canShare({ files: [file] })) {
      try {
        await navigator.share({ files: [file], title: defaultName });
        return true;
      } catch (_e) {}
    }
    const url = URL.createObjectURL(blob);
    const a = document.createElement("a");
    a.href = url;
    a.download = defaultName || "PetPal.md";
    document.body.appendChild(a);
    a.click();
    a.remove();
    setTimeout(() => URL.revokeObjectURL(url), 1000);
    return true;
  },

  async pickIcsFile() {
    return await new Promise((resolve) => {
      const inp = document.createElement("input");
      inp.type = "file";
      inp.accept = ".ics,text/calendar";
      inp.onchange = () => {
        const f = inp.files?.[0];
        if (!f) return resolve(null);
        const r = new FileReader();
        r.onload = () => resolve(String(r.result || ""));
        r.onerror = () => resolve(null);
        r.readAsText(f);
      };
      inp.click();
    });
  },

  openExternalUrl(url) {
    window.open(url, "_blank", "noopener,noreferrer");
  },

  onBroadcast(cb) {
    const h = (e) => cb(e.detail);
    bus.addEventListener("msg", h);
    return () => bus.removeEventListener("msg", h);
  },

  onGlobalKeystroke(cb) {
    keyListeners.add(cb);
    return () => keyListeners.delete(cb);
  },

  onActiveAppTick(cb) {
    activeListeners.add(cb);
    return () => activeListeners.delete(cb);
  }
};

// Track in-app foreground session time every 1s when visible on phone
setInterval(() => {
  if (document.visibilityState === "visible") {
    activeListeners.forEach((cb) => cb({ appName: "PetPal Mobile", isFullscreen: false }));
  }
}, 1000);
