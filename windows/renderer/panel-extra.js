// PetPal Main Panel — Tabs 7..11 (History & Review, Pet Creator & Refined Cutout Studio + 24 AI Styles, VFX Workshop, Screen Time, Settings)
import { L } from "./i18n.js";
import {
  PlannerStore,
  PRESET_EMOJIS,
  MOOD_OPTIONS,
  AI_ART_STYLES,
  AI_PORTAL_URLS,
  Day,
  colorHex,
  generateAIPetImage
} from "./store.js";
import { CutoutStudioController } from "./cutout-studio.js";
import { PetVFX, VFX_THEME_META } from "./vfx-engine.js";
import { esc } from "./panel.js";

// ============================================================================
// 7. HISTORY & DAILY REVIEW JOURNAL TAB
// ============================================================================
let historyDay = Day.today;

export function renderHistoryTab(mainEl, renderAll) {
  const rev = PlannerStore.getReview(historyDay);
  const dayTasks = PlannerStore.tasksForDay(historyDay);
  const doneCnt = dayTasks.filter((t) => t.done).length;

  // Recent 14 days list
  const recentDays = Array.from({ length: 14 }, (_, i) => Day.addDays(Day.today, -i));

  mainEl.innerHTML = `
    <div class="page-hdr">
      <div>
        <h1 class="page-title">🗃️ ${esc(L("tab.history"))}</h1>
      </div>
      <button class="btn btn-primary" id="hs-export">📤 导出 Markdown 归档 (.md)</button>
    </div>

    <div style="display:grid;grid-template-columns:220px 1fr;gap:16px;">
      <div class="card" style="display:flex;flex-direction:column;gap:5px;">
        <div class="card-title"><span>📆 最近日期</span></div>
        ${recentDays
          .map((d) => {
            const r = PlannerStore.data.dailyReviews[d];
            const ts = PlannerStore.tasksForDay(d);
            return `
              <button class="nav-btn ${d === historyDay ? "active" : ""}" data-hs-day="${d}" style="justify-content:space-between;">
                <span>${d} ${r?.mood || ""}</span>
                <span style="font-size:11px;opacity:0.75;">${ts.filter((x) => x.done).length}/${ts.length}</span>
              </button>`;
          })
          .join("")}
      </div>

      <div style="display:flex;flex-direction:column;gap:14px;">
        <div class="card">
          <div class="card-title">
            <span>🌙 ${historyDay} 每日心情与复盘随笔</span>
            <div style="display:flex;gap:6px;">
              ${MOOD_OPTIONS.map(
                (m) =>
                  `<button class="btn btn-sm ${rev.mood === m ? "btn-primary" : ""}" data-hs-mood="${m}" style="font-size:16px;">${m}</button>`
              ).join("")}
            </div>
          </div>
          <textarea id="hs-note" class="textarea" style="min-height:130px;" placeholder="写下今天的收获、小确幸或复盘思考（全局随手记追加的随笔也会自动汇总在这里）…">${esc(rev.note || "")}</textarea>
        </div>

        <div class="card">
          <div class="card-title"><span>✅ 当日事项记录 (${doneCnt}/${dayTasks.length})</span></div>
          ${
            dayTasks.length
              ? dayTasks
                  .map(
                    (t) => `<div class="task-row">
                      <span>${t.done ? "✅" : "⬜"}</span>
                      <span class="task-title ${t.done ? "done" : ""}">${esc(t.title)}</span>
                    </div>`
                  )
                  .join("")
              : `<div style="color:var(--muted);">当日无待办记录</div>`
          }
        </div>
      </div>
    </div>
  `;

  mainEl.querySelectorAll("[data-hs-day]").forEach((b) => {
    b.onclick = () => { historyDay = b.dataset.hsDay; renderAll(true); };
  });
  mainEl.querySelectorAll("[data-hs-mood]").forEach((b) => {
    b.onclick = () => {
      PlannerStore.setReview(historyDay, { mood: b.dataset.hsMood });
      renderAll(true);
    };
  });
  document.getElementById("hs-note").oninput = (e) => {
    PlannerStore.setReview(historyDay, { note: e.target.value });
  };
  document.getElementById("hs-export").onclick = async () => {
    const lines = [`# 🐾 PetPal 历史与每日复盘导出 (${Day.today})\n`];
    for (const d of recentDays) {
      const r = PlannerStore.getReview(d);
      const ts = PlannerStore.tasksForDay(d);
      if (!ts.length && !r.note) continue;
      lines.push(`## ${d} ${r.mood || ""}`);
      if (r.note) lines.push(r.note + "\n");
      for (const t of ts) lines.push(`- [${t.done ? "x" : " "}] ${t.title}`);
      lines.push("");
    }
    await window.petpalAPI.exportMarkdownFile(`PetPal-History-${Day.today}.md`, lines.join("\n"));
  };
}

// ============================================================================
// 8. PET CREATOR & REFINED CUTOUT STUDIO + 24 AI ART STYLES TAB
// ============================================================================
const petState = {
  aiStyleCat: "cute",
  aiStyleId: "chibiSticker",
  aiPrompt: "",
  aiBusy: false,
  aiError: "",
  origTool: "crop", // 'crop' | 'point'
  studio: null
};

