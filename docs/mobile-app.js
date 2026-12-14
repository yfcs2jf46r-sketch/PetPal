// PetPal Mobile App (iPhone iOS & Android) — Floating Pet, Quick Capture Sheet, Bottom Nav & Core Planner Tabs
import { L, Lines } from "./i18n.js";
import {
  PlannerStore,
  URGENCY_COLORS,
  Day,
  uid,
  colorHex,
  formatDDLCountdown,
  layoutTimelineBlocks,
  callAIChatLLM
} from "./store.js";
import { PetVFX, VFX_THEME_META } from "./vfx-engine.js";
import {
  renderMobileVFXTab,
  renderMobilePetCreatorTab,
  renderMobileHistoryTab,
  renderMobileScreenTimeTab,
  renderMobileSettingsTab
} from "./mobile-extra.js";

const mainEl = document.getElementById("mobile-main");
const navEl = document.getElementById("bottom-nav");
const petFloatEl = document.getElementById("pet-float");
const petTopSlot = document.getElementById("pet-top-slot");
const petTouchBody = document.getElementById("pet-touch-body");
const petAvatarWrap = document.getElementById("mpet-avatar-wrap");
const petMenuDot = document.getElementById("mpet-menu-dot");
const mpetBackCv = document.getElementById("mpet-vfx-back");
const mpetFrontCv = document.getElementById("mpet-vfx-front");
const fabQc = document.getElementById("fab-qc");
const sheetBackdrop = document.getElementById("sheet-backdrop");
const sheetPanel = document.getElementById("sheet-panel");
const installBanner = document.getElementById("install-banner");

const HUB_TABS = [
  { id: "vfx", icon: "🪄" },
  { id: "pet", icon: "🐾" },
  { id: "aiAssistant", icon: "✨" },
  { id: "memo", icon: "📝" },
  { id: "history", icon: "🗃️" },
  { id: "screenTime", icon: "⌛" },
  { id: "settings", icon: "⚙️" }
];

let activeTab = "today"; // Any of the 11 tabs
let lastHubTab = "vfx";

export const mui = {
  todayDate: Day.today,
  todayMode: "timeline",
  newColorIdx: 0,
  weekMonday: Day.mondayOf(new Date()),
  weekCount: 7,
  ddlColorIdx: 1,
  aiMode: "planner",
  aiBlueprint: null,
  aiLoading: false,
  aiError: "",
  aiChatHistory: [],
  selectedMemoId: null
};

