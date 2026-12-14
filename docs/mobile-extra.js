// PetPal Mobile Extra Tabs — VFX Workshop (with Touch Rhythm Pad), Touch Cutout Studio + 24 AI Styles, History, ScreenTime, Settings
import { L } from "./i18n.js";
import {
  PlannerStore,
  PRESET_EMOJIS,
  MOOD_OPTIONS,
  AI_ART_STYLES,
  AI_PORTAL_URLS,
  Day,
  generateAIPetImage
} from "./store.js";
import { CutoutStudioController } from "./cutout-studio.js";
import { PetVFX, VFX_THEME_META } from "./vfx-engine.js";
import { esc } from "./mobile-app.js";

// ============================================================================
// 1. MOBILE VFX WORKSHOP (Live Stage + Multi-Touch Rhythm Tap Pad + 7 Themes + 3 Ambient Switches)
// ============================================================================
let unregMobileStage = null;

export function renderMobileVFXTab(mainEl, renderApp, hubHtml, bindHub) {
  if (unregMobileStage) {
    unregMobileStage();
    unregMobileStage = null;
  }

  const s = PlannerStore.settings;
  const cur = VFX_THEME_META.find((t) => t.id === (s.vfxTheme || "fire")) || VFX_THEME_META[0];
  const sensVal = Number(s.vfxSensitivity) || 0.7;
  const sensTag = sensVal < 0.85 ? "0.7" : sensVal > 1.18 ? "1.35" : "1.0";

  mainEl.innerHTML = `
    ${hubHtml()}
    <div class="m-hdr">
      <div>
        <h1 class="m-title">🪄 ${esc(L("tab.vfx"))}</h1>
        <div class="m-sub">打字或连点下方触控垫，体验跟随节奏实时变化的 60 帧萌宠特效</div>
      </div>
    </div>

    <!-- Live Stage + Metrics -->
    <div class="card">
      <div style="width:100%;height:208px;border-radius:14px;background:linear-gradient(135deg,#1b1e2b,#282b3d);position:relative;overflow:hidden;display:flex;align-items:center;justify-content:center;margin-bottom:12px;">
        <div style="position:absolute;top:9px;left:10px;right:10px;display:flex;justify-content:space-between;z-index:20;">
          <span style="font-size:11px;color:rgba(255,255,255,0.75);background:rgba(255,255,255,0.1);padding:2px 8px;border-radius:99px;">${cur.badge} ${esc(L("vfx.theme." + cur.id))}</span>
          <span id="mvfx-tier" style="font-size:11px;font-weight:700;color:#fff;background:rgba(255,255,255,0.18);padding:2px 8px;border-radius:99px;">${esc(L("vfx.tier." + PetVFX.tier))}</span>
        </div>

        <canvas id="mws-back" style="position:absolute;left:50%;top:50%;transform:translate(-50%,-50%);pointer-events:none;"></canvas>
        <div style="width:108px;height:108px;display:flex;align-items:center;justify-content:center;position:relative;z-index:5;">
          ${
            PlannerStore.petImageDataUrl
              ? `<img src="${PlannerStore.petImageDataUrl}" style="width:100%;height:100%;object-fit:contain;" />`
              : `<span style="font-size:76px;line-height:1;">${s.petEmoji || "🐱"}</span>`
          }
        </div>
        <canvas id="mws-front" style="position:absolute;left:50%;top:50%;transform:translate(-50%,-50%);pointer-events:none;z-index:10;"></canvas>

        <div style="position:absolute;bottom:9px;left:12px;right:12px;height:5px;border-radius:99px;background:rgba(255,255,255,0.14);overflow:hidden;">
          <div id="mvfx-bar" style="height:100%;width:${Math.max(4, Math.round(PetVFX.intensity * 100))}%;background:${cur.accent};"></div>
        </div>
      </div>

      <div style="display:grid;grid-template-columns:repeat(4,1fr);gap:7px;margin-bottom:11px;text-align:center;">
        <div style="background:rgba(255,138,43,0.12);padding:7px 4px;border-radius:10px;">
          <div style="font-size:10.5px;color:#FF8A2B;font-weight:700;">手速</div>
          <div id="mvfx-kpm" style="font-size:15px;font-weight:800;">${PetVFX.kpm}</div>
        </div>
        <div style="background:rgba(6,182,212,0.12);padding:7px 4px;border-radius:10px;">
          <div style="font-size:10.5px;color:#06B6D4;font-weight:700;">连击</div>
          <div id="mvfx-cmb" style="font-size:15px;font-weight:800;">x${PetVFX.combo}</div>
        </div>
        <div style="background:rgba(59,130,246,0.12);padding:7px 4px;border-radius:10px;">
          <div style="font-size:10.5px;color:#3B82F6;font-weight:700;">今日敲击</div>
          <div id="mvfx-keys" style="font-size:15px;font-weight:800;">${PetVFX.todayKeystrokes}</div>
        </div>
        <div style="background:rgba(234,179,8,0.14);padding:7px 4px;border-radius:10px;">
          <div style="font-size:10.5px;color:#D97706;font-weight:700;">今日功德</div>
          <div id="mvfx-mrt" style="font-size:15px;font-weight:800;">${PetVFX.todayMerit}</div>
        </div>
      </div>

      <!-- Mobile Touch Rhythm Tap Pad + Virtual Keyboard Sandbox -->
      <div id="rhythm-pad" class="rhythm-tap-pad" style="margin-bottom:10px;">
        👆 ${cur.id === "woodenFish" ? "连点此处敲响赛博木鱼（功德 +1）" : "快速连点此处体验手速爆燃特效"}
      </div>

      <div style="display:flex;gap:8px;">
        <input class="input" style="flex:1;" placeholder="或在此唤出手机键盘打字试手感…" />
        <button id="mvfx-sim" class="btn btn-primary">🔥 暴走</button>
      </div>
    </div>

    <!-- 7 Switchable VFX Themes -->
    <div class="card">
      <div class="card-title">
        <span>✨ 7 款节奏联动特效</span>
        <div style="display:flex;gap:4px;">
          ${[["0.7", "轻松"], ["1.0", "标准"], ["1.35", "硬核"]].map(([v, t]) => `<button class="btn btn-sm ${sensTag === v ? "btn-primary" : ""}" data-msens="${v}">${t}</button>`).join("")}
        </div>
      </div>
      ${
        cur.id === "woodenFish"
          ? `<label style="display:flex;align-items:center;gap:8px;margin-bottom:10px;font-size:13px;">
              <input type="checkbox" id="m-wsnd" ${s.vfxWoodenFishSound ? "checked" : ""} style="width:18px;height:18px;accent-color:var(--accent);" />
              <span>🔊 ${esc(L("vfx.woodSound"))}</span>
             </label>`
          : ""
      }
      <div style="display:grid;grid-template-columns:repeat(2,1fr);gap:8px;">
        ${VFX_THEME_META.map((it) => {
          const sel = (s.vfxTheme || "fire") === it.id;
          return `
            <div data-mpick="${it.id}" style="padding:10px;border-radius:12px;border:${sel ? "2px" : "1px"} solid ${sel ? it.accent : "var(--border)"};background:${sel ? it.accent + "18" : "var(--card-alt)"};cursor:pointer;">
              <div style="font-weight:700;margin-bottom:4px;">${it.badge} ${esc(L("vfx.theme." + it.id))}</div>
              <div style="font-size:11px;color:var(--muted);line-height:1.38;">${esc(L("vfx.desc." + it.id))}</div>
            </div>`;
        }).join("")}
      </div>
    </div>

    <!-- 3 Ambient Easter Egg Switches -->
    <div class="card">
      <div class="card-title"><span>🌙 ${esc(L("vfx.ambientSection"))}</span></div>
      ${mAmbRow("🍄", L("vfx.mushroomTitle"), "vfxMushroomIdle", s.vfxMushroomIdle !== false, "mp-mush")}
      ${mAmbRow("🕯️", L("vfx.nightTitle"), "vfxNightLamp", s.vfxNightLamp !== false, "mp-night")}
      ${mAmbRow("🎊", L("vfx.confettiTitle"), "vfxConfetti", s.vfxConfetti !== false, "mp-conf")}
    </div>
  `;

  bindHub(mainEl);

  const wb = document.getElementById("mws-back");
  const wf = document.getElementById("mws-front");
  unregMobileStage = PetVFX.registerStage(wb, wf, 108);

  const onUpd = () => {
    const k = document.getElementById("mvfx-kpm");
    if (!k) return PetVFX.removeEventListener("update", onUpd);
    k.textContent = `${PetVFX.kpm}`;
    document.getElementById("mvfx-cmb").textContent = `x${PetVFX.combo}`;
    document.getElementById("mvfx-keys").textContent = `${PetVFX.todayKeystrokes}`;
    document.getElementById("mvfx-mrt").textContent = `${PetVFX.todayMerit}`;
    document.getElementById("mvfx-tier").textContent = L("vfx.tier." + PetVFX.tier);
    document.getElementById("mvfx-bar").style.width = `${Math.max(4, Math.round(PetVFX.intensity * 100))}%`;
  };
  PetVFX.addEventListener("update", onUpd);

  document.getElementById("rhythm-pad").addEventListener("pointerdown", (e) => {
    e.preventDefault();
    if (navigator.vibrate) navigator.vibrate(8);
    PetVFX.recordKeystroke(true);
  });

  document.getElementById("mvfx-sim").onclick = () => PetVFX.simulateOverdriveBurst();
  document.getElementById("m-wsnd")?.addEventListener("change", (e) => PlannerStore.updateSettings({ vfxWoodenFishSound: e.target.checked }));

  mainEl.querySelectorAll("[data-msens]").forEach((b) => {
    b.onclick = async () => { await PlannerStore.updateSettings({ vfxSensitivity: Number(b.dataset.msens) }); renderApp(true); };
  });
  mainEl.querySelectorAll("[data-mpick]").forEach((el) => {
    el.onclick = async () => {
      await PlannerStore.updateSettings({ vfxTheme: el.dataset.mpick });
      renderApp(true);
      if (el.dataset.mpick !== "none") {
        for (let i = 0; i < 6; i++) setTimeout(() => PetVFX.recordKeystroke(false), i * 80);
      }
    };
  });
  mainEl.querySelectorAll("[data-mamb]").forEach((cb) => {
    cb.onchange = async () => { await PlannerStore.updateSettings({ [cb.dataset.mamb]: cb.checked }); renderApp(true); };
  });
  document.getElementById("mp-mush")?.addEventListener("click", () => PetVFX.triggerMushroomPreview());
  document.getElementById("mp-night")?.addEventListener("click", () => PetVFX.toggleNightLampPreview());
  document.getElementById("mp-conf")?.addEventListener("click", () => PetVFX.triggerConfetti());
}