export function renderPetCreatorTab(mainEl, renderAll) {
  if (!petState.studio) {
    petState.studio = new CutoutStudioController({
      onChange: () => drawStudioViewport()
    });
  }
  const st = petState.studio;
  const petSize = Number(PlannerStore.settings.petSize) || 150;
  const curEmoji = PlannerStore.settings.petEmoji || "🐱";
  const stylesInCat = AI_ART_STYLES.filter((s) => s.cat === petState.aiStyleCat);

  mainEl.innerHTML = `
    <div class="page-hdr">
      <div>
        <h1 class="page-title">🐾 ${esc(L("tab.pet"))}</h1>
        <div class="page-sub">12 款内置萌宠预设 · 上传/粘贴图片精细化抠图工坊 · 24 种精选画风 AI 文生图</div>
      </div>
      <div style="display:flex;align-items:center;gap:10px;">
        <span style="font-size:12.5px;color:var(--muted);">桌宠大小 ${petSize}px</span>
        <input id="pt-size" type="range" min="80" max="240" value="${petSize}" style="accent-color:var(--accent);" />
        <button class="btn btn-sm" id="pt-reset">${esc(L("pet.resetBtn"))}</button>
      </div>
    </div>

    <!-- 1. 12 Built-in Emoji Presets -->
    <div class="card" style="margin-bottom:16px;">
      <div class="card-title"><span>🎀 内置萌宠形象一键切换</span></div>
      <div style="display:flex;flex-wrap:wrap;gap:8px;">
        ${PRESET_EMOJIS.map(
          (em) => `
          <button class="btn ${!PlannerStore.petImageDataUrl && curEmoji === em ? "btn-primary" : ""}" data-preset-em="${em}" style="font-size:24px;padding:6px 12px;">
            ${em}
          </button>`
        ).join("")}
      </div>
    </div>

    <!-- 2. Upload / Clipboard Paste + Refined Cutout Studio -->
    <div class="card" style="margin-bottom:16px;">
      <div class="card-title">
        <span>✂️ 精细化抠图工坊（原图框选/点选主体 + 6 大精修工具 + 35 步撤销重做）</span>
        <div style="display:flex;gap:8px;">
          <label class="btn btn-sm" style="cursor:pointer;">
            📁 选择本地图片 <input id="pt-file" type="file" accept="image/*" style="display:none;" />
          </label>
          <button class="btn btn-sm" id="pt-paste">📋 粘贴剪贴板图片</button>
          ${st.hasImage ? `<button class="btn btn-sm btn-primary" id="pt-apply-cutout">✅ 设为我的桌面宠物</button>` : ""}
        </div>
      </div>

      ${
        st.hasImage
          ? `<div style="display:grid;grid-template-columns:250px 1fr;gap:14px;align-items:start;">
              <!-- Left: Original Image ROI Box / Point Subject Selector -->
              <div>
                <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:6px;font-size:12px;">
                  <strong>原图选取区域</strong>
                  <div style="display:flex;gap:4px;">
                    <button class="btn btn-sm ${petState.origTool === "crop" ? "btn-primary" : ""}" id="orig-t-crop">框选区域</button>
                    <button class="btn btn-sm ${petState.origTool === "point" ? "btn-primary" : ""}" id="orig-t-pt">点选主体</button>
                  </div>
                </div>
                <canvas id="orig-canvas" style="width:100%;border-radius:10px;border:1px solid var(--border);cursor:crosshair;"></canvas>
                <div style="font-size:11px;color:var(--muted);margin-top:4px;">在原图上拖拽框选目标区域，或点选单个主体重新智能抠图</div>
              </div>

              <!-- Right: 6-Tool Cutout Studio Canvas -->
              <div>
                <div style="display:flex;flex-wrap:wrap;gap:6px;align-items:center;margin-bottom:8px;">
                  ${[
                    ["eraser", "🧽 柔和橡皮擦"],
                    ["restore", "🖌️ 恢复原图笔"],
                    ["wand", "🪄 魔棒去色"],
                    ["lassoKeep", "⭕ 套索保留"],
                    ["lassoErase", "✂️ 套索擦除"],
                    ["pan", "✋ 拖拽平移"]
                  ]
                    .map(
                      ([id, label]) =>
                        `<button class="btn btn-sm ${st.tool === id ? "btn-primary" : ""}" data-st-tool="${id}">${label}</button>`
                    )
                    .join("")}
                  <button class="btn btn-sm" id="st-defringe">✨ 一键去白边</button>
                  <button class="btn btn-sm" id="st-undo" ${st.undoStack.length <= 1 ? "disabled" : ""}>↩ 撤销</button>
                  <button class="btn btn-sm" id="st-redo" ${!st.redoStack.length ? "disabled" : ""}>↪ 重做</button>
                  <button class="btn btn-sm" id="st-auto">🤖 重新自动抠图</button>
                </div>

                <div style="display:flex;flex-wrap:wrap;gap:12px;align-items:center;margin-bottom:8px;font-size:12px;color:var(--muted);">
                  ${
                    st.tool === "eraser" || st.tool === "restore"
                      ? `<label>笔刷 ${st.brushSize}px <input id="st-brush" type="range" min="4" max="80" value="${st.brushSize}" style="vertical-align:middle;" /></label>`
                      : ""
                  }
                  ${
                    st.tool === "restore"
                      ? `<label><input id="st-ghost" type="checkbox" ${st.showGhost ? "checked" : ""} /> 半透明显示原图底图</label>`
                      : ""
                  }
                  ${
                    st.tool === "wand"
                      ? `<label>容差 ${st.tolerance} <input id="st-tol" type="range" min="5" max="95" value="${st.tolerance}" style="vertical-align:middle;" /></label>
                         <label><input id="st-contig" type="checkbox" ${st.contiguous ? "checked" : ""} /> 仅连续区域</label>`
                      : ""
                  }
                  <label>缩放 ${Math.round(st.zoom * 100)}% <input id="st-zoom" type="range" min="100" max="450" value="${Math.round(st.zoom * 100)}" style="vertical-align:middle;" /></label>
                  <button class="btn btn-sm" id="st-zoom-reset">100%</button>
                </div>

                <div style="border-radius:12px;overflow:hidden;border:1px solid var(--border);height:340px;position:relative;" class="checkerboard">
                  <canvas id="studio-viewport" width="640" height="340" style="width:100%;height:100%;display:block;cursor:crosshair;"></canvas>
                </div>
              </div>
             </div>`
          : `<div id="pt-dropzone" style="border:2px dashed var(--border);border-radius:12px;padding:28px;text-align:center;color:var(--muted);">
              把任意宠物照片、表情包或插画拖进这里（或点击右上角上传 / 按 Ctrl+V 粘贴），即可开启智能抠图与精修工坊！
             </div>`
      }
    </div>

    <!-- 3. AI Image Generator with 24 Categorized Art Styles -->
    <div class="card">
      <div class="card-title">
        <span>🎨 AI 宠物形象生成（24 种精选画风）</span>
        <div style="display:flex;gap:6px;">
          ${[
            ["cute", "🧸 可爱萌系"],
            ["anime", "⚡ 动漫二次元"],
            ["art", "🎨 艺术插画"],
            ["cyber", "🌃 潮流幻想"]
          ]
            .map(
              ([cid, label]) =>
                `<button class="btn btn-sm ${petState.aiStyleCat === cid ? "btn-primary" : ""}" data-ai-cat="${cid}">${label}</button>`
            )
            .join("")}
        </div>
      </div>

      <div style="display:grid;grid-template-columns:repeat(auto-fill, minmax(145px, 1fr));gap:8px;margin-bottom:12px;">
        ${stylesInCat
          .map(
            (s) => `
            <button class="btn ${petState.aiStyleId === s.id ? "btn-primary" : ""}" data-ai-style="${s.id}" style="justify-content:flex-start;padding:8px 10px;">
              <span>${s.emoji}</span>
              <span>${esc(L("ai.style." + s.id) !== "ai.style." + s.id ? L("ai.style." + s.id) : s.id)}</span>
            </button>`
          )
          .join("")}
      </div>

      <div style="display:flex;gap:8px;align-items:center;">
        <input id="pt-ai-prompt" class="input" style="flex:1;" value="${esc(petState.aiPrompt)}" placeholder="描述你想要的桌面宠物（例如：戴着小巫师帽的橘猫 / 抱松果的柴犬）…" />
        <button class="btn btn-primary" id="pt-ai-gen" ${petState.aiBusy ? "disabled" : ""}>
          ${petState.aiBusy ? "✨ 生成中…" : "✨ AI 生成并进入抠图"}
        </button>
      </div>
      ${petState.aiError ? `<div style="color:var(--danger);font-size:12px;margin-top:6px;">${esc(petState.aiError)}</div>` : ""}
    </div>
  `;

  // Bind preset emojis & size
  document.getElementById("pt-size").oninput = (e) => {
    PlannerStore.updateSettings({ petSize: Number(e.target.value) });
  };
  document.getElementById("pt-reset").onclick = async () => {
    await window.petpalAPI.clearPetImage("🐱");
    await PlannerStore.updateSettings({ petEmoji: "🐱" });
    renderAll(true);
  };
  mainEl.querySelectorAll("[data-preset-em]").forEach((b) => {
    b.onclick = async () => {
      await window.petpalAPI.clearPetImage(b.dataset.presetEm);
      await PlannerStore.updateSettings({ petEmoji: b.dataset.presetEm });
      window.petpalAPI.broadcastEvent("pet-say", { text: L("pet.newLook"), seconds: 4 });
      renderAll(true);
    };
  });

  // File input, drag-drop & clipboard paste
  const loadFile = (file) => {
    if (!file) return;
    const reader = new FileReader();
    reader.onload = async () => {
      await st.loadFromDataUrl(reader.result, true);
      renderAll(true);
    };
    reader.readAsDataURL(file);
  };
  document.getElementById("pt-file").onchange = (e) => loadFile(e.target.files?.[0]);
  document.getElementById("pt-paste").onclick = async () => {
    try {
      const items = await navigator.clipboard.read();
      for (const item of items) {
        const imgType = item.types.find((t) => t.startsWith("image/"));
        if (imgType) {
          const blob = await item.getType(imgType);
          loadFile(blob);
          return;
        }
      }
      alert("剪贴板中未检测到图片");
    } catch (_e) {}
  };
  const dz = document.getElementById("pt-dropzone");
  if (dz) {
    dz.ondragover = (e) => e.preventDefault();
    dz.ondrop = (e) => {
      e.preventDefault();
      loadFile(e.dataTransfer.files?.[0]);
    };
  }

  document.getElementById("pt-apply-cutout")?.addEventListener("click", async () => {
    const outUrl = st.exportTrimmedDataUrl();
    if (outUrl) {
      await window.petpalAPI.savePetImage(outUrl);
      PlannerStore.petImageDataUrl = outUrl;
      window.petpalAPI.broadcastEvent("pet-say", { text: L("pet.newLook"), seconds: 4 });
      renderAll(true);
    }
  });

  // Studio controls
  if (st.hasImage) {
    bindStudioCanvasInteractions(mainEl, st, renderAll);
  }

  // AI Style & Generate
  mainEl.querySelectorAll("[data-ai-cat]").forEach((b) => {
    b.onclick = () => {
      petState.aiStyleCat = b.dataset.aiCat;
      const first = AI_ART_STYLES.find((s) => s.cat === petState.aiStyleCat);
      if (first) petState.aiStyleId = first.id;
      renderAll(true);
    };
  });
  mainEl.querySelectorAll("[data-ai-style]").forEach((b) => {
    b.onclick = () => { petState.aiStyleId = b.dataset.aiStyle; renderAll(true); };
  });
  document.getElementById("pt-ai-gen").onclick = async () => {
    petState.aiPrompt = document.getElementById("pt-ai-prompt").value.trim();
    if (!petState.aiPrompt) return;
    petState.aiBusy = true;
    petState.aiError = "";
    renderAll(true);
    try {
      const provider = PlannerStore.settings.aiImageProvider || "zhipu";
      const dataUrl = await generateAIPetImage({
        prompt: petState.aiPrompt,
        styleId: petState.aiStyleId,
        provider,
        settings: PlannerStore.settings
      });
      await st.loadFromDataUrl(dataUrl, true);
    } catch (err) {
      petState.aiError = err.message || String(err);
    }
    petState.aiBusy = false;
    renderAll(true);
  };
}

