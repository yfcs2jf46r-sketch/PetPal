const {
  app,
  BrowserWindow,
  Tray,
  Menu,
  ipcMain,
  screen,
  globalShortcut,
  Notification,
  shell,
  dialog,
  nativeImage
} = require("electron");
const path = require("path");
const fs = require("fs");
const { spawn } = require("child_process");

const I18N = JSON.parse(fs.readFileSync(path.join(__dirname, "i18n-main.json"), "utf-8"));

// Single instance lock
const gotLock = app.requestSingleInstanceLock();
if (!gotLock) {
  app.quit();
}

const PET_WIN_W = 340;
const PET_WIN_H = 400;

let petWindow = null;
let panelWindow = null;
let quickCaptureWindow = null;
let tray = null;
let isQuitting = false;
let userHiddenPet = false;
let hiddenByFullscreen = false;
let reminderActive = false;
let quietTimer = null;
let winSensorProc = null;

// Data directory: %APPDATA%/PetPal on Windows
function dataDir() {
  const dir = path.join(app.getPath("userData"), "PetPalData");
  if (!fs.existsSync(dir)) fs.mkdirSync(dir, { recursive: true });
  return dir;
}

function filePath(name) {
  return path.join(dataDir(), name);
}

function readJsonSafe(fp, fallback) {
  try {
    if (fs.existsSync(fp)) {
      return JSON.parse(fs.readFileSync(fp, "utf-8"));
    }
  } catch (_e) {}
  return fallback;
}

function writeJsonSafe(fp, obj, mode) {
  const tmp = fp + ".tmp";
  fs.writeFileSync(tmp, JSON.stringify(obj, null, 2), mode ? { encoding: "utf-8", mode } : "utf-8");
  fs.renameSync(tmp, fp);
}

const DEFAULT_SETTINGS = {
  appLanguage: "system",
  petSize: 150,
  petEmoji: "🐱",
  walkEnabled: true,
  chatterEnabled: true,
  notifyEnabled: true,
  reminderMinutes: 45,
  autoHideFullscreenVideo: true,
  timelineIndependentScroll: true,
  quickCaptureShortcut: "Alt+Space",
  sysCalendarEnabled: false,
  sysCalendarIcsUrl: "",
  sysCalendarIcsContent: "",
  vfxTheme: "fire",
  vfxSensitivity: 1.0,
  vfxWoodenFishSound: false,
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
  petX: null,
  petY: null,
  hasGlobalInputAccess: process.platform === "win32"
};

let settings = { ...DEFAULT_SETTINGS };

function loadSettings() {
  const saved = readJsonSafe(filePath("settings.json"), {});
  settings = { ...DEFAULT_SETTINGS, ...saved };
}

function saveSettingsPatch(patch) {
  settings = { ...settings, ...patch };
  writeJsonSafe(filePath("settings.json"), settings);
}

// Localization helper in Main process
function resolveLangIdx() {
  let code = settings.appLanguage || "system";
  if (code === "system") {
    const loc = (app.getLocale() || "zh-CN").toLowerCase();
    if (loc.startsWith("zh-tw") || loc.startsWith("zh-hk") || loc.includes("hant")) return 2;
    if (loc.startsWith("zh")) return 1;
    if (loc.startsWith("ja")) return 3;
    return 0;
  }
  if (code === "en") return 0;
  if (code === "zh-Hans") return 1;
  if (code === "zh-Hant") return 2;
  if (code === "ja") return 3;
  return 1;
}

function L(key) {
  const row = I18N[key];
  const idx = resolveLangIdx();
  return row ? (row[idx] || row[0] || key) : key;
}

const VFX_THEMES = [
  { id: "fire", badge: "🔥" },
  { id: "woodenFish", badge: "🪵" },
  { id: "lightning", badge: "⚡" },
  { id: "hardWork", badge: "💦" },
  { id: "music", badge: "🎹" },
  { id: "sakura", badge: "🌸" },
  { id: "alchemy", badge: "🫧" },
  { id: "none", badge: "⏸️" }
];

function broadcastToAll(type, payload) {
  const msg = { type, payload };
  for (const win of [petWindow, panelWindow, quickCaptureWindow]) {
    if (win && !win.isDestroyed()) {
      win.webContents.send("petpal:event", msg);
    }
  }
}