function mAmbRow(em, title, key, isOn, btnId) {
  return `
    <div class="task-row" style="justify-content:space-between;">
      <span style="font-weight:600;">${em} ${esc(title)}</span>
      <div style="display:flex;align-items:center;gap:8px;">
        <button class="btn btn-sm" id="${btnId}" ${!isOn ? "disabled" : ""}>预览</button>
        <input type="checkbox" data-mamb="${key}" ${isOn ? "checked" : ""} style="width:20px;height:20px;accent-color:var(--accent);" />
      </div>
    </div>`;
}

// ============================================================================
// 2. MOBILE PET CREATOR & TOUCH CUTOUT STUDIO + 24 AI STYLES
// ============================================================================
const mPet = {
  studio: null,
  aiCat: "cute",
  aiStyle: "chibiSticker",
  aiPrompt: "",
  aiBusy: false,
  aiErr: "",
  lassoPts: []
};

export function renderMobilePetCreatorTab(mainEl, renderApp, hubHtml, bindHub) {
  if (!mPet.studio) {
    mPet.studio = new CutoutStudioController({ onChange: () => drawMobileStudio() });
  }
  const st = mPet.studio;
  const s = PlannerStore.settings;
  const styles = AI_ART_STYLES.filter((x) => x.cat === mPet.aiCat);

  mainEl.innerHTML = `
    ${hubHtml()}
    <div class="m-hdr">
      <h1 class="m-title">🐾 ${esc(L("tab.pet"))}</h1>
      <div style="display:flex;gap:6px;align-items:center;">
        <label class="btn btn-sm" style="margin:0;">
          <input type="checkbox" id="mp-show" ${s.showFloatingPet !== false ? "checked" : ""} /> 悬浮宠
        </label>
        <button class="btn btn-sm" id="mp-rst">重置默认</button>
      </div>
    </div>

    <div class="card">
      <div class="card-title">
        <span>🎀 12 款内置萌宠预设</span>
        <span style="font-size:11.5px;color:var(--muted);">大小 <input id="mp-sz" type="range" min="72" max="130" value="${s.petSize || 92}" style="width:80px;vertical-align:middle;" /></span>
      </div>
      <div style="display:grid;grid-template-columns:repeat(6,1fr);gap:6px;">
        ${PRESET_EMOJIS.map((em) => `<button class="btn ${!PlannerStore.petImageDataUrl && s.petEmoji === em ? "btn-primary" : ""}" data-mpem="${em}" style="font-size:22px;padding:6px;">${em}</button>`).join("")}
      </div>
    </div>

    <!-- Touch Cutout Studio -->
    <div class="card">
      <div class="card-title">
        <span>✂️ 相册照片智能抠图与触屏精修</span>
        <label class="btn btn-sm btn-primary" style="cursor:pointer;">
          📷 选图/拍照 <input id="mp-file" type="file" accept="image/*" style="display:none;" />
        </label>
      </div>
      ${
        st.hasImage
          ? `<div style="display:flex;flex-wrap:wrap;gap:5px;margin-bottom:8px;">
              ${[["eraser", "🧽橡皮"], ["restore", "🖌️恢复"], ["wand", "🪄魔棒"], ["lassoKeep", "⭕保留"], ["lassoErase", "✂️套除"], ["pan", "✋平移"]]
                .map(([id, lb]) => `<button class="btn btn-sm ${st.tool === id ? "btn-primary" : ""}" data-mt="${id}">${lb}</button>`).join("")}
              <button class="btn btn-sm" id="mt-def">去白边</button>
              <button class="btn btn-sm" id="mt-un" ${st.undoStack.length <= 1 ? "disabled" : ""}>↩</button>
              <button class="btn btn-sm" id="mt-re" ${!st.redoStack.length ? "disabled" : ""}>↪</button>
             </div>
             <div style="display:flex;gap:10px;align-items:center;font-size:12px;color:var(--muted);margin-bottom:8px;">
              <span>画笔 <input id="mt-br" type="range" min="4" max="70" value="${st.brushSize}" style="width:75px;vertical-align:middle;" /></span>
              <span>缩放 <input id="mt-zm" type="range" min="100" max="400" value="${Math.round(st.zoom * 100)}" style="width:75px;vertical-align:middle;" /></span>
             </div>
             <div class="checkerboard" style="border-radius:12px;overflow:hidden;border:1px solid var(--border);height:270px;touch-action:none;">
               <canvas id="m-studio-cv" width="520" height="270" style="width:100%;height:100%;display:block;touch-action:none;"></canvas>
             </div>
             <button id="mt-save" class="btn btn-primary" style="width:100%;margin-top:10px;">✅ 保存并设为当前萌宠形象</button>`
          : `<div style="color:var(--muted);font-size:12.5px;text-align:center;padding:16px 0;">从手机相册选择任意宠物或动漫角色图，自动去除背景并支持手指涂抹精修！</div>`
      }
    </div>

    <!-- 24 AI Art Styles -->
    <div class="card">
      <div class="card-title"><span>🎨 AI 文生图（24 种画风）</span></div>
      <div class="pill-strip" style="margin-bottom:8px;">
        ${[["cute", "🧸 萌系"], ["anime", "⚡ 动漫"], ["art", "🎨 插画"], ["cyber", "🌃 幻想"]]
          .map(([c, lb]) => `<button class="strip-tab ${mPet.aiCat === c ? "active" : ""}" data-mcat="${c}">${lb}</button>`).join("")}
      </div>
      <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:6px;margin-bottom:10px;">
        ${styles.map((x) => `<button class="btn btn-sm ${mPet.aiStyle === x.id ? "btn-primary" : ""}" data-msty="${x.id}">${x.emoji} ${esc(L("ai.style." + x.id) !== "ai.style." + x.id ? L("ai.style." + x.id) : x.id)}</button>`).join("")}
      </div>
      <div style="display:flex;gap:8px;">
        <input id="mp-aip" class="input" style="flex:1;" value="${esc(mPet.aiPrompt)}" placeholder="描述宠物外观…" />
        <button id="mp-aigo" class="btn btn-primary" ${mPet.aiBusy ? "disabled" : ""}>${mPet.aiBusy ? "生成中" : "✨ 生成"}</button>
      </div>
      ${mPet.aiErr ? `<div style="color:var(--danger);font-size:12px;margin-top:6px;">${esc(mPet.aiErr)}</div>` : ""}
    </div>
  `;

  bindHub(mainEl);
  document.getElementById("mp-show").onchange = (e) => PlannerStore.updateSettings({ showFloatingPet: e.target.checked });
  document.getElementById("mp-sz").oninput = (e) => PlannerStore.updateSettings({ petSize: Number(e.target.value) });
  document.getElementById("mp-rst").onclick = async () => {
    await window.petpalAPI.clearPetImage("🐱");
    await PlannerStore.updateSettings({ petEmoji: "🐱" });
    renderApp(true);
  };
  mainEl.querySelectorAll("[data-mpem]").forEach((b) => {
    b.onclick = async () => {
      await window.petpalAPI.clearPetImage(b.dataset.mpem);
      await PlannerStore.updateSettings({ petEmoji: b.dataset.mpem });
      renderApp(true);
    };
  });
  document.getElementById("mp-file").onchange = (e) => {
    const f = e.target.files?.[0];
    if (!f) return;
    const r = new FileReader();
    r.onload = async () => { await st.loadFromDataUrl(r.result, true); renderApp(true); };
    r.readAsDataURL(f);
  };

  if (st.hasImage) {
    mainEl.querySelectorAll("[data-mt]").forEach((b) => { b.onclick = () => { st.tool = b.dataset.mt; renderApp(true); }; });
    document.getElementById("mt-def").onclick = () => { st.defringe(true); renderApp(true); };
    document.getElementById("mt-un").onclick = () => { st.undo(); renderApp(true); };
    document.getElementById("mt-re").onclick = () => { st.redo(); renderApp(true); };
    document.getElementById("mt-br").oninput = (e) => { st.brushSize = Number(e.target.value); };
    document.getElementById("mt-zm").oninput = (e) => { st.zoom = Number(e.target.value) / 100; drawMobileStudio(); };
    document.getElementById("mt-save").onclick = async () => {
      const url = st.exportTrimmedDataUrl();
      if (url) {
        await window.petpalAPI.savePetImage(url);
        PlannerStore.petImageDataUrl = url;
        renderApp(true);
      }
    };

    // PointerEvents for smooth iOS/Android finger & stylus drawing!
    const cv = document.getElementById("m-studio-cv");
    let drawing = false, lastPt = null, panStart = null;
    const toImg = (cx, cy) => {
      const rect = cv.getBoundingClientRect();
      const vx = ((cx - rect.left) / rect.width) * cv.width;
      const vy = ((cy - rect.top) / rect.height) * cv.height;
      const fit = Math.min((cv.width - 16) / st.workCanvas.width, (cv.height - 16) / st.workCanvas.height) * st.zoom;
      const ox = (cv.width - st.workCanvas.width * fit) / 2 + st.panX;
      const oy = (cv.height - st.workCanvas.height * fit) / 2 + st.panY;
      return { x: (vx - ox) / fit, y: (vy - oy) / fit };
    };
    cv.addEventListener("pointerdown", (e) => {
      e.preventDefault();
      cv.setPointerCapture(e.pointerId);
      const pt = toImg(e.clientX, e.clientY);
      if (st.tool === "wand") { st.magicWandAt(pt.x, pt.y); renderApp(true); return; }
      if (st.tool === "pan") { panStart = { x: e.clientX, y: e.clientY, px: st.panX, py: st.panY }; return; }
      drawing = true; lastPt = pt;
      if (st.tool === "lassoKeep" || st.tool === "lassoErase") mPet.lassoPts = [pt];
      else { st.paintStroke(pt.x, pt.y, pt.x, pt.y, st.tool); drawMobileStudio(); }
    });
    cv.addEventListener("pointermove", (e) => {
      if (panStart) {
        st.panX = panStart.px + (e.clientX - panStart.x);
        st.panY = panStart.py + (e.clientY - panStart.y);
        drawMobileStudio();
        return;
      }
      if (!drawing) return;
      const pt = toImg(e.clientX, e.clientY);
      if (st.tool === "lassoKeep" || st.tool === "lassoErase") { mPet.lassoPts.push(pt); drawMobileStudio(); }
      else { st.paintStroke(lastPt.x, lastPt.y, pt.x, pt.y, st.tool); lastPt = pt; drawMobileStudio(); }
    });
    cv.addEventListener("pointerup", () => {
      panStart = null;
      if (!drawing) return;
      drawing = false;
      if (st.tool === "lassoKeep" || st.tool === "lassoErase") {
        st.applyLasso(mPet.lassoPts, st.tool === "lassoKeep");
        mPet.lassoPts = [];
      } else st.finishStroke();
      renderApp(true);
    });
    drawMobileStudio();
  }

  mainEl.querySelectorAll("[data-mcat]").forEach((b) => {
    b.onclick = () => {
      mPet.aiCat = b.dataset.mcat;
      mPet.aiStyle = AI_ART_STYLES.find((s) => s.cat === mPet.aiCat)?.id || "chibiSticker";
      renderApp(true);
    };
  });
  mainEl.querySelectorAll("[data-msty]").forEach((b) => { b.onclick = () => { mPet.aiStyle = b.dataset.msty; renderApp(true); }; });
  document.getElementById("mp-aigo").onclick = async () => {
    mPet.aiPrompt = document.getElementById("mp-aip").value.trim();
    if (!mPet.aiPrompt) return;
    mPet.aiBusy = true; mPet.aiErr = ""; renderApp(true);
    try {
      const url = await generateAIPetImage({
        prompt: mPet.aiPrompt,
        styleId: mPet.aiStyle,
        provider: s.aiImageProvider || "zhipu",
        settings: s
      });
      await st.loadFromDataUrl(url, true);
    } catch (err) { mPet.aiErr = err.message || String(err); }
    mPet.aiBusy = false; renderApp(true);
  };
}