let activeLassoPoints = [];

function bindStudioCanvasInteractions(mainEl, st, renderAll) {
  // Draw original image preview
  const origCv = document.getElementById("orig-canvas");
  origCv.width = st.sourceCanvas.width;
  origCv.height = st.sourceCanvas.height;
  const octx = origCv.getContext("2d");
  octx.drawImage(st.sourceCanvas, 0, 0);

  document.getElementById("orig-t-crop").onclick = () => { petState.origTool = "crop"; renderAll(true); };
  document.getElementById("orig-t-pt").onclick = () => { petState.origTool = "point"; renderAll(true); };

  let cropStart = null;
  origCv.onmousedown = (e) => {
    const r = origCv.getBoundingClientRect();
    const nx = (e.clientX - r.left) / r.width;
    const ny = (e.clientY - r.top) / r.height;
    if (petState.origTool === "point") {
      st.autoRemoveBackground({ x: nx, y: ny });
      renderAll(true);
    } else {
      cropStart = { nx, ny };
    }
  };
  origCv.onmousemove = (e) => {
    if (!cropStart) return;
    const r = origCv.getBoundingClientRect();
    const nx = (e.clientX - r.left) / r.width;
    const ny = (e.clientY - r.top) / r.height;
    octx.clearRect(0, 0, origCv.width, origCv.height);
    octx.drawImage(st.sourceCanvas, 0, 0);
    octx.strokeStyle = "#FF8A2B";
    octx.lineWidth = Math.max(2, origCv.width / 120);
    octx.strokeRect(
      Math.min(cropStart.nx, nx) * origCv.width,
      Math.min(cropStart.ny, ny) * origCv.height,
      Math.abs(nx - cropStart.nx) * origCv.width,
      Math.abs(ny - cropStart.ny) * origCv.height
    );
  };
  origCv.onmouseup = (e) => {
    if (!cropStart) return;
    const r = origCv.getBoundingClientRect();
    const nx = (e.clientX - r.left) / r.width;
    const ny = (e.clientY - r.top) / r.height;
    const x0 = Math.min(cropStart.nx, nx);
    const y0 = Math.min(cropStart.ny, ny);
    const nw = Math.abs(nx - cropStart.nx);
    const nh = Math.abs(ny - cropStart.ny);
    cropStart = null;
    if (nw > 0.05 && nh > 0.05) {
      st.cropNormalizedRect(x0, y0, nw, nh);
      renderAll(true);
    }
  };

  // Tool buttons
  mainEl.querySelectorAll("[data-st-tool]").forEach((b) => {
    b.onclick = () => { st.tool = b.dataset.stTool; renderAll(true); };
  });
  document.getElementById("st-defringe").onclick = () => { st.defringe(true); renderAll(true); };
  document.getElementById("st-undo").onclick = () => { st.undo(); renderAll(true); };
  document.getElementById("st-redo").onclick = () => { st.redo(); renderAll(true); };
  document.getElementById("st-auto").onclick = () => { st.autoRemoveBackground(); renderAll(true); };
  document.getElementById("st-brush")?.addEventListener("input", (e) => { st.brushSize = Number(e.target.value); renderAll(true); });
  document.getElementById("st-ghost")?.addEventListener("change", (e) => { st.showGhost = e.target.checked; drawStudioViewport(); });
  document.getElementById("st-tol")?.addEventListener("input", (e) => { st.tolerance = Number(e.target.value); });
  document.getElementById("st-contig")?.addEventListener("change", (e) => { st.contiguous = e.target.checked; });
  document.getElementById("st-zoom").oninput = (e) => { st.zoom = Number(e.target.value) / 100; drawStudioViewport(); };
  document.getElementById("st-zoom-reset").onclick = () => { st.zoom = 1; st.panX = 0; st.panY = 0; renderAll(true); };

  const vp = document.getElementById("studio-viewport");
  let drawing = false;
  let lastImgPt = null;
  let panStart = null;

  const clientToImage = (clientX, clientY) => {
    const rect = vp.getBoundingClientRect();
    const vx = ((clientX - rect.left) / rect.width) * vp.width;
    const vy = ((clientY - rect.top) / rect.height) * vp.height;
    const fit = Math.min((vp.width - 24) / st.workCanvas.width, (vp.height - 24) / st.workCanvas.height) * st.zoom;
    const ox = (vp.width - st.workCanvas.width * fit) / 2 + st.panX;
    const oy = (vp.height - st.workCanvas.height * fit) / 2 + st.panY;
    return { x: (vx - ox) / fit, y: (vy - oy) / fit };
  };

  vp.onmousedown = (e) => {
    const pt = clientToImage(e.clientX, e.clientY);
    if (st.tool === "wand") {
      st.magicWandAt(pt.x, pt.y);
      renderAll(true);
      return;
    }
    if (st.tool === "pan") {
      panStart = { cx: e.clientX, cy: e.clientY, px: st.panX, py: st.panY };
      return;
    }
    drawing = true;
    lastImgPt = pt;
    if (st.tool === "lassoKeep" || st.tool === "lassoErase") {
      activeLassoPoints = [pt];
    } else {
      st.paintStroke(pt.x, pt.y, pt.x, pt.y, st.tool);
      drawStudioViewport();
    }
  };

  vp.onmousemove = (e) => {
    if (panStart) {
      st.panX = panStart.px + (e.clientX - panStart.cx);
      st.panY = panStart.py + (e.clientY - panStart.cy);
      drawStudioViewport();
      return;
    }
    if (!drawing) return;
    const pt = clientToImage(e.clientX, e.clientY);
    if (st.tool === "lassoKeep" || st.tool === "lassoErase") {
      activeLassoPoints.push(pt);
      drawStudioViewport();
    } else {
      st.paintStroke(lastImgPt.x, lastImgPt.y, pt.x, pt.y, st.tool);
      lastImgPt = pt;
      drawStudioViewport();
    }
  };

  window.addEventListener(
    "mouseup",
    () => {
      if (panStart) panStart = null;
      if (!drawing) return;
      drawing = false;
      if (st.tool === "lassoKeep" || st.tool === "lassoErase") {
        st.applyLasso(activeLassoPoints, st.tool === "lassoKeep");
        activeLassoPoints = [];
      } else {
        st.finishStroke();
      }
      renderAll(true);
    },
    { once: true }
  );

  drawStudioViewport();
}

