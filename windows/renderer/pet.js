// PetPal Floating Desktop Pet Window Controller (Animations, Click-Through, Bubbles, Walking & VFX)
import { L, Lines } from "./i18n.js";
import { PlannerStore, Day, colorHex, formatDDLCountdown } from "./store.js";
import { PetVFX } from "./vfx-engine.js";

const topSlot = document.getElementById("top-slot");
const petStage = document.getElementById("pet-stage");
const avatarWrap = document.getElementById("pet-avatar-wrap");
const avatarEl = document.getElementById("pet-avatar");
const miniToggleBtn = document.getElementById("mini-toggle");
const backCanvas = document.getElementById("vfx-back");
const frontCanvas = document.getElementById("vfx-front");

let mood = "idle"; // 'idle' | 'happy' | 'sleeping' | 'alert' | 'walking'
let facingLeft = false;
let petCount = 0;
let showMiniToday = false;
let bubbleState = null; // { text, actions: [{ title, onClick }], isReminder }
let bubbleTimer = null;
let moodTimer = null;
let jumpOffset = 0;
let walkInterval = null;

// Pixel-smart click-through: only capture mouse when hovering interactive elements
let ignoringMouse = true;
document.addEventListener("mousemove", (e) => {
  const hit = Boolean(e.target && e.target.closest && e.target.closest(".interactive-zone"));
  const shouldIgnore = !hit && !dragging;
  if (shouldIgnore !== ignoringMouse) {
    ignoringMouse = shouldIgnore;
    window.petpalAPI.setPetIgnoreMouse(shouldIgnore);
  }
});

// Dragging Pet on Desktop
let dragging = false;
let dragMoved = false;
let lastScreenX = 0;
let lastScreenY = 0;

petStage.addEventListener("mousedown", (e) => {
  if (e.button !== 0 || e.target === miniToggleBtn) return;
  stopWalking();
  dragging = true;
  dragMoved = false;
  lastScreenX = e.screenX;
  lastScreenY = e.screenY;
});

window.addEventListener("mousemove", (e) => {
  if (!dragging) return;
  const dx = e.screenX - lastScreenX;
  const dy = e.screenY - lastScreenY;
  if (Math.abs(dx) > 2 || Math.abs(dy) > 2) {
    dragMoved = true;
    lastScreenX = e.screenX;
    lastScreenY = e.screenY;
    window.petpalAPI.movePetBy(dx, dy);
  }
});

window.addEventListener("mouseup", () => {
  if (!dragging) return;
  const wasDrag = dragMoved;
  dragging = false;
  dragMoved = false;
  if (wasDrag) triggerJump();
});

// Single-click to Pet / Double-click to Open Today Plan / Right-click Native Menu
let clickDelayTimer = null;
petStage.addEventListener("click", (e) => {
  if (e.target === miniToggleBtn || dragMoved) return;
  if (clickDelayTimer) {
    clearTimeout(clickDelayTimer);
    clickDelayTimer = null;
    window.petpalAPI.openPanel("today");
  } else {
    clickDelayTimer = setTimeout(() => {
      clickDelayTimer = null;
      interactPet();
    }, 210);
  }
});

petStage.addEventListener("contextmenu", (e) => {
  e.preventDefault();
  window.petpalAPI.showPetContextMenu();
});

miniToggleBtn.addEventListener("click", (e) => {
  e.stopPropagation();
  showMiniToday = !showMiniToday;
  renderTopOverlay();
});

// Procedural Pet Animation Loop (Breathing, Happy bounce, Walking hop, Alert wiggle)
function animateAvatar(ms) {
  const t = ms / 1000;
  let sx = 1, sy = 1, rot = 0, hop = 0;
  if (mood === "sleeping") {
    sy = 0.94 + 0.03 * Math.sin(t * 1.2);
    sx = 1.04;
  } else if (mood === "happy") {
    sy = 1 + 0.06 * Math.sin(t * 12);
    sx = 1 - 0.04 * Math.sin(t * 12);
  } else {
    sy = 1 + 0.025 * Math.sin(t * 2.4);
    sx = 1 - 0.012 * Math.sin(t * 2.4);
  }
  if (mood === "alert") rot = 7 * Math.sin(t * 18);
  else if (mood === "walking") {
    rot = 4 * Math.sin(t * 9);
    hop = -Math.abs(Math.sin(t * 9)) * 8;
  }

  const flip = facingLeft ? -1 : 1;
  avatarWrap.style.transform = `translateY(${hop + jumpOffset}px) rotate(${rot}deg) scale(${sx * flip}, ${sy})`;
  avatarWrap.style.opacity = mood === "sleeping" ? "0.86" : "1";
  requestAnimationFrame(animateAvatar);
}