function emitKeystrokeTick() {
  for (const win of [petWindow, panelWindow]) {
    if (win && !win.isDestroyed()) {
      win.webContents.send("petpal:keystroke");
    }
  }
}

// MARK: - Windows Native Privacy-Safe Keystroke Timing & Foreground App / Fullscreen Sensor
// Uses built-in Windows .NET User32 low-level timing hook: ONLY emits "K" on non-repeat keyDown
// (never reads characters or virtual-key text) and "A|AppName|0or1" every 1s for ScreenTime & Fullscreen Video auto-hide.
function startWindowsNativeSensor() {
  if (process.platform !== "win32") return;

  const psScript = `
Add-Type -ReferencedAssemblies System.Windows.Forms,System.Drawing -TypeDefinition @"
using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Windows.Forms;

public class PetPalWinSensor {
    private const int WH_KEYBOARD_LL = 13;
    private const int WM_KEYDOWN = 0x0100;
    private const int WM_KEYUP = 0x0101;
    private const int WM_SYSKEYDOWN = 0x0104;
    private const int WM_SYSKEYUP = 0x0105;

    private delegate IntPtr LowLevelKeyboardProc(int nCode, IntPtr wParam, IntPtr lParam);
    private static LowLevelKeyboardProc _proc = HookCallback;
    private static IntPtr _hookID = IntPtr.Zero;
    private static bool[] _down = new bool[256];

    [StructLayout(LayoutKind.Sequential)]
    private struct RECT { public int Left; public int Top; public int Right; public int Bottom; }

    [DllImport("user32.dll", CharSet = CharSet.Auto, SetLastError = true)]
    private static extern IntPtr SetWindowsHookEx(int idHook, LowLevelKeyboardProc lpfn, IntPtr hMod, uint dwThreadId);
    [DllImport("user32.dll", CharSet = CharSet.Auto, SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool UnhookWindowsHookEx(IntPtr hhk);
    [DllImport("user32.dll", CharSet = CharSet.Auto, SetLastError = true)]
    private static extern IntPtr CallNextHookEx(IntPtr hhk, int nCode, IntPtr wParam, IntPtr lParam);
    [DllImport("kernel32.dll", CharSet = CharSet.Auto, SetLastError = true)]
    private static extern IntPtr GetModuleHandle(string lpModuleName);
    [DllImport("user32.dll")]
    private static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")]
    private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);
    [DllImport("user32.dll")]
    private static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);

    private static IntPtr HookCallback(int nCode, IntPtr wParam, IntPtr lParam) {
        if (nCode >= 0) {
            int msg = wParam.ToInt32();
            int idx = Marshal.ReadInt32(lParam) & 0xFF;
            if (msg == WM_KEYDOWN || msg == WM_SYSKEYDOWN) {
                if (!_down[idx]) {
                    _down[idx] = true;
                    // Privacy-safe: emit only an anonymous rhythm tick "K", never key content
                    Console.WriteLine("K");
                    Console.Out.Flush();
                }
            } else if (msg == WM_KEYUP || msg == WM_SYSKEYUP) {
                _down[idx] = false;
            }
        }
        return CallNextHookEx(_hookID, nCode, wParam, lParam);
    }

    private static void PollActiveWindow(object sender, EventArgs e) {
        try {
            IntPtr hwnd = GetForegroundWindow();
            if (hwnd == IntPtr.Zero) return;
            uint pid = 0;
            GetWindowThreadProcessId(hwnd, out pid);
            if (pid == 0) return;
            string name = Process.GetProcessById((int)pid).ProcessName;
            RECT r;
            bool isFull = false;
            if (GetWindowRect(hwnd, out r)) {
                Screen scr = Screen.FromHandle(hwnd);
                var b = scr.Bounds;
                int w = r.Right - r.Left;
                int h = r.Bottom - r.Top;
                string low = (name ?? "").ToLowerInvariant();
                if (w >= b.Width && h >= b.Height && low != "explorer" && low != "petpal" && low != "electron" && low != "searchhost" && low != "shellexperiencehost") {
                    isFull = true;
                }
            }
            Console.WriteLine("A|" + name + "|" + (isFull ? "1" : "0"));
            Console.Out.Flush();
        } catch {}
    }

    public static void MainLoop() {
        using (Process curProcess = Process.GetCurrentProcess())
        using (ProcessModule curModule = curProcess.MainModule) {
            _hookID = SetWindowsHookEx(WH_KEYBOARD_LL, _proc, GetModuleHandle(curModule.ModuleName), 0);
        }
        Timer t = new Timer();
        t.Interval = 1000;
        t.Tick += new EventHandler(PollActiveWindow);
        t.Start();
        Application.Run();
        UnhookWindowsHookEx(_hookID);
    }
}
"@
[PetPalWinSensor]::MainLoop()
`;

  try {
    winSensorProc = spawn(
      "powershell.exe",
      ["-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-WindowStyle", "Hidden", "-Command", psScript],
      { windowsHide: true, stdio: ["ignore", "pipe", "ignore"] }
    );

    let buf = "";
    winSensorProc.stdout.on("data", (chunk) => {
      buf += chunk.toString("utf-8");
      let nl;
      while ((nl = buf.indexOf("\n")) !== -1) {
        const line = buf.slice(0, nl).trim();
        buf = buf.slice(nl + 1);
        if (line === "K") {
          if (!settings.hasGlobalInputAccess) {
            saveSettingsPatch({ hasGlobalInputAccess: true });
          }
          emitKeystrokeTick();
        } else if (line.startsWith("A|")) {
          const parts = line.split("|");
          const appName = parts[1] || "Windows";
          const isFullscreen = parts[2] === "1";
          handleFullscreenAndScreenTime(appName, isFullscreen);
        }
      }
    });

    winSensorProc.on("error", () => {
      saveSettingsPatch({ hasGlobalInputAccess: false });
    });
  } catch (_err) {
    saveSettingsPatch({ hasGlobalInputAccess: false });
  }
}