function drawMobileStudio() {
  const st = mPet.studio;
  const cv = document.getElementById("m-studio-cv");
  if (!st || !st.hasImage || !cv) return;
  const ctx = cv.getContext("2d");
  ctx.clearRect(0, 0, cv.width, cv.height);
  const fit = Math.min((cv.width - 16) / st.workCanvas.width, (cv.height - 16) / st.workCanvas.height) * st.zoom;
  const ox = (cv.width - st.workCanvas.width * fit) / 2 + st.panX;
  const oy = (cv.height - st.workCanvas.height * fit) / 2 + st.panY;
  ctx.save();
  ctx.translate(ox, oy);
  ctx.scale(fit, fit);
  if (st.tool === "restore") { ctx.globalAlpha = 0.28; ctx.drawImage(st.sourceCanvas, 0, 0); ctx.globalAlpha = 1; }
  ctx.drawImage(st.workCanvas, 0, 0);
  if (mPet.lassoPts.length > 1) {
    ctx.strokeStyle = "#FF8A2B"; ctx.lineWidth = 2 / fit;
    ctx.beginPath(); ctx.moveTo(mPet.lassoPts[0].x, mPet.lassoPts[0].y);
    mPet.lassoPts.forEach((p) => ctx.lineTo(p.x, p.y));
    ctx.stroke();
  }
  ctx.restore();
}