function triggerJump() {
  jumpOffset = -26;
  avatarWrap.style.transition = "transform 0.15s ease-out";
  setTimeout(() => {
    jumpOffset = 0;
    setTimeout(() => {
      avatarWrap.style.transition = "";
    }, 240);
  }, 150);
}

function setMood(m, seconds = null) {
  if (moodTimer) clearTimeout(moodTimer);
  mood = m;
  if (seconds) {
    moodTimer = setTimeout(() => {
      if (mood === m) mood = "idle";
    }, seconds * 1000);
  }
}

function emitParticles(symbol = "❤️", count = 3) {
  for (let i = 0; i < count; i++) {
    setTimeout(() => {
      const el = document.createElement("div");
      el.className = "floating-heart";
      el.textContent = symbol;
      el.style.setProperty("--dx", `${Math.round(Math.random() * 88 - 44)}px`);
      petStage.appendChild(el);
      setTimeout(() => el.remove(), 1300);
    }, i * 120);
  }
}

function say(text, seconds = 4, actions = [], isReminder = false) {
  if (bubbleState?.isReminder && !isReminder) return;
  if (bubbleTimer) clearTimeout(bubbleTimer);
  bubbleState = { text, actions, isReminder };
  if (isReminder) {
    showMiniToday = false;
    window.petpalAPI.setReminderTopmost(true);
  }
  renderTopOverlay();
  bubbleTimer = setTimeout(() => {
    hideBubble();
  }, seconds * 1000);
}

function hideBubble() {
  if (bubbleState?.isReminder) {
    window.petpalAPI.setReminderTopmost(false);
  }
  bubbleState = null;
  renderTopOverlay();
}

function interactPet() {
  if (PetVFX.hasIdleMushroom) PetVFX.recordKeystroke(false);
  if (mood === "sleeping") {
    setMood("idle");
    say(L("pet.wokenUp"), 3.5);
    return;
  }
  petCount++;
  setMood("happy", 1.6);
  triggerJump();
  emitParticles("❤️", 3);
  const lines = Lines(petCount > 15 ? "pet.linesTooMuch" : "pet.lines");
  say(lines[Math.floor(Math.random() * lines.length)] || "❤️", 3);
}

// Render Pet Image or Preset Emoji
function renderPetAvatar() {
  const petSize = Math.max(80, Math.min(240, Number(PlannerStore.settings.petSize) || 150));
  petStage.style.width = `${petSize}px`;
  petStage.style.height = `${petSize}px`;
  avatarWrap.style.width = `${petSize}px`;
  avatarWrap.style.height = `${petSize}px`;
  PetVFX.updateStagePetSize(backCanvas, petSize);

  if (PlannerStore.petImageDataUrl) {
    avatarEl.innerHTML = `<img class="pet-img" src="${PlannerStore.petImageDataUrl}" alt="pet" />`;
  } else {
    const emoji = PlannerStore.settings.petEmoji || "🐱";
    avatarEl.innerHTML = `<div class="pet-emoji" style="font-size:${Math.round(petSize * 0.74)}px">${emoji}</div>`;
  }
}