function handleFullscreenAndScreenTime(appName, isFullscreen) {
  for (const win of [petWindow, panelWindow]) {
    if (win && !win.isDestroyed()) {
      win.webContents.send("petpal:active-app", { appName, isFullscreen });
    }
  }
  updatePetVisibilityForFullscreen(isFullscreen);
}

function updatePetVisibilityForFullscreen(isFullscreen) {
  if (!petWindow || petWindow.isDestroyed() || userHiddenPet) return;
  if (reminderActive) {
    if (hiddenByFullscreen || !petWindow.isVisible()) {
      hiddenByFullscreen = false;
      petWindow.setAlwaysOnTop(true, "screen-saver");
      petWindow.showInactive();
    }
    return;
  }
  const shouldHide = Boolean(settings.autoHideFullscreenVideo && isFullscreen);
  if (shouldHide && !hiddenByFullscreen) {
    hiddenByFullscreen = true;
    petWindow.hide();
  } else if (!shouldHide && hiddenByFullscreen) {
    hiddenByFullscreen = false;
    petWindow.setAlwaysOnTop(true, "floating");
    petWindow.showInactive();
  }
}

// MARK: - Windows Creation

function createPetWindow() {
  const primary = screen.getPrimaryDisplay();
  const wa = primary.workArea;
  let startX = typeof settings.petX === "number" ? settings.petX : wa.x + wa.width - PET_WIN_W - 36;
  let startY = typeof settings.petY === "number" ? settings.petY : wa.y + wa.height - PET_WIN_H;

  // Clamp inside visible displays
  const displays = screen.getAllDisplays();
  const onAny = displays.some((d) => {
    const b = d.bounds;
    return startX >= b.x - 100 && startX <= b.x + b.width && startY >= b.y - 100 && startY <= b.y + b.height;
  });
  if (!onAny) {
    startX = wa.x + wa.width - PET_WIN_W - 36;
    startY = wa.y + wa.height - PET_WIN_H;
  }

  petWindow = new BrowserWindow({
    x: Math.round(startX),
    y: Math.round(startY),
    width: PET_WIN_W,
    height: PET_WIN_H,
    transparent: true,
    frame: false,
    resizable: false,
    movable: true,
    minimizable: false,
    maximizable: false,
    fullscreenable: false,
    skipTaskbar: true,
    hasShadow: false,
    focusable: false, // Prevents stealing focus from other apps or interfering with Chinese IME candidate windows
    alwaysOnTop: true,
    icon: path.join(__dirname, "assets", "icon.ico"),
    webPreferences: {
      preload: path.join(__dirname, "preload.js"),
      contextIsolation: true,
      nodeIntegration: false,
      backgroundThrottling: false
    }
  });

  petWindow.setAlwaysOnTop(true, "floating");
  petWindow.setVisibleOnAllWorkspaces(true, { visibleOnFullScreen: true });
  petWindow.setIgnoreMouseEvents(true, { forward: true });
  petWindow.loadFile(path.join(__dirname, "renderer", "pet.html"));
}