// ============================================================================
// 3. MOBILE HISTORY & DAILY REVIEW + 4. SCREEN TIME + 5. SETTINGS
// ============================================================================
let mHistDay = Day.today;

export function renderMobileHistoryTab(mainEl, renderApp, hubHtml, bindHub) {
  const rev = PlannerStore.getReview(mHistDay);
  const ts = PlannerStore.tasksForDay(mHistDay);
  const days = Array.from({ length: 10 }, (_, i) => Day.addDays(Day.today, -i));

  mainEl.innerHTML = `
    ${hubHtml()}
    <div class="m-hdr">
      <h1 class="m-title">🗃️ ${esc(L("tab.history"))}</h1>
      <button class="btn btn-sm btn-primary" id="mhs-exp">📤 分享/导出 .md</button>
    </div>
    <div class="pill-strip">
      ${days.map((d) => `<button class="strip-tab ${d === mHistDay ? "active" : ""}" data-mhd="${d}">${d.slice(5)} ${PlannerStore.data.dailyReviews[d]?.mood || ""}</button>`).join("")}
    </div>
    <div class="card">
      <div class="card-title">
        <span>🌙 ${mHistDay} 心情与复盘随笔</span>
        <div style="display:flex;gap:4px;">
          ${MOOD_OPTIONS.map((m) => `<button class="btn btn-sm ${rev.mood === m ? "btn-primary" : ""}" data-mhm="${m}">${m}</button>`).join("")}
        </div>
      </div>
      <textarea id="mhs-n" class="textarea" placeholder="记录今日复盘与感想…">${esc(rev.note || "")}</textarea>
    </div>
    <div class="card">
      <div class="card-title"><span>当日事项 (${ts.filter((x) => x.done).length}/${ts.length})</span></div>
      ${ts.length ? ts.map((t) => `<div class="task-row"><span>${t.done ? "✅" : "⬜"}</span><span class="task-title ${t.done ? "done" : ""}">${esc(t.title)}</span></div>`).join("") : `<div style="color:var(--muted);">当日无记录</div>`}
    </div>
  `;
  bindHub(mainEl);
  mainEl.querySelectorAll("[data-mhd]").forEach((b) => { b.onclick = () => { mHistDay = b.dataset.mhd; renderApp(true); }; });
  mainEl.querySelectorAll("[data-mhm]").forEach((b) => { b.onclick = () => { PlannerStore.setReview(mHistDay, { mood: b.dataset.mhm }); renderApp(true); }; });
  document.getElementById("mhs-n").oninput = (e) => PlannerStore.setReview(mHistDay, { note: e.target.value });
  document.getElementById("mhs-exp").onclick = () => {
    const out = [`# PetPal 复盘归档 (${Day.today})\n`];
    days.forEach((d) => {
      const r = PlannerStore.getReview(d);
      const list = PlannerStore.tasksForDay(d);
      if (!r.note && !list.length) return;
      out.push(`## ${d} ${r.mood || ""}\n${r.note || ""}`);
      list.forEach((t) => out.push(`- [${t.done ? "x" : " "}] ${t.title}`));
      out.push("");
    });
    window.petpalAPI.exportMarkdownFile(`PetPal-${Day.today}.md`, out.join("\n"));
  };
}