// Render Top Slot: Mini Today Card OR Speech Bubble OR Pinned Live DDL Countdown
function renderTopOverlay() {
  miniToggleBtn.classList.toggle("visible", showMiniToday);
  miniToggleBtn.textContent = showMiniToday ? "✕" : "📅";

  if (showMiniToday) {
    const pending = PlannerStore.todayPending;
    const done = PlannerStore.todayDone;
    const total = pending.length + done.length;
    const cn = PlannerStore.currentAndNext;
    const nearDDL = PlannerStore.pinnedCountdownDDL || PlannerStore.nearestActiveDDL;

    const rows = [];
    if (cn.current) rows.push({ task: cn.current, tag: L("mini.now") });
    if (cn.next) rows.push({ task: cn.next, tag: Day.formatTime(cn.next.startMinute) });
    const extras = pending.filter((t) => t.id !== cn.current?.id && t.id !== cn.next?.id).slice(0, 2);
    for (const t of extras) rows.push({ task: t, tag: t.startMinute != null ? Day.formatTime(t.startMinute) : "" });

    let ddlHtml = "";
    if (nearDDL) {
      const cd = formatDDLCountdown(nearDDL.dueDate, Date.now(), true);
      const col = cd.isOverdue ? "#EF4444" : colorHex(nearDDL.colorIdx);
      ddlHtml = `
        <div id="mini-ddl-jump" style="margin-top:6px;padding-top:6px;border-top:1px solid rgba(0,0,0,0.08);display:flex;align-items:center;gap:5px;cursor:pointer;">
          <span style="color:${col};font-size:11px;">⏳</span>
          <span style="flex:1;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;font-weight:600;">${escapeHtml(nearDDL.title)}</span>
          <span style="background:${col}24;color:${col};padding:1px 6px;border-radius:99px;font-size:10px;font-weight:700;font-variant-numeric:tabular-nums;">${escapeHtml(cd.text)}</span>
        </div>`;
    }

    topSlot.innerHTML = `
      <div class="mini-card interactive-zone">
        <div class="mini-hdr">
          <span>☀️ ${escapeHtml(L("tab.today"))}</span>
          <span style="color:#888;font-weight:500;font-size:11px;">${done.length}/${total}</span>
        </div>
        ${
          rows.length
            ? rows
                .map(({ task, tag }) => {
                  const c = colorHex(task.colorIdx);
                  return `<div class="mini-row">
                    <button class="mini-check" data-task-id="${escapeHtml(task.id)}" style="border-color:${c}"></button>
                    ${tag ? `<span class="mini-tag" style="background:${c}24;color:${c}">${escapeHtml(tag)}</span>` : ""}
                    <span class="mini-title">${escapeHtml(task.title)}</span>
                  </div>`;
                })
                .join("")
            : `<div style="color:#888;padding:4px 0;">${escapeHtml(total === 0 ? L("mini.empty") : L("mini.allDone"))}</div>`
        }
        ${ddlHtml}
        <button id="mini-open-full" class="mini-open-btn">
          <span>${escapeHtml(L("mini.openFull"))}</span><span>↗</span>
        </button>
      </div>`;

    topSlot.querySelectorAll(".mini-check").forEach((btn) => {
      btn.addEventListener("click", () => {
        PlannerStore.toggleTask(btn.dataset.taskId);
      });
    });
    topSlot.querySelector("#mini-open-full")?.addEventListener("click", () => {
      showMiniToday = false;
      renderTopOverlay();
      window.petpalAPI.openPanel("today");
    });
    topSlot.querySelector("#mini-ddl-jump")?.addEventListener("click", () => {
      showMiniToday = false;
      renderTopOverlay();
      window.petpalAPI.openPanel("ddl");
    });
    return;
  }

  if (bubbleState) {
    topSlot.innerHTML = `
      <div class="bubble interactive-zone">
        <div>${escapeHtml(bubbleState.text)}</div>
        ${
          bubbleState.actions?.length
            ? `<div class="bubble-actions">
                ${bubbleState.actions.map((a, idx) => `<button class="bubble-btn" data-act="${idx}">${escapeHtml(a.title)}</button>`).join("")}
               </div>`
            : ""
        }
      </div>`;
    topSlot.querySelectorAll(".bubble-btn").forEach((btn) => {
      btn.addEventListener("click", () => {
        const act = bubbleState?.actions?.[Number(btn.dataset.act)];
        if (act?.onClick) act.onClick();
      });
    });
    return;
  }

  const pinned = PlannerStore.pinnedCountdownDDL;
  if (pinned) {
    const cd = formatDDLCountdown(pinned.dueDate, Date.now(), true);
    const col = cd.isOverdue ? "#EF4444" : colorHex(pinned.colorIdx);
    topSlot.innerHTML = `
      <div id="pinned-ddl-pill" class="pinned-ddl interactive-zone">
        <span style="color:${col}">${cd.isOverdue ? "⚠️" : "⏳"}</span>
        <span class="pinned-ddl-title">${escapeHtml(pinned.title)}</span>
        <span class="pinned-ddl-time" style="background:${col}24;color:${col}">${escapeHtml(cd.text)}</span>
      </div>`;
    topSlot.querySelector("#pinned-ddl-pill")?.addEventListener("click", () => {
      window.petpalAPI.openPanel("ddl");
    });
    return;
  }

  topSlot.innerHTML = "";
}