function openPanelWindow(tab = "today") {
  if (!panelWindow || panelWindow.isDestroyed()) {
    const wa = screen.getPrimaryDisplay().workAreaSize;
    const width = Math.min(1280, wa.width - 40);
    const height = Math.min(820, wa.height - 40);

    panelWindow = new BrowserWindow({
      width,
      height,
      minWidth: 860,
      minHeight: 580,
      title: "PetPal",
      autoHideMenuBar: true,
      alwaysOnTop: false, // Standard normal window z-order so other apps come cleanly in front when clicked
      icon: path.join(__dirname, "assets", "icon.ico"),
      webPreferences: {
        preload: path.join(__dirname, "preload.js"),
        contextIsolation: true,
        nodeIntegration: false
      }
    });

    panelWindow.loadFile(path.join(__dirname, "renderer", "panel.html"), {
      query: { tab }
    });

    panelWindow.on("close", (e) => {
      if (!isQuitting) {
        e.preventDefault();
        panelWindow.hide();
      }
    });
  } else {
    if (panelWindow.isMinimized()) panelWindow.restore();
    panelWindow.show();
    panelWindow.focus();
    panelWindow.webContents.send("petpal:event", { type: "switch-tab", payload: tab });
  }
}

function openQuickCaptureWindow() {
  if (!quickCaptureWindow || quickCaptureWindow.isDestroyed()) {
    const wa = screen.getPrimaryDisplay().workArea;
    quickCaptureWindow = new BrowserWindow({
      width: 580,
      height: 225,
      x: Math.round(wa.x + (wa.width - 580) / 2),
      y: Math.round(wa.y + wa.height * 0.22),
      frame: false,
      transparent: true,
      resizable: false,
      skipTaskbar: true,
      alwaysOnTop: true,
      icon: path.join(__dirname, "assets", "icon.ico"),
      webPreferences: {
        preload: path.join(__dirname, "preload.js"),
        contextIsolation: true,
        nodeIntegration: false
      }
    });
    quickCaptureWindow.loadFile(path.join(__dirname, "renderer", "quick-capture.html"));
    quickCaptureWindow.on("blur", () => {
      if (quickCaptureWindow && !quickCaptureWindow.isDestroyed()) {
        quickCaptureWindow.hide();
      }
    });
  } else {
    const wa = screen.getPrimaryDisplay().workArea;
    quickCaptureWindow.setPosition(
      Math.round(wa.x + (wa.width - 580) / 2),
      Math.round(wa.y + wa.height * 0.22)
    );
    quickCaptureWindow.show();
    quickCaptureWindow.focus();
    quickCaptureWindow.webContents.send("petpal:event", { type: "qc-focus", payload: null });
  }
}

// MARK: - Global Hotkey & System Tray

function mapShortcutToAccelerator(sc) {
  switch (sc) {
    case "optSpace":
    case "Alt+Space":
      return "Alt+Space";
    case "ctrlOptSpace":
    case "Ctrl+Shift+Space":
      return "CommandOrControl+Shift+Space";
    case "cmdShiftM":
    case "Ctrl+Shift+M":
      return "CommandOrControl+Shift+M";
    case "off":
      return null;
    default:
      return sc || "Alt+Space";
  }
}

function reloadGlobalShortcut() {
  globalShortcut.unregisterAll();
  const acc = mapShortcutToAccelerator(settings.quickCaptureShortcut);
  if (!acc) return;
  try {
    globalShortcut.register(acc, () => {
      if (quickCaptureWindow && !quickCaptureWindow.isDestroyed() && quickCaptureWindow.isVisible()) {
        quickCaptureWindow.hide();
      } else {
        openQuickCaptureWindow();
      }
    });
  } catch (_e) {}
}

