// PetPal Main Panel — Navigation + Plan Tabs (Today, Week, Project DDL, Long-Term Goals & Life Focus Board, AI Goal Coach, Memo)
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
import { PetVFX } from "./vfx-engine.js";
import {
  renderHistoryTab,
  renderPetCreatorTab,
  renderVFXWorkshopTab,
  renderScreenTimeTab,
  renderSettingsTab
} from "./panel-extra.js";

const PLAN_TABS = [
  { id: "today", icon: "☀️" },
  { id: "week", icon: "📅" },
  { id: "ddl", icon: "⏳" },
  { id: "goals", icon: "🏔️" },
  { id: "aiAssistant", icon: "✨" },
  { id: "memo", icon: "📝" },
  { id: "history", icon: "🗃️" }
];

const PET_TABS = [
  { id: "pet", icon: "🐾" },
  { id: "vfx", icon: "🪄" },
  { id: "screenTime", icon: "⌛" },
  { id: "settings", icon: "⚙️" }
];

const sidebarEl = document.getElementById("sidebar");
const mainEl = document.getElementById("main-pane");

const params = new URLSearchParams(window.location.search);
let currentTab = params.get("tab") || "today";

// View-local UI states
const ui = {
  todayDate: Day.today,
  todayViewMode: "timeline", // 'timeline' | 'clock'
  newColorIdx: 0,
  weekMonday: Day.mondayOf(new Date()),
  weekDaysCount: 7,
  ddlColorIdx: 1,
  goalViewSub: "list", // 'list' | 'board'
  aiMode: "planner", // 'planner' | 'chat'
  aiBlueprint: null,
  aiLoading: false,
  aiError: "",
  aiChatHistory: [],
  selectedMemoId: null,
  memoSearch: ""
};