export function renderMobileScreenTimeTab(mainEl, renderApp, hubHtml, bindHub) {
  const rec = PlannerStore.data.screenTime.days[Day.today] || { total: 0, breaks: 0 };
  const fmt = (s) => `${Math.floor(s / 60)}m`;
  mainEl.innerHTML = `
    ${hubHtml()}
    <div class="m-hdr">
      <h1 class="m-title">⌛ ${esc(L("tab.screenTime"))}</h1>
      <button class="btn btn-sm btn-primary" id="mst-brk">☕ 记录一次休息</button>
    </div>
    <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:8px;margin-bottom:12px;text-align:center;">
      <div class="card" style="margin:0;"><div style="font-size:11px;color:var(--muted);">今日专注</div><div style="font-size:20px;font-weight:800;">${fmt(rec.total)}</div></div>
      <div class="card" style="margin:0;"><div style="font-size:11px;color:var(--muted);">连续时长</div><div style="font-size:20px;font-weight:800;">${fmt(PlannerStore.continuousSeconds)}</div></div>
      <div class="card" style="margin:0;"><div style="font-size:11px;color:var(--muted);">休息次数</div><div style="font-size:20px;font-weight:800;">${rec.breaks}</div></div>
    </div>
  `;
  bindHub(mainEl);
  document.getElementById("mst-brk").onclick = () => { PlannerStore.markBreakTaken(); renderApp(true); };
}