function drawStudioViewport() {
  const st = petState.studio;
  const vp = document.getElementById("studio-viewport");
  if (!st || !st.hasImage || !vp) return;
  const ctx = vp.getContext("2d");
  ctx.clearRect(0, 0, vp.width, vp.height);

  const fit = Math.min((vp.width - 24) / st.workCanvas.width, (vp.height - 24) / st.workCanvas.height) * st.zoom;
  const ox = (vp.width - st.workCanvas.width * fit) / 2 + st.panX;
  const oy = (vp.height - st.workCanvas.height * fit) / 2 + st.panY;

  ctx.save();
  ctx.translate(ox, oy);
  ctx.scale(fit, fit);

  if (st.tool === "restore" && st.showGhost) {
    ctx.globalAlpha = 0.28;
    ctx.drawImage(st.sourceCanvas, 0, 0);
    ctx.globalAlpha = 1.0;
  }
  ctx.drawImage(st.workCanvas, 0, 0);

  if (activeLassoPoints.length > 1) {
    ctx.strokeStyle = "#FF8A2B";
    ctx.lineWidth = 2 / fit;
    ctx.setLineDash([5 / fit, 4 / fit]);
    ctx.beginPath();
    ctx.moveTo(activeLassoPoints[0].x, activeLassoPoints[0].y);
    for (let i = 1; i < activeLassoPoints.length; i++) ctx.lineTo(activeLassoPoints[i].x, activeLassoPoints[i].y);
    ctx.stroke();
  }
  ctx.restore();
}

// ============================================================================
// 9. PET VFX WORKSHOP TAB (Live Preview Stage + Typing Sandbox + 7 Themes + 3 Ambient Switches)
// ============================================================================
let unregisterWorkshopStage = null;