export function esc(s) {
  return String(s ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

export function colorDotsHtml(selectedIdx) {
  return `<div class="color-dots">
    ${URGENCY_COLORS.map(
      (c) => `<button type="button" class="color-dot ${c.id === Number(selectedIdx) ? "active" : ""}" data-cidx="${c.id}" style="background:${c.hex}"></button>`
    ).join("")}
  </div>`;
}

export function switchMobileTab(tab) {
  activeTab = tab;
  if (HUB_TABS.some((t) => t.id === tab)) lastHubTab = tab;
  renderApp(true);
  window.scrollTo({ top: 0, behavior: "instant" });
}

// ============================================================================
// INSTALL BANNER (iPhone Safari "Add to Home Screen" & Android PWA Prompt)
// ============================================================================
let deferredInstallPrompt = null;
window.addEventListener("beforeinstallprompt", (e) => {
  e.preventDefault();
  deferredInstallPrompt = e;
  renderInstallBanner();
});

function renderInstallBanner() {
  if (window.petpalAPI.isStandalone || localStorage.getItem("petpal_hide_install") === "1") {
    installBanner.classList.add("hidden");
    return;
  }
  installBanner.classList.remove("hidden");
  const msg = window.petpalAPI.isIOS
    ? "📲 添加到 iPhone 主屏幕，享全屏独立 App 体验"
    : "📲 安装 PetPal 到手机桌面，离线秒开";
  installBanner.innerHTML = `
    <span id="ib-open" style="cursor:pointer;flex:1;">${msg} ➔</span>
    <button id="ib-close" style="border:none;background:rgba(0,0,0,0.18);color:#fff;border-radius:50%;width:22px;height:22px;cursor:pointer;">✕</button>
  `;
  document.getElementById("ib-open").onclick = () => {
    if (deferredInstallPrompt) {
      deferredInstallPrompt.prompt();
    } else {
      openInstallGuideSheet();
    }
  };
  document.getElementById("ib-close").onclick = () => {
    localStorage.setItem("petpal_hide_install", "1");
    installBanner.classList.add("hidden");
  };
}

export function openInstallGuideSheet() {
  openSheet(`
    <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:12px;">
      <strong style="font-size:17px;">📲 安装 PetPal 到手机主屏幕</strong>
      <button class="btn-ghost" id="sh-close">✕</button>
    </div>
    <div style="display:flex;flex-direction:column;gap:12px;font-size:13.5px;line-height:1.55;">
      <div class="card" style="margin:0;background:var(--card-alt);">
        <strong>🍎 iPhone / iPad（Safari 浏览器）</strong>
        <ol style="margin:6px 0 0;padding-left:18px;">
          <li>用系统自带 <strong>Safari</strong> 打开当前页面；</li>
          <li>点击底部中间的 <strong>「分享」按钮（方框向上箭头 📤）</strong>；</li>
          <li>上滑菜单，点击 <strong>「添加到主屏幕 (Add to Home Screen)」</strong> → 右上角点击「添加」。</li>
        </ol>
      </div>
      <div class="card" style="margin:0;background:var(--card-alt);">
        <strong>🤖 Android 安卓手机（Chrome / Edge / 系统浏览器）</strong>
        <ol style="margin:6px 0 0;padding-left:18px;">
          <li>点击浏览器右上角 <strong>「⋮」菜单</strong>；</li>
          <li>选择 <strong>「安装应用」或「添加到主屏幕」</strong> 即可生成独立桌面图标，全屏无地址栏且支持断网离线使用！</li>
        </ol>
      </div>
    </div>
  `);
  document.getElementById("sh-close").onclick = closeSheet;
}

// ============================================================================
// BOTTOM SHEET & QUICK CAPTURE
// ============================================================================
export function openSheet(html) {
  sheetPanel.innerHTML = html;
  sheetBackdrop.classList.remove("hidden");
}
export function closeSheet() {
  sheetBackdrop.classList.add("hidden");
  sheetPanel.innerHTML = "";
}
sheetBackdrop.addEventListener("click", (e) => {
  if (e.target === sheetBackdrop) closeSheet();
});

function openQuickCaptureSheet() {
  let mode = "todo";
  let cIdx = 0;
  const draw = () => {
    openSheet(`
      <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:10px;">
        <div style="display:flex;gap:6px;">
          <button class="strip-tab ${mode === "todo" ? "active" : ""}" data-qcm="todo">☀️ ${esc(L("qc.mode.todo"))}</button>
          <button class="strip-tab ${mode === "memo" ? "active" : ""}" data-qcm="memo">📝 ${esc(L("qc.mode.memo"))}</button>
          <button class="strip-tab ${mode === "journal" ? "active" : ""}" data-qcm="journal">🌙 ${esc(L("qc.mode.journal"))}</button>
        </div>
        <button class="btn-ghost" id="qc-x">✕</button>
      </div>
      ${
        mode === "todo"
          ? `<div style="display:flex;align-items:center;justify-content:space-between;margin-bottom:10px;">
              <input id="qc-t" type="time" class="input" style="padding:5px 8px;" />
              <div id="qc-cols">${colorDotsHtml(cIdx)}</div>
             </div>
             <input id="qc-in" class="input" style="width:100%;margin-bottom:12px;" placeholder="${esc(L("qc.placeholder.todo"))}" />`
          : `<textarea id="qc-in" class="textarea" style="margin-bottom:12px;" placeholder="${esc(L(mode === "memo" ? "qc.placeholder.memo" : "qc.placeholder.journal"))}"></textarea>`
      }
      <button id="qc-ok" class="btn btn-primary" style="width:100%;padding:10px;">✅ ${esc(L("common.add"))}</button>
    `);
    document.getElementById("qc-x").onclick = closeSheet;
    sheetPanel.querySelectorAll("[data-qcm]").forEach((b) => {
      b.onclick = () => { mode = b.dataset.qcm; draw(); };
    });
    sheetPanel.querySelectorAll("#qc-cols .color-dot").forEach((b) => {
      b.onclick = () => { cIdx = Number(b.dataset.cidx); draw(); };
    });
    document.getElementById("qc-ok").onclick = async () => {
      const val = (document.getElementById("qc-in")?.value || "").trim();
      if (!val) return;
      if (mode === "todo") {
        const tv = document.getElementById("qc-t")?.value;
        let sm = null;
        if (tv) { const [h, m] = tv.split(":").map(Number); sm = h * 60 + m; }
        PlannerStore.addTask({ title: val, day: Day.today, startMinute: sm, colorIdx: cIdx });
      } else if (mode === "memo") {
        const ls = val.split(/\r?\n/);
        PlannerStore.addMemo(ls[0], ls.slice(1).join("\n"));
      } else {
        PlannerStore.appendJournalThought(val);
      }
      await PlannerStore.saveNow();
      petSay(L("qc.savedPet"), 3);
      closeSheet();
      renderApp(true);
    };
    setTimeout(() => document.getElementById("qc-in")?.focus(), 40);
  };
  draw();
}

fabQc.addEventListener("click", openQuickCaptureSheet);

// ============================================================================
// FLOATING TOUCH-DRAGGABLE PET + LIVE VFX + QUICK VFX SWITCHER SHEET
// ============================================================================
let petMood = "idle";
let petSayText = "";
let petSayTimer = null;
let petTapCount = 0;

function petSay(txt, sec = 3.5) {
  if (petSayTimer) clearTimeout(petSayTimer);
  petSayText = txt;
  renderFloatingPetOverlay();
  petSayTimer = setTimeout(() => {
    petSayText = "";
    renderFloatingPetOverlay();
  }, sec * 1000);
}

function renderFloatingPet() {
  const show = PlannerStore.settings.showFloatingPet !== false;
  petFloatEl.classList.toggle("hidden", !show);
  if (!show) return;
  const sz = Math.max(72, Math.min(130, Number(PlannerStore.settings.petSize) || 92));
  petTouchBody.style.width = `${sz}px`;
  petTouchBody.style.height = `${sz}px`;
  PetVFX.updateStagePetSize(mpetBackCv, sz);

  if (PlannerStore.petImageDataUrl) {
    petAvatarWrap.innerHTML = `<img src="${PlannerStore.petImageDataUrl}" style="width:100%;height:100%;object-fit:contain;filter:drop-shadow(0 3px 5px rgba(0,0,0,0.28));pointer-events:none;" />`;
  } else {
    const em = PlannerStore.settings.petEmoji || "🐱";
    petAvatarWrap.innerHTML = `<span style="font-size:${Math.round(sz * 0.72)}px;line-height:1;filter:drop-shadow(0 3px 5px rgba(0,0,0,0.22));pointer-events:none;">${em}</span>`;
  }
  renderFloatingPetOverlay();
}

function renderFloatingPetOverlay() {
  if (petSayText) {
    petTopSlot.innerHTML = `<div class="pet-bubble">${esc(petSayText)}</div>`;
    return;
  }
  const pinned = PlannerStore.pinnedCountdownDDL;
  if (pinned) {
    const cd = formatDDLCountdown(pinned.dueDate, Date.now(), true);
    const col = cd.isOverdue ? "#EF4444" : colorHex(pinned.colorIdx);
    petTopSlot.innerHTML = `
      <div class="pet-ddl-pill" id="mpet-ddl-jump">
        <span style="color:${col}">⏳</span>
        <span style="max-width:95px;overflow:hidden;text-overflow:ellipsis;">${esc(pinned.title)}</span>
        <span style="color:${col};font-variant-numeric:tabular-nums;">${esc(cd.text)}</span>
      </div>`;
    document.getElementById("mpet-ddl-jump").onclick = () => switchMobileTab("ddl");
    return;
  }
  petTopSlot.innerHTML = "";
}

// Touch dragging + Tap to pet & trigger rhythm beat!
let pDrag = null;
petTouchBody.addEventListener("pointerdown", (e) => {
  if (e.target === petMenuDot) return;
  petTouchBody.setPointerCapture(e.pointerId);
  const rect = petFloatEl.getBoundingClientRect();
  pDrag = { id: e.pointerId, sx: e.clientX, sy: e.clientY, ox: rect.left, oy: rect.top, moved: false };
});
petTouchBody.addEventListener("pointermove", (e) => {
  if (!pDrag || e.pointerId !== pDrag.id) return;
  const dx = e.clientX - pDrag.sx;
  const dy = e.clientY - pDrag.sy;
  if (Math.abs(dx) > 5 || Math.abs(dy) > 5) pDrag.moved = true;
  if (pDrag.moved) {
    const nx = Math.max(4, Math.min(window.innerWidth - 96, pDrag.ox + dx));
    const ny = Math.max(40, Math.min(window.innerHeight - 150, pDrag.oy + dy));
    petFloatEl.style.left = `${nx}px`;
    petFloatEl.style.top = `${ny}px`;
    petFloatEl.style.right = "auto";
    petFloatEl.style.bottom = "auto";
  }
});
petTouchBody.addEventListener("pointerup", (e) => {
  if (!pDrag || e.pointerId !== pDrag.id) return;
  const wasMoved = pDrag.moved;
  pDrag = null;
  if (!wasMoved) {
    // Tapping the pet on mobile triggers a VFX rhythm stroke + cute interaction!
    if (navigator.vibrate) navigator.vibrate(10);
    PetVFX.recordKeystroke(true);
    petTapCount++;
    petMood = "happy";
    setTimeout(() => { petMood = "idle"; }, 1300);
    if (PlannerStore.settings.vfxTheme !== "woodenFish") {
      const pool = Lines(petTapCount > 15 ? "pet.linesTooMuch" : "pet.lines");
      petSay(pool[Math.floor(Math.random() * pool.length)] || "❤️", 2.8);
    }
  }
});

petMenuDot.addEventListener("click", (e) => {
  e.stopPropagation();
  const cur = PlannerStore.settings.vfxTheme || "fire";
  openSheet(`
    <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:10px;">
      <strong style="font-size:16px;">🐾 萌宠快捷菜单 & 秒切特效</strong>
      <button class="btn-ghost" id="pm-x">✕</button>
    </div>
    <div style="display:grid;grid-template-columns:repeat(2,1fr);gap:8px;margin-bottom:12px;">
      ${VFX_THEME_META.map(
        (t) => `
        <button class="btn ${cur === t.id ? "btn-primary" : ""}" data-pm-vfx="${t.id}" style="justify-content:flex-start;">
          <span>${t.badge}</span><span>${esc(L("vfx.theme." + t.id))}</span>
        </button>`
      ).join("")}
    </div>
    <div style="display:flex;gap:8px;flex-wrap:wrap;">
      <button class="btn" id="pm-go-vfx" style="flex:1;">🪄 打开特效工坊</button>
      <button class="btn" id="pm-go-pet" style="flex:1;">🎨 更换宠物形象</button>
      <button class="btn" id="pm-hide">🙈 暂时隐藏悬浮宠</button>
    </div>
  `);
  document.getElementById("pm-x").onclick = closeSheet;
  sheetPanel.querySelectorAll("[data-pm-vfx]").forEach((b) => {
    b.onclick = async () => {
      await PlannerStore.updateSettings({ vfxTheme: b.dataset.pmVfx });
      closeSheet();
      if (b.dataset.pmVfx !== "none") {
        for (let i = 0; i < 6; i++) setTimeout(() => PetVFX.recordKeystroke(false), i * 80);
      }
      renderApp(true);
    };
  });
  document.getElementById("pm-go-vfx").onclick = () => { closeSheet(); switchMobileTab("vfx"); };
  document.getElementById("pm-go-pet").onclick = () => { closeSheet(); switchMobileTab("pet"); };
  document.getElementById("pm-hide").onclick = async () => {
    await PlannerStore.updateSettings({ showFloatingPet: false });
    closeSheet();
    renderApp(true);
  };
});

function animateMobilePet(ms) {
  const t = ms / 1000;
  const sy = petMood === "happy" ? 1 + 0.06 * Math.sin(t * 12) : 1 + 0.025 * Math.sin(t * 2.5);
  const sx = petMood === "happy" ? 1 - 0.04 * Math.sin(t * 12) : 1 - 0.012 * Math.sin(t * 2.5);
  petAvatarWrap.style.transform = `scale(${sx}, ${sy})`;
  requestAnimationFrame(animateMobilePet);
}

// ============================================================================
// NAVIGATION & MAIN RENDERER
// ============================================================================
function renderBottomNav() {
  const inHub = HUB_TABS.some((t) => t.id === activeTab);
  const items = [
    { id: "today", icon: "☀️", label: L("tab.today") },
    { id: "week", icon: "📅", label: L("tab.week") },
    { id: "ddl", icon: "⏳", label: "DDL" },
    { id: "goals", icon: "🏔️", label: L("tab.goals") },
    { id: lastHubTab, icon: "🐾", label: L("side.pet"), active: inHub }
  ];
  navEl.innerHTML = items
    .map(
      (it) => `
      <button class="bnav-btn ${(it.active ?? activeTab === it.id) ? "active" : ""}" data-nav="${it.id}">
        <span class="ico">${it.icon}</span>
        <span>${esc(it.label)}</span>
      </button>`
    )
    .join("");
  navEl.querySelectorAll("[data-nav]").forEach((b) => {
    b.onclick = () => switchMobileTab(b.dataset.nav);
  });
}

export function renderHubStripHtml() {
  return `
    <div class="pill-strip">
      ${HUB_TABS.map(
        (t) => `<button class="strip-tab ${activeTab === t.id ? "active" : ""}" data-hub="${t.id}">${t.icon} ${esc(L("tab." + t.id))}</button>`
      ).join("")}
    </div>`;
}

export function bindHubStrip(root) {
  root.querySelectorAll("[data-hub]").forEach((b) => {
    b.onclick = () => switchMobileTab(b.dataset.hub);
  });
}

export function renderApp(force = false) {
  const act = document.activeElement;
  if (!force && act && (act.tagName === "INPUT" || act.tagName === "TEXTAREA")) {
    if (act.type !== "checkbox" && act.type !== "range") return;
  }

  renderBottomNav();
  renderFloatingPet();

  switch (activeTab) {
    case "today": renderToday(); break;
    case "week": renderWeek(); break;
    case "ddl": renderDDL(); break;
    case "goals": renderGoals(); break;
    case "aiAssistant": renderAICoach(); break;
    case "memo": renderMemo(); break;
    case "vfx": renderMobileVFXTab(mainEl, renderApp, renderHubStripHtml, bindHubStrip); break;
    case "pet": renderMobilePetCreatorTab(mainEl, renderApp, renderHubStripHtml, bindHubStrip); break;
    case "history": renderMobileHistoryTab(mainEl, renderApp, renderHubStripHtml, bindHubStrip); break;
    case "screenTime": renderMobileScreenTimeTab(mainEl, renderApp, renderHubStripHtml, bindHubStrip); break;
    case "settings": renderMobileSettingsTab(mainEl, renderApp, renderHubStripHtml, bindHubStrip, openInstallGuideSheet); break;
    default: renderToday(); break;
  }
}

// ============================================================================
// 1. TODAY (Mobile Touch 24h Timeline + Clock Dial + Anytime + Recurring + Backlog)
// ============================================================================
function renderToday() {
  const d = mui.todayDate;
  const all = PlannerStore.tasksForDay(d);
  const scheduled = all.filter((t) => t.startMinute != null);
  const anytime = all.filter((t) => t.startMinute == null && !t.isRecurring);
  const recurring = all.filter((t) => t.isRecurring);
  const pool = PlannerStore.backlogPool;
  const calEvents = d === Day.today ? PlannerStore.calendarEventsToday : [];

  mainEl.innerHTML = `
    <div class="m-hdr">
      <div>
        <h1 class="m-title">☀️ ${esc(L("tab.today"))} · <span style="color:var(--accent)">${d.slice(5)}</span></h1>
      </div>
      <div style="display:flex;gap:5px;">
        <button class="btn btn-sm" id="mtd-prev">◀</button>
        <button class="btn btn-sm" id="mtd-now">${esc(L("tab.today"))}</button>
        <button class="btn btn-sm" id="mtd-next">▶</button>
        <button class="btn btn-sm ${mui.todayMode === "timeline" ? "btn-primary" : ""}" id="mtd-tl">24h轴</button>
        <button class="btn btn-sm ${mui.todayMode === "clock" ? "btn-primary" : ""}" id="mtd-clk">钟表</button>
      </div>
    </div>

    <div class="card">
      <form id="mtd-form" style="display:flex;flex-direction:column;gap:8px;">
        <div style="display:flex;gap:8px;">
          <input id="mtd-title" class="input" style="flex:1;" placeholder="${esc(L("qc.placeholder.todo"))}" />
          <button type="submit" class="btn btn-primary">+ ${esc(L("common.add"))}</button>
        </div>
        <div style="display:flex;align-items:center;justify-content:space-between;gap:8px;flex-wrap:wrap;">
          <div style="display:flex;gap:6px;align-items:center;">
            <input id="mtd-time" type="time" class="input" style="padding:4px 8px;font-size:14px;" />
            <select id="mtd-target" class="select" style="padding:4px 8px;font-size:13px;">
              <option value="today">今日计划</option>
              <option value="pool">待办时间池</option>
            </select>
          </div>
          <div id="mtd-cols">${colorDotsHtml(mui.newColorIdx)}</div>
        </div>
      </form>
    </div>

    <div class="card">
      <div class="card-title"><span>🌿 今日随心办 (${anytime.filter((x) => !x.done).length})</span></div>
      ${anytime.length ? anytime.map((t) => mTaskRow(t, true)).join("") : `<div style="color:var(--muted);font-size:12.5px;">暂无随心办事项</div>`}
    </div>

    <div class="card">
      <div class="card-title">
        <span>🔁 周期性待办</span>
        <button class="btn btn-sm" id="mtd-add-rec">+ 新增</button>
      </div>
      ${recurring.length ? recurring.map((t) => mTaskRow(t, true)).join("") : `<div style="color:var(--muted);font-size:12.5px;">今日无周期打卡项</div>`}
    </div>

    <div class="card">
      <div class="card-title"><span>⏱️ 24 小时${mui.todayMode === "timeline" ? "时间轴" : "钟表盘"} (${scheduled.length})</span></div>
      ${
        mui.todayMode === "timeline"
          ? `<div class="m-tl-wrap" id="mtl-wrap"><div class="m-tl-inner" id="mtl-inner"></div></div>`
          : `<div style="display:flex;justify-content:center;"><canvas id="m-clk-cv" width="310" height="310"></canvas></div>`
      }
    </div>

    <div class="card">
      <div class="card-title"><span>📥 24h 待办时间池 (${pool.length})</span></div>
      ${
        pool.length
          ? pool.map((t) => `
              <div class="task-row">
                <span style="width:9px;height:9px;border-radius:50%;background:${colorHex(t.colorIdx)};"></span>
                <span class="task-title">${esc(t.title)}</span>
                <button class="btn btn-sm" data-to-td="${esc(t.id)}">排入今日</button>
                <button class="btn-ghost" data-del="${esc(t.id)}">✕</button>
              </div>`).join("")
          : `<div style="color:var(--muted);font-size:12.5px;">待办池暂无未排期事项</div>`
      }
    </div>
  `;

  document.getElementById("mtd-prev").onclick = () => { mui.todayDate = Day.addDays(d, -1); renderApp(true); };
  document.getElementById("mtd-now").onclick = () => { mui.todayDate = Day.today; renderApp(true); };
  document.getElementById("mtd-next").onclick = () => { mui.todayDate = Day.addDays(d, 1); renderApp(true); };
  document.getElementById("mtd-tl").onclick = () => { mui.todayMode = "timeline"; renderApp(true); };
  document.getElementById("mtd-clk").onclick = () => { mui.todayMode = "clock"; renderApp(true); };

  mainEl.querySelectorAll("#mtd-cols .color-dot").forEach((b) => {
    b.onclick = () => { mui.newColorIdx = Number(b.dataset.cidx); renderApp(true); };
  });

  document.getElementById("mtd-form").onsubmit = (e) => {
    e.preventDefault();
    const title = document.getElementById("mtd-title").value.trim();
    if (!title) return;
    const tv = document.getElementById("mtd-time").value;
    let sm = null;
    if (tv) { const [h, m] = tv.split(":").map(Number); sm = h * 60 + m; }
    const tg = document.getElementById("mtd-target").value;
    PlannerStore.addTask({ title, day: tg === "pool" ? null : d, startMinute: tg === "pool" ? null : sm, colorIdx: mui.newColorIdx });
    renderApp(true);
  };

  document.getElementById("mtd-add-rec").onclick = () => {
    const t = prompt("新增每日周期打卡待办：");
    if (t && t.trim()) {
      PlannerStore.addRecurringTask({ title: t.trim(), rule: { type: "daily" }, colorIdx: mui.newColorIdx });
      renderApp(true);
    }
  };

  bindTaskActions(mainEl, d);

  if (mui.todayMode === "timeline") {
    const inner = document.getElementById("mtl-inner");
    const pxH = 44, pxM = pxH / 60;
    let html = "";
    for (let h = 0; h <= 24; h++) {
      html += `<div class="m-tl-lbl" style="top:${h * pxH}px">${String(h).padStart(2, "0")}:00</div>`;
      html += `<div class="m-tl-line" style="top:${h * pxH}px"></div>`;
    }
    if (d === Day.today) {
      html += `<div style="position:absolute;left:44px;right:0;height:2px;background:#EF4444;top:${Day.nowMinutes() * pxM}px;z-index:8;"></div>`;
    }
    const items = layoutTimelineBlocks([
      ...scheduled,
      ...calEvents.filter((e) => !e.isAllDay).map((e) => ({ ...e, isCal: true, colorIdx: 3 }))
    ]);
    for (const it of items) {
      const top = (it.startMinute || 0) * pxM;
      const ht = Math.max(22, (it.duration || 45) * pxM);
      const cw = (100 - 15) / it.totalCols;
      const lp = 14 + it.col * cw;
      const col = it.isCal ? "#0EA5E9" : colorHex(it.colorIdx);
      html += `
        <div class="m-tl-blk" style="top:${top}px;height:${ht}px;left:${lp}%;width:calc(${cw}% - 4px);background:${col}22;border-left-color:${col};">
          <strong style="color:${col}">${Day.formatTime(it.startMinute)}</strong> ${esc(it.title)}
        </div>`;
    }
    inner.innerHTML = html;
    const wrap = document.getElementById("mtl-wrap");
    if (wrap) wrap.scrollTop = Math.max(0, (Day.nowMinutes() - 120) * pxM);
  } else {
    const cv = document.getElementById("m-clk-cv");
    const ctx = cv.getContext("2d");
    const cx = 155, cy = 155, r = 118;
    ctx.strokeStyle = "rgba(128,128,128,0.25)";
    ctx.lineWidth = 2;
    ctx.beginPath(); ctx.arc(cx, cy, r, 0, Math.PI * 2); ctx.stroke();
    for (const t of scheduled) {
      const a0 = ((t.startMinute || 0) / 1440) * Math.PI * 2 - Math.PI / 2;
      const a1 = (((t.startMinute || 0) + (t.duration || 45)) / 1440) * Math.PI * 2 - Math.PI / 2;
      ctx.strokeStyle = colorHex(t.colorIdx);
      ctx.lineWidth = 15;
      ctx.beginPath(); ctx.arc(cx, cy, r - 12, a0, a1); ctx.stroke();
    }
    ctx.fillStyle = "#888"; ctx.font = "600 10px sans-serif"; ctx.textAlign = "center"; ctx.textBaseline = "middle";
    for (let h = 0; h < 24; h += 3) {
      const a = (h / 24) * Math.PI * 2 - Math.PI / 2;
      ctx.fillText(`${h}:00`, cx + Math.cos(a) * (r + 18), cy + Math.sin(a) * (r + 18));
    }
  }
}

function mTaskRow(t, showTimePicker = false) {
  const c = colorHex(t.colorIdx);
  return `
    <div class="task-row">
      <button class="task-check" data-tog="${esc(t.id)}" style="border-color:${c};${t.done ? `background:${c};` : ""}">${t.done ? "✓" : ""}</button>
      <span class="task-title ${t.done ? "done" : ""}">${esc(t.title)}</span>
      ${
        showTimePicker
          ? `<input type="time" class="input" style="padding:2px 5px;font-size:12px;width:86px;" value="${t.startMinute != null ? Day.formatTime(t.startMinute) : ""}" data-tm="${esc(t.id)}" />`
          : ""
      }
      <button class="btn-ghost" data-del="${esc(t.id)}">✕</button>
    </div>`;
}

function bindTaskActions(root, targetDay = Day.today) {
  root.querySelectorAll("[data-tog]").forEach((b) => {
    b.onclick = () => { PlannerStore.toggleTask(b.dataset.tog); renderApp(true); };
  });
  root.querySelectorAll("[data-del]").forEach((b) => {
    b.onclick = () => { PlannerStore.deleteTask(b.dataset.del); renderApp(true); };
  });
  root.querySelectorAll("[data-tm]").forEach((inp) => {
    inp.onchange = () => {
      if (!inp.value) PlannerStore.updateTask(inp.dataset.tm, { startMinute: null });
      else {
        const [h, m] = inp.value.split(":").map(Number);
        PlannerStore.updateTask(inp.dataset.tm, { startMinute: h * 60 + m });
      }
      renderApp(true);
    };
  });
  root.querySelectorAll("[data-to-td]").forEach((b) => {
    b.onclick = () => { PlannerStore.updateTask(b.dataset.toTd, { day: targetDay }); renderApp(true); };
  });
}

// ============================================================================
// 2. WEEK (Touch-Friendly Day Reassignment + Weekly Anytime "本周随心办")
// ============================================================================
function renderWeek() {
  const mon = mui.weekMonday;
  const days = Array.from({ length: mui.weekCount }, (_, i) => Day.addDays(mon, i));
  const wAny = PlannerStore.weeklyAnytimeTasks(mon);

  mainEl.innerHTML = `
    <div class="m-hdr">
      <h1 class="m-title">📅 ${esc(L("tab.week"))}</h1>
      <div style="display:flex;gap:5px;">
        <button class="btn btn-sm" id="mw-p">◀</button>
        <button class="btn btn-sm" id="mw-t">本周</button>
        <button class="btn btn-sm" id="mw-n">▶</button>
        <button class="btn btn-sm ${mui.weekCount === 5 ? "btn-primary" : ""}" id="mw-5">5天</button>
        <button class="btn btn-sm ${mui.weekCount === 7 ? "btn-primary" : ""}" id="mw-7">7天</button>
      </div>
    </div>

    <div class="card">
      <div class="card-title"><span>🌈 本周随心办 (${wAny.filter((x) => !x.done).length})</span></div>
      <form id="mw-any-f" style="display:flex;gap:8px;margin-bottom:8px;">
        <input id="mw-any-in" class="input" style="flex:1;" placeholder="添加本周随心办…" />
        <button type="submit" class="btn btn-primary">+</button>
      </form>
      ${wAny.map((t) => `
        <div class="task-row">
          <button class="task-check" data-tog="${esc(t.id)}" style="border-color:${colorHex(t.colorIdx)};${t.done ? `background:${colorHex(t.colorIdx)};` : ""}">${t.done ? "✓" : ""}</button>
          <span class="task-title ${t.done ? "done" : ""}">${esc(t.title)}</span>
          <select class="select" data-mv-day="${esc(t.id)}" style="padding:3px 6px;font-size:12px;">
            <option value="">排入某天…</option>
            ${days.map((d) => `<option value="${d}">${d.slice(5)}</option>`).join("")}
          </select>
          <button class="btn-ghost" data-del="${esc(t.id)}">✕</button>
        </div>`).join("")}
    </div>

    ${days.map((d) => {
      const list = PlannerStore.tasksForDay(d);
      const isTd = d === Day.today;
      return `
        <div class="card" style="${isTd ? "border-color:var(--accent);" : ""}">
          <div class="card-title">
            <span style="${isTd ? "color:var(--accent);" : ""}">${d} ${isTd ? "· 今天" : ""}</span>
            <button class="btn btn-sm" data-add-d="${d}">+ 添加</button>
          </div>
          ${list.length ? list.map((t) => mTaskRow(t, false)).join("") : `<div style="color:var(--muted);font-size:12px;">暂无安排</div>`}
        </div>`;
    }).join("")}
  `;

  document.getElementById("mw-p").onclick = () => { mui.weekMonday = Day.addDays(mon, -7); renderApp(true); };
  document.getElementById("mw-t").onclick = () => { mui.weekMonday = Day.mondayOf(new Date()); renderApp(true); };
  document.getElementById("mw-n").onclick = () => { mui.weekMonday = Day.addDays(mon, 7); renderApp(true); };
  document.getElementById("mw-5").onclick = () => { mui.weekCount = 5; renderApp(true); };
  document.getElementById("mw-7").onclick = () => { mui.weekCount = 7; renderApp(true); };

  document.getElementById("mw-any-f").onsubmit = (e) => {
    e.preventDefault();
    const v = document.getElementById("mw-any-in").value.trim();
    if (v) { PlannerStore.addTask({ title: v, day: null, weekKey: mon }); renderApp(true); }
  };
  mainEl.querySelectorAll("[data-mv-day]").forEach((sel) => {
    sel.onchange = () => {
      if (sel.value) {
        PlannerStore.updateTask(sel.dataset.mvDay, { day: sel.value, weekKey: null });
        renderApp(true);
      }
    };
  });
  mainEl.querySelectorAll("[data-add-d]").forEach((b) => {
    b.onclick = () => {
      const t = prompt(`添加 ${b.dataset.addD} 待办：`);
      if (t && t.trim()) { PlannerStore.addTask({ title: t.trim(), day: b.dataset.addD }); renderApp(true); }
    };
  });
  bindTaskActions(mainEl);
}

// ============================================================================
// 3. PROJECT DDL (Live 1s Countdown + Pin to Floating Pet + 1-Tap Dispatch)
// ============================================================================
let mDdlTimer = null;
function renderDDL() {
  if (mDdlTimer) clearInterval(mDdlTimer);
  const now = Date.now();
  const ddls = [...PlannerStore.data.projectDDLs].sort((a, b) => a.dueDate - b.dueDate);
  const defDue = new Date(Date.now() + 3 * 86400000);
  const defIso = new Date(defDue.getTime() - defDue.getTimezoneOffset() * 60000).toISOString().slice(0, 16);

  mainEl.innerHTML = `
    <div class="m-hdr">
      <div>
        <h1 class="m-title">⏳ ${esc(L("tab.ddl"))}</h1>
        <div class="m-sub">秒级倒计时 · 📌 钉在悬浮萌宠头顶 · 子步骤一键派发今日/本周</div>
      </div>
    </div>

    <div class="card">
      <form id="mddl-f" style="display:flex;flex-direction:column;gap:8px;">
        <input id="mddl-t" class="input" placeholder="输入项目 DDL 名称…" />
        <div style="display:flex;align-items:center;justify-content:space-between;gap:8px;flex-wrap:wrap;">
          <input id="mddl-d" type="datetime-local" class="input" style="font-size:13.5px;padding:6px 8px;" value="${defIso}" />
          <div id="mddl-cols">${colorDotsHtml(mui.ddlColorIdx)}</div>
          <button type="submit" class="btn btn-primary">+ 新建 DDL</button>
        </div>
      </form>
    </div>

    ${ddls.length ? ddls.map((d) => {
      const c = colorHex(d.colorIdx);
      const cd = formatDDLCountdown(d.dueDate, now, false);
      const subs = d.subtasks || [];
      return `
        <div class="card" style="border-left:4.5px solid ${cd.isOverdue && !d.completed ? "#EF4444" : c};">
          <div style="display:flex;justify-content:space-between;align-items:flex-start;gap:8px;">
            <div style="display:flex;gap:8px;align-items:center;">
              <button class="task-check" data-dd-ok="${esc(d.id)}" style="border-color:${c};${d.completed ? `background:${c};` : ""}">${d.completed ? "✓" : ""}</button>
              <div>
                <div style="font-weight:700;font-size:15px;${d.completed ? "text-decoration:line-through;opacity:0.6;" : ""}">${esc(d.title)}</div>
                <div style="font-size:11.5px;color:var(--muted);">${new Date(d.dueDate).toLocaleString()}</div>
              </div>
            </div>
            <button class="btn-ghost" data-dd-del="${esc(d.id)}">✕</button>
          </div>
          ${!d.completed ? `
            <div style="display:flex;align-items:center;justify-content:space-between;margin-top:9px;gap:8px;">
              <span class="pill" data-mcd="${d.dueDate}" style="font-size:13px;padding:4px 10px;background:${c}20;color:${cd.isOverdue ? "#EF4444" : c};font-variant-numeric:tabular-nums;">${esc(cd.text)}</span>
              <button class="btn btn-sm ${d.pinned ? "btn-primary" : ""}" data-dd-pin="${esc(d.id)}">📌 ${d.pinned ? "已钉萌宠" : "钉上萌宠"}</button>
            </div>
            <div style="margin-top:9px;padding-top:8px;border-top:1px solid var(--border);">
              ${subs.map((s) => `
                <div class="task-row" style="padding:5px 0;">
                  <button class="task-check" data-mds="${esc(d.id)}::${esc(s.id)}" style="border-color:${c};${s.done ? `background:${c};` : ""}">${s.done ? "✓" : ""}</button>
                  <span class="task-title ${s.done ? "done" : ""}" style="font-size:13px;">${esc(s.title)}</span>
                  <button class="btn btn-sm" data-mdd="${esc(d.id)}::${esc(s.id)}::today">${s.dispatchedTarget === "today" ? "✅今日" : "派今日"}</button>
                  <button class="btn btn-sm" data-mdd="${esc(d.id)}::${esc(s.id)}::week">${s.dispatchedTarget === "week" ? "✅本周" : "派本周"}</button>
                </div>`).join("")}
              <form data-mdf="${esc(d.id)}" style="display:flex;gap:6px;margin-top:6px;">
                <input class="input" style="flex:1;padding:6px 9px;font-size:14px;" placeholder="添加拆解子步骤…" />
                <button type="submit" class="btn btn-sm">+ 步骤</button>
              </form>
            </div>` : ""}
        </div>`;
    }).join("") : `<div class="card" style="text-align:center;color:var(--muted);padding:26px;">暂无项目 DDL</div>`}
  `;

  mainEl.querySelectorAll("#mddl-cols .color-dot").forEach((b) => {
    b.onclick = () => { mui.ddlColorIdx = Number(b.dataset.cidx); renderApp(true); };
  });
  document.getElementById("mddl-f").onsubmit = (e) => {
    e.preventDefault();
    const t = document.getElementById("mddl-t").value.trim();
    if (!t) return;
    const due = new Date(document.getElementById("mddl-d").value).getTime() || Date.now() + 86400000;
    PlannerStore.addProjectDDL({ title: t, dueDate: due, colorIdx: mui.ddlColorIdx, pinned: !PlannerStore.data.projectDDLs.length });
    renderApp(true);
  };
  mainEl.querySelectorAll("[data-dd-ok]").forEach((b) => { b.onclick = () => { PlannerStore.toggleDDLCompleted(b.dataset.ddOk); renderApp(true); }; });
  mainEl.querySelectorAll("[data-dd-pin]").forEach((b) => { b.onclick = () => { PlannerStore.togglePinDDL(b.dataset.ddPin); renderApp(true); }; });
  mainEl.querySelectorAll("[data-dd-del]").forEach((b) => { b.onclick = () => { PlannerStore.deleteProjectDDL(b.dataset.ddDel); renderApp(true); }; });
  mainEl.querySelectorAll("[data-mds]").forEach((b) => {
    b.onclick = () => { const [d, s] = b.dataset.mds.split("::"); PlannerStore.toggleDDLSubtask(d, s); renderApp(true); };
  });
  mainEl.querySelectorAll("[data-mdd]").forEach((b) => {
    b.onclick = () => { const [d, s, tg] = b.dataset.mdd.split("::"); PlannerStore.dispatchDDLSubtask(d, s, tg); renderApp(true); };
  });
  mainEl.querySelectorAll("[data-mdf]").forEach((f) => {
    f.onsubmit = (e) => {
      e.preventDefault();
      const inp = f.querySelector("input");
      if (inp?.value.trim()) { PlannerStore.addDDLSubtask(f.dataset.mdf, inp.value.trim()); renderApp(true); }
    };
  });

  mDdlTimer = setInterval(() => {
    if (activeTab !== "ddl") return clearInterval(mDdlTimer);
    const ms = Date.now();
    mainEl.querySelectorAll("[data-mcd]").forEach((el) => {
      el.textContent = formatDDLCountdown(Number(el.dataset.mcd), ms, false).text;
    });
  }, 1000);
}

// ============================================================================
// 4. LONG-TERM GOALS & LIFE FOCUS RADAR / TOUCH BOARD
// ============================================================================
function renderGoals() {
  const goals = PlannerStore.data.goals;
  const dims = [...PlannerStore.data.lifeDimensions].sort((a, b) => (a.order ?? 0) - (b.order ?? 0));

  mainEl.innerHTML = `
    <div class="m-hdr">
      <h1 class="m-title">🏔️ ${esc(L("tab.goals"))}</h1>
      <div style="display:flex;gap:6px;">
        <button class="btn btn-sm" id="mgl-ai">✨ AI 拆解</button>
        <button class="btn btn-sm" id="mgl-dim">+ 新维度</button>
      </div>
    </div>

    <div class="card">
      <div class="card-title"><span>📋 长期规划总览 & 八维平衡雷达</span></div>
      <div style="display:flex;justify-content:center;margin-bottom:10px;">
        <canvas id="m-radar" width="230" height="200"></canvas>
      </div>
      ${goals.map((g) => {
        const st = PlannerStore.goalCheckInStats(g);
        const pct = Math.round(st.progress * 100);
        const col = colorHex(g.colorIdx);
        return `
          <div style="margin-bottom:8px;">
            <div style="display:flex;justify-content:space-between;font-size:12.5px;margin-bottom:3px;">
              <strong>${esc(g.title)}</strong>
              <span style="color:${col};font-weight:700;">${st.checkedDays}/${st.totalDays}天 (${pct}%)</span>
            </div>
            <div style="height:6px;border-radius:99px;background:rgba(128,128,128,0.16);overflow:hidden;">
              <div style="height:100%;width:${pct}%;background:${col};"></div>
            </div>
          </div>`;
      }).join("")}
    </div>

    <div class="card">
      <form id="mgl-f" style="display:flex;flex-direction:column;gap:8px;">
        <input id="mgl-t" class="input" placeholder="新建长期目标名称…" />
        <div style="display:flex;gap:8px;align-items:center;">
          <select id="mgl-d" class="select" style="flex:1;">
            ${dims.map((d) => `<option value="${esc(d.id)}">${d.emoji} ${esc(PlannerStore.dimensionTitle(d))}</option>`).join("")}
          </select>
          <input id="mgl-days" type="number" min="1" max="365" value="30" class="input" style="width:76px;" />
          <span style="font-size:12px;color:var(--muted);">天</span>
          <button type="submit" class="btn btn-primary">+ 创建</button>
        </div>
      </form>
    </div>

    ${goals.map((g) => {
      const col = colorHex(g.colorIdx);
      const st = PlannerStore.goalCheckInStats(g);
      const cSet = new Set(g.checkedDays || []);
      const tdOn = cSet.has(Day.today);
      const cells = [];
      for (let i = 0; i < st.totalDays; i++) {
        const ds = Day.addDays(g.startDay || Day.today, i);
        cells.push(`<div class="hm-cell" data-gck="${esc(g.id)}::${ds}" style="${cSet.has(ds) ? `background:${col};` : ""}"></div>`);
      }
      return `
        <div class="card" style="border-left:4px solid ${col};">
          <div style="display:flex;justify-content:space-between;align-items:center;gap:6px;">
            <div data-gcol="${esc(g.id)}" style="cursor:pointer;font-weight:700;font-size:15px;">
              ${g.collapsed ? "▶" : "▼"} ${esc(g.title)}
            </div>
            <div style="display:flex;gap:6px;align-items:center;">
              <button class="btn btn-sm ${tdOn ? "btn-primary" : ""}" data-gck="${esc(g.id)}::${Day.today}">${tdOn ? "✅已打卡" : "🐾打卡"}</button>
              <button class="btn-ghost" data-gdel="${esc(g.id)}">✕</button>
            </div>
          </div>
          ${!g.collapsed ? `
            <div style="margin-top:10px;padding-top:10px;border-top:1px solid var(--border);">
              <div style="display:flex;align-items:center;justify-content:space-between;margin-bottom:8px;font-size:12px;">
                <span style="color:var(--muted);">所属人生关注维度：</span>
                <select class="select" data-gdim="${esc(g.id)}" style="padding:3px 8px;font-size:12.5px;">
                  ${dims.map((d) => `<option value="${esc(d.id)}" ${d.id === g.dimensionId ? "selected" : ""}>${d.emoji} ${esc(PlannerStore.dimensionTitle(d))}</option>`).join("")}
                </select>
              </div>
              <div style="font-size:11.5px;color:var(--muted);margin-bottom:6px;">打卡热力图（共 ${st.totalDays} 天，点方块补卡）：</div>
              <div class="heatmap-wrap">${cells.join("")}</div>
            </div>` : ""}
        </div>`;
    }).join("")}
  `;

  document.getElementById("mgl-ai").onclick = () => switchMobileTab("aiAssistant");
  document.getElementById("mgl-dim").onclick = () => {
    const nm = prompt("新增人生关注维度名称：");
    if (!nm?.trim()) return;
    const em = prompt("选择代表 Emoji：", "🌟") || "🌟";
    PlannerStore.data.lifeDimensions.push({ id: uid(), emoji: em.trim(), customTitle: nm.trim(), colorIdx: dims.length % 6, order: dims.length });
    PlannerStore.scheduleSave();
    renderApp(true);
  };
  document.getElementById("mgl-f").onsubmit = (e) => {
    e.preventDefault();
    const t = document.getElementById("mgl-t").value.trim();
    if (!t) return;
    PlannerStore.addGoal({
      title: t,
      dimensionId: document.getElementById("mgl-d").value,
      targetDays: Number(document.getElementById("mgl-days").value) || 30,
      colorIdx: Math.floor(Math.random() * 6)
    });
    renderApp(true);
  };
  mainEl.querySelectorAll("[data-gcol]").forEach((el) => {
    el.onclick = () => {
      const g = goals.find((x) => x.id === el.dataset.gcol);
      if (g) { g.collapsed = !g.collapsed; PlannerStore.scheduleSave(); renderApp(true); }
    };
  });
  mainEl.querySelectorAll("[data-gck]").forEach((el) => {
    el.onclick = () => { const [gid, ds] = el.dataset.gck.split("::"); PlannerStore.markGoalCheckIn(gid, ds); renderApp(true); };
  });
  mainEl.querySelectorAll("[data-gdim]").forEach((sel) => {
    sel.onchange = () => {
      const g = goals.find((x) => x.id === sel.dataset.gdim);
      if (g) { g.dimensionId = sel.value; PlannerStore.scheduleSave(); renderApp(true); }
    };
  });
  mainEl.querySelectorAll("[data-gdel]").forEach((b) => {
    b.onclick = () => {
      PlannerStore.data.goals = goals.filter((x) => x.id !== b.dataset.gdel);
      PlannerStore.scheduleSave();
      renderApp(true);
    };
  });

  // Draw radar
  const cv = document.getElementById("m-radar");
  if (cv && dims.length >= 3) {
    const ctx = cv.getContext("2d");
    const cx = 115, cy = 100, r = 68, n = Math.min(8, dims.length);
    ctx.strokeStyle = "rgba(128,128,128,0.22)";
    for (const f of [0.33, 0.66, 1]) {
      ctx.beginPath();
      for (let i = 0; i < n; i++) {
        const a = (i / n) * Math.PI * 2 - Math.PI / 2;
        if (i === 0) ctx.moveTo(cx + Math.cos(a) * r * f, cy + Math.sin(a) * r * f);
        else ctx.lineTo(cx + Math.cos(a) * r * f, cy + Math.sin(a) * r * f);
      }
      ctx.closePath(); ctx.stroke();
    }
    ctx.beginPath();
    for (let i = 0; i < n; i++) {
      const d = dims[i];
      const dg = goals.filter((g) => g.dimensionId === d.id);
      const val = Math.max(0.14, dg.length ? dg.reduce((s, g) => s + PlannerStore.goalCheckInStats(g).progress, 0) / dg.length : 0.14);
      const a = (i / n) * Math.PI * 2 - Math.PI / 2;
      if (i === 0) ctx.moveTo(cx + Math.cos(a) * r * val, cy + Math.sin(a) * r * val);
      else ctx.lineTo(cx + Math.cos(a) * r * val, cy + Math.sin(a) * r * val);
      ctx.font = "12px sans-serif"; ctx.textAlign = "center"; ctx.textBaseline = "middle";
      ctx.fillText(d.emoji, cx + Math.cos(a) * (r + 17), cy + Math.sin(a) * (r + 17));
    }
    ctx.closePath();
    ctx.fillStyle = "rgba(255,138,43,0.28)"; ctx.fill();
    ctx.strokeStyle = "#FF8A2B"; ctx.lineWidth = 2; ctx.stroke();
  }
}

// ============================================================================
// 5. AI GOAL COACH & 6. MEMO (Inside Hub Strip)
// ============================================================================
function renderAICoach() {
  mainEl.innerHTML = `
    ${renderHubStripHtml()}
    <div class="m-hdr">
      <h1 class="m-title">✨ ${esc(L("tab.aiAssistant"))}</h1>
      <div style="display:flex;gap:6px;">
        <button class="btn btn-sm ${mui.aiMode === "planner" ? "btn-primary" : ""}" id="mai-p">目标拆解</button>
        <button class="btn btn-sm ${mui.aiMode === "chat" ? "btn-primary" : ""}" id="mai-c">对话咨询</button>
      </div>
    </div>
    ${
      mui.aiMode === "planner"
        ? `<div class="card">
            <textarea id="mai-wish" class="textarea" placeholder="${esc(L("aichat.wishPlaceholder"))}"></textarea>
            <button id="mai-go" class="btn btn-primary" style="width:100%;margin-top:10px;" ${mui.aiLoading ? "disabled" : ""}>
              ✨ ${esc(mui.aiLoading ? L("aichat.thinking") : L("aichat.generatePlan"))}
            </button>
            ${mui.aiError ? `<div style="color:var(--danger);font-size:12px;margin-top:6px;">${esc(mui.aiError)}</div>` : ""}
           </div>
           ${mui.aiBlueprint ? `
             <div class="card">
               <strong>🎯 ${esc(mui.aiBlueprint.goalTitle)} (${mui.aiBlueprint.targetDays || 30}天)</strong>
               <div style="margin:8px 0;font-size:13px;">${(mui.aiBlueprint.habits || []).map((h) => `<div>🔁 ${esc(h)}</div>`).join("")}</div>
               <div style="margin:8px 0;font-size:13px;">${(mui.aiBlueprint.starters || []).map((s) => `<div>🚀 ${esc(s)}</div>`).join("")}</div>
               <button id="mai-apply" class="btn btn-primary" style="width:100%;">✅ 一键导入长期目标与今日计划</button>
             </div>` : ""}`
        : `<div class="card">
            <div style="display:flex;flex-direction:column;gap:8px;max-height:340px;overflow-y:auto;margin-bottom:10px;">
              ${mui.aiChatHistory.map((m) => `<div style="padding:9px 12px;border-radius:11px;align-self:${m.role === "user" ? "flex-end" : "flex-start"};background:${m.role === "user" ? "var(--accent)" : "var(--card-alt)"};color:${m.role === "user" ? "#fff" : "var(--text)"};">${esc(m.content)}</div>`).join("")}
            </div>
            <form id="mai-cf" style="display:flex;gap:8px;">
              <input id="mai-cin" class="input" style="flex:1;" placeholder="${esc(L("aichat.inputPlaceholder"))}" />
              <button type="submit" class="btn btn-primary">${esc(L("aichat.send"))}</button>
            </form>
           </div>`
    }
  `;
  bindHubStrip(mainEl);
  document.getElementById("mai-p").onclick = () => { mui.aiMode = "planner"; renderApp(true); };
  document.getElementById("mai-c").onclick = () => { mui.aiMode = "chat"; renderApp(true); };
  document.getElementById("mai-go")?.addEventListener("click", async () => {
    const w = document.getElementById("mai-wish").value.trim();
    if (!w) return;
    mui.aiLoading = true; mui.aiError = ""; renderApp(true);
    try {
      const reply = await callAIChatLLM({
        provider: PlannerStore.settings.aiChatProvider || "zhipu",
        settings: PlannerStore.settings,
        messages: [
          { role: "system", content: `Return ONLY valid JSON: {"goalTitle":"...","targetDays":30,"habits":["..."],"starters":["..."]}` },
          { role: "user", content: w }
        ]
      });
      const m = /\{[\s\S]*\}/.exec(reply);
      if (!m) throw new Error(L("aichat.err.parse"));
      mui.aiBlueprint = JSON.parse(m[0]);
    } catch (e) { mui.aiError = e.message || String(e); }
    mui.aiLoading = false; renderApp(true);
  });
  document.getElementById("mai-apply")?.addEventListener("click", () => {
    const bp = mui.aiBlueprint;
    if (!bp) return;
    const g = PlannerStore.addGoal({ title: bp.goalTitle, targetDays: bp.targetDays || 30, dimensionId: PlannerStore.data.lifeDimensions[0]?.id });
    (bp.habits || []).forEach((h) => PlannerStore.addRecurringTask({ title: h, rule: { type: "daily" }, goalId: g?.id }));
    (bp.starters || []).forEach((s) => PlannerStore.addTask({ title: s, day: Day.today, goalId: g?.id }));
    mui.aiBlueprint = null;
    petSay(L("aichat.petCheer"), 4);
    switchMobileTab("goals");
  });
  document.getElementById("mai-cf")?.addEventListener("submit", async (e) => {
    e.preventDefault();
    const txt = document.getElementById("mai-cin").value.trim();
    if (!txt) return;
    mui.aiChatHistory.push({ role: "user", content: txt });
    mui.aiLoading = true; renderApp(true);
    try {
      const reply = await callAIChatLLM({
        provider: PlannerStore.settings.aiChatProvider || "zhipu",
        settings: PlannerStore.settings,
        messages: mui.aiChatHistory
      });
      mui.aiChatHistory.push({ role: "assistant", content: reply });
    } catch (err) { mui.aiChatHistory.push({ role: "assistant", content: "⚠️ " + (err.message || String(err)) }); }
    mui.aiLoading = false; renderApp(true);
  });
}

function renderMemo() {
  const list = [...PlannerStore.data.memos].sort((a, b) => (b.pinned ? 1 : 0) - (a.pinned ? 1 : 0) || b.updatedAt - a.updatedAt);
  if (!mui.selectedMemoId && list[0]) mui.selectedMemoId = list[0].id;
  const cur = list.find((m) => m.id === mui.selectedMemoId) || null;

  mainEl.innerHTML = `
    ${renderHubStripHtml()}
    <div class="m-hdr">
      <h1 class="m-title">📝 ${esc(L("tab.memo"))}</h1>
      <button class="btn btn-primary btn-sm" id="mmm-add">+ 新建备忘</button>
    </div>
    ${cur ? `
      <div class="card">
        <div style="display:flex;gap:6px;margin-bottom:8px;">
          <input id="mmm-t" class="input" style="flex:1;font-weight:700;" value="${esc(cur.title)}" />
          <button class="btn btn-sm" id="mmm-pin">${cur.pinned ? "取消置顶" : "📌"}</button>
          <button class="btn btn-sm" id="mmm-del" style="color:var(--danger);">🗑</button>
        </div>
        <textarea id="mmm-b" class="textarea" style="min-height:150px;">${esc(cur.content)}</textarea>
      </div>` : ""}
    <div class="card">
      <div class="card-title"><span>全部备忘 (${list.length})</span></div>
      ${list.map((m) => `
        <div class="task-row" data-mms="${esc(m.id)}" style="cursor:pointer;">
          <span>${m.pinned ? "📌" : "📄"}</span>
          <strong style="flex:1;color:${m.id === mui.selectedMemoId ? "var(--accent)" : "var(--text)"};">${esc(m.title)}</strong>
        </div>`).join("")}
    </div>
  `;
  bindHubStrip(mainEl);
  document.getElementById("mmm-add").onclick = () => { const m = PlannerStore.addMemo(L("memo.untitled"), ""); mui.selectedMemoId = m.id; renderApp(true); };
  mainEl.querySelectorAll("[data-mms]").forEach((el) => { el.onclick = () => { mui.selectedMemoId = el.dataset.mms; renderApp(true); }; });
  if (cur) {
    document.getElementById("mmm-t").onchange = (e) => { cur.title = e.target.value; cur.updatedAt = Date.now(); PlannerStore.scheduleSave(); };
    document.getElementById("mmm-b").oninput = (e) => { cur.content = e.target.value; cur.updatedAt = Date.now(); PlannerStore.scheduleSave(); };
    document.getElementById("mmm-pin").onclick = () => { cur.pinned = !cur.pinned; PlannerStore.scheduleSave(); renderApp(true); };
    document.getElementById("mmm-del").onclick = () => { PlannerStore.data.memos = PlannerStore.data.memos.filter((x) => x.id !== cur.id); mui.selectedMemoId = null; PlannerStore.scheduleSave(); renderApp(true); };
  }
}

// ============================================================================
// MOBILE VIRTUAL KEYBOARD RHYTHM DETECTION + BOOTSTRAP
// ============================================================================
let lastStrokeMs = 0;
function triggerMobileTypingStroke() {
  const now = performance.now();
  if (now - lastStrokeMs < 32) return;
  lastStrokeMs = now;
  PetVFX.recordKeystroke(true);
}

window.addEventListener("keydown", (e) => {
  if (!e.repeat) triggerMobileTypingStroke();
});
window.addEventListener("beforeinput", () => triggerMobileTypingStroke());

(async () => {
  await PlannerStore.init(true);
  PetVFX.applySettings(PlannerStore.settings);
  await PetVFX.updateContour(PlannerStore.petImageDataUrl, PlannerStore.settings.petEmoji);
  PetVFX.registerStage(mpetBackCv, mpetFrontCv, Number(PlannerStore.settings.petSize) || 92);

  renderInstallBanner();
  renderApp(true);
  requestAnimationFrame(animateMobilePet);

  // Greeting
  const h = new Date().getHours();
  const gk = h >= 5 && h < 11 ? "greet.morning" : h >= 11 && h < 14 ? "greet.noon" : h >= 14 && h < 18 ? "greet.afternoon" : h >= 18 && h < 23 ? "greet.evening" : "greet.late";
  petSay(L(gk), 4);

  PlannerStore.addEventListener("change", () => {
    PetVFX.applySettings(PlannerStore.settings);
    PetVFX.updateContour(PlannerStore.petImageDataUrl, PlannerStore.settings.petEmoji);
    renderApp(false);
  });

  setInterval(() => {
    if (PlannerStore.pinnedCountdownDDL) renderFloatingPetOverlay();
  }, 1000);

  window.petpalAPI.onBroadcast((msg) => {
    const p = msg.payload || {};
    if (msg.type === "switch-tab" && p) switchMobileTab(p);
    else if (msg.type === "open-qc-sheet") openQuickCaptureSheet();
    else if (msg.type === "celebrate-task") {
      petMood = "happy";
      setTimeout(() => { petMood = "idle"; }, 2000);
      if (p.allDone) { PetVFX.triggerConfetti(); petSay(L("pet.allDone"), 5); }
      else {
        const pool = Lines("pet.taskDone");
        petSay(pool[Math.floor(Math.random() * pool.length)] || "⭐", 2.5);
      }
    } else if (msg.type === "celebrate-goal") {
      PetVFX.triggerConfetti();
      petSay(L("pet.goalDone"), 5);
    } else if (msg.type === "remind-task" && p.task) {
      petSay(`${Day.formatTime(p.task.startMinute)} ${p.task.title}`, 10);
    } else if (msg.type === "remind-ddl" && p.ddl) {
      petSay(`⏳ ${p.ddl.title} (${p.remainText})`, 10);
    }
  });
})();