export async function renderMobileSettingsTab(mainEl, renderApp, hubHtml, bindHub, openInstallGuideSheet) {
  const s = PlannerStore.settings;
  const keys = await window.petpalAPI.getKeys();

  mainEl.innerHTML = `
    ${hubHtml()}
    <div class="m-hdr">
      <h1 class="m-title">⚙️ ${esc(L("tab.settings"))}</h1>
      <button class="btn btn-sm btn-primary" id="mset-inst">📲 添加到主屏幕教程</button>
    </div>

    <div class="card">
      <div class="card-title"><span>🌏 界面语言 & 萌宠开关</span></div>
      <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:10px;">
        <span>语言 (Language)</span>
        <select id="mset-lang" class="select">
          <option value="system" ${s.appLanguage === "system" ? "selected" : ""}>跟随系统</option>
          <option value="zh-Hans" ${s.appLanguage === "zh-Hans" ? "selected" : ""}>简体中文</option>
          <option value="zh-Hant" ${s.appLanguage === "zh-Hant" ? "selected" : ""}>繁體中文</option>
          <option value="en" ${s.appLanguage === "en" ? "selected" : ""}>English</option>
          <option value="ja" ${s.appLanguage === "ja" ? "selected" : ""}>日本語</option>
        </select>
      </div>
      <label style="display:flex;justify-content:space-between;align-items:center;padding:6px 0;">
        <span>🐾 显示屏幕右下角悬浮萌宠</span>
        <input type="checkbox" id="mset-fp" ${s.showFloatingPet !== false ? "checked" : ""} style="width:20px;height:20px;accent-color:var(--accent);" />
      </label>
      <label style="display:flex;justify-content:space-between;align-items:center;padding:6px 0;">
        <span>📅 导入手机日历 (.ics)</span>
        <button class="btn btn-sm" id="mset-ics">选择 .ics 文件</button>
      </label>
    </div>

    <div class="card">
      <div class="card-title"><span>🤖 AI 服务商与 API Key（仅保存在本机）</span></div>
      ${[["zhipu", "智谱 GLM/CogView (免费)"], ["siliconflow", "硅基流动 (免费)"], ["openai", "OpenAI"], ["gemini", "Google Gemini"]]
        .map(([id, lb]) => `
          <div style="margin-bottom:10px;">
            <div style="display:flex;justify-content:space-between;font-size:12.5px;margin-bottom:4px;">
              <strong>${lb} ${keys[id] ? "✅" : ""}</strong>
              <a href="${AI_PORTAL_URLS[id]}" target="_blank" style="color:var(--accent);text-decoration:none;">获取 Key ↗</a>
            </div>
            <input type="password" class="input" style="width:100%;" data-mkey="${id}" value="${esc(keys[id] || "")}" placeholder="粘贴 ${lb} API Key…" />
          </div>`).join("")}
    </div>

    <div class="card">
      <div class="card-title"><span>💾 本地数据备份与恢复</span></div>
      <div style="display:flex;gap:8px;">
        <button class="btn" id="mset-bak" style="flex:1;">📤 导出 JSON 备份</button>
        <label class="btn" style="flex:1;cursor:pointer;">
          📥 导入恢复 <input id="mset-res" type="file" accept=".json,application/json" style="display:none;" />
        </label>
      </div>
    </div>
  `;

  bindHub(mainEl);
  document.getElementById("mset-inst").onclick = openInstallGuideSheet;
  document.getElementById("mset-lang").onchange = async (e) => {
    await PlannerStore.updateSettings({ appLanguage: e.target.value });
    renderApp(true);
  };
  document.getElementById("mset-fp").onchange = async (e) => {
    await PlannerStore.updateSettings({ showFloatingPet: e.target.checked });
    renderApp(true);
  };
  document.getElementById("mset-ics").onclick = async () => {
    const txt = await window.petpalAPI.pickIcsFile();
    if (txt) {
      await PlannerStore.updateSettings({ sysCalendarEnabled: true, sysCalendarIcsContent: txt });
      alert("已导入日历！");
    }
  };
  mainEl.querySelectorAll("[data-mkey]").forEach((inp) => {
    inp.onchange = async () => { await window.petpalAPI.setKey(inp.dataset.mkey, inp.value.trim()); renderApp(true); };
  });
  document.getElementById("mset-bak").onclick = () => {
    window.petpalAPI.exportMarkdownFile(`PetPal-Backup-${Day.today}.json`, JSON.stringify(PlannerStore.data, null, 2));
  };
  document.getElementById("mset-res").onchange = (e) => {
    const f = e.target.files?.[0];
    if (!f) return;
    const r = new FileReader();
    r.onload = async () => {
      try {
        const parsed = JSON.parse(String(r.result || "{}"));
        PlannerStore._hydrate(parsed);
        await PlannerStore.saveNow();
        alert("数据恢复成功！");
        renderApp(true);
      } catch (_err) { alert("JSON 格式无效"); }
    };
    r.readAsText(f);
  };
}