export function renderVFXWorkshopTab(mainEl, renderAll) {
  if (unregisterWorkshopStage) {
    unregisterWorkshopStage();
    unregisterWorkshopStage = null;
  }

  const s = PlannerStore.settings;
  const curTheme = VFX_THEME_META.find((t) => t.id === (s.vfxTheme || "fire")) || VFX_THEME_META[0];
  const sensVal = Number(s.vfxSensitivity) || 1.0;
  const sensTag = sensVal < 0.85 ? "0.7" : sensVal > 1.18 ? "1.35" : "1.0";

  mainEl.innerHTML = `
    <div class="page-hdr">
      <div>
        <div style="display:flex;align-items:center;gap:10px;">
          <h1 class="page-title">🪄 ${esc(L("tab.vfx"))}</h1>
          <span class="pill" style="background:${curTheme.accent}22;color:${curTheme.accent};">${curTheme.badge} ${esc(L("vfx.theme." + curTheme.id))}</span>
        </div>
        <div class="page-sub">${esc(L("vfx.subtitle"))}</div>
      </div>
    </div>

    <!-- 1. Live Preview Stage + Sandbox -->
    <div class="card" style="margin-bottom:20px;display:grid;grid-template-columns:260px 1fr;gap:18px;align-items:center;">
      <div style="width:256px;height:228px;border-radius:16px;background:linear-gradient(135deg,#1b1e2b,#282b3d);position:relative;overflow:hidden;display:flex;align-items:center;justify-content:center;">
        <div style="position:absolute;top:10px;left:10px;right:10px;display:flex;justify-content:space-between;z-index:20;">
          <span style="font-size:11px;color:rgba(255,255,255,0.75);background:rgba(255,255,255,0.1);padding:2px 8px;border-radius:99px;">${esc(L("vfx.stageTitle"))}</span>
          <span id="vfx-tier-pill" style="font-size:11px;font-weight:700;color:#fff;background:rgba(255,255,255,0.18);padding:2px 8px;border-radius:99px;">${esc(L("vfx.tier." + PetVFX.tier))}</span>
        </div>

        <canvas id="ws-vfx-back" style="position:absolute;left:50%;top:50%;transform:translate(-50%,-50%);pointer-events:none;"></canvas>
        <div style="width:116px;height:116px;display:flex;align-items:center;justify-content:center;position:relative;z-index:5;">
          ${
            PlannerStore.petImageDataUrl
              ? `<img src="${PlannerStore.petImageDataUrl}" style="width:100%;height:100%;object-fit:contain;" />`
              : `<span style="font-size:82px;line-height:1;">${s.petEmoji || "🐱"}</span>`
          }
        </div>
        <canvas id="ws-vfx-front" style="position:absolute;left:50%;top:50%;transform:translate(-50%,-50%);pointer-events:none;z-index:10;"></canvas>

        <div style="position:absolute;bottom:10px;left:12px;right:12px;height:6px;border-radius:99px;background:rgba(255,255,255,0.14);overflow:hidden;">
          <div id="vfx-meter-bar" style="height:100%;width:${Math.max(4, Math.round(PetVFX.intensity * 100))}%;background:${curTheme.accent};transition:width 0.12s;"></div>
        </div>
      </div>

      <div style="display:flex;flex-direction:column;gap:14px;">
        <div style="display:grid;grid-template-columns:repeat(4,1fr);gap:10px;">
          <div class="card" style="background:rgba(255,138,43,0.1);padding:10px;">
            <div style="font-size:11px;color:#FF8A2B;font-weight:600;">⚡ ${esc(L("vfx.kpmLabel"))}</div>
            <div id="vfx-m-kpm" style="font-size:19px;font-weight:800;font-variant-numeric:tabular-nums;">${PetVFX.kpm} KPM</div>
          </div>
          <div class="card" style="background:rgba(34,211,238,0.1);padding:10px;">
            <div style="font-size:11px;color:#06B6D4;font-weight:600;">🔥 ${esc(L("vfx.comboLabel"))}</div>
            <div id="vfx-m-combo" style="font-size:19px;font-weight:800;font-variant-numeric:tabular-nums;">x${PetVFX.combo}</div>
          </div>
          <div class="card" style="background:rgba(59,130,246,0.1);padding:10px;">
            <div style="font-size:11px;color:#3B82F6;font-weight:600;">⌨️ ${esc(L("vfx.todayKeysLabel"))}</div>
            <div id="vfx-m-keys" style="font-size:19px;font-weight:800;font-variant-numeric:tabular-nums;">${PetVFX.todayKeystrokes}</div>
          </div>
          <div class="card" style="background:rgba(234,179,8,0.12);padding:10px;">
            <div style="font-size:11px;color:#D97706;font-weight:600;">✨ ${esc(L("vfx.todayMeritLabel"))}</div>
            <div id="vfx-m-merit" style="font-size:19px;font-weight:800;font-variant-numeric:tabular-nums;">${PetVFX.todayMerit}</div>
          </div>
        </div>

        <div style="display:flex;gap:10px;">
          <input id="vfx-sandbox" class="input" style="flex:1;padding:10px 12px;" placeholder="${esc(L("vfx.sandboxPlaceholder"))}" />
          <button id="vfx-sim-btn" class="btn btn-primary" style="background:${curTheme.id === "none" ? "#FF8A2B" : curTheme.accent};border-color:transparent;">
            🔥 ${esc(L("vfx.simBurstBtn"))}
          </button>
        </div>

        <div style="padding:9px 12px;border-radius:10px;background:rgba(16,185,129,0.1);font-size:12px;color:var(--muted);display:flex;align-items:center;gap:8px;">
          <span>🛡️</span>
          <span>${esc(L("vfx.permGranted"))}</span>
        </div>
      </div>
    </div>

    <!-- 2. 7 Switchable Typing VFX Cards -->
    <div style="margin-bottom:20px;">
      <div style="display:flex;align-items:center;justify-content:space-between;margin-bottom:10px;flex-wrap:wrap;gap:10px;">
        <strong style="font-size:15px;">✨ ${esc(L("vfx.typingSection"))}</strong>
        <div style="display:flex;align-items:center;gap:14px;">
          ${
            curTheme.id === "woodenFish"
              ? `<label class="switch" style="font-size:12.5px;">
                  <input type="checkbox" id="vfx-wood-snd" ${s.vfxWoodenFishSound ? "checked" : ""} />
                  <span>🔊 ${esc(L("vfx.woodSound"))}</span>
                 </label>`
              : ""
          }
          <div style="display:flex;align-items:center;gap:5px;font-size:12px;">
            <span style="color:var(--muted);">${esc(L("vfx.sensitivity"))}</span>
            ${[
              ["0.7", L("vfx.sens.easy")],
              ["1.0", L("vfx.sens.normal")],
              ["1.35", L("vfx.sens.hard")]
            ]
              .map(
                ([val, txt]) =>
                  `<button class="btn btn-sm ${sensTag === val ? "btn-primary" : ""}" data-vfx-sens="${val}">${esc(txt)}</button>`
              )
              .join("")}
          </div>
        </div>
      </div>

      <div style="display:grid;grid-template-columns:repeat(auto-fill, minmax(225px, 1fr));gap:12px;">
        ${VFX_THEME_META.map((item) => {
          const sel = (s.vfxTheme || "fire") === item.id;
          return `
            <div class="card" data-vfx-pick="${item.id}" style="cursor:pointer;border-width:${sel ? "2px" : "1px"};border-color:${sel ? item.accent : "var(--border)"};background:${sel ? item.accent + "14" : "var(--card)"};">
              <div style="display:flex;align-items:center;justify-content:space-between;margin-bottom:8px;">
                <div style="display:flex;align-items:center;gap:8px;">
                  <span style="font-size:24px;">${item.badge}</span>
                  <strong>${esc(L("vfx.theme." + item.id))}</strong>
                </div>
                <span style="color:${sel ? item.accent : "var(--muted)"};font-weight:700;">${sel ? "●" : "○"}</span>
              </div>
              <div style="font-size:12px;color:var(--muted);line-height:1.45;">${esc(L("vfx.desc." + item.id))}</div>
            </div>`;
        }).join("")}
      </div>
    </div>

    <!-- 3. 3 Ambient & Milestone Easter Eggs -->
    <div>
      <strong style="font-size:15px;display:block;margin-bottom:10px;">🌙 ${esc(L("vfx.ambientSection"))}</strong>
      <div style="display:flex;flex-direction:column;gap:10px;">
        ${renderAmbientRowHtml("🍄", L("vfx.mushroomTitle"), L("vfx.mushroomDesc"), "vfxMushroomIdle", s.vfxMushroomIdle !== false, "prev-mush")}
        ${renderAmbientRowHtml("🕯️", L("vfx.nightTitle"), L("vfx.nightDesc"), "vfxNightLamp", s.vfxNightLamp !== false, "prev-night")}
        ${renderAmbientRowHtml("🎊", L("vfx.confettiTitle"), L("vfx.confettiDesc"), "vfxConfetti", s.vfxConfetti !== false, "prev-conf")}
      </div>
    </div>
  `;

  // Mount live workshop VFX stage
  const wb = document.getElementById("ws-vfx-back");
  const wf = document.getElementById("ws-vfx-front");
  unregisterWorkshopStage = PetVFX.registerStage(wb, wf, 116);

  // Live metrics update without re-rendering DOM inputs
  const onVfxTick = () => {
    const kEl = document.getElementById("vfx-m-kpm");
    if (!kEl) {
      PetVFX.removeEventListener("update", onVfxTick);
      return;
    }
    kEl.textContent = `${PetVFX.kpm} KPM`;
    document.getElementById("vfx-m-combo").textContent = `x${PetVFX.combo}`;
    document.getElementById("vfx-m-keys").textContent = `${PetVFX.todayKeystrokes}`;
    document.getElementById("vfx-m-merit").textContent = `${PetVFX.todayMerit}`;
    document.getElementById("vfx-tier-pill").textContent = L("vfx.tier." + PetVFX.tier);
    document.getElementById("vfx-meter-bar").style.width = `${Math.max(4, Math.round(PetVFX.intensity * 100))}%`;
  };
  PetVFX.addEventListener("update", onVfxTick);

  document.getElementById("vfx-sim-btn").onclick = () => {
    PetVFX.simulateOverdriveBurst();
    window.petpalAPI.broadcastEvent("vfx-sim-overdrive", {});
  };

  document.getElementById("vfx-wood-snd")?.addEventListener("change", async (e) => {
    await PlannerStore.updateSettings({ vfxWoodenFishSound: e.target.checked });
  });

  mainEl.querySelectorAll("[data-vfx-sens]").forEach((b) => {
    b.onclick = async () => {
      await PlannerStore.updateSettings({ vfxSensitivity: Number(b.dataset.vfxSens) });
      renderAll(true);
    };
  });

  mainEl.querySelectorAll("[data-vfx-pick]").forEach((card) => {
    card.onclick = async () => {
      const id = card.dataset.vfxPick;
      await PlannerStore.updateSettings({ vfxTheme: id });
      renderAll(true);
      if (id !== "none") {
        for (let i = 0; i < 6; i++) {
          setTimeout(() => {
            PetVFX.recordKeystroke(false);
            window.petpalAPI.recordLocalKeystroke();
          }, i * 80);
        }
      }
    };
  });

  mainEl.querySelectorAll("[data-amb-key]").forEach((cb) => {
    cb.onchange = async () => {
      await PlannerStore.updateSettings({ [cb.dataset.ambKey]: cb.checked });
      renderAll(true);
    };
  });

  document.getElementById("prev-mush")?.addEventListener("click", () => {
    PetVFX.triggerMushroomPreview();
    window.petpalAPI.broadcastEvent("vfx-preview-mushroom", {});
  });
  document.getElementById("prev-night")?.addEventListener("click", () => {
    PetVFX.toggleNightLampPreview();
    window.petpalAPI.broadcastEvent("vfx-preview-night", {});
  });
  document.getElementById("prev-conf")?.addEventListener("click", () => {
    PetVFX.triggerConfetti();
    window.petpalAPI.broadcastEvent("vfx-preview-confetti", {});
  });
}