function buildTrayMenu() {
  return Menu.buildFromTemplate([
    { label: L("menu.togglePet"), click: () => togglePetVisible() },
    { label: L("menu.quickCapture"), click: () => openQuickCaptureWindow() },
    { type: "separator" },
    { label: L("menu.today"), click: () => openPanelWindow("today") },
    { label: L("menu.week"), click: () => openPanelWindow("week") },
    { label: L("menu.ddl"), click: () => openPanelWindow("ddl") },
    { label: L("menu.goals"), click: () => openPanelWindow("goals") },
    { label: L("menu.aiAssistant"), click: () => openPanelWindow("aiAssistant") },
    { label: L("menu.memo"), click: () => openPanelWindow("memo") },
    { label: L("menu.history"), click: () => openPanelWindow("history") },
    { type: "separator" },
    { label: L("menu.petLook"), click: () => openPanelWindow("pet") },
    { label: L("menu.vfx"), click: () => openPanelWindow("vfx") },
    { label: L("menu.screenTime"), click: () => openPanelWindow("screenTime") },
    { label: L("menu.settings"), click: () => openPanelWindow("settings") },
    { type: "separator" },
    {
      label: L("menu.quit"),
      click: () => {
        isQuitting = true;
        app.quit();
      }
    }
  ]);
}

function setupTray() {
  const iconPath = path.join(__dirname, "assets", process.platform === "win32" ? "icon.ico" : "tray.png");
  const img = nativeImage.createFromPath(iconPath);
  tray = new Tray(img);
  tray.setToolTip("PetPal");
  tray.setContextMenu(buildTrayMenu());
  tray.on("click", () => openPanelWindow("today"));
  tray.on("right-click", () => {
    tray.setContextMenu(buildTrayMenu());
    tray.popUpContextMenu();
  });
}

function togglePetVisible() {
  if (!petWindow || petWindow.isDestroyed()) return;
  if (!userHiddenPet && petWindow.isVisible()) {
    userHiddenPet = true;
    petWindow.hide();
  } else {
    userHiddenPet = false;
    hiddenByFullscreen = false;
    if (quietTimer) {
      clearTimeout(quietTimer);
      quietTimer = null;
    }
    petWindow.setAlwaysOnTop(true, "floating");
    petWindow.showInactive();
  }
}

function hidePetForMinutes(minutes) {
  if (!petWindow || petWindow.isDestroyed()) return;
  userHiddenPet = true;
  petWindow.hide();
  if (quietTimer) clearTimeout(quietTimer);
  quietTimer = setTimeout(() => {
    userHiddenPet = false;
    petWindow.setAlwaysOnTop(true, "floating");
    petWindow.showInactive();
    broadcastToAll("pet-say", { text: L("pet.backFromHide"), seconds: 4 });
  }, minutes * 60 * 1000);
}

function showPetContextMenu() {
  if (!petWindow || petWindow.isDestroyed()) return;
  const vfxSubmenu = VFX_THEMES.map((item) => ({
    label: `${item.badge} ${L("vfx.theme." + item.id)}`,
    type: "radio",
    checked: settings.vfxTheme === item.id,
    click: () => {
      saveSettingsPatch({ vfxTheme: item.id });
      broadcastToAll("settings-updated", settings);
      if (item.id !== "none") emitKeystrokeTick();
    }
  }));
  vfxSubmenu.push({ type: "separator" });
  vfxSubmenu.push({
    label: L("ctx.openVFXWorkshop"),
    click: () => openPanelWindow("vfx")
  });

  const menu = Menu.buildFromTemplate([
    { label: L("ctx.pet"), click: () => broadcastToAll("pet-interact", {}) },
    { label: L("ctx.quickCapture"), click: () => openQuickCaptureWindow() },
    { label: L("mini.toggle"), click: () => broadcastToAll("toggle-mini-today", {}) },
    { label: L("ctx.today"), click: () => openPanelWindow("today") },
    { label: L("ctx.ddl"), click: () => openPanelWindow("ddl") },
    { label: L("ctx.aiAssistant"), click: () => openPanelWindow("aiAssistant") },
    { label: L("ctx.memo"), click: () => openPanelWindow("memo") },
    { label: L("ctx.changeLook"), click: () => openPanelWindow("pet") },
    { label: L("ctx.vfxMenu"), submenu: vfxSubmenu },
    { label: L("ctx.screenTime"), click: () => openPanelWindow("screenTime") },
    { type: "separator" },
    {
      label: L("ctx.walk"),
      type: "checkbox",
      checked: Boolean(settings.walkEnabled),
      click: (mi) => {
        saveSettingsPatch({ walkEnabled: mi.checked });
        broadcastToAll("settings-updated", settings);
      }
    },
    { label: L("ctx.quiet"), click: () => hidePetForMinutes(30) },
    { label: L("ctx.hide"), click: () => togglePetVisible() }
  ]);
  menu.popup({ window: petWindow });
}