export function esc(s) {
  return String(s ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

export function renderColorDotsHtml(selectedIdx, attrName = "data-cidx") {
  return `<div class="color-dots">
    ${URGENCY_COLORS.map(
      (c) =>
        `<button type="button" class="color-dot ${c.id === Number(selectedIdx) ? "active" : ""}" ${attrName}="${c.id}" style="background:${c.hex}" title="${esc(L(c.nameKey))}"></button>`
    ).join("")}
  </div>`;
}

export function switchTab(tab) {
  currentTab = tab;
  renderAll(true);
}

function renderSidebar() {
  sidebarEl.innerHTML = `
    <div class="brand">🐾 <span>PetPal</span></div>
    <div>
      <div class="side-sec-label">${esc(L("side.plan"))}</div>
      ${PLAN_TABS.map(
        (t) =>
          `<button class="nav-btn ${currentTab === t.id ? "active" : ""}" data-tab="${t.id}">
            <span>${t.icon}</span><span>${esc(L("tab." + t.id))}</span>
          </button>`
      ).join("")}
    </div>
    <div>
      <div class="side-sec-label">${esc(L("side.pet"))}</div>
      ${PET_TABS.map(
        (t) =>
          `<button class="nav-btn ${currentTab === t.id ? "active" : ""}" data-tab="${t.id}">
            <span>${t.icon}</span><span>${esc(L("tab." + t.id))}</span>
          </button>`
      ).join("")}
    </div>
  `;
  sidebarEl.querySelectorAll(".nav-btn").forEach((btn) => {
    btn.addEventListener("click", () => switchTab(btn.dataset.tab));
  });
}

export function renderAll(force = false) {
  // Do not interrupt active text typing / Chinese IME composition on background timer ticks
  const active = document.activeElement;
  if (!force && active && (active.tagName === "INPUT" || active.tagName === "TEXTAREA" || active.isContentEditable)) {
    if (active.type !== "checkbox" && active.type !== "radio" && active.type !== "range") {
      return;
    }
  }

  renderSidebar();
  const lockTodayScroll = currentTab === "today" && PlannerStore.settings.timelineIndependentScroll !== false && ui.todayViewMode === "timeline";
  mainEl.classList.toggle("lock-scroll", lockTodayScroll);

  switch (currentTab) {
    case "today": renderTodayTab(); break;
    case "week": renderWeekTab(); break;
    case "ddl": renderDDLTab(); break;
    case "goals": renderGoalsTab(); break;
    case "aiAssistant": renderAIAssistantTab(); break;
    case "memo": renderMemoTab(); break;
    case "history": renderHistoryTab(mainEl, renderAll); break;
    case "pet": renderPetCreatorTab(mainEl, renderAll); break;
    case "vfx": renderVFXWorkshopTab(mainEl, renderAll); break;
    case "screenTime": renderScreenTimeTab(mainEl, renderAll); break;
    case "settings": renderSettingsTab(mainEl, renderAll); break;
    default: renderTodayTab(); break;
  }
}

// ============================================================================
// 1. TODAY TAB (24h Timeline with Independent/Page Scroll + Clock View + Anytime + Recurring + Backlog)
// ============================================================================
function renderTodayTab() {
  const dayStr = ui.todayDate;
  const all = PlannerStore.tasksForDay(dayStr);
  const scheduled = all.filter((t) => t.startMinute != null);
  const anytime = all.filter((t) => t.startMinute == null && !t.isRecurring);
  const recurring = all.filter((t) => t.isRecurring);
  const pool = PlannerStore.backlogPool;
  const indep = PlannerStore.settings.timelineIndependentScroll !== false;
  const calEvents = dayStr === Day.today ? PlannerStore.calendarEventsToday : [];

  mainEl.innerHTML = `
    <div class="page-hdr">
      <div>
        <h1 class="page-title">☀️ ${esc(L("tab.today"))} · <span style="color:var(--accent);font-variant-numeric:tabular-nums;">${esc(dayStr)}</span></h1>
      </div>
      <div style="display:flex;align-items:center;gap:8px;flex-wrap:wrap;">
        <button class="btn btn-sm" id="td-prev">◀</button>
        <button class="btn btn-sm" id="td-now">${esc(L("tab.today"))}</button>
        <button class="btn btn-sm" id="td-next">▶</button>
        <button class="btn btn-sm ${ui.todayViewMode === "timeline" ? "btn-primary" : ""}" id="td-mode-tl">📊 24h Timeline</button>
        <button class="btn btn-sm ${ui.todayViewMode === "clock" ? "btn-primary" : ""}" id="td-mode-clk">🕒 Clock</button>
        ${
          ui.todayViewMode === "timeline"
            ? `<button class="btn btn-sm" id="td-scroll-toggle" title="Toggle independent timeline scroll vs full page scroll">
                ${indep ? "🔒 时间轴独立滚动" : "📜 整页联动滚动"}
               </button>`
            : ""
        }
      </div>
    </div>

    <!-- Quick Add Bar -->
    <div class="card" style="margin-bottom:14px;padding:11px 14px;">
      <form id="td-add-form" style="display:flex;align-items:center;gap:8px;flex-wrap:wrap;">
        <input id="td-new-title" class="input" style="flex:1;min-width:200px;" placeholder="${esc(L("qc.placeholder.todo"))}" />
        <input id="td-new-time" type="time" class="input" title="Start time (optional)" />
        <select id="td-new-dur" class="select">
          <option value="30">30m</option>
          <option value="45" selected>45m</option>
          <option value="60">1h</option>
          <option value="90">1.5h</option>
          <option value="120">2h</option>
        </select>
        <select id="td-new-target" class="select">
          <option value="today">☀️ ${esc(L("tab.today"))}</option>
          <option value="pool">📥 Backlog Pool</option>
        </select>
        <div id="td-color-picker">${renderColorDotsHtml(ui.newColorIdx)}</div>
        <button type="submit" class="btn btn-primary">+ ${esc(L("common.add"))}</button>
      </form>
    </div>

    <div class="today-grid" style="${indep && ui.todayViewMode === "timeline" ? "overflow:hidden;" : ""}">
      <!-- Left: 24h Timeline OR 24h Clock View -->
      <div class="card" style="display:flex;flex-direction:column;min-height:0;padding:12px;">
        <div class="card-title">
          <span>${ui.todayViewMode === "timeline" ? "⏱️ 24h 时间轴 (00:00 – 24:00)" : "🕒 24h 钟表日程盘"}</span>
          <span style="font-size:12px;color:var(--muted);font-weight:500;">${scheduled.length} 项排程${calEvents.length ? ` · 📅 ${calEvents.length}` : ""}</span>
        </div>
        ${
          ui.todayViewMode === "timeline"
            ? `<div id="tl-scroll" class="timeline-scroll" style="${indep ? "flex:1;" : "max-height:none;overflow:visible;"}">
                <div id="tl-canvas" class="timeline-canvas"></div>
               </div>`
            : `<div style="display:flex;justify-content:center;align-items:center;padding:16px;">
                <canvas id="clock-canvas" width="380" height="380" style="max-width:100%;"></canvas>
               </div>`
        }
      </div>

      <!-- Right: Today Anytime + Recurring + Backlog Pool -->
      <div style="display:flex;flex-direction:column;gap:12px;${indep && ui.todayViewMode === "timeline" ? "overflow-y:auto;padding-right:4px;" : ""}">
        <div class="card">
          <div class="card-title">
            <span>🌿 今日随心办</span>
            <span class="pill" style="background:var(--accent-soft);color:var(--accent);">${anytime.filter((x) => !x.done).length} 待完成</span>
          </div>
          ${anytime.length ? anytime.map((t) => renderTaskRowHtml(t, true)).join("") : `<div style="color:var(--muted);font-size:12.5px;">暂无未排时间的随心待办</div>`}
        </div>

        <div class="card">
          <div class="card-title">
            <span>🔁 周期性待办</span>
            <button type="button" class="btn btn-sm" id="td-add-rec-btn">+ 新增周期项</button>
          </div>
          ${recurring.length ? recurring.map((t) => renderTaskRowHtml(t, true)).join("") : `<div style="color:var(--muted);font-size:12.5px;">今日无周期性打卡待办</div>`}
        </div>

        <div class="card">
          <div class="card-title">
            <span>📥 24h 待办时间池 (Backlog)</span>
            <span style="font-size:12px;color:var(--muted);">${pool.length}</span>
          </div>
          ${
            pool.length
              ? pool
                  .map(
                    (t) => `<div class="task-row">
                      <span style="width:9px;height:9px;border-radius:50%;background:${colorHex(t.colorIdx)};flex-shrink:0;"></span>
                      <span class="task-title">${esc(t.title)}</span>
                      <button class="btn btn-sm" data-pool-to-today="${esc(t.id)}">排入今日</button>
                      <button class="btn-ghost" data-del-task="${esc(t.id)}">✕</button>
                    </div>`
                  )
                  .join("")
              : `<div style="color:var(--muted);font-size:12.5px;">待办池空空如也～随时把暂不定日期的想法放进来</div>`
          }
        </div>
      </div>
    </div>
  `;

  // Bind navigation & toggles
  document.getElementById("td-prev").onclick = () => { ui.todayDate = Day.addDays(ui.todayDate, -1); renderAll(true); };
  document.getElementById("td-now").onclick = () => { ui.todayDate = Day.today; renderAll(true); };
  document.getElementById("td-next").onclick = () => { ui.todayDate = Day.addDays(ui.todayDate, 1); renderAll(true); };
  document.getElementById("td-mode-tl").onclick = () => { ui.todayViewMode = "timeline"; renderAll(true); };
  document.getElementById("td-mode-clk").onclick = () => { ui.todayViewMode = "clock"; renderAll(true); };
  document.getElementById("td-scroll-toggle")?.addEventListener("click", () => {
    PlannerStore.updateSettings({ timelineIndependentScroll: !indep });
  });

  document.querySelectorAll("#td-color-picker .color-dot").forEach((b) => {
    b.onclick = () => {
      ui.newColorIdx = Number(b.dataset.cidx);
      renderAll(true);
    };
  });

  document.getElementById("td-add-form").onsubmit = (e) => {
    e.preventDefault();
    const title = document.getElementById("td-new-title").value.trim();
    if (!title) return;
    const tv = document.getElementById("td-new-time").value;
    let startMinute = null;
    if (tv) {
      const [h, m] = tv.split(":").map(Number);
      startMinute = h * 60 + m;
    }
    const duration = Number(document.getElementById("td-new-dur").value) || 45;
    const target = document.getElementById("td-new-target").value;
    PlannerStore.addTask({
      title,
      day: target === "pool" ? null : dayStr,
      startMinute: target === "pool" ? null : startMinute,
      duration,
      colorIdx: ui.newColorIdx
    });
    renderAll(true);
  };

  document.getElementById("td-add-rec-btn").onclick = () => {
    const title = prompt("输入周期性待办名称（如：背单词 20 分钟）：");
    if (!title || !title.trim()) return;
    const ruleType = prompt("周期类型：输入 daily（每天）/ weekdays（工作日）/ weekends（周末）", "daily") || "daily";
    PlannerStore.addRecurringTask({
      title: title.trim(),
      rule: { type: ["daily", "weekdays", "weekends"].includes(ruleType) ? ruleType : "daily" },
      colorIdx: ui.newColorIdx
    });
    renderAll(true);
  };

  bindCommonTaskRowActions(mainEl, dayStr);

  if (ui.todayViewMode === "timeline") {
    populate24hTimeline(scheduled, calEvents, dayStr);
  } else {
    draw24hClockCanvas(scheduled, calEvents);
  }
}

function renderTaskRowHtml(t, allowTimeAssign = false) {
  const c = colorHex(t.colorIdx);
  return `
    <div class="task-row">
      <button class="task-check ${t.done ? "done" : ""}" data-toggle-task="${esc(t.id)}" style="border-color:${c};${t.done ? `background:${c};` : ""}">
        ${t.done ? "✓" : ""}
      </button>
      ${t.isRecurring ? `<span title="Recurring" style="font-size:11px;">🔁</span>` : ""}
      ${
        t.startMinute != null
          ? `<span class="pill" style="background:${c}22;color:${c};font-variant-numeric:tabular-nums;">${Day.formatTime(t.startMinute)}</span>`
          : ""
      }
      <span class="task-title ${t.done ? "done" : ""}">${esc(t.title)}</span>
      ${
        allowTimeAssign
          ? `<input type="time" class="input" style="padding:2px 5px;font-size:11px;width:82px;" value="${t.startMinute != null ? Day.formatTime(t.startMinute) : ""}" data-set-time="${esc(t.id)}" title="Set timeline time" />`
          : ""
      }
      <button class="btn-ghost" data-del-task="${esc(t.id)}">✕</button>
    </div>`;
}

function bindCommonTaskRowActions(root, targetDay = Day.today) {
  root.querySelectorAll("[data-toggle-task]").forEach((b) => {
    b.onclick = () => {
      PlannerStore.toggleTask(b.dataset.toggleTask);
      renderAll(true);
    };
  });
  root.querySelectorAll("[data-del-task]").forEach((b) => {
    b.onclick = () => {
      PlannerStore.deleteTask(b.dataset.delTask);
      renderAll(true);
    };
  });
  root.querySelectorAll("[data-set-time]").forEach((inp) => {
    inp.onchange = () => {
      if (!inp.value) {
        PlannerStore.updateTask(inp.dataset.setTime, { startMinute: null });
      } else {
        const [h, m] = inp.value.split(":").map(Number);
        PlannerStore.updateTask(inp.dataset.setTime, { startMinute: h * 60 + m });
      }
      renderAll(true);
    };
  });
  root.querySelectorAll("[data-pool-to-today]").forEach((b) => {
    b.onclick = () => {
      PlannerStore.updateTask(b.dataset.poolToToday, { day: targetDay });
      renderAll(true);
    };
  });
}

function populate24hTimeline(scheduled, calEvents, dayStr) {
  const canvas = document.getElementById("tl-canvas");
  const scrollWrap = document.getElementById("tl-scroll");
  if (!canvas) return;
  const pxPerHour = 48;
  const pxPerMin = pxPerHour / 60;

  let html = "";
  for (let h = 0; h <= 24; h++) {
    const top = h * pxPerHour;
    html += `<div class="tl-hour-label" style="top:${top}px">${String(h).padStart(2, "0")}:00</div>`;
    html += `<div class="tl-hour-line" style="top:${top}px"></div>`;
  }

  if (dayStr === Day.today) {
    const nowTop = Day.nowMinutes() * pxPerMin;
    html += `<div class="tl-now-line" style="top:${nowTop}px"></div>`;
  }

  const combined = [
    ...scheduled.map((t) => ({ ...t, isCal: false })),
    ...calEvents.filter((e) => !e.isAllDay).map((e) => ({ ...e, isCal: true, colorIdx: 3 }))
  ];
  const laidOut = layoutTimelineBlocks(combined);

  for (const item of laidOut) {
    const top = (item.startMinute ?? 0) * pxPerMin;
    const height = Math.max(22, (item.duration || 45) * pxPerMin);
    const colW = (100 - 12) / item.totalCols;
    const leftPct = 10 + item.col * colW;
    const col = item.isCal ? "#0EA5E9" : colorHex(item.colorIdx);

    html += `
      <div class="tl-block" data-tl-id="${item.isCal ? "" : esc(item.id)}"
           style="top:${top}px;height:${height}px;left:${leftPct}%;width:calc(${colW}% - 6px);background:${col}20;border-left-color:${col};">
        <div style="display:flex;align-items:center;gap:5px;">
          ${
            item.isCal
              ? `<span>📅</span>`
              : `<input type="checkbox" ${item.done ? "checked" : ""} data-toggle-tl="${esc(item.id)}" style="accent-color:${col};cursor:pointer;" />`
          }
          <strong style="font-size:11px;color:${col};font-variant-numeric:tabular-nums;">${Day.formatTime(item.startMinute)}</strong>
          <span style="font-weight:600;${item.done ? "text-decoration:line-through;opacity:0.6;" : ""};white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${esc(item.title)}</span>
        </div>
      </div>`;
  }

  canvas.innerHTML = html;

  canvas.querySelectorAll("[data-toggle-tl]").forEach((cb) => {
    cb.onclick = (e) => {
      e.stopPropagation();
      PlannerStore.toggleTask(cb.dataset.toggleTl);
      renderAll(true);
    };
  });

  // Drag block vertically to reschedule in 15-minute increments
  canvas.querySelectorAll(".tl-block[data-tl-id]").forEach((blk) => {
    const id = blk.dataset.tlId;
    if (!id) return;
    blk.addEventListener("mousedown", (e) => {
      if (e.target.tagName === "INPUT") return;
      const startY = e.clientY;
      const origTop = parseFloat(blk.style.top) || 0;
      const onMove = (me) => {
        const ny = Math.max(0, Math.min(1152 - 24, origTop + (me.clientY - startY)));
        blk.style.top = `${ny}px`;
      };
      const onUp = (ue) => {
        window.removeEventListener("mousemove", onMove);
        window.removeEventListener("mouseup", onUp);
        if (Math.abs(ue.clientY - startY) < 4) return;
        const rawMin = (parseFloat(blk.style.top) || 0) / pxPerMin;
        const snapped = Math.max(0, Math.min(1410, Math.round(rawMin / 15) * 15));
        PlannerStore.updateTask(id, { startMinute: snapped });
        renderAll(true);
      };
      window.addEventListener("mousemove", onMove);
      window.addEventListener("mouseup", onUp);
    });
  });

  // Auto scroll near current hour
  if (scrollWrap && PlannerStore.settings.timelineIndependentScroll !== false) {
    const targetScroll = Math.max(0, (Day.nowMinutes() - 120) * pxPerMin);
    scrollWrap.scrollTop = targetScroll;
  }
}

function draw24hClockCanvas(scheduled, calEvents) {
  const cv = document.getElementById("clock-canvas");
  if (!cv) return;
  const ctx = cv.getContext("2d");
  const cx = 190, cy = 190, r = 148;
  ctx.clearRect(0, 0, 380, 380);

  ctx.strokeStyle = "rgba(128,128,128,0.25)";
  ctx.lineWidth = 2;
  ctx.beginPath();
  ctx.arc(cx, cy, r, 0, Math.PI * 2);
  ctx.stroke();

  // Task arcs on 24h dial
  for (const t of [...scheduled, ...calEvents.map((e) => ({ ...e, colorIdx: 3 }))]) {
    const a0 = ((t.startMinute || 0) / 1440) * Math.PI * 2 - Math.PI / 2;
    const a1 = (((t.startMinute || 0) + (t.duration || 45)) / 1440) * Math.PI * 2 - Math.PI / 2;
    ctx.strokeStyle = colorHex(t.colorIdx);
    ctx.lineWidth = 18;
    ctx.beginPath();
    ctx.arc(cx, cy, r - 14, a0, a1);
    ctx.stroke();
  }

  // 24 hour markers
  ctx.fillStyle = "#888";
  ctx.font = "600 11px system-ui";
  ctx.textAlign = "center";
  ctx.textBaseline = "middle";
  for (let h = 0; h < 24; h += 2) {
    const ang = (h / 24) * Math.PI * 2 - Math.PI / 2;
    ctx.fillText(`${h}:00`, cx + Math.cos(ang) * (r + 22), cy + Math.sin(ang) * (r + 22));
  }

  // Current time hand
  const nowA = (Day.nowMinutes() / 1440) * Math.PI * 2 - Math.PI / 2;
  ctx.strokeStyle = "#EF4444";
  ctx.lineWidth = 2.5;
  ctx.beginPath();
  ctx.moveTo(cx, cy);
  ctx.lineTo(cx + Math.cos(nowA) * (r - 6), cy + Math.sin(nowA) * (r - 6));
  ctx.stroke();
}

// ============================================================================
// 2. WEEK TAB (5-Day / 7-Day Drag Board + Weekly Anytime "本周随心办")
// ============================================================================
function renderWeekTab() {
  const mon = ui.weekMonday;
  const count = ui.weekDaysCount;
  const days = Array.from({ length: count }, (_, i) => Day.addDays(mon, i));
  const weeklyAny = PlannerStore.weeklyAnytimeTasks(mon);

  mainEl.innerHTML = `
    <div class="page-hdr">
      <div>
        <h1 class="page-title">📅 ${esc(L("tab.week"))} · <span style="color:var(--accent)">${esc(mon)} ~ ${esc(days[days.length - 1])}</span></h1>
      </div>
      <div style="display:flex;gap:8px;">
        <button class="btn btn-sm" id="wk-prev">◀ 上周</button>
        <button class="btn btn-sm" id="wk-this">本周</button>
        <button class="btn btn-sm" id="wk-next">下周 ▶</button>
        <button class="btn btn-sm ${count === 5 ? "btn-primary" : ""}" id="wk-5d">5 天</button>
        <button class="btn btn-sm ${count === 7 ? "btn-primary" : ""}" id="wk-7d">7 天</button>
      </div>
    </div>

    <!-- Weekly Anytime Section (本周随心办) -->
    <div class="card" style="margin-bottom:16px;">
      <div class="card-title">
        <span>🌈 本周随心办（不指定具体星期，本周内灵活完成，可拖拽到下方某一天）</span>
        <span class="pill" style="background:var(--accent-soft);color:var(--accent);">${weeklyAny.filter((t) => !t.done).length} 项</span>
      </div>
      <form id="wk-any-form" style="display:flex;gap:8px;margin-bottom:10px;">
        <input id="wk-any-input" class="input" style="flex:1;" placeholder="添加一条本周随心办事项…" />
        <button type="submit" class="btn btn-primary">+ ${esc(L("common.add"))}</button>
      </form>
      <div style="display:flex;flex-wrap:wrap;gap:8px;">
        ${
          weeklyAny.length
            ? weeklyAny
                .map(
                  (t) => `<div class="task-row" draggable="true" data-drag-task="${esc(t.id)}" style="background:var(--card-alt);border:1px solid var(--border);">
                    <button class="task-check ${t.done ? "done" : ""}" data-toggle-task="${esc(t.id)}" style="border-color:${colorHex(t.colorIdx)};${t.done ? `background:${colorHex(t.colorIdx)};` : ""}">${t.done ? "✓" : ""}</button>
                    <span class="task-title ${t.done ? "done" : ""}">${esc(t.title)}</span>
                    <button class="btn-ghost" data-del-task="${esc(t.id)}">✕</button>
                  </div>`
                )
                .join("")
            : `<span style="color:var(--muted);font-size:12.5px;">暂无本周随心办事项</span>`
        }
      </div>
    </div>

    <div class="week-cols" style="grid-template-columns: repeat(${count}, minmax(135px, 1fr));">
      ${days
        .map((d) => {
          const list = PlannerStore.tasksForDay(d);
          const isToday = d === Day.today;
          return `
            <div class="week-col ${isToday ? "today-col" : ""}" data-drop-day="${d}">
              <div style="display:flex;justify-content:space-between;align-items:center;padding-bottom:6px;border-bottom:1px solid var(--border);">
                <strong style="font-size:12.5px;${isToday ? "color:var(--accent);" : ""}">${d.slice(5)}</strong>
                <button class="btn-ghost" data-quick-day="${d}" title="Add">+ </button>
              </div>
              ${list
                .map(
                  (t) => `
                  <div class="task-row" draggable="${!t.isRecurring}" data-drag-task="${t.isRecurring ? "" : esc(t.id)}" style="padding:5px 6px;font-size:12px;">
                    <button class="task-check ${t.done ? "done" : ""}" data-toggle-task="${esc(t.id)}" style="width:14px;height:14px;border-color:${colorHex(t.colorIdx)};${t.done ? `background:${colorHex(t.colorIdx)};` : ""}">${t.done ? "✓" : ""}</button>
                    <span class="task-title ${t.done ? "done" : ""}">${esc(t.title)}</span>
                  </div>`
                )
                .join("")}
            </div>`;
        })
        .join("")}
    </div>
  `;

  document.getElementById("wk-prev").onclick = () => { ui.weekMonday = Day.addDays(mon, -7); renderAll(true); };
  document.getElementById("wk-this").onclick = () => { ui.weekMonday = Day.mondayOf(new Date()); renderAll(true); };
  document.getElementById("wk-next").onclick = () => { ui.weekMonday = Day.addDays(mon, 7); renderAll(true); };
  document.getElementById("wk-5d").onclick = () => { ui.weekDaysCount = 5; renderAll(true); };
  document.getElementById("wk-7d").onclick = () => { ui.weekDaysCount = 7; renderAll(true); };

  document.getElementById("wk-any-form").onsubmit = (e) => {
    e.preventDefault();
    const v = document.getElementById("wk-any-input").value.trim();
    if (!v) return;
    PlannerStore.addTask({ title: v, day: null, weekKey: mon, colorIdx: 0 });
    renderAll(true);
  };

  mainEl.querySelectorAll("[data-quick-day]").forEach((b) => {
    b.onclick = () => {
      const title = prompt(`添加 ${b.dataset.quickDay} 的待办：`);
      if (title && title.trim()) {
        PlannerStore.addTask({ title: title.trim(), day: b.dataset.quickDay });
        renderAll(true);
      }
    };
  });

  // Cross-day drag-and-drop
  mainEl.querySelectorAll("[data-drag-task]").forEach((el) => {
    const id = el.dataset.dragTask;
    if (!id) return;
    el.addEventListener("dragstart", (e) => e.dataTransfer.setData("text/plain", id));
  });
  mainEl.querySelectorAll("[data-drop-day]").forEach((col) => {
    col.addEventListener("dragover", (e) => e.preventDefault());
    col.addEventListener("drop", (e) => {
      e.preventDefault();
      const id = e.dataTransfer.getData("text/plain");
      if (id) {
        PlannerStore.updateTask(id, { day: col.dataset.dropDay, weekKey: null });
        renderAll(true);
      }
    });
  });

  bindCommonTaskRowActions(mainEl);
}

// ============================================================================
// 3. PROJECT DDL TAB (Live 1s Digital Countdown + Urgency Groups + Pin to Pet + 1-Click Subtask Dispatch)
// ============================================================================
let ddlTicker = null;
function renderDDLTab() {
  if (ddlTicker) clearInterval(ddlTicker);
  const now = Date.now();
  const ddls = [...PlannerStore.data.projectDDLs].sort((a, b) => a.dueDate - b.dueDate);
  const active = ddls.filter((d) => !d.completed);
  const completed = ddls.filter((d) => d.completed);

  const defaultDue = new Date(Date.now() + 3 * 86400000);
  const defaultIso = new Date(defaultDue.getTime() - defaultDue.getTimezoneOffset() * 60000).toISOString().slice(0, 16);

  mainEl.innerHTML = `
    <div class="page-hdr">
      <div>
        <h1 class="page-title">⏳ ${esc(L("tab.ddl"))}</h1>
        <div class="page-sub">梳理所有项目截止节点 · 秒级跳动倒计时 · 📌 钉在桌宠头顶 · 子任务一键派发今日/本周</div>
      </div>
    </div>

    <div class="card" style="margin-bottom:16px;">
      <form id="ddl-add-form" style="display:flex;align-items:center;gap:8px;flex-wrap:wrap;">
        <input id="ddl-title" class="input" style="flex:1;min-width:200px;" placeholder="新建项目 DDL 名称（例如：毕业论文初稿提交 / 产品 v1.0 上线）" />
        <input id="ddl-due" type="datetime-local" class="input" value="${defaultIso}" />
        <div id="ddl-colors">${renderColorDotsHtml(ui.ddlColorIdx)}</div>
        <button type="submit" class="btn btn-primary">+ 新建项目 DDL</button>
      </form>
    </div>

    <div style="display:flex;flex-direction:column;gap:12px;">
      ${active.length ? active.map((d) => renderDDLCardHtml(d, now)).join("") : `<div class="card" style="color:var(--muted);text-align:center;padding:28px;">暂无进行中的项目 DDL，在上方新建一个吧！</div>`}
      ${
        completed.length
          ? `<div class="card">
              <div class="card-title"><span>✅ 已交付归档 (${completed.length})</span></div>
              ${completed.map((d) => renderDDLCardHtml(d, now)).join("")}
             </div>`
          : ""
      }
    </div>
  `;

  mainEl.querySelectorAll("#ddl-colors .color-dot").forEach((b) => {
    b.onclick = () => { ui.ddlColorIdx = Number(b.dataset.cidx); renderAll(true); };
  });

  document.getElementById("ddl-add-form").onsubmit = (e) => {
    e.preventDefault();
    const title = document.getElementById("ddl-title").value.trim();
    const dueVal = document.getElementById("ddl-due").value;
    if (!title) return;
    const dueMs = dueVal ? new Date(dueVal).getTime() : Date.now() + 86400000;
    PlannerStore.addProjectDDL({ title, dueDate: dueMs, colorIdx: ui.ddlColorIdx, pinned: PlannerStore.data.projectDDLs.length === 0 });
    renderAll(true);
  };

  mainEl.querySelectorAll("[data-ddl-done]").forEach((b) => {
    b.onclick = () => { PlannerStore.toggleDDLCompleted(b.dataset.ddlDone); renderAll(true); };
  });
  mainEl.querySelectorAll("[data-ddl-pin]").forEach((b) => {
    b.onclick = () => { PlannerStore.togglePinDDL(b.dataset.ddlPin); renderAll(true); };
  });
  mainEl.querySelectorAll("[data-ddl-del]").forEach((b) => {
    b.onclick = () => { PlannerStore.deleteProjectDDL(b.dataset.ddlDel); renderAll(true); };
  });
  mainEl.querySelectorAll("[data-sub-form]").forEach((f) => {
    f.onsubmit = (e) => {
      e.preventDefault();
      const inp = f.querySelector("input");
      if (inp?.value.trim()) {
        PlannerStore.addDDLSubtask(f.dataset.subForm, inp.value.trim());
        renderAll(true);
      }
    };
  });
  mainEl.querySelectorAll("[data-sub-toggle]").forEach((b) => {
    b.onclick = () => {
      const [did, sid] = b.dataset.subToggle.split("::");
      PlannerStore.toggleDDLSubtask(did, sid);
      renderAll(true);
    };
  });
  mainEl.querySelectorAll("[data-sub-dispatch]").forEach((b) => {
    b.onclick = () => {
      const [did, sid, target] = b.dataset.subDispatch.split("::");
      PlannerStore.dispatchDDLSubtask(did, sid, target);
      renderAll(true);
    };
  });

  // Live 1-second digital countdown ticker
  ddlTicker = setInterval(() => {
    if (currentTab !== "ddl") {
      clearInterval(ddlTicker);
      return;
    }
    const ms = Date.now();
    mainEl.querySelectorAll("[data-cd-due]").forEach((el) => {
      const cd = formatDDLCountdown(Number(el.dataset.cdDue), ms, false);
      el.textContent = cd.text;
    });
  }, 1000);
}

function renderDDLCardHtml(d, nowMs) {
  const c = colorHex(d.colorIdx);
  const cd = formatDDLCountdown(d.dueDate, nowMs, false);
  const subs = d.subtasks || [];
  const doneSubs = subs.filter((s) => s.done).length;
  const dueStr = new Date(d.dueDate).toLocaleString();

  return `
    <div class="card" style="border-left: 5px solid ${cd.isOverdue && !d.completed ? "#EF4444" : c};">
      <div style="display:flex;align-items:center;justify-content:space-between;gap:10px;flex-wrap:wrap;">
        <div style="display:flex;align-items:center;gap:10px;">
          <button class="task-check ${d.completed ? "done" : ""}" data-ddl-done="${esc(d.id)}" style="width:20px;height:20px;border-color:${c};${d.completed ? `background:${c};` : ""}">${d.completed ? "✓" : ""}</button>
          <div>
            <div style="font-size:15.5px;font-weight:700;${d.completed ? "text-decoration:line-through;opacity:0.6;" : ""}">${esc(d.title)}</div>
            <div style="font-size:12px;color:var(--muted);">截止：${esc(dueStr)} ${subs.length ? `· 子步骤 ${doneSubs}/${subs.length}` : ""}</div>
          </div>
        </div>
        <div style="display:flex;align-items:center;gap:8px;">
          ${
            !d.completed
              ? `<span class="pill" data-cd-due="${d.dueDate}" style="font-size:13.5px;font-weight:800;padding:5px 12px;font-variant-numeric:tabular-nums;background:${cd.isOverdue ? "#EF444422" : c + "20"};color:${cd.isOverdue ? "#EF4444" : c};">
                  ${esc(cd.text)}
                 </span>
                 <button class="btn btn-sm ${d.pinned ? "btn-primary" : ""}" data-ddl-pin="${esc(d.id)}" title="钉在桌面宠物头顶实时倒计时">📌 ${d.pinned ? "已钉桌宠" : "钉上桌宠"}</button>`
              : ""
          }
          <button class="btn-ghost" data-ddl-del="${esc(d.id)}">✕</button>
        </div>
      </div>

      ${
        !d.completed
          ? `<div style="margin-top:12px;padding-top:10px;border-top:1px solid var(--border);">
              ${subs
                .map(
                  (s) => `<div class="task-row" style="padding:4px 6px;">
                    <button class="task-check ${s.done ? "done" : ""}" data-sub-toggle="${esc(d.id)}::${esc(s.id)}" style="border-color:${c};${s.done ? `background:${c};` : ""}">${s.done ? "✓" : ""}</button>
                    <span class="task-title ${s.done ? "done" : ""}">${esc(s.title)}</span>
                    <button class="btn btn-sm" data-sub-dispatch="${esc(d.id)}::${esc(s.id)}::today">${s.dispatchedTarget === "today" ? "✅ 已派今日" : "↗ 派发今日"}</button>
                    <button class="btn btn-sm" data-sub-dispatch="${esc(d.id)}::${esc(s.id)}::week">${s.dispatchedTarget === "week" ? "✅ 已派本周" : "📅 派发本周"}</button>
                  </div>`
                )
                .join("")}
              <form data-sub-form="${esc(d.id)}" style="display:flex;gap:6px;margin-top:6px;">
                <input class="input" style="flex:1;padding:5px 9px;font-size:12px;" placeholder="拆解子步骤（回车添加，支持一键派发到今日或本周）…" />
                <button type="submit" class="btn btn-sm">+ 步骤</button>
              </form>
             </div>`
          : ""
      }
    </div>`;
}

// ============================================================================
// 4. LONG-TERM GOALS & LIFE FOCUS DIMENSIONS BOARD (Top Summary + 8-Axis Radar + Drag Board + Collapsible Exact-Day Heatmap Cards)
// ============================================================================
function renderGoalsTab() {
  const goals = PlannerStore.data.goals;
  const dims = [...PlannerStore.data.lifeDimensions].sort((a, b) => (a.order ?? 0) - (b.order ?? 0));

  mainEl.innerHTML = `
    <div class="page-hdr">
      <div>
        <h1 class="page-title">🏔️ ${esc(L("tab.goals"))}</h1>
        <div class="page-sub">按实际打卡天数衡量长期目标进度 · 八维人生平衡看板支持直接拖拽归类</div>
      </div>
      <div style="display:flex;gap:8px;">
        <button class="btn btn-sm" id="gl-ai-jump">✨ ${esc(L("goal.aiCreate"))}</button>
        <button class="btn btn-sm" id="gl-add-dim">+ 自定义关注维度</button>
      </div>
    </div>

    <!-- 1. Top Summary Overview Card (长期规划总览 + 八维雷达图) -->
    <div class="card" style="margin-bottom:16px;display:grid;grid-template-columns:1.4fr 260px;gap:16px;align-items:center;">
      <div>
        <div class="card-title"><span>📋 全部长期规划总览（进度 = 已打卡天数 / 设置总天数）</span></div>
        ${
          goals.length
            ? `<div style="display:flex;flex-direction:column;gap:9px;">
                ${goals
                  .map((g) => {
                    const st = PlannerStore.goalCheckInStats(g);
                    const pct = Math.round(st.progress * 100);
                    const col = colorHex(g.colorIdx);
                    const dim = dims.find((d) => d.id === g.dimensionId);
                    return `
                      <div>
                        <div style="display:flex;justify-content:space-between;font-size:12.5px;margin-bottom:3px;">
                          <span><strong>${esc(g.title)}</strong> ${dim ? `<span class="pill" style="background:${col}18;color:${col}">${dim.emoji} ${esc(PlannerStore.dimensionTitle(dim))}</span>` : ""}</span>
                          <span style="font-variant-numeric:tabular-nums;font-weight:700;color:${col}">${st.checkedDays} / ${st.totalDays} 天 (${pct}%)</span>
                        </div>
                        <div style="height:7px;border-radius:99px;background:rgba(128,128,128,0.16);overflow:hidden;">
                          <div style="height:100%;width:${pct}%;background:${col};border-radius:99px;"></div>
                        </div>
                      </div>`;
                  })
                  .join("")}
               </div>`
            : `<div style="color:var(--muted);">还没有长期目标，在下方创建或用 AI 目标助手一键拆解吧！</div>`
        }
      </div>
      <div style="display:flex;flex-direction:column;align-items:center;">
        <canvas id="life-radar" width="240" height="210"></canvas>
      </div>
    </div>

    <!-- 2. Drag-and-Drop Life Focus Areas Board (看重的几个大块方面，支持直接拖拽) -->
    <div class="card" style="margin-bottom:16px;">
      <div class="card-title">
        <span>🧭 人生关注维度看板（直接拖拽目标卡片切换维度，或拖拽维度卡片调整先后顺序）</span>
      </div>
      <div style="display:grid;grid-template-columns:repeat(auto-fill, minmax(210px, 1fr));gap:10px;">
        ${dims
          .map((dim) => {
            const dGoals = goals.filter((g) => g.dimensionId === dim.id);
            const col = colorHex(dim.colorIdx);
            return `
              <div class="card" draggable="true" data-dim-card="${esc(dim.id)}" style="background:var(--card-alt);padding:10px;border-top:3px solid ${col};">
                <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:6px;">
                  <strong style="font-size:13px;">${dim.emoji} ${esc(PlannerStore.dimensionTitle(dim))}</strong>
                  <button class="btn-ghost" data-del-dim="${esc(dim.id)}" title="删除维度" style="font-size:11px;">✕</button>
                </div>
                <div style="display:flex;flex-direction:column;gap:5px;min-height:34px;">
                  ${
                    dGoals.length
                      ? dGoals
                          .map((g) => {
                            const st = PlannerStore.goalCheckInStats(g);
                            return `<div draggable="true" data-drag-goal="${esc(g.id)}" style="padding:5px 8px;border-radius:7px;background:var(--card);border:1px solid var(--border);font-size:12px;cursor:grab;display:flex;justify-content:space-between;">
                              <span style="overflow:hidden;text-overflow:ellipsis;white-space:nowrap;">${esc(g.title)}</span>
                              <span style="color:${colorHex(g.colorIdx)};font-weight:700;margin-left:4px;">${st.checkedDays}/${st.totalDays}d</span>
                            </div>`;
                          })
                          .join("")
                      : `<span style="font-size:11px;color:var(--muted);">拖入目标至此维度</span>`
                  }
                </div>
              </div>`;
          })
          .join("")}
      </div>
    </div>

    <!-- 3. Create New Goal Form -->
    <div class="card" style="margin-bottom:16px;">
      <form id="gl-create-form" style="display:flex;gap:8px;align-items:center;flex-wrap:wrap;">
        <input id="gl-title" class="input" style="flex:1;min-width:190px;" placeholder="新建长期规划目标（例如：备考雅思 7.5 / 减脂塑形 45 天）" />
        <select id="gl-dim" class="select">
          ${dims.map((d) => `<option value="${esc(d.id)}">${d.emoji} ${esc(PlannerStore.dimensionTitle(d))}</option>`).join("")}
        </select>
        <label style="font-size:12px;color:var(--muted);">打卡总天数：</label>
        <input id="gl-days" type="number" min="1" max="365" value="30" class="input" style="width:74px;" />
        <button type="submit" class="btn btn-primary">+ 创建长期目标</button>
      </form>
    </div>

    <!-- 4. Collapsible Individual Goal Cards with Exact-Days Check-in Heatmap & Linked Recurring Habits -->
    <div style="display:flex;flex-direction:column;gap:12px;">
      ${goals.map((g) => renderGoalCardHtml(g, dims)).join("")}
    </div>
  `;

  document.getElementById("gl-ai-jump").onclick = () => switchTab("aiAssistant");
  document.getElementById("gl-add-dim").onclick = () => {
    const name = prompt("输入新的人生关注维度名称（如：副业探索 / 语言学习）：");
    if (!name || !name.trim()) return;
    const emoji = prompt("选择一个代表 Emoji：", "🌟") || "🌟";
    PlannerStore.data.lifeDimensions.push({
      id: uid(),
      emoji: emoji.trim(),
      customTitle: name.trim(),
      colorIdx: PlannerStore.data.lifeDimensions.length % 6,
      order: PlannerStore.data.lifeDimensions.length
    });
    PlannerStore.scheduleSave();
    renderAll(true);
  };

  document.getElementById("gl-create-form").onsubmit = (e) => {
    e.preventDefault();
    const title = document.getElementById("gl-title").value.trim();
    if (!title) return;
    const dimensionId = document.getElementById("gl-dim").value;
    const targetDays = Math.max(1, Math.min(365, Number(document.getElementById("gl-days").value) || 30));
    PlannerStore.addGoal({ title, dimensionId, targetDays, colorIdx: Math.floor(Math.random() * 6) });
    renderAll(true);
  };

  // Drag Goal -> Dimension OR Drag Dimension -> Reorder Dimensions
  mainEl.querySelectorAll("[data-drag-goal]").forEach((el) => {
    el.addEventListener("dragstart", (e) => {
      e.stopPropagation();
      e.dataTransfer.setData("application/x-goal", el.dataset.dragGoal);
    });
  });
  mainEl.querySelectorAll("[data-dim-card]").forEach((card) => {
    const dimId = card.dataset.dimCard;
    card.addEventListener("dragstart", (e) => {
      if (e.target.dataset.dragGoal) return;
      e.dataTransfer.setData("application/x-dim", dimId);
    });
    card.addEventListener("dragover", (e) => e.preventDefault());
    card.addEventListener("drop", (e) => {
      e.preventDefault();
      const gId = e.dataTransfer.getData("application/x-goal");
      if (gId) {
        const g = PlannerStore.data.goals.find((x) => x.id === gId);
        if (g) {
          g.dimensionId = dimId;
          PlannerStore.scheduleSave();
          renderAll(true);
        }
        return;
      }
      const srcDimId = e.dataTransfer.getData("application/x-dim");
      if (srcDimId && srcDimId !== dimId) {
        const ordered = [...PlannerStore.data.lifeDimensions].sort((a, b) => (a.order ?? 0) - (b.order ?? 0));
        const fromIdx = ordered.findIndex((d) => d.id === srcDimId);
        const toIdx = ordered.findIndex((d) => d.id === dimId);
        if (fromIdx >= 0 && toIdx >= 0) {
          const [moved] = ordered.splice(fromIdx, 1);
          ordered.splice(toIdx, 0, moved);
          ordered.forEach((d, idx) => (d.order = idx));
          PlannerStore.scheduleSave();
          renderAll(true);
        }
      }
    });
  });

  mainEl.querySelectorAll("[data-del-dim]").forEach((b) => {
    b.onclick = () => {
      PlannerStore.data.lifeDimensions = PlannerStore.data.lifeDimensions.filter((d) => d.id !== b.dataset.delDim);
      PlannerStore.scheduleSave();
      renderAll(true);
    };
  });

  // Goal card actions (collapse, today check-in, exact heatmap cell click, delete)
  mainEl.querySelectorAll("[data-goal-collapse]").forEach((b) => {
    b.onclick = () => {
      const g = PlannerStore.data.goals.find((x) => x.id === b.dataset.goalCollapse);
      if (g) { g.collapsed = !g.collapsed; PlannerStore.scheduleSave(); renderAll(true); }
    };
  });
  mainEl.querySelectorAll("[data-goal-checkin]").forEach((b) => {
    b.onclick = () => {
      const [gid, dayStr] = b.dataset.goalCheckin.split("::");
      PlannerStore.markGoalCheckIn(gid, dayStr);
      renderAll(true);
    };
  });
  mainEl.querySelectorAll("[data-goal-del]").forEach((b) => {
    b.onclick = () => {
      PlannerStore.data.goals = PlannerStore.data.goals.filter((g) => g.id !== b.dataset.goalDel);
      PlannerStore.scheduleSave();
      renderAll(true);
    };
  });

  drawLifeRadarChart(dims, goals);
}

function renderGoalCardHtml(g, dims) {
  const col = colorHex(g.colorIdx);
  const st = PlannerStore.goalCheckInStats(g);
  const checkedSet = new Set(g.checkedDays || []);
  const todayChecked = checkedSet.has(Day.today);
  const linkedRec = PlannerStore.data.recurringTasks.filter((r) => r.goalId === g.id);
  const dim = dims.find((d) => d.id === g.dimensionId);

  // Exact targetDays heatmap cells!
  const cells = [];
  const start = g.startDay || Day.today;
  for (let i = 0; i < st.totalDays; i++) {
    const dStr = Day.addDays(start, i);
    const on = checkedSet.has(dStr);
    cells.push(
      `<div class="hm-cell" data-goal-checkin="${esc(g.id)}::${dStr}" title="Day ${i + 1} (${dStr}) — 点击切换打卡"
            style="${on ? `background:${col};` : ""}"></div>`
    );
  }

  return `
    <div class="card" style="border-left:4px solid ${col};">
      <div style="display:flex;justify-content:space-between;align-items:center;gap:10px;">
        <div style="display:flex;align-items:center;gap:8px;cursor:pointer;" data-goal-collapse="${esc(g.id)}">
          <span>${g.collapsed ? "▶" : "▼"}</span>
          <strong style="font-size:15px;">${esc(g.title)}</strong>
          ${dim ? `<span class="pill" style="background:${col}18;color:${col}">${dim.emoji} ${esc(PlannerStore.dimensionTitle(dim))}</span>` : ""}
          <span class="pill" style="background:rgba(128,128,128,0.13);font-variant-numeric:tabular-nums;">已打卡 ${st.checkedDays} / ${st.totalDays} 天</span>
        </div>
        <div style="display:flex;align-items:center;gap:8px;">
          <button class="btn btn-sm ${todayChecked ? "btn-primary" : ""}" data-goal-checkin="${esc(g.id)}::${Day.today}">
            ${todayChecked ? "✅ 今日已打卡" : "🐾 今日打卡"}
          </button>
          <button class="btn-ghost" data-goal-del="${esc(g.id)}">✕</button>
        </div>
      </div>

      ${
        !g.collapsed
          ? `<div style="margin-top:12px;padding-top:12px;border-top:1px solid var(--border);display:flex;flex-direction:column;gap:10px;">
              <div>
                <div style="font-size:12px;color:var(--muted);margin-bottom:6px;">打卡热力图（共 ${st.totalDays} 格，与目标设置天数 1:1 对应，点击方块可补卡/取消）：</div>
                <div class="heatmap-wrap">${cells.join("")}</div>
              </div>
              ${
                linkedRec.length
                  ? `<div>
                      <div style="font-size:12px;color:var(--muted);margin-bottom:4px;">🔗 关联周期性待办：</div>
                      <div style="display:flex;flex-wrap:wrap;gap:6px;">
                        ${linkedRec.map((r) => `<span class="pill" style="background:${col}18;color:${col}">🔁 ${esc(r.title)}</span>`).join("")}
                      </div>
                     </div>`
                  : ""
              }
             </div>`
          : ""
      }
    </div>`;
}

function drawLifeRadarChart(dims, goals) {
  const cv = document.getElementById("life-radar");
  if (!cv || dims.length < 3) return;
  const ctx = cv.getContext("2d");
  const cx = 120, cy = 105, r = 72;
  ctx.clearRect(0, 0, 240, 210);
  const n = Math.min(8, dims.length);

  // Rings
  ctx.strokeStyle = "rgba(128,128,128,0.22)";
  ctx.lineWidth = 1;
  for (const frac of [0.33, 0.66, 1.0]) {
    ctx.beginPath();
    for (let i = 0; i < n; i++) {
      const a = (i / n) * Math.PI * 2 - Math.PI / 2;
      const px = cx + Math.cos(a) * r * frac;
      const py = cy + Math.sin(a) * r * frac;
      if (i === 0) ctx.moveTo(px, py);
      else ctx.lineTo(px, py);
    }
    ctx.closePath();
    ctx.stroke();
  }

  // Values polygon
  ctx.beginPath();
  for (let i = 0; i < n; i++) {
    const dim = dims[i];
    const dg = goals.filter((g) => g.dimensionId === dim.id);
    const avg = dg.length ? dg.reduce((s, g) => s + PlannerStore.goalCheckInStats(g).progress, 0) / dg.length : 0.12;
    const val = Math.max(0.12, Math.min(1, avg));
    const a = (i / n) * Math.PI * 2 - Math.PI / 2;
    const px = cx + Math.cos(a) * r * val;
    const py = cy + Math.sin(a) * r * val;
    if (i === 0) ctx.moveTo(px, py);
    else ctx.lineTo(px, py);

    ctx.fillStyle = "#888";
    ctx.font = "11px system-ui";
    ctx.textAlign = "center";
    ctx.textBaseline = "middle";
    ctx.fillText(dim.emoji, cx + Math.cos(a) * (r + 18), cy + Math.sin(a) * (r + 18));
  }
  ctx.closePath();
  ctx.fillStyle = "rgba(255, 138, 43, 0.28)";
  ctx.fill();
  ctx.strokeStyle = "#FF8A2B";
  ctx.lineWidth = 2;
  ctx.stroke();
}

// ============================================================================
// 5. AI GOAL COACH TAB (Structured Blueprint Breakdown + Coach Chat)
// ============================================================================
function renderAIAssistantTab() {
  const examples = Lines("aichat.goalExamples");
  mainEl.innerHTML = `
    <div class="page-hdr">
      <div>
        <h1 class="page-title">✨ ${esc(L("tab.aiAssistant"))}</h1>
        <div class="page-sub">${esc(L("aichat.subtitle"))}</div>
      </div>
      <div style="display:flex;gap:8px;">
        <button class="btn btn-sm ${ui.aiMode === "planner" ? "btn-primary" : ""}" id="ai-m-plan">🎯 ${esc(L("aichat.mode.planner"))}</button>
        <button class="btn btn-sm ${ui.aiMode === "chat" ? "btn-primary" : ""}" id="ai-m-chat">💬 ${esc(L("aichat.mode.chat"))}</button>
      </div>
    </div>

    ${
      ui.aiMode === "planner"
        ? `<div class="card" style="margin-bottom:16px;">
            <div style="font-weight:600;margin-bottom:8px;">${esc(L("aichat.wishLabel"))}</div>
            <textarea id="ai-wish" class="textarea" placeholder="${esc(L("aichat.wishPlaceholder"))}"></textarea>
            <div style="display:flex;flex-wrap:wrap;gap:6px;margin:8px 0;">
              ${examples.map((ex) => `<button type="button" class="btn btn-sm" data-ai-ex="${esc(ex)}">${esc(ex)}</button>`).join("")}
            </div>
            <div style="display:flex;align-items:center;gap:10px;margin-top:10px;">
              <button id="ai-gen-btn" class="btn btn-primary" ${ui.aiLoading ? "disabled" : ""}>
                ✨ ${esc(ui.aiLoading ? L("aichat.thinking") : L("aichat.generatePlan"))}
              </button>
              ${ui.aiError ? `<span style="color:var(--danger);font-size:12.5px;">${esc(ui.aiError)}</span>` : ""}
            </div>
           </div>
           ${
             ui.aiBlueprint
               ? `<div class="card">
                    <div class="card-title"><span>📋 ${esc(L("aichat.previewTitle"))}</span></div>
                    <div style="margin-bottom:10px;"><strong>🎯 目标：</strong>${esc(ui.aiBlueprint.goalTitle)}（建议 ${ui.aiBlueprint.targetDays || 30} 天）</div>
                    <div style="margin-bottom:10px;">
                      <strong>🔁 周期习惯：</strong>
                      ${(ui.aiBlueprint.habits || []).map((h) => `<div style="padding:3px 0;">• ${esc(h)}</div>`).join("")}
                    </div>
                    <div style="margin-bottom:12px;">
                      <strong>🚀 ${esc(L("aichat.starters"))}：</strong>
                      ${(ui.aiBlueprint.starters || []).map((s) => `<div style="padding:3px 0;">• ${esc(s)}</div>`).join("")}
                    </div>
                    <button id="ai-apply-btn" class="btn btn-primary">✅ ${esc(L("aichat.applyNew"))}</button>
                  </div>`
               : ""
           }`
        : `<div class="card" style="display:flex;flex-direction:column;gap:12px;">
            <div style="color:var(--muted);font-size:12.5px;">${esc(L("aichat.welcome"))}</div>
            <div style="max-height:360px;overflow-y:auto;display:flex;flex-direction:column;gap:8px;">
              ${ui.aiChatHistory
                .map(
                  (m) => `<div style="padding:10px 13px;border-radius:11px;max-width:85%;align-self:${m.role === "user" ? "flex-end" : "flex-start"};background:${m.role === "user" ? "var(--accent)" : "var(--card-alt)"};color:${m.role === "user" ? "#fff" : "var(--text)"};white-space:pre-wrap;">${esc(m.content)}</div>`
                )
                .join("")}
            </div>
            <form id="ai-chat-form" style="display:flex;gap:8px;">
              <input id="ai-chat-in" class="input" style="flex:1;" placeholder="${esc(L("aichat.inputPlaceholder"))}" />
              <button type="submit" class="btn btn-primary" ${ui.aiLoading ? "disabled" : ""}>${esc(L("aichat.send"))}</button>
            </form>
           </div>`
    }
  `;

  document.getElementById("ai-m-plan").onclick = () => { ui.aiMode = "planner"; renderAll(true); };
  document.getElementById("ai-m-chat").onclick = () => { ui.aiMode = "chat"; renderAll(true); };
  mainEl.querySelectorAll("[data-ai-ex]").forEach((b) => {
    b.onclick = () => { document.getElementById("ai-wish").value = b.dataset.aiEx; };
  });

  document.getElementById("ai-gen-btn")?.addEventListener("click", async () => {
    const wish = document.getElementById("ai-wish").value.trim();
    if (!wish) return;
    ui.aiLoading = true;
    ui.aiError = "";
    renderAll(true);
    try {
      const sys = `You are a friendly goal planning coach. Return ONLY valid JSON (no markdown fences): {"goalTitle":"...","targetDays":30,"habits":["daily habit 1","habit 2"],"starters":["today step 1","today step 2"]}. Language must match user's input.`;
      const reply = await callAIChatLLM({
        provider: PlannerStore.settings.aiChatProvider || "zhipu",
        settings: PlannerStore.settings,
        messages: [
          { role: "system", content: sys },
          { role: "user", content: wish }
        ]
      });
      const match = /\{[\s\S]*\}/.exec(reply);
      if (!match) throw new Error(L("aichat.err.parse"));
      ui.aiBlueprint = JSON.parse(match[0]);
    } catch (err) {
      ui.aiError = err.message || String(err);
    }
    ui.aiLoading = false;
    renderAll(true);
  });

  document.getElementById("ai-apply-btn")?.addEventListener("click", () => {
    const bp = ui.aiBlueprint;
    if (!bp) return;
    const g = PlannerStore.addGoal({
      title: bp.goalTitle || "New Goal",
      targetDays: Number(bp.targetDays) || 30,
      dimensionId: PlannerStore.data.lifeDimensions[0]?.id || null
    });
    for (const h of bp.habits || []) {
      PlannerStore.addRecurringTask({ title: h, rule: { type: "daily" }, goalId: g?.id });
    }
    for (const s of bp.starters || []) {
      PlannerStore.addTask({ title: s, day: Day.today, goalId: g?.id });
    }
    ui.aiBlueprint = null;
    window.petpalAPI.broadcastEvent("pet-say", { text: L("aichat.petCheer"), seconds: 5 });
    switchTab("goals");
  });

  document.getElementById("ai-chat-form")?.addEventListener("submit", async (e) => {
    e.preventDefault();
    const inp = document.getElementById("ai-chat-in");
    const txt = inp.value.trim();
    if (!txt) return;
    ui.aiChatHistory.push({ role: "user", content: txt });
    ui.aiLoading = true;
    renderAll(true);
    try {
      const ctxInfo = `Current Goals: ${PlannerStore.data.goals.map((g) => g.title).join(", ") || "None"}. Today's pending tasks: ${PlannerStore.todayPending.length}.`;
      const reply = await callAIChatLLM({
        provider: PlannerStore.settings.aiChatProvider || "zhipu",
        settings: PlannerStore.settings,
        messages: [{ role: "system", content: `You are PetPal's warm, concise personal productivity coach. ${ctxInfo}` }, ...ui.aiChatHistory]
      });
      ui.aiChatHistory.push({ role: "assistant", content: reply });
    } catch (err) {
      ui.aiChatHistory.push({ role: "assistant", content: "⚠️ " + (err.message || String(err)) });
    }
    ui.aiLoading = false;
    renderAll(true);
  });
}

// ============================================================================
// 6. MEMO TAB
// ============================================================================
function renderMemoTab() {
  const all = [...PlannerStore.data.memos].sort((a, b) => (b.pinned ? 1 : 0) - (a.pinned ? 1 : 0) || b.updatedAt - a.updatedAt);
  const filtered = ui.memoSearch
    ? all.filter((m) => (m.title + "\n" + m.content).toLowerCase().includes(ui.memoSearch.toLowerCase()))
    : all;
  if (!ui.selectedMemoId && filtered[0]) ui.selectedMemoId = filtered[0].id;
  const current = PlannerStore.data.memos.find((m) => m.id === ui.selectedMemoId) || null;

  mainEl.innerHTML = `
    <div class="page-hdr">
      <h1 class="page-title">📝 ${esc(L("tab.memo"))}</h1>
      <button class="btn btn-primary" id="mm-new">+ ${esc(L("common.add"))}</button>
    </div>
    <div style="display:grid;grid-template-columns:250px 1fr;gap:14px;min-height:480px;">
      <div class="card" style="display:flex;flex-direction:column;gap:8px;">
        <input id="mm-search" class="input" placeholder="搜索备忘…" value="${esc(ui.memoSearch)}" />
        <div style="display:flex;flex-direction:column;gap:5px;overflow-y:auto;">
          ${filtered
            .map(
              (m) => `
              <div data-mm-sel="${esc(m.id)}" style="padding:8px 10px;border-radius:9px;cursor:pointer;background:${m.id === ui.selectedMemoId ? "var(--accent-soft)" : "transparent"};">
                <div style="font-weight:700;font-size:13px;">${m.pinned ? "📌 " : ""}${esc(m.title)}</div>
                <div style="font-size:11.5px;color:var(--muted);overflow:hidden;text-overflow:ellipsis;white-space:nowrap;">${esc(m.content || "...")}</div>
              </div>`
            )
            .join("")}
        </div>
      </div>

      <div class="card" style="display:flex;flex-direction:column;gap:10px;">
        ${
          current
            ? `<div style="display:flex;gap:8px;align-items:center;">
                <input id="mm-title" class="input" style="flex:1;font-weight:700;font-size:15px;" value="${esc(current.title)}" />
                <button class="btn btn-sm" id="mm-pin">${current.pinned ? "取消置顶" : "📌 置顶"}</button>
                <button class="btn btn-sm" id="mm-del" style="color:var(--danger);">删除</button>
               </div>
               <textarea id="mm-body" class="textarea" style="flex:1;min-height:360px;">${esc(current.content)}</textarea>`
            : `<div style="color:var(--muted);padding:40px;text-align:center;">点击右上角新建一条备忘录</div>`
        }
      </div>
    </div>
  `;

  document.getElementById("mm-new").onclick = () => {
    const m = PlannerStore.addMemo(L("memo.untitled"), "");
    ui.selectedMemoId = m.id;
    renderAll(true);
  };
  document.getElementById("mm-search").oninput = (e) => {
    ui.memoSearch = e.target.value;
    renderAll(true);
  };
  mainEl.querySelectorAll("[data-mm-sel]").forEach((el) => {
    el.onclick = () => { ui.selectedMemoId = el.dataset.mmSel; renderAll(true); };
  });
  if (current) {
    document.getElementById("mm-title").onchange = (e) => {
      current.title = e.target.value;
      current.updatedAt = Date.now();
      PlannerStore.scheduleSave();
    };
    document.getElementById("mm-body").oninput = (e) => {
      current.content = e.target.value;
      current.updatedAt = Date.now();
      PlannerStore.scheduleSave();
    };
    document.getElementById("mm-pin").onclick = () => {
      current.pinned = !current.pinned;
      PlannerStore.scheduleSave();
      renderAll(true);
    };
    document.getElementById("mm-del").onclick = () => {
      PlannerStore.data.memos = PlannerStore.data.memos.filter((x) => x.id !== current.id);
      ui.selectedMemoId = null;
      PlannerStore.scheduleSave();
      renderAll(true);
    };
  }
}

// ============================================================================
// BOOTSTRAP
// ============================================================================
window.addEventListener("keydown", (e) => {
  if (!e.repeat) {
    PetVFX.recordKeystroke(false);
    window.petpalAPI.recordLocalKeystroke();
  }
});

(async () => {
  await PlannerStore.init(false);
  PetVFX.applySettings(PlannerStore.settings);
  await PetVFX.updateContour(PlannerStore.petImageDataUrl, PlannerStore.settings.petEmoji);

  PlannerStore.addEventListener("change", () => {
    PetVFX.applySettings(PlannerStore.settings);
    PetVFX.updateContour(PlannerStore.petImageDataUrl, PlannerStore.settings.petEmoji);
    renderAll(false);
  });

  window.petpalAPI.onGlobalKeystroke(() => {
    PetVFX.recordKeystroke(false);
  });

  window.petpalAPI.onBroadcast((msg) => {
    if (msg.type === "switch-tab" && msg.payload) {
      switchTab(msg.payload);
    }
  });

  renderAll(true);
})();