function renderAmbientRowHtml(emoji, title, desc, settingKey, isOn, btnId) {
  return `
    <div class="card" style="display:flex;align-items:center;justify-content:space-between;gap:12px;">
      <div style="display:flex;align-items:center;gap:12px;">
        <span style="font-size:24px;">${emoji}</span>
        <div>
          <div style="font-weight:700;">${esc(title)}</div>
          <div style="font-size:12px;color:var(--muted);">${esc(desc)}</div>
        </div>
      </div>
      <div style="display:flex;align-items:center;gap:10px;flex-shrink:0;">
        <button class="btn btn-sm" id="${btnId}" ${!isOn ? "disabled" : ""}>▶ ${esc(L("vfx.previewBtn"))}</button>
        <label class="switch">
          <input type="checkbox" data-amb-key="${settingKey}" ${isOn ? "checked" : ""} />
        </label>
      </div>
    </div>`;
}

// ============================================================================
// 10. SCREEN TIME TAB
// ============================================================================
export function renderScreenTimeTab(mainEl, renderAll) {
  const todayRec = PlannerStore.data.screenTime.days[Day.today] || { total: 0, breaks: 0, apps: {} };
  const limitSec = Math.max(1, Number(PlannerStore.settings.reminderMinutes) || 45) * 60;
  const untilSec = Math.max(0, limitSec - (PlannerStore.continuousSeconds % limitSec));
  const fmtDur = (sec) => {
    const h = Math.floor(sec / 3600);
    const m = Math.floor((sec % 3600) / 60);
    return h > 0 ? `${h}h ${m}m` : `${m}m`;
  };

  const last7 = Array.from({ length: 7 }, (_, i) => {
    const d = Day.addDays(Day.today, -(6 - i));
    return { day: d.slice(5), sec: PlannerStore.data.screenTime.days[d]?.total || 0 };
  });
  const max7 = Math.max(3600, ...last7.map((x) => x.sec));
  const apps = Object.entries(todayRec.apps || {}).sort((a, b) => b[1] - a[1]).slice(0, 10);
  const maxApp = Math.max(1, apps[0]?.[1] || 1);

  mainEl.innerHTML = `
    <div class="page-hdr">
      <h1 class="page-title">⌛ ${esc(L("tab.screenTime"))}</h1>
      <button class="btn btn-primary" id="st-break-btn">☕ ${esc(L("st.breakTaken"))}</button>
    </div>

    <div style="display:grid;grid-template-columns:repeat(4,1fr);gap:12px;margin-bottom:16px;">
      <div class="card"><div style="font-size:12px;color:#3B82F6;">🖥️ ${esc(L("st.today"))}</div><div style="font-size:22px;font-weight:800;margin-top:4px;">${fmtDur(todayRec.total)}</div></div>
      <div class="card"><div style="font-size:12px;color:#FF8A2B;">⏱️ ${esc(L("st.continuous"))}</div><div style="font-size:22px;font-weight:800;margin-top:4px;">${fmtDur(PlannerStore.continuousSeconds)}</div></div>
      <div class="card"><div style="font-size:12px;color:#10B981;">🚶 ${esc(L("st.untilReminder"))}</div><div style="font-size:22px;font-weight:800;margin-top:4px;">${fmtDur(untilSec)}</div></div>
      <div class="card"><div style="font-size:12px;color:#8B5CF6;">☕ ${esc(L("st.breaks"))}</div><div style="font-size:22px;font-weight:800;margin-top:4px;">${todayRec.breaks}</div></div>
    </div>

    <div class="card" style="margin-bottom:16px;">
      <div class="card-title"><span>📊 ${esc(L("st.last7"))}</span></div>
      <div style="display:flex;align-items:flex-end;gap:14px;height:160px;padding:12px 8px 0;">
        ${last7
          .map((item, idx) => {
            const hPct = Math.max(4, Math.round((item.sec / max7) * 100));
            const isTd = idx === 6;
            return `
              <div style="flex:1;display:flex;flex-direction:column;align-items:center;gap:6px;height:100%;justify-content:flex-end;">
                <span style="font-size:11px;color:var(--muted);">${fmtDur(item.sec)}</span>
                <div style="width:100%;max-width:44px;height:${hPct}%;background:${isTd ? "#FF8A2B" : "#3B82F699"};border-radius:6px 6px 2px 2px;"></div>
                <span style="font-size:11.5px;font-weight:600;">${item.day}</span>
              </div>`;
          })
          .join("")}
      </div>
    </div>

    <div class="card">
      <div class="card-title"><span>🏆 ${esc(L("st.appRanking"))}</span></div>
      ${
        apps.length
          ? apps
              .map(
                ([name, sec]) => `
                <div style="display:flex;align-items:center;gap:10px;padding:5px 0;">
                  <span style="width:140px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;font-weight:600;">${esc(name)}</span>
                  <div style="flex:1;height:11px;border-radius:99px;background:var(--card-alt);overflow:hidden;">
                    <div style="height:100%;width:${Math.max(3, Math.round((sec / maxApp) * 100))}%;background:#3B82F6;border-radius:99px;"></div>
                  </div>
                  <span style="width:74px;text-align:right;color:var(--muted);font-variant-numeric:tabular-nums;">${fmtDur(sec)}</span>
                </div>`
              )
              .join("")
          : `<div style="color:var(--muted);">${esc(L("st.noData"))}</div>`
      }
    </div>
  `;

  document.getElementById("st-break-btn").onclick = () => {
    PlannerStore.markBreakTaken();
    renderAll(true);
  };
}