// MARK: - IPC Handlers

ipcMain.handle("petpal:load-bootstrap", () => {
  const storeData = readJsonSafe(filePath("planner-v2.json"), null);
  let petImageDataUrl = null;
  const petPng = filePath("pet.png");
  if (fs.existsSync(petPng)) {
    try {
      const b64 = fs.readFileSync(petPng).toString("base64");
      petImageDataUrl = `data:image/png;base64,${b64}`;
    } catch (_e) {}
  }
  const primary = screen.getPrimaryDisplay();
  return {
    settings,
    storeData,
    petImageDataUrl,
    workArea: primary.workArea
  };
});

ipcMain.handle("petpal:save-store", (_e, data) => {
  writeJsonSafe(filePath("planner-v2.json"), data);
  broadcastToAll("store-reloaded", null);
  return true;
});

ipcMain.handle("petpal:save-settings", (_e, patch) => {
  const prevLang = settings.appLanguage;
  const prevSc = settings.quickCaptureShortcut;
  saveSettingsPatch(patch);
  if (patch.appLanguage && patch.appLanguage !== prevLang && tray) {
    tray.setContextMenu(buildTrayMenu());
  }
  if (patch.quickCaptureShortcut && patch.quickCaptureShortcut !== prevSc) {
    reloadGlobalShortcut();
  }
  broadcastToAll("settings-updated", settings);
  return settings;
});

ipcMain.handle("petpal:get-keys", () => {
  return readJsonSafe(filePath("keys.json"), {});
});

ipcMain.handle("petpal:set-key", (_e, { provider, value }) => {
  const keys = readJsonSafe(filePath("keys.json"), {});
  if (!value) delete keys[provider];
  else keys[provider] = value;
  writeJsonSafe(filePath("keys.json"), keys, 0o600);
  return true;
});

ipcMain.handle("petpal:save-pet-image", (_e, dataUrl) => {
  const m = /^data:image\/\w+;base64,(.+)$/.exec(dataUrl || "");
  if (m) {
    fs.writeFileSync(filePath("pet.png"), Buffer.from(m[1], "base64"));
    broadcastToAll("pet-image-updated", { petImageDataUrl: dataUrl, presetEmoji: settings.petEmoji });
    return true;
  }
  return false;
});

ipcMain.handle("petpal:clear-pet-image", (_e, presetEmoji) => {
  const p = filePath("pet.png");
  if (fs.existsSync(p)) fs.unlinkSync(p);
  if (presetEmoji) saveSettingsPatch({ petEmoji: presetEmoji });
  broadcastToAll("pet-image-updated", { petImageDataUrl: null, presetEmoji: settings.petEmoji });
  return true;
});

ipcMain.on("petpal:open-panel", (_e, tab) => openPanelWindow(tab || "today"));
ipcMain.on("petpal:open-quick-capture", () => openQuickCaptureWindow());
ipcMain.on("petpal:close-quick-capture", () => {
  if (quickCaptureWindow && !quickCaptureWindow.isDestroyed()) quickCaptureWindow.hide();
});

ipcMain.on("petpal:pet-ignore-mouse", (_e, ignore) => {
  if (petWindow && !petWindow.isDestroyed()) {
    petWindow.setIgnoreMouseEvents(Boolean(ignore), { forward: true });
  }
});

ipcMain.on("petpal:move-pet-by", (_e, { dx, dy }) => {
  if (!petWindow || petWindow.isDestroyed()) return;
  const [x, y] = petWindow.getPosition();
  const nx = Math.round(x + dx);
  const ny = Math.round(y + dy);
  petWindow.setPosition(nx, ny);
  saveSettingsPatch({ petX: nx, petY: ny });
});

ipcMain.handle("petpal:get-pet-bounds", () => {
  if (!petWindow || petWindow.isDestroyed()) return { x: 0, y: 0, workArea: screen.getPrimaryDisplay().workArea };
  const [x, y] = petWindow.getPosition();
  const disp = screen.getDisplayNearestPoint({ x: x + 100, y: y + 100 }) || screen.getPrimaryDisplay();
  return { x, y, workArea: disp.workArea };
});