// Random Walking & Idle Chatter
async function startWalking() {
  if (dragging || bubbleState || showMiniToday) return;
  const bounds = await window.petpalAPI.getPetBounds();
  const wa = bounds.workArea;
  const dist = 80 + Math.random() * 180;
  let dir = Math.random() < 0.5 ? 1 : -1;
  const minX = wa.x - 20;
  const maxX = wa.x + wa.width - 320;
  if (bounds.x + dir * dist > maxX || bounds.x + dir * dist < minX) dir = -dir;
  const targetX = Math.max(minX, Math.min(maxX, bounds.x + dir * dist));

  facingLeft = dir < 0;
  PetVFX.facingLeft = facingLeft;
  setMood("walking");

  let curX = bounds.x;
  const curY = bounds.y;
  stopWalking();
  walkInterval = setInterval(() => {
    const step = 1.4;
    if (Math.abs(targetX - curX) <= step || mood !== "walking" || dragging) {
      stopWalking();
      return;
    }
    curX += targetX > curX ? step : -step;
    window.petpalAPI.setPetPosition(curX, curY);
  }, 16);
}

function stopWalking() {
  if (walkInterval) {
    clearInterval(walkInterval);
    walkInterval = null;
  }
  if (mood === "walking") mood = "idle";
}

function escapeHtml(s) {
  return String(s ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

// Bootstrap
async function boot() {
  await PlannerStore.init(true);
  PetVFX.applySettings(PlannerStore.settings);
  await PetVFX.updateContour(PlannerStore.petImageDataUrl, PlannerStore.settings.petEmoji);
  PetVFX.registerStage(backCanvas, frontCanvas, Number(PlannerStore.settings.petSize) || 150);

  renderPetAvatar();
  renderTopOverlay();
  requestAnimationFrame(animateAvatar);

  // Greeting on launch
  const h = new Date().getHours();
  const gKey = h >= 5 && h < 11 ? "greet.morning" : h >= 11 && h < 14 ? "greet.noon" : h >= 14 && h < 18 ? "greet.afternoon" : h >= 18 && h < 23 ? "greet.evening" : "greet.late";
  triggerJump();
  say(L(gKey), 5);
  setTimeout(() => {
    const n = PlannerStore.todayPending.length;
    if (n > 0) {
      say(L("pet.todayBrief", n), 7, [
        {
          title: L("pet.viewPlan"),
          onClick: () => {
            hideBubble();
            window.petpalAPI.openPanel("today");
          }
        }
      ]);
    }
  }, 6000);

  // Store & VFX updates
  PlannerStore.addEventListener("change", async () => {
    PetVFX.applySettings(PlannerStore.settings);
    await PetVFX.updateContour(PlannerStore.petImageDataUrl, PlannerStore.settings.petEmoji);
    renderPetAvatar();
    renderTopOverlay();
  });

  // Live 1-second tick for pinned DDL countdown
  setInterval(() => {
    if (PlannerStore.pinnedCountdownDDL || showMiniToday) {
      renderTopOverlay();
    }
  }, 1000);

  // Random walk & chatter loop
  setInterval(() => {
    if (mood !== "idle" || dragging || bubbleState || showMiniToday) return;
    const r = Math.random();
    if (r < 0.32 && PlannerStore.settings.walkEnabled !== false) {
      startWalking();
    } else if (r < 0.40 && PlannerStore.settings.chatterEnabled !== false) {
      const hr = new Date().getHours();
      let pool = Lines("chatter.lines");
      if (hr >= 23 || hr < 5) pool = pool.concat(Lines("chatter.late"));
      if (pool.length) say(pool[Math.floor(Math.random() * pool.length)], 4);
    }
  }, 9000);

  // Global keystroke listener for live typing VFX
  window.petpalAPI.onGlobalKeystroke(() => {
    PetVFX.recordKeystroke(true);
  });

  // Broadcast events from Panel / QuickCapture / Main
  window.petpalAPI.onBroadcast((msg) => {
    const p = msg.payload || {};
    switch (msg.type) {
      case "pet-interact":
        interactPet();
        break;
      case "toggle-mini-today":
        showMiniToday = !showMiniToday;
        renderTopOverlay();
        break;
      case "pet-say":
        say(p.text || "", p.seconds || 4);
        break;
      case "vfx-preview-mushroom":
        PetVFX.triggerMushroomPreview();
        break;
      case "vfx-preview-night":
        PetVFX.toggleNightLampPreview();
        break;
      case "vfx-preview-confetti":
        PetVFX.triggerConfetti();
        break;
      case "vfx-sim-overdrive":
        PetVFX.simulateOverdriveBurst();
        break;
      case "celebrate-task":
        setMood("happy", p.allDone ? 3 : 1.6);
        triggerJump();
        if (p.allDone) {
          emitParticles("🎉", 6);
          PetVFX.triggerConfetti();
          say(L("pet.allDone"), 6);
        } else {
          emitParticles("⭐", 2);
          const pool = Lines("pet.taskDone");
          say(pool[Math.floor(Math.random() * pool.length)] || "⭐", 3);
        }
        break;
      case "celebrate-goal":
        setMood("happy", 3);
        triggerJump();
        emitParticles("🏆", 5);
        PetVFX.triggerConfetti();
        say(L("pet.goalDone"), 6);
        break;
      case "praise-break":
        setMood("happy", 2);
        emitParticles("✨", 3);
        say(L("pet.praiseBreak"), 5);
        break;
      case "remind-break":
        setMood("alert", 15);
        say(
          L("pet.remind", p.minutes || 45),
          30,
          [
            {
              title: L("pet.remind.ok"),
              onClick: () => {
                hideBubble();
                PlannerStore.markBreakTaken();
              }
            },
            {
              title: L("pet.remind.later"),
              onClick: () => {
                hideBubble();
                setMood("idle");
              }
            }
          ],
          true
        );
        break;
      case "remind-task": {
        const t = p.task;
        if (!t) break;
        const ts = Day.formatTime(t.startMinute);
        const txt = p.inMinutes > 0 ? L("pet.scheduleSoon", p.inMinutes, ts, t.title) : L("pet.scheduleNow", ts, t.title);
        setMood("alert", 8);
        triggerJump();
        say(
          txt,
          25,
          [
            {
              title: L("pet.scheduleStart"),
              onClick: () => {
                hideBubble();
                setMood("happy", 1.5);
                emitParticles("💪", 2);
              }
            },
            {
              title: L("pet.scheduleDone"),
              onClick: () => {
                hideBubble();
                PlannerStore.toggleTask(t.id);
              }
            }
          ],
          true
        );
        break;
      }
      case "remind-ddl": {
        const d = p.ddl;
        if (!d) break;
        const txt = p.stage === "due" ? L("pet.ddlDueNow", d.title) : L("pet.ddlSoon", d.title, p.remainText);
        setMood("alert", 10);
        triggerJump();
        say(
          txt,
          25,
          [
            {
              title: L("pet.viewDDL"),
              onClick: () => {
                hideBubble();
                window.petpalAPI.openPanel("ddl");
              }
            },
            {
              title: L("pet.ddlMarkDone"),
              onClick: () => {
                hideBubble();
                PlannerStore.toggleDDLCompleted(d.id);
              }
            }
          ],
          true
        );
        break;
      }
    }
  });
}

boot();