// ============================================================================
// 11. SETTINGS TAB (4 Languages, Break Reminder, Behavior, QuickCapture Hotkey, .ics Calendar, API Keys)
// ============================================================================
export async function renderSettingsTab(mainEl, renderAll) {
  const s = PlannerStore.settings;
  const keys = await window.petpalAPI.getKeys();

  mainEl.innerHTML = `
    <div class="page-hdr">
      <h1 class="page-title">⚙️ ${esc(L("tab.settings"))}</h1>
    </div>

    <div style="display:flex;flex-direction:column;gap:14px;max-width:860px;">
      <!-- Language -->
      <div class="card">
        <div class="card-title"><span>🌏 ${esc(L("set.language"))}</span></div>
        <select id="set-lang" class="select">
          <option value="system" ${s.appLanguage === "system" ? "selected" : ""}>跟随系统 (System)</option>
          <option value="zh-Hans" ${s.appLanguage === "zh-Hans" ? "selected" : ""}>简体中文</option>
          <option value="zh-Hant" ${s.appLanguage === "zh-Hant" ? "selected" : ""}>繁體中文</option>
          <option value="en" ${s.appLanguage === "en" ? "selected" : ""}>English</option>
          <option value="ja" ${s.appLanguage === "ja" ? "selected" : ""}>日本語</option>
        </select>
      </div>

      <!-- Break Reminder -->
      <div class="card">
        <div class="card-title"><span>⏰ ${esc(L("set.reminder"))}</span></div>
        <div style="display:flex;align-items:center;gap:8px;flex-wrap:wrap;margin-bottom:10px;">
          <span>${esc(L("set.reminderPrefix"))}</span>
          <input id="set-rem-min" type="number" min="1" max="180" value="${s.reminderMinutes || 45}" class="input" style="width:74px;" />
          <span>${esc(L("set.reminderSuffix"))}</span>
          ${[15, 25, 30, 45, 60, 90]
            .map((m) => `<button class="btn btn-sm ${Number(s.reminderMinutes) === m ? "btn-primary" : ""}" data-rem-p="${m}">${m}m</button>`)
            .join("")}
        </div>
        <label class="switch">
          <input type="checkbox" id="set-notify" ${s.notifyEnabled !== false ? "checked" : ""} />
          <span>${esc(L("set.notify"))}</span>
        </label>
      </div>

      <!-- Desktop Pet Behavior -->
      <div class="card" style="display:flex;flex-direction:column;gap:8px;">
        <div class="card-title"><span>🐾 ${esc(L("set.behavior"))}</span></div>
        <label class="switch"><input type="checkbox" id="set-walk" ${s.walkEnabled !== false ? "checked" : ""} /><span>${esc(L("ctx.walk"))}</span></label>
        <label class="switch"><input type="checkbox" id="set-chat" ${s.chatterEnabled !== false ? "checked" : ""} /><span>${esc(L("set.chatter"))}</span></label>
        <label class="switch"><input type="checkbox" id="set-full" ${s.autoHideFullscreenVideo !== false ? "checked" : ""} /><span>${esc(L("set.hideFullscreen"))}</span></label>
      </div>

      <!-- Quick Capture Hotkey & Calendar Sync -->
      <div class="card" style="display:flex;flex-direction:column;gap:10px;">
        <div class="card-title"><span>⚡ ${esc(L("set.tools"))}</span></div>
        <div style="display:flex;align-items:center;gap:10px;flex-wrap:wrap;">
          <span>${esc(L("set.qcShortcut"))}：</span>
          <select id="set-qc-sc" class="select">
            <option value="Alt+Space" ${s.quickCaptureShortcut === "Alt+Space" ? "selected" : ""}>Alt + Space</option>
            <option value="Ctrl+Shift+Space" ${s.quickCaptureShortcut === "Ctrl+Shift+Space" ? "selected" : ""}>Ctrl + Shift + Space</option>
            <option value="Ctrl+Shift+M" ${s.quickCaptureShortcut === "Ctrl+Shift+M" ? "selected" : ""}>Ctrl + Shift + M</option>
            <option value="off" ${s.quickCaptureShortcut === "off" ? "selected" : ""}>关闭 (Off)</option>
          </select>
          <button class="btn btn-sm" id="set-qc-open">⚡ ${esc(L("set.qcOpenNow"))}</button>
        </div>

        <label class="switch">
          <input type="checkbox" id="set-cal-on" ${s.sysCalendarEnabled ? "checked" : ""} />
          <span>📅 同步日历日程到今日时间轴与钟表视图（支持导入 Outlook / Apple / Google 日历 .ics 或订阅链接）</span>
        </label>
        <div style="display:flex;gap:8px;align-items:center;">
          <input id="set-cal-url" class="input" style="flex:1;" value="${esc(s.sysCalendarIcsUrl || "")}" placeholder="可选：粘贴 iCal / Outlook 日历 .ics 订阅 URL…" />
          <button class="btn btn-sm" id="set-cal-file">📂 导入本地 .ics 文件</button>
        </div>
      </div>

      <!-- AI Providers & API Keys -->
      <div class="card" style="display:flex;flex-direction:column;gap:12px;">
        <div class="card-title"><span>🤖 ${esc(L("set.ai"))}</span></div>
        <div style="display:grid;grid-template-columns:1fr 1fr;gap:10px;">
          <label>AI 生图默认服务商：
            <select id="set-img-prov" class="select" style="width:100%;margin-top:4px;">
              <option value="zhipu" ${s.aiImageProvider === "zhipu" ? "selected" : ""}>智谱 CogView (cogview-3-flash 免费)</option>
              <option value="siliconflow" ${s.aiImageProvider === "siliconflow" ? "selected" : ""}>硅基流动 Kolors (免费额度)</option>
              <option value="openai" ${s.aiImageProvider === "openai" ? "selected" : ""}>OpenAI DALL·E</option>
              <option value="gemini" ${s.aiImageProvider === "gemini" ? "selected" : ""}>Google Gemini Imagen</option>
            </select>
          </label>
          <label>${esc(L("set.ai.chatDefault"))}：
            <select id="set-chat-prov" class="select" style="width:100%;margin-top:4px;">
              <option value="zhipu" ${s.aiChatProvider === "zhipu" ? "selected" : ""}>智谱 GLM (glm-4-flash 免费)</option>
              <option value="siliconflow" ${s.aiChatProvider === "siliconflow" ? "selected" : ""}>硅基流动 (Qwen2.5-7B 免费)</option>
              <option value="openai" ${s.aiChatProvider === "openai" ? "selected" : ""}>OpenAI</option>
              <option value="gemini" ${s.aiChatProvider === "gemini" ? "selected" : ""}>Google Gemini</option>
            </select>
          </label>
        </div>

        ${[
          ["zhipu", "智谱 GLM / CogView", "zhipuImageModel", "zhipuChatModel"],
          ["siliconflow", "硅基流动 SiliconFlow", "siliconImageModel", "siliconChatModel"],
          ["openai", "OpenAI", "openAIImageModel", "openAIChatModel"],
          ["gemini", "Google Gemini", "geminiImageModel", "geminiChatModel"]
        ]
          .map(
            ([pid, label, imgKey, chatKey]) => `
            <div style="padding-top:10px;border-top:1px solid var(--border);display:flex;flex-direction:column;gap:6px;">
              <div style="display:flex;justify-content:space-between;align-items:center;">
                <strong>${label} ${keys[pid] ? "✅" : ""}</strong>
                <button class="btn-ghost" data-open-portal="${AI_PORTAL_URLS[pid]}" style="color:var(--accent);font-weight:600;">↗ ${esc(L("set.ai.getKey"))}</button>
              </div>
              <div style="display:grid;grid-template-columns:1.4fr 1fr 1fr;gap:8px;">
                <input type="password" class="input" data-api-key="${pid}" value="${esc(keys[pid] || "")}" placeholder="粘贴 ${label} API Key…" />
                <input class="input" data-model-key="${imgKey}" value="${esc(s[imgKey] || "")}" placeholder="生图模型" />
                <input class="input" data-model-key="${chatKey}" value="${esc(s[chatKey] || "")}" placeholder="对话模型" />
              </div>
            </div>`
          )
          .join("")}
      </div>
    </div>
  `;

  document.getElementById("set-lang").onchange = async (e) => {
    await PlannerStore.updateSettings({ appLanguage: e.target.value });
    window.petpalAPI.broadcastEvent("pet-say", { text: L("lang.changed"), seconds: 3 });
    renderAll(true);
  };
  document.getElementById("set-rem-min").onchange = (e) => {
    PlannerStore.updateSettings({ reminderMinutes: Math.max(1, Math.min(180, Number(e.target.value) || 45)) });
  };
  mainEl.querySelectorAll("[data-rem-p]").forEach((b) => {
    b.onclick = async () => {
      await PlannerStore.updateSettings({ reminderMinutes: Number(b.dataset.remP) });
      renderAll(true);
    };
  });
  document.getElementById("set-notify").onchange = (e) => PlannerStore.updateSettings({ notifyEnabled: e.target.checked });
  document.getElementById("set-walk").onchange = (e) => PlannerStore.updateSettings({ walkEnabled: e.target.checked });
  document.getElementById("set-chat").onchange = (e) => PlannerStore.updateSettings({ chatterEnabled: e.target.checked });
  document.getElementById("set-full").onchange = (e) => PlannerStore.updateSettings({ autoHideFullscreenVideo: e.target.checked });
  document.getElementById("set-qc-sc").onchange = (e) => PlannerStore.updateSettings({ quickCaptureShortcut: e.target.value });
  document.getElementById("set-qc-open").onclick = () => window.petpalAPI.openQuickCapture();

  document.getElementById("set-cal-on").onchange = (e) => PlannerStore.updateSettings({ sysCalendarEnabled: e.target.checked });
  document.getElementById("set-cal-url").onchange = (e) => PlannerStore.updateSettings({ sysCalendarIcsUrl: e.target.value.trim() });
  document.getElementById("set-cal-file").onclick = async () => {
    const content = await window.petpalAPI.pickIcsFile();
    if (content) {
      await PlannerStore.updateSettings({ sysCalendarEnabled: true, sysCalendarIcsContent: content });
      alert("已成功导入 .ics 日历文件！");
    }
  };

  document.getElementById("set-img-prov").onchange = (e) => PlannerStore.updateSettings({ aiImageProvider: e.target.value });
  document.getElementById("set-chat-prov").onchange = (e) => PlannerStore.updateSettings({ aiChatProvider: e.target.value });

  mainEl.querySelectorAll("[data-api-key]").forEach((inp) => {
    inp.onchange = async () => {
      await window.petpalAPI.setKey(inp.dataset.apiKey, inp.value.trim());
      renderAll(true);
    };
  });
  mainEl.querySelectorAll("[data-model-key]").forEach((inp) => {
    inp.onchange = () => PlannerStore.updateSettings({ [inp.dataset.modelKey]: inp.value.trim() });
  });
  mainEl.querySelectorAll("[data-open-portal]").forEach((b) => {
    b.onclick = () => window.petpalAPI.openExternalUrl(b.dataset.openPortal);
  });
}