ipcMain.on("petpal:set-pet-pos", (_e, { x, y }) => {
  if (!petWindow || petWindow.isDestroyed()) return;
  const nx = Math.round(x);
  const ny = Math.round(y);
  petWindow.setPosition(nx, ny);
  saveSettingsPatch({ petX: nx, petY: ny });
});

ipcMain.on("petpal:show-pet-context-menu", () => showPetContextMenu());
ipcMain.on("petpal:toggle-pet-visible", () => togglePetVisible());
ipcMain.on("petpal:hide-pet-minutes", (_e, mins) => hidePetForMinutes(mins || 30));

ipcMain.on("petpal:set-reminder-topmost", (_e, active) => {
  reminderActive = Boolean(active);
  if (!petWindow || petWindow.isDestroyed() || userHiddenPet) return;
  if (reminderActive) {
    hiddenByFullscreen = false;
    petWindow.setAlwaysOnTop(true, "screen-saver");
    petWindow.showInactive();
  } else {
    petWindow.setAlwaysOnTop(true, "floating");
  }
});

ipcMain.on("petpal:notify", (_e, { title, body }) => {
  if (!settings.notifyEnabled) return;
  try {
    if (Notification.isSupported()) {
      const n = new Notification({
        title: title || "PetPal",
        body: body || "",
        icon: path.join(__dirname, "assets", "icon.png")
      });
      n.on("click", () => openPanelWindow("today"));
      n.show();
    }
  } catch (_e) {}
});

ipcMain.on("petpal:broadcast", (_e, { type, payload }) => {
  broadcastToAll(type, payload);
});

ipcMain.on("petpal:local-keystroke", () => {
  // When global hook isn't active (e.g. non-Windows dev preview), forward in-app keystrokes to pet window
  if (!winSensorProc) {
    emitKeystrokeTick();
  }
});

ipcMain.on("petpal:open-external", (_e, url) => {
  if (typeof url === "string" && /^https?:\/\//i.test(url)) {
    shell.openExternal(url);
  }
});

// CORS-free HTTP request handler for AI LLMs, AI Image Generators, and iCal URLs
ipcMain.handle("petpal:http-request", async (_e, { url, method = "GET", headers = {}, body = null }) => {
  const res = await fetch(url, {
    method,
    headers,
    body: body ? (typeof body === "string" ? body : JSON.stringify(body)) : undefined
  });
  const text = await res.text();
  if (!res.ok) {
    throw new Error(`HTTP ${res.status}: ${text.slice(0, 260)}`);
  }
  return text;
});

ipcMain.handle("petpal:fetch-image-dataurl", async (_e, url) => {
  const res = await fetch(url);
  if (!res.ok) throw new Error(`Image HTTP ${res.status}`);
  const buf = Buffer.from(await res.arrayBuffer());
  const ct = res.headers.get("content-type") || "image/png";
  return `data:${ct};base64,${buf.toString("base64")}`;
});

ipcMain.handle("petpal:export-markdown", async (_e, { defaultName, content }) => {
  const { canceled, filePath: out } = await dialog.showSaveDialog({
    defaultPath: defaultName || "PetPal-History.md",
    filters: [{ name: "Markdown", extensions: ["md"] }]
  });
  if (canceled || !out) return false;
  fs.writeFileSync(out, content, "utf-8");
  return true;
});

ipcMain.handle("petpal:pick-ics-file", async () => {
  const { canceled, filePaths } = await dialog.showOpenDialog({
    properties: ["openFile"],
    filters: [{ name: "iCalendar (.ics)", extensions: ["ics"] }]
  });
  if (canceled || !filePaths || !filePaths[0]) return null;
  return fs.readFileSync(filePaths[0], "utf-8");
});

// MARK: - App Lifecycle

app.on("second-instance", () => {
  openPanelWindow("today");
});

app.whenReady().then(() => {
  loadSettings();
  setupTray();
  createPetWindow();
  reloadGlobalShortcut();
  startWindowsNativeSensor();
});

app.on("will-quit", () => {
  globalShortcut.unregisterAll();
  if (winSensorProc) {
    try {
      winSensorProc.kill();
    } catch (_e) {}
  }
});

app.on("window-all-closed", (e) => {
  if (!isQuitting) e.preventDefault();
});
