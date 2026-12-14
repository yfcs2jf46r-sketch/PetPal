// Legacy mobile WebView Canvas polyfills
if (typeof CanvasRenderingContext2D !== "undefined") {
  if (!CanvasRenderingContext2D.prototype.roundRect) {
    CanvasRenderingContext2D.prototype.roundRect = function (x, y, w, h, r) {
      const rad = Math.min(typeof r === "number" ? r : 4, Math.abs(w) / 2, Math.abs(h) / 2);
      this.moveTo(x + rad, y);
      this.arcTo(x + w, y, x + w, y + h, rad);
      this.arcTo(x + w, y + h, x, y + h, rad);
      this.arcTo(x, y + h, x, y, rad);
      this.arcTo(x, y, x + w, y, rad);
      this.closePath();
    };
  }
  if (!CanvasRenderingContext2D.prototype.createConicGradient) {
    CanvasRenderingContext2D.prototype.createConicGradient = function (_ang, cx, cy) {
      return this.createLinearGradient(cx - 60, cy - 60, cx + 60, cy + 60);
    };
  }
}

// PetPal Dual-Layer 60fps Procedural VFX Engine (Contour-Hugging Fire, Glazed Cyber Wooden Fish, and 7 Themes)
import { L } from "./i18n.js";
import { Day } from "./store.js";

export const VFX_THEME_META = [
  { id: "fire", badge: "🔥", accent: "#FF7A1A" },
  { id: "woodenFish", badge: "🪵", accent: "#E5AC44" },
  { id: "lightning", badge: "⚡", accent: "#22D3EE" },
  { id: "hardWork", badge: "💦", accent: "#3B82F6" },
  { id: "music", badge: "🎹", accent: "#A855F7" },
  { id: "sakura", badge: "🌸", accent: "#F472B6" },
  { id: "alchemy", badge: "🫧", accent: "#14B8A6" },
  { id: "none", badge: "⏸️", accent: "#8E8E93" }
];

const BIN_COUNT = 72;

// Synthesize a warm natural woodblock ("wooden fish") knock via WebAudio API
let audioCtx = null;
function playWoodblockKnock() {
  try {
    if (!audioCtx) audioCtx = new (window.AudioContext || window.webkitAudioContext)();
    if (audioCtx.state === "suspended") audioCtx.resume();
    const now = audioCtx.currentTime;
    const osc = audioCtx.createOscillator();
    const gain = audioCtx.createGain();
    osc.type = "sine";
    osc.frequency.setValueAtTime(760, now);
    osc.frequency.exponentialRampToValueAtTime(510, now + 0.065);
    gain.gain.setValueAtTime(0.22, now);
    gain.gain.exponentialRampToValueAtTime(0.001, now + 0.095);
    osc.connect(gain);
    gain.connect(audioCtx.destination);
    osc.start(now);
    osc.stop(now + 0.1);
  } catch (_e) {}
}

// Extract 56x56 silhouette edge points & 72-angle polar contour from custom pet PNG or emoji
export async function extractPetSilhouette(petImageDataUrl, presetEmoji = "🐱") {
  const grid = 56;
  const c = document.createElement("canvas");
  c.width = grid;
  c.height = grid;
  const ctx = c.getContext("2d", { willReadFrequently: true });
  ctx.clearRect(0, 0, grid, grid);

  if (petImageDataUrl) {
    try {
      const img = await new Promise((res, rej) => {
        const i = new Image();
        i.onload = () => res(i);
        i.onerror = rej;
        i.src = petImageDataUrl;
      });
      const scale = Math.min(grid / img.width, grid / img.height);
      const dw = img.width * scale;
      const dh = img.height * scale;
      ctx.drawImage(img, (grid - dw) / 2, (grid - dh) / 2, dw, dh);
    } catch (_e) {
      drawEmojiToGrid(ctx, presetEmoji, grid);
    }
  } else {
    drawEmojiToGrid(ctx, presetEmoji, grid);
  }

  const pixels = ctx.getImageData(0, 0, grid, grid).data;
  const isSolid = (x, y) => x >= 0 && x < grid && y >= 0 && y < grid && pixels[(y * grid + x) * 4 + 3] > 36;

  let sumX = 0, sumY = 0, solidCount = 0;
  let minPy = 0.4, maxPy = -0.4;
  const rawEdges = [];

  for (let y = 0; y < grid; y++) {
    for (let x = 0; x < grid; x++) {
      if (!isSolid(x, y)) continue;
      const px = (x + 0.5) / grid - 0.5;
      const py = (y + 0.5) / grid - 0.5;
      sumX += px;
      sumY += py;
      solidCount++;

      if (!isSolid(x - 1, y) || !isSolid(x + 1, y) || !isSolid(x, y - 1) || !isSolid(x, y + 1)) {
        let gx = 0, gy = 0;
        for (let dy = -1; dy <= 1; dy++) {
          for (let dx = -1; dx <= 1; dx++) {
            if ((dx || dy) && !isSolid(x + dx, y + dy)) {
              gx += dx;
              gy += dy;
            }
          }
        }
        const len = Math.max(0.001, Math.hypot(gx, gy));
        rawEdges.push({ px, py, nx: gx / len, ny: gy / len });
        if (py < minPy) minPy = py;
        if (py > maxPy) maxPy = py;
      }
    }
  }

  if (solidCount < 16 || rawEdges.length < 12) {
    return fallbackSilhouette();
  }

  const cx = sumX / solidCount;
  const cy = sumY / solidCount;
  const spanY = Math.max(0.15, maxPy - minPy);
  const maxR = new Float32Array(BIN_COUNT);
  const rimPoints = [];

  for (const e of rawEdges) {
    const heightFrac = Math.min(1, Math.max(0, (maxPy - e.py) / spanY));
    rimPoints.push({ x: e.px, y: e.py, nx: e.nx, ny: e.ny, heightFrac });
    let ang = Math.atan2(e.py - cy, e.px - cx);
    if (ang < 0) ang += Math.PI * 2;
    const bin = Math.floor((ang / (Math.PI * 2)) * BIN_COUNT) % BIN_COUNT;
    const dist = Math.hypot(e.px - cx, e.py - cy);
    if (dist > maxR[bin]) maxR[bin] = dist;
  }

  let validSum = 0, validCnt = 0;
  for (let i = 0; i < BIN_COUNT; i++) {
    if (maxR[i] > 0.01) { validSum += maxR[i]; validCnt++; }
  }
  const avgR = Math.max(0.24, validCnt ? validSum / validCnt : 0.32);

  for (let i = 0; i < BIN_COUNT; i++) {
    if (maxR[i] < 0.03) {
      let found = avgR;
      for (let s = 1; s <= 8; s++) {
        const prev = maxR[(i - s + BIN_COUNT) % BIN_COUNT];
        const next = maxR[(i + s) % BIN_COUNT];
        if (prev > 0.03 && next > 0.03) { found = (prev + next) * 0.5; break; }
        if (prev > 0.03) { found = prev; break; }
        if (next > 0.03) { found = next; break; }
      }
      maxR[i] = found;
    }
  }

  let smoothed = Float32Array.from(maxR);
  for (let pass = 0; pass < 2; pass++) {
    const nxt = new Float32Array(BIN_COUNT);
    for (let i = 0; i < BIN_COUNT; i++) {
      nxt[i] =
        smoothed[(i - 1 + BIN_COUNT) % BIN_COUNT] * 0.22 +
        smoothed[i] * 0.56 +
        smoothed[(i + 1) % BIN_COUNT] * 0.22;
    }
    smoothed = nxt;
  }

  return { centroid: { x: cx, y: cy }, polarRadii: smoothed, rimPoints };
}

function drawEmojiToGrid(ctx, emoji, grid) {
  ctx.font = `${Math.round(grid * 0.72)}px "Segoe UI Emoji", "Apple Color Emoji", sans-serif`;
  ctx.textAlign = "center";
  ctx.textBaseline = "middle";
  ctx.fillText(emoji || "🐱", grid / 2, grid / 2 + 2);
}

function fallbackSilhouette() {
  const polarRadii = new Float32Array(BIN_COUNT);
  const rimPoints = [];
  for (let i = 0; i < BIN_COUNT; i++) {
    const a = (i / BIN_COUNT) * Math.PI * 2;
    const r = 0.34 + 0.03 * Math.cos(a * 2);
    polarRadii[i] = r;
    rimPoints.push({
      x: Math.cos(a) * r,
      y: Math.sin(a) * r,
      nx: Math.cos(a),
      ny: Math.sin(a),
      heightFrac: 0.5 - 0.5 * Math.sin(a)
    });
  }
  return { centroid: { x: 0, y: 0 }, polarRadii, rimPoints };
}

function contourPointAtBin(contour, idx, facingLeft, extraRadius = 0) {
  const k = ((idx % BIN_COUNT) + BIN_COUNT) % BIN_COUNT;
  const angle = (k / BIN_COUNT) * Math.PI * 2;
  const r = contour.polarRadii[k] + extraRadius;
  const rx = contour.centroid.x + Math.cos(angle) * r;
  const ry = contour.centroid.y + Math.sin(angle) * r;
  return { x: facingLeft ? -rx : rx, y: ry };
}

function randomRimPoint(contour, maxHeightFrac, facingLeft) {
  const pool = contour.rimPoints.filter((p) => p.heightFrac <= maxHeightFrac);
  const arr = pool.length ? pool : contour.rimPoints;
  const chosen = arr[Math.floor(Math.random() * arr.length)] || { x: 0, y: 0.3, nx: 0, ny: 1, heightFrac: 0 };
  if (facingLeft) {
    return { x: -chosen.x, y: chosen.y, nx: -chosen.nx, ny: chosen.ny, heightFrac: chosen.heightFrac };
  }
  return chosen;
}

// MARK: - PetVFXController (manages state, physics particles, and renders into any pair of back/front canvases)

export class PetVFXController extends EventTarget {
  constructor() {
    super();
    this.theme = "fire";
    this.sensitivity = 1.0;
    this.woodenFishSound = false;
    this.mushroomIdleEnabled = true;
    this.nightLampEnabled = true;
    this.confettiEnabled = true;

    this.kpm = 0;
    this.intensity = 0;
    this.tier = 0;
    this.combo = 0;
    this.todayKeystrokes = 0;
    this.todayMerit = 0;
    this.meritDay = Day.today;

    this.lastStrikeAt = 0;
    this.lastInputTime = performance.now() / 1000;
    this.strikeToggle = false;
    this.hasIdleMushroom = false;
    this.previewNightLamp = false;
    this._nightPreviewTimer = null;

    this.recentTimestamps = [];
    this.sparks = [];
    this.wisps = [];
    this.petals = [];
    this.bubbles = [];
    this.bursts = [];
    this.confettiPieces = [];
    this.confettiBornAt = 0;
    this.confettiActive = false;

    this._sparkCarry = 0;
    this._wispCarry = 0;
    this._petalCarry = 0;
    this._bubbleCarry = 0;

    this.contour = fallbackSilhouette();
    this.facingLeft = false;
    this.stages = []; // [{ backCanvas, frontCanvas, petSize }]
    this._rafId = null;
    this._lastFrameSec = 0;
    this._simInterval = null;

    setInterval(() => this._tickDecay(), 120);
  }

  applySettings(s) {
    if (!s) return;
    this.theme = s.vfxTheme || "fire";
    this.sensitivity = Number(s.vfxSensitivity) || 1.0;
    this.woodenFishSound = Boolean(s.vfxWoodenFishSound);
    this.mushroomIdleEnabled = s.vfxMushroomIdle !== false;
    if (!this.mushroomIdleEnabled) this.hasIdleMushroom = false;

    this.nightLampEnabled = s.vfxNightLamp !== false;
    if (!this.nightLampEnabled) this.previewNightLamp = false;

    this.confettiEnabled = s.vfxConfetti !== false;
    if (!this.confettiEnabled) {
      this.confettiActive = false;
      this.confettiPieces = [];
    }

    const today = Day.today;
    if (s.vfxMeritDay === today) {
      this.todayMerit = Number(s.vfxTodayMerit) || 0;
      this.todayKeystrokes = Number(s.vfxTodayKeys) || 0;
      this.meritDay = today;
    } else {
      this.meritDay = today;
      this.todayMerit = 0;
      this.todayKeystrokes = 0;
    }
    this._ensureLoop();
    this._emitUpdate();
  }

  async updateContour(petImageDataUrl, presetEmoji) {
    this.contour = await extractPetSilhouette(petImageDataUrl, presetEmoji);
  }

  registerStage(backCanvas, frontCanvas, petSize) {
    const entry = { backCanvas, frontCanvas, petSize };
    this.stages.push(entry);
    this._resizeStage(entry);
    this._ensureLoop();
    return () => {
      this.stages = this.stages.filter((x) => x !== entry);
    };
  }

  updateStagePetSize(backCanvas, petSize) {
    const st = this.stages.find((x) => x.backCanvas === backCanvas);
    if (st && st.petSize !== petSize) {
      st.petSize = petSize;
      this._resizeStage(st);
    }
  }

  _resizeStage(st) {
    const dpr = window.devicePixelRatio || 1;
    const logical = Math.round(st.petSize * 1.95);
    for (const cv of [st.backCanvas, st.frontCanvas]) {
      if (!cv) continue;
      cv.width = Math.round(logical * dpr);
      cv.height = Math.round(logical * dpr);
      cv.style.width = `${logical}px`;
      cv.style.height = `${logical}px`;
    }
  }

  get shouldShowNightLamp() {
    if (!this.nightLampEnabled) return false;
    if (this.previewNightLamp) return true;
    const h = new Date().getHours();
    return h >= 23 || h < 5;
  }

  get needsLoop() {
    const now = performance.now() / 1000;
    return (
      this.intensity > 0.008 ||
      now - this.lastStrikeAt < 3.6 ||
      this.sparks.length > 0 ||
      this.wisps.length > 0 ||
      this.petals.length > 0 ||
      this.bubbles.length > 0 ||
      this.bursts.length > 0 ||
      this.confettiActive ||
      this.shouldShowNightLamp ||
      this.hasIdleMushroom
    );
  }

  recordKeystroke(persistCounters = false) {
    const now = performance.now() / 1000;

    if (this.hasIdleMushroom) {
      this.hasIdleMushroom = false;
      this._spawnBurst({ text: "🍄💨", color: "#FF8A2B", startX: 0, startY: -55, driftX: 48, riseY: -70, scale: 1.25, lifetime: 1.0 });
    }

    if (now - this.lastInputTime > 2.4) this.combo = 1;
    else this.combo += 1;

    this.lastInputTime = now;
    this.lastStrikeAt = now;
    this.strikeToggle = !this.strikeToggle;

    const today = Day.today;
    if (this.meritDay !== today) {
      this.meritDay = today;
      this.todayKeystrokes = 0;
      this.todayMerit = 0;
    }
    this.todayKeystrokes += 1;

    this.recentTimestamps.push(now);
    this.recentTimestamps = this.recentTimestamps.filter((t) => now - t <= 3.2);
    this._updateSpeedMetrics(now);

    if (this.theme !== "none") {
      this._emitKeystrokeParticles(now);
    }

    if (persistCounters && this.todayKeystrokes % 5 === 0) {
      window.petpalAPI.saveSettings({
        vfxMeritDay: this.meritDay,
        vfxTodayKeys: this.todayKeystrokes,
        vfxTodayMerit: this.todayMerit
      });
    }

    this._ensureLoop();
    this._emitUpdate();
  }

  _updateSpeedMetrics(now) {
    const valid = this.recentTimestamps.filter((t) => now - t <= 3.0);
    const rawKPM = Math.round((valid.length / 3.0) * 60);
    this.kpm = rawKPM;
    const fullScale = Math.max(80, 225 * this.sensitivity);
    const target = Math.min(1, rawKPM / fullScale);
    this.intensity = this.intensity * 0.3 + target * 0.7;

    if (rawKPM === 0 || this.intensity < 0.03) this.tier = 0;
    else if (this.intensity < 0.36) this.tier = 1;
    else if (this.intensity < 0.74) this.tier = 2;
    else this.tier = 3;
  }

  _emitKeystrokeParticles(now) {
    const p = this.intensity;
    if (this.theme === "fire") {
      const reachH = Math.min(1, 0.35 + p * 0.8);
      const sparkBurst = p < 0.36 ? 4 : p < 0.72 ? 6 : 9;
      for (let i = 0; i < sparkBurst; i++) this._spawnFireSpark(Math.max(0.16, p), reachH, true);
      const wispBurst = p < 0.26 ? 1 : p < 0.68 ? 2 : 4;
      for (let i = 0; i < wispBurst; i++) this._spawnFireWisp(Math.max(0.15, p), reachH);
    } else if (this.theme === "woodenFish") {
      const isCrit = this.tier === 3 && this.combo % 20 === 0;
      this.todayMerit += isCrit ? 99 : 1;
      if (this.woodenFishSound) playWoodblockKnock();
      this._spawnBurst({
        text: isCrit ? L("vfx.meritCrit") : L("vfx.meritPlus1"),
        style: "gildedWeibei",
        color: "#E5AC44",
        startX: 46 + (Math.random() * 20 - 10),
        startY: -10,
        driftX: Math.random() * 24 - 10,
        riseY: isCrit ? -86 : -58,
        scale: isCrit ? 1.24 : 1.0,
        lifetime: isCrit ? 1.35 : 0.98
      });
    } else if (this.theme === "music") {
      const notes = ["♪", "♫", "♬", "♩"];
      const cols = ["#FF73C7", "#AD73FF", "#40E0FF", "#FFC740"];
      this._spawnBurst({
        text: notes[this.combo % notes.length],
        color: cols[this.combo % cols.length],
        startX: Math.random() * 68 - 34,
        startY: -18,
        driftX: Math.random() * 76 - 38,
        riseY: -50 - Math.random() * 38,
        scale: this.tier === 3 ? 1.22 : 0.96,
        lifetime: 1.05
      });
    } else if (this.theme === "hardWork") {
      if (this.tier >= 2 && this.combo % 3 === 0) {
        const steam = this.tier === 3 && this.combo % 6 === 0;
        this._spawnBurst({
          text: steam ? "💨" : "💧",
          color: "#22D3EE",
          startX: Math.random() * 72 - 36,
          startY: -26,
          driftX: Math.random() * 68 - 34,
          riseY: steam ? -70 : -34,
          scale: this.tier === 3 ? 1.02 : 0.84,
          lifetime: 0.75
        });
      }
    } else if (this.theme === "sakura") {
      const cnt = p > 0.65 ? 3 : 2;
      for (let i = 0; i < cnt; i++) this._spawnSakuraPetal(Math.max(0.2, p));
    } else if (this.theme === "alchemy") {
      const cnt = p > 0.65 ? 3 : 1;
      for (let i = 0; i < cnt; i++) this._spawnBubble(Math.max(0.2, p));
    }
  }

  _spawnBurst({ text, color, style = "standard", startX, startY, driftX, riseY, scale, lifetime }) {
    this.bursts.push({
      text,
      color,
      style,
      startX,
      startY,
      driftX,
      riseY,
      scale,
      bornAt: performance.now() / 1000,
      lifetime
    });
    if (this.bursts.length > 26) this.bursts.shift();
  }

  simulateOverdriveBurst() {
    if (this._simInterval) clearInterval(this._simInterval);
    if (this.theme === "none") this.theme = "fire";
    let ticks = 0;
    this._simInterval = setInterval(() => {
      this.recordKeystroke(false);
      ticks++;
      if (ticks >= 34) {
        clearInterval(this._simInterval);
        this._simInterval = null;
      }
    }, 80);
  }

  triggerMushroomPreview() {
    if (!this.mushroomIdleEnabled) return;
    if (this.hasIdleMushroom) this.recordKeystroke(false);
    else {
      this.hasIdleMushroom = true;
      this._ensureLoop();
      this._emitUpdate();
    }
  }

  toggleNightLampPreview() {
    if (!this.nightLampEnabled) {
      this.previewNightLamp = false;
      return;
    }
    if (this._nightPreviewTimer) clearTimeout(this._nightPreviewTimer);
    this.previewNightLamp = !this.previewNightLamp;
    if (this.previewNightLamp) {
      this._nightPreviewTimer = setTimeout(() => {
        this.previewNightLamp = false;
        this._emitUpdate();
      }, 8000);
    }
    this._ensureLoop();
    this._emitUpdate();
  }

  triggerConfetti() {
    if (!this.confettiEnabled) return;
    const palette = ["#EF4444", "#F97316", "#FACC15", "#22C55E", "#06B6D4", "#3B82F6", "#A855F7", "#EC4899"];
    this.confettiPieces = Array.from({ length: 46 }, (_, i) => ({
      color: palette[i % palette.length],
      startX: Math.random() * 70 - 35,
      vx: Math.random() * 260 - 130,
      vy: -85 - Math.random() * 115,
      spin: Math.random() * 16 - 8,
      w: 5 + Math.random() * 4,
      h: 8 + Math.random() * 5
    }));
    this.confettiBornAt = performance.now() / 1000;
    this.confettiActive = true;
    this._ensureLoop();
    this._emitUpdate();
  }

  _tickDecay() {
    const now = performance.now() / 1000;
    this.bursts = this.bursts.filter((b) => now - b.bornAt < b.lifetime);
    if (this.confettiActive && now - this.confettiBornAt > 2.7) {
      this.confettiActive = false;
      this.confettiPieces = [];
    }

    let changed = false;
    if (this.recentTimestamps.length > 0 || this.intensity > 0.008) {
      this.recentTimestamps = this.recentTimestamps.filter((t) => now - t <= 3.2);
      if (!this.recentTimestamps.length) {
        this.intensity *= 0.83;
        if (this.intensity < 0.015) {
          this.intensity = 0;
          this.kpm = 0;
          this.tier = 0;
          if (now - this.lastInputTime > 2.5) this.combo = 0;
        }
      } else {
        this._updateSpeedMetrics(now);
      }
      changed = true;
    }

    if (this.mushroomIdleEnabled && !this.hasIdleMushroom && now - this.lastInputTime >= 300) {
      this.hasIdleMushroom = true;
      this._ensureLoop();
      changed = true;
    }

    if (changed) this._emitUpdate();
  }

  _emitUpdate() {
    this.dispatchEvent(new CustomEvent("update"));
  }

  _ensureLoop() {
    if (this._rafId || !this.needsLoop) return;
    this._lastFrameSec = performance.now() / 1000;
    const loop = (ms) => {
      const now = ms / 1000;
      const dt = Math.min(0.05, Math.max(0.001, now - this._lastFrameSec));
      this._lastFrameSec = now;

      this._stepParticles(dt, now);
      for (const st of this.stages) {
        this._renderStage(st, now);
      }

      if (this.needsLoop) {
        this._rafId = requestAnimationFrame(loop);
      } else {
        this._rafId = null;
        for (const st of this.stages) this._clearStage(st);
      }
    };
    this._rafId = requestAnimationFrame(loop);
  }

  _clearStage(st) {
    for (const cv of [st.backCanvas, st.frontCanvas]) {
      if (cv) cv.getContext("2d").clearRect(0, 0, cv.width, cv.height);
    }
  }

  // MARK: - Particle Physics Simulation

  _stepParticles(dt, now) {
    const p = this.intensity;

    // 1. Fire sparks & wisps
    const fireP = this.theme === "fire" ? p : 0;
    if (fireP > 0.015) {
      const reachH = Math.min(1, 0.28 + fireP * 0.88);
      this._sparkCarry += (8 + 64 * Math.pow(fireP, 1.35)) * dt;
      while (this._sparkCarry >= 1) {
        this._sparkCarry -= 1;
        this._spawnFireSpark(fireP, reachH, false);
      }
      const wRate = fireP < 0.28 ? 7.5 * fireP : 6 + 34 * Math.pow(fireP, 1.4);
      this._wispCarry += wRate * dt;
      while (this._wispCarry >= 1) {
        this._wispCarry -= 1;
        this._spawnFireWisp(fireP, reachH);
      }
    }

    this.sparks = this.sparks.filter((s) => {
      s.age += dt;
      if (s.age >= s.life) return false;
      const swirl = Math.sin(s.y * 9 - now * 6.5 + s.seed) * (0.55 + 0.85 * fireP);
      s.vx += (swirl - s.x * 0.35) * dt;
      s.vy -= (0.65 + 0.95 * fireP) * dt;
      s.vx *= 1 - 1.2 * dt;
      s.x += s.vx * dt;
      s.y += s.vy * dt;
      return true;
    });
    if (this.sparks.length > 95) this.sparks.splice(0, this.sparks.length - 95);

    this.wisps = this.wisps.filter((w) => {
      w.age += dt;
      if (w.age >= w.life) return false;
      const curl = Math.sin(w.age * w.curlFreq + w.seed) * w.curlAmp;
      w.vx += (curl - w.x * 0.55) * dt;
      w.vy -= (0.75 + 0.85 * fireP) * dt;
      w.x += w.vx * dt;
      w.y += w.vy * dt;
      return true;
    });
    if (this.wisps.length > 44) this.wisps.splice(0, this.wisps.length - 44);

    // 2. Sakura petals
    const sakP = this.theme === "sakura" ? p : 0;
    if (sakP > 0.02) {
      this._petalCarry += (5 + 24 * sakP) * dt;
      while (this._petalCarry >= 1) {
        this._petalCarry -= 1;
        this._spawnSakuraPetal(sakP);
      }
    }
    this.petals = this.petals.filter((pt) => {
      pt.age += dt;
      if (pt.age >= pt.life) return false;
      pt.vx += Math.sin(now * 2.8 + pt.tumble) * 0.28 * dt;
      pt.x += pt.vx * dt;
      pt.y += pt.vy * dt;
      pt.spin += pt.spinSpeed * dt;
      return true;
    });

    // 3. Alchemy bubbles
    const alcP = this.theme === "alchemy" ? p : 0;
    if (alcP > 0.02) {
      this._bubbleCarry += (4 + 20 * alcP) * dt;
      while (this._bubbleCarry >= 1) {
        this._bubbleCarry -= 1;
        this._spawnBubble(alcP);
      }
    }
    this.bubbles = this.bubbles.filter((b) => {
      b.age += dt;
      if (b.age >= b.life) return false;
      b.x += (b.vx + Math.sin(b.age * 5 + b.hue) * 0.12) * dt;
      b.y += b.vy * dt;
      return true;
    });
  }

  _spawnFireSpark(power, maxH, impulse) {
    const pt = randomRimPoint(this.contour, maxH, this.facingLeft);
    const out = 0.005 + Math.random() * 0.035;
    const sp = (0.28 + 0.75 * power) * (impulse ? 1.22 : 1.0);
    this.sparks.push({
      x: pt.x + pt.nx * out,
      y: pt.y + pt.ny * out,
      vx: pt.nx * (0.08 + Math.random() * 0.24) * sp + (Math.random() * 0.36 - 0.18),
      vy: -(0.28 + Math.random() * 0.54) * sp + Math.min(0, pt.ny * 0.18),
      age: 0,
      life: 0.55 + Math.random() * 0.7,
      size: (0.013 + Math.random() * 0.017) * (0.85 + 0.45 * power),
      seed: Math.random() * 20,
      isFront: Math.random() < 0.62,
      warmth: Math.random()
    });
  }

  _spawnFireWisp(power, maxH) {
    const pt = randomRimPoint(this.contour, maxH, this.facingLeft);
    const out = Math.random() * 0.035;
    const onOuter = pt.heightFrac < 0.26 || Math.abs(pt.x) > 0.22;
    const front = onOuter && Math.random() < 0.3;
    this.wisps.push({
      x: pt.x + pt.nx * out,
      y: pt.y + pt.ny * out,
      vx: pt.nx * (0.04 + Math.random() * 0.12) * (0.5 + power),
      vy: -(0.22 + Math.random() * 0.34) * (0.55 + 0.85 * power),
      age: 0,
      life: 0.38 + Math.random() * 0.4,
      width: (0.055 + Math.random() * 0.07) * (0.55 + 0.78 * power) * (front ? 0.72 : 1.0),
      height: (0.14 + Math.random() * 0.2) * (0.5 + 0.95 * power) * (front ? 0.72 : 1.0),
      curlAmp: 0.45 + Math.random() * 0.7,
      curlFreq: 7.5 + Math.random() * 6,
      seed: Math.random() * 30,
      isFront: front
    });
  }

  _spawnSakuraPetal(power) {
    const pt = randomRimPoint(this.contour, 1.0, this.facingLeft);
    const up = power > 0.55;
    this.petals.push({
      x: pt.x + (Math.random() * 0.28 - 0.14),
      y: up ? pt.y : pt.y - 0.18,
      vx: (Math.random() * 0.68 - 0.34) * (0.6 + 0.7 * power),
      vy: up ? -0.12 - Math.random() * 0.43 : 0.12 + Math.random() * 0.24,
      age: 0,
      life: 0.9 + Math.random() * 0.7,
      size: 0.045 + Math.random() * 0.04,
      spin: Math.random() * 6.28,
      spinSpeed: Math.random() * 9 - 4.5,
      tumble: Math.random() * 10,
      isFront: Math.random() < 0.5,
      isStar: Math.random() < 0.22 + 0.25 * power
    });
  }

  _spawnBubble(power) {
    const pt = randomRimPoint(this.contour, 0.55, this.facingLeft);
    this.bubbles.push({
      x: pt.x + pt.nx * 0.04,
      y: pt.y + 0.03,
      vx: pt.nx * (0.03 + Math.random() * 0.13),
      vy: -(0.24 + Math.random() * 0.34) * (0.7 + 0.6 * power),
      age: 0,
      life: 0.85 + Math.random() * 0.65,
      radius: (0.026 + Math.random() * 0.042) * (0.8 + 0.35 * power),
      hue: Math.floor(Math.random() * 5),
      isFront: Math.random() < 0.45
    });
  }

  // MARK: - Dual-Layer Canvas Rendering

  _renderStage(st, t) {
    const dpr = window.devicePixelRatio || 1;
    const ps = st.petSize;
    const w = st.backCanvas.width / dpr;
    const h = st.backCanvas.height / dpr;
    const cx = w / 2;
    const cy = h / 2;

    // 1. BACKDROP
    const bctx = st.backCanvas.getContext("2d");
    bctx.save();
    bctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    bctx.clearRect(0, 0, w, h);

    if (this.shouldShowNightLamp) this._drawNightLamp(bctx, cx, cy, ps, t, false);
    if (this.theme !== "none") {
      switch (this.theme) {
        case "fire": this._drawFireBack(bctx, cx, cy, ps, t); break;
        case "woodenFish": this._drawWoodenFishBack(bctx, cx, cy, ps, t); break;
        case "lightning": this._drawLightning(bctx, cx, cy, ps, t, false); break;
        case "hardWork": this._drawHardWorkBack(bctx, cx, cy, ps, t); break;
        case "music": this._drawMusicBack(bctx, cx, cy, ps, t); break;
        case "sakura": this._drawSakura(bctx, cx, cy, ps, t, false); break;
        case "alchemy": this._drawAlchemyBack(bctx, cx, cy, ps, t); break;
      }
    }
    bctx.restore();

    // 2. FOREGROUND
    const fctx = st.frontCanvas.getContext("2d");
    fctx.save();
    fctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    fctx.clearRect(0, 0, w, h);

    if (this.shouldShowNightLamp) this._drawNightLamp(fctx, cx, cy, ps, t, true);
    if (this.theme !== "none") {
      switch (this.theme) {
        case "fire": this._drawFireFront(fctx, cx, cy, ps); break;
        case "woodenFish":
          this._drawWoodenFishFrontMotes(fctx, cx, cy, ps, t);
          if (this.intensity > 0.015 || t - this.lastStrikeAt < 3.6) {
            this._drawWoodenFishAccessory(fctx, cx, cy, ps, t);
          }
          break;
        case "lightning": this._drawLightning(fctx, cx, cy, ps, t, true); break;
        case "hardWork":
          if (this.intensity > 0.03) this._drawLaptopAccessory(fctx, cx, cy, ps, t);
          break;
        case "sakura": this._drawSakura(fctx, cx, cy, ps, t, true); break;
        case "alchemy": this._drawAlchemyFront(fctx, cx, cy, ps); break;
      }
    }

    if (this.hasIdleMushroom) {
      fctx.save();
      fctx.font = `${Math.max(20, Math.round(ps * 0.2))}px "Segoe UI Emoji", sans-serif`;
      fctx.textAlign = "center";
      fctx.textBaseline = "middle";
      const sc = 1 + 0.06 * Math.sin(t * 3.2);
      fctx.translate(cx - ps * 0.08, cy - ps * 0.46);
      fctx.scale(sc, sc);
      fctx.fillText("🍄", 0, 0);
      fctx.restore();
    }

    for (const b of this.bursts) {
      this._drawBurstText(fctx, cx, cy, b, t);
    }

    if (this.confettiActive) {
      this._drawConfetti(fctx, cx, cy, t);
    }

    fctx.restore();
  }

  // MARK: - 🔥 Contour-Hugging Blazing Soul

  _drawFireBack(ctx, cx, cy, ps, t) {
    const p = this.intensity;
    ctx.save();
    ctx.globalCompositeOperation = "lighter";

    if (p > 0.02) {
      const glowR = ps * (0.42 + 0.46 * p);
      const gy = cy + ps * (0.14 - 0.14 * p);
      const g = ctx.createRadialGradient(cx, gy, ps * 0.08, cx, gy, glowR);
      g.addColorStop(0, `rgba(255, 108, 16, ${0.10 + 0.34 * p})`);
      g.addColorStop(0.55, `rgba(218, 30, 5, ${0.04 + 0.18 * p})`);
      g.addColorStop(1, "rgba(0,0,0,0)");
      ctx.fillStyle = g;
      ctx.beginPath();
      ctx.arc(cx, gy, glowR, 0, Math.PI * 2);
      ctx.fill();
    }

    if (p > 0.14) {
      const cp = Math.min(1, (p - 0.14) / 0.86);
      const topY = cy - ps * (0.45 + 0.35 * cp);
      const botY = cy + ps * 0.48;

      // Outer crimson roaring corona
      this._traceContourFlameShell(ctx, cx, cy, ps, t, cp, 0.06 + 0.19 * cp, 0.05 + 0.24 * cp, 1.0, 0);
      const g1 = ctx.createLinearGradient(cx, topY, cx, botY);
      g1.addColorStop(0, `rgba(235, 36, 5, ${0.32 + 0.38 * cp})`);
      g1.addColorStop(0.5, `rgba(255, 92, 10, ${0.45 + 0.38 * cp})`);
      g1.addColorStop(1, `rgba(242, 56, 5, ${0.28 + 0.30 * cp})`);
      ctx.fillStyle = g1;
      ctx.fill();

      // Mid molten gold-amber flame layer
      this._traceContourFlameShell(ctx, cx, cy, ps, t * 1.18, cp, 0.04 + 0.13 * cp, 0.03 + 0.16 * cp, 1.35, 2.1);
      const g2 = ctx.createLinearGradient(cx, topY + ps * 0.08, cx, botY);
      g2.addColorStop(0, `rgba(255, 148, 20, ${0.35 + 0.42 * cp})`);
      g2.addColorStop(1, `rgba(255, 194, 41, ${0.42 + 0.44 * cp})`);
      ctx.fillStyle = g2;
      ctx.fill();

      // Inner white-hot contour rim
      this._traceContourFlameShell(ctx, cx, cy, ps, t * 1.35, cp, 0.018 + 0.055 * cp, 0.015 + 0.075 * cp, 1.7, 4.3);
      ctx.fillStyle = `rgba(255, 242, 178, ${0.24 + 0.48 * cp})`;
      ctx.fill();
    } else if (p > 0.02) {
      this._traceContourFlameShell(ctx, cx, cy, ps, t, 0.15, 0.045, 0.03, 1.0, 0);
      ctx.fillStyle = `rgba(255, 108, 20, ${(p / 0.14) * 0.32})`;
      ctx.fill();
    }

    for (const w of this.wisps) if (!w.isFront) this._drawFlameWisp(ctx, cx, cy, ps, w, 0.92);
    for (const s of this.sparks) if (!s.isFront) this._drawFireSpark(ctx, cx, cy, ps, s);

    ctx.restore();
  }

  _drawFireFront(ctx, cx, cy, ps) {
    ctx.save();
    ctx.globalCompositeOperation = "lighter";
    for (const w of this.wisps) if (w.isFront) this._drawFlameWisp(ctx, cx, cy, ps, w, 0.56);
    for (const s of this.sparks) if (s.isFront) this._drawFireSpark(ctx, cx, cy, ps, s);
    ctx.restore();
  }

  _traceContourFlameShell(ctx, cx, cy, ps, t, covPower, radialAmp, upLift, freqScale, phase) {
    const spreadThreshold = 1.0 - Math.min(1.0, covPower * 1.15) * 2.15;
    const pts = [];
    for (let k = 0; k < BIN_COUNT; k++) {
      const a = (k / BIN_COUNT) * Math.PI * 2;
      const sinA = Math.sin(a);
      const cosA = Math.cos(a);
      const env = Math.min(1, Math.max(0, (sinA - spreadThreshold) / 0.55));
      const climb = sinA * 4.2 * freqScale + t * (6.8 + 5.2 * covPower) + phase;
      const w1 = Math.sin(climb + cosA * 2.4);
      const w2 = Math.sin(climb * 1.9 - a * 4.0 + 1.3);
      const w3 = Math.sin(climb * 3.3 + a * 7.0 - t * 4.0);
      const raw = Math.max(0, 0.52 + 0.27 * w1 + 0.13 * w2 + 0.08 * w3);
      const tongue = Math.pow(raw, 1.55) * env;
      const extraR = radialAmp * (0.22 * env + 1.05 * tongue);
      const p = contourPointAtBin(this.contour, k, this.facingLeft, extraR);
      const upFactor = Math.max(0.15, 0.65 - 0.5 * sinA);
      p.x += Math.sin(t * 7.5 + sinA * 5 + phase) * 0.022 * tongue;
      p.y -= upLift * tongue * upFactor;
      pts.push({ x: cx + p.x * ps, y: cy + p.y * ps });
    }

    ctx.beginPath();
    const last = pts[pts.length - 1];
    ctx.moveTo((last.x + pts[0].x) * 0.5, (last.y + pts[0].y) * 0.5);
    for (let i = 0; i < pts.length; i++) {
      const cur = pts[i];
      const nxt = pts[(i + 1) % pts.length];
      ctx.quadraticCurveTo(cur.x, cur.y, (cur.x + nxt.x) * 0.5, (cur.y + nxt.y) * 0.5);
    }
    ctx.closePath();
  }

  _drawFlameWisp(ctx, cx, cy, ps, wisp, opScale) {
    const p = Math.min(1, Math.max(0, wisp.age / Math.max(0.05, wisp.life)));
    const alpha = Math.min(1, p / 0.18) * Math.pow(1 - p, 1.25) * opScale;
    if (alpha <= 0.02) return;

    const x = cx + wisp.x * ps;
    const y = cy + wisp.y * ps;
    const w = wisp.width * ps * (1 - 0.45 * p);
    const h = wisp.height * ps * (0.75 + 0.45 * Math.sin(p * Math.PI));
    const bend = Math.sin(wisp.age * wisp.curlFreq + wisp.seed) * w * 0.85;
    const baseY = y + h * 0.35;
    const tipX = x + bend;
    const tipY = y - h * 0.65;

    ctx.beginPath();
    ctx.moveTo(x, baseY);
    ctx.bezierCurveTo(x - w, y + h * 0.25, x - w * 0.35 + bend * 0.4, y - h * 0.25, tipX, tipY);
    ctx.bezierCurveTo(x + w * 0.35 + bend * 0.4, y - h * 0.25, x + w, y + h * 0.25, x, baseY);
    ctx.closePath();

    const g = ctx.createLinearGradient(tipX, tipY, x, baseY);
    if (p < 0.32) {
      g.addColorStop(0, `rgba(255, 173, 30, ${alpha})`);
      g.addColorStop(1, `rgba(255, 245, 184, ${alpha})`);
    } else if (p < 0.68) {
      g.addColorStop(0, `rgba(245, 61, 8, ${alpha})`);
      g.addColorStop(1, `rgba(255, 178, 36, ${alpha})`);
    } else {
      g.addColorStop(0, `rgba(199, 20, 5, ${alpha * 0.85})`);
      g.addColorStop(1, `rgba(250, 92, 13, ${alpha})`);
    }
    ctx.fillStyle = g;
    ctx.fill();
  }

  _drawFireSpark(ctx, cx, cy, ps, spark) {
    const p = Math.min(1, Math.max(0, spark.age / Math.max(0.05, spark.life)));
    const twinkle = 0.52 + 0.48 * Math.sin(spark.age * 20 + spark.seed);
    const alpha = Math.min(1, p / 0.12) * Math.pow(1 - p, 0.85) * twinkle;
    if (alpha <= 0.03) return;

    const x = cx + spark.x * ps;
    const y = cy + spark.y * ps;
    const r = Math.max(1.3, spark.size * ps * (1 - 0.35 * p));
    const tx = cx + (spark.x - spark.vx * 0.055) * ps;
    const ty = cy + (spark.y - spark.vy * 0.055) * ps;
    const rgb = spark.warmth > 0.45 ? "255, 143, 26" : "255, 82, 15";

    const lg = ctx.createLinearGradient(tx, ty, x, y);
    lg.addColorStop(0, `rgba(${rgb}, 0)`);
    lg.addColorStop(1, `rgba(${rgb}, ${alpha * 0.85})`);
    ctx.strokeStyle = lg;
    ctx.lineWidth = r * 1.35;
    ctx.lineCap = "round";
    ctx.beginPath();
    ctx.moveTo(tx, ty);
    ctx.lineTo(x, y);
    ctx.stroke();

    const haloR = r * 3.4;
    const rg = ctx.createRadialGradient(x, y, 0.2, x, y, haloR);
    rg.addColorStop(0, `rgba(${rgb}, ${alpha * 0.65})`);
    rg.addColorStop(0.5, `rgba(230, 46, 5, ${alpha * 0.18})`);
    rg.addColorStop(1, "rgba(0,0,0,0)");
    ctx.fillStyle = rg;
    ctx.beginPath();
    ctx.arc(x, y, haloR, 0, Math.PI * 2);
    ctx.fill();

    ctx.fillStyle = `rgba(255, 247, 204, ${Math.min(1, alpha * 1.25)})`;
    ctx.beginPath();
    ctx.arc(x, y, r * 0.78, 0, Math.PI * 2);
    ctx.fill();
  }

  // MARK: - 🪵 Cyber Wooden Fish (Glazed 5-Color Lotus Nimbus + Natural Wood & Walnut Stand)

  _drawWoodenFishBack(ctx, cx, cy, ps, t) {
    const dt = t - this.lastStrikeAt;
    const power = this.intensity;
    const glazed = [
      [255, 219, 117],
      [255, 158, 92],
      [245, 122, 158],
      [117, 224, 204],
      [143, 199, 255],
      [255, 219, 117]
    ];

    ctx.save();
    ctx.globalCompositeOperation = "lighter";

    // 1. Color-rendered soundwave ripples
    if (dt < 1.05) {
      const p = dt / 1.05;
      const ox = cx + ps * 0.35;
      const oy = cy + ps * 0.25;
      for (let ring = 0; ring < 2; ring++) {
        const rp = Math.max(0, p - ring * 0.16);
        if (rp <= 0 || rp >= 1) continue;
        const eased = 1 - Math.pow(1 - rp, 2);
        const fade = Math.pow(1 - rp, 1.35);
        const rx = ps * (0.14 + 0.62 * eased);
        const ry = rx * 0.54;

        for (const [lw, op] of [[7.5 * (1 - 0.5 * rp), 0.34 * fade], [1.8 * (1 - 0.4 * rp), 0.82 * fade]]) {
          const cg = ctx.createConicGradient(t * 1.2 + ring, ox, oy);
          glazed.forEach((rgb, i) => cg.addColorStop(i / (glazed.length - 1), `rgba(${rgb.join(",")}, ${op})`));
          ctx.strokeStyle = cg;
          ctx.lineWidth = lw;
          ctx.beginPath();
          ctx.ellipse(ox, oy, rx, ry, 0, 0, Math.PI * 2);
          ctx.stroke();
        }
      }
    }

    // 2. Multi-color glazed Buddhist/cyber lotus halo
    const boost = dt < 0.9 ? (1 - dt / 0.9) * 0.22 : 0;
    const eff = Math.min(1, power + boost);
    if (eff > 0.08) {
      const ha = Math.min(1, (eff - 0.08) / 0.72);
      const haloR = ps * (0.44 + 0.1 * eff) * (1 + 0.025 * Math.sin(t * 2.4));
      const hy = cy - ps * 0.03;

      const ambR = haloR * 1.38;
      const rg = ctx.createRadialGradient(cx, hy, ps * 0.08, cx, hy, ambR);
      rg.addColorStop(0, `rgba(255, 214, 107, ${0.22 * ha})`);
      rg.addColorStop(0.5, `rgba(250, 138, 112, ${0.12 * ha})`);
      rg.addColorStop(0.8, `rgba(92, 219, 199, ${0.08 * ha})`);
      rg.addColorStop(1, "rgba(0,0,0,0)");
      ctx.fillStyle = rg;
      ctx.beginPath();
      ctx.arc(cx, hy, ambR, 0, Math.PI * 2);
      ctx.fill();

      // 8 Translucent Lotus Light Petals
      for (let i = 0; i < 8; i++) {
        const ba = t * 0.32 + (i * Math.PI * 2) / 8;
        const sp = (Math.PI / 8) * 0.88;
        const p1x = cx + Math.cos(ba - sp) * haloR * 0.92;
        const p1y = hy + Math.sin(ba - sp) * haloR * 0.92;
        const p2x = cx + Math.cos(ba + sp) * haloR * 0.92;
        const p2y = hy + Math.sin(ba + sp) * haloR * 0.92;
        const tipR = haloR * (1.16 + 0.06 * eff + 0.025 * Math.sin(t * 3 + i));
        const tx = cx + Math.cos(ba) * tipR;
        const ty = hy + Math.sin(ba) * tipR;
        const rgb = glazed[i % 5];

        ctx.beginPath();
        ctx.moveTo(p1x, p1y);
        ctx.quadraticCurveTo(tx, ty, p2x, p2y);
        ctx.closePath();
        const pg = ctx.createRadialGradient(cx, hy, haloR * 0.88, cx, hy, tipR);
        pg.addColorStop(0, `rgba(${rgb.join(",")}, ${0.28 * ha})`);
        pg.addColorStop(1, "rgba(0,0,0,0)");
        ctx.fillStyle = pg;
        ctx.fill();
        ctx.strokeStyle = `rgba(${rgb.join(",")}, ${0.36 * ha})`;
        ctx.lineWidth = 1.1;
        ctx.stroke();
      }

      // 3-pass conic gradient glazed ring
      for (const [lw, op] of [[ps * 0.105, 0.24 * ha], [ps * 0.042, 0.46 * ha], [1.7, 0.86 * ha]]) {
        const cg = ctx.createConicGradient(t * 0.55, cx, hy);
        glazed.forEach((rgb, i) => cg.addColorStop(i / (glazed.length - 1), `rgba(${rgb.join(",")}, ${op})`));
        ctx.strokeStyle = cg;
        ctx.lineWidth = lw;
        ctx.beginPath();
        ctx.arc(cx, hy, haloR, 0, Math.PI * 2);
        ctx.stroke();
      }
    }

    ctx.restore();
  }

  _drawWoodenFishFrontMotes(ctx, cx, cy, ps, t) {
    if (this.intensity <= 0.18) return;
    const alpha = Math.min(1, (this.intensity - 0.18) / 0.7);
    const cols = ["255, 224, 128", "117, 230, 209", "255, 163, 133"];
    ctx.save();
    ctx.globalCompositeOperation = "lighter";
    const cnt = Math.round(3 + this.intensity * 5);
    for (let i = 0; i < cnt; i++) {
      const seed = i * 1.73;
      const cyc = (t * 0.55 + seed) % 1;
      const fade = Math.sin(cyc * Math.PI);
      const ang = seed * 2.4 + Math.sin(t * 1.2 + seed) * 0.25;
      const r = ps * (0.4 + 0.12 * Math.sin(seed * 3.1));
      const mx = cx + Math.cos(ang) * r;
      const my = cy + Math.sin(ang) * r * 0.65 - cyc * ps * 0.24;
      const g = ctx.createRadialGradient(mx, my, 0.2, mx, my, 5.5);
      g.addColorStop(0, `rgba(${cols[i % 3]}, ${0.55 * alpha * fade})`);
      g.addColorStop(1, "rgba(0,0,0,0)");
      ctx.fillStyle = g;
      ctx.beginPath();
      ctx.arc(mx, my, 5.5, 0, Math.PI * 2);
      ctx.fill();
    }
    ctx.restore();
  }

  _drawWoodenFishAccessory(ctx, cx, cy, ps, t) {
    const dt = t - this.lastStrikeAt;
    const hitProg = dt < 0.12 ? 1 - dt / 0.12 : 0;
    const hitAngle = ((24 + hitProg * -40) * Math.PI) / 180;
    const squish = dt < 0.09 ? 0.89 + 0.11 * (dt / 0.09) : 1.0;

    const ox = cx + ps * 0.36;
    const oy = cy + ps * 0.25;

    ctx.save();
    ctx.translate(ox, oy);

    // Strike aura
    if (dt < 0.28) {
      const fade = 1 - dt / 0.28;
      const rg = ctx.createRadialGradient(0, 0, 2, 0, 0, 30);
      rg.addColorStop(0, `rgba(255, 224, 143, ${0.5 * fade})`);
      rg.addColorStop(0.5, `rgba(255, 158, 107, ${0.24 * fade})`);
      rg.addColorStop(1, "rgba(0,0,0,0)");
      ctx.fillStyle = rg;
      ctx.beginPath();
      ctx.arc(0, 0, 30, 0, Math.PI * 2);
      ctx.fill();
    }

    ctx.save();
    ctx.translate(0, 14);
    ctx.scale(2 - squish, squish);
    ctx.translate(0, -14);

    // 1. Carved Dark Walnut Wooden Stand (NO RED!)
    ctx.fillStyle = "#422B1A";
    ctx.fillRect(-13, 14.5, 6.5, 3);
    ctx.fillRect(6.5, 14.5, 6.5, 3);

    const sg = ctx.createLinearGradient(-16, 9, 16, 16);
    sg.addColorStop(0, "#8C633D");
    sg.addColorStop(0.5, "#694729");
    sg.addColorStop(1, "#472E1A");
    ctx.fillStyle = sg;
    ctx.beginPath();
    ctx.moveTo(-17.5, 9.5);
    ctx.quadraticCurveTo(0, 11.2, 17.5, 9.5);
    ctx.lineTo(15, 15.2);
    ctx.quadraticCurveTo(0, 16.2, -15, 15.2);
    ctx.closePath();
    ctx.fill();

    // 2. Natural Camphor / Boxwood Wooden Fish Body
    const bg = ctx.createRadialGradient(-5, -6, 2, 0, 0, 28);
    bg.addColorStop(0, "#E0C294");
    bg.addColorStop(0.42, "#BD9161");
    bg.addColorStop(0.78, "#8C633D");
    bg.addColorStop(1, "#634226");
    ctx.fillStyle = bg;
    ctx.beginPath();
    ctx.moveTo(-18.5, 0.5);
    ctx.bezierCurveTo(-18.5, -8.5, -9.5, -12.8, 2, -12.5);
    ctx.bezierCurveTo(11.5, -12.2, 18.2, -6, 18, 1);
    ctx.bezierCurveTo(17.8, 7.8, 9.5, 11.5, -1, 11.5);
    ctx.bezierCurveTo(-11.5, 11.5, -18.5, 7.5, -18.5, 0.5);
    ctx.closePath();
    ctx.fill();

    // Carved resonance eye & acoustic slot
    ctx.strokeStyle = "rgba(224, 189, 138, 0.45)";
    ctx.lineWidth = 3.2;
    ctx.lineCap = "round";
    ctx.beginPath();
    ctx.moveTo(-16.5, 2.3);
    ctx.quadraticCurveTo(-5, 5.3, 6, 1.3);
    ctx.stroke();

    ctx.fillStyle = "#361F0F";
    ctx.beginPath();
    ctx.arc(6.2, 0.8, 2.8, 0, Math.PI * 2);
    ctx.fill();
    ctx.strokeStyle = "#361F0F";
    ctx.lineWidth = 2.4;
    ctx.beginPath();
    ctx.moveTo(-16.8, 1.8);
    ctx.quadraticCurveTo(-5, 4.8, 5.8, 0.9);
    ctx.stroke();
    ctx.restore();

    // 3. Two-tone Natural Hardwood Mallet
    ctx.save();
    ctx.translate(22, -16);
    ctx.rotate(hitAngle);
    ctx.fillStyle = "#8C633D";
    ctx.fillRect(-19, -1.4, 19, 2.8);
    ctx.fillStyle = "#AD8559";
    ctx.beginPath();
    ctx.ellipse(-22, 0, 5.6, 4.5, 0, 0, Math.PI * 2);
    ctx.fill();
    ctx.fillStyle = "#E6C99E";
    ctx.fillRect(-22.9, -4.3, 1.8, 8.6);
    ctx.restore();

    ctx.restore();
  }

  // MARK: - Other 5 Upgraded Themes + Night Lamp + Confetti + Gilded Weibei Text

  _drawLightning(ctx, cx, cy, ps, t, isFront) {
    const p = this.intensity;
    if (p <= 0.02) return;
    ctx.save();
    ctx.globalCompositeOperation = "lighter";
    if (!isFront) {
      const gr = ps * (0.42 + 0.3 * p);
      const rg = ctx.createRadialGradient(cx, cy, 8, cx, cy, gr);
      rg.addColorStop(0, `rgba(34, 211, 238, ${0.1 + 0.22 * p})`);
      rg.addColorStop(0.6, `rgba(168, 85, 247, ${0.05 + 0.14 * p})`);
      rg.addColorStop(1, "rgba(0,0,0,0)");
      ctx.fillStyle = rg;
      ctx.beginPath();
      ctx.arc(cx, cy, gr, 0, Math.PI * 2);
      ctx.fill();
    }
    const arcs = Math.max(2, Math.round(2 + p * 7));
    const seed = Math.floor(t * 18);
    for (let a = 0; a < arcs; a++) {
      if ((a % 3 === 0) !== isFront) continue;
      const startBin = Math.floor(seed * 7 + a * (BIN_COUNT / arcs)) % BIN_COUNT;
      const span = 6 + Math.floor(p * 10);
      ctx.beginPath();
      for (let s = 0; s <= span; s++) {
        const env = Math.sin((s / span) * Math.PI);
        const jit = Math.sin(seed * 13.7 + a * 31 + s * 17) * (0.025 + 0.085 * p) * env;
        const pt = contourPointAtBin(this.contour, startBin + s, this.facingLeft, 0.025 + 0.04 * p + jit);
        const px = cx + pt.x * ps, py = cy + pt.y * ps;
        if (s === 0) ctx.moveTo(px, py);
        else ctx.lineTo(px, py);
      }
      const al = isFront ? 0.78 : 0.95;
      for (const [col, lw] of [[`rgba(140,64,255,${0.42 * al})`, 6], [`rgba(34,211,238,${0.8 * al})`, 2.8], [`rgba(255,255,255,${0.95 * al})`, 1.1]]) {
        ctx.strokeStyle = col;
        ctx.lineWidth = lw;
        ctx.lineJoin = "round";
        ctx.lineCap = "round";
        ctx.stroke();
      }
    }
    ctx.restore();
  }

  _drawHardWorkBack(ctx, cx, cy, ps, t) {
    const p = this.intensity;
    if (p <= 0.15) return;
    ctx.save();
    ctx.globalCompositeOperation = "lighter";
    if (p > 0.55) {
      const al = ((p - 0.55) / 0.45) * 0.36;
      for (const side of [-1, 1]) {
        const shift = side * (8 + 8 * Math.sin(t * 30)) * p;
        ctx.beginPath();
        for (let k = 0; k < BIN_COUNT; k++) {
          const pt = contourPointAtBin(this.contour, k, this.facingLeft, 0.01);
          if (k === 0) ctx.moveTo(cx + shift + pt.x * ps, cy + pt.y * ps);
          else ctx.lineTo(cx + shift + pt.x * ps, cy + pt.y * ps);
        }
        ctx.closePath();
        ctx.strokeStyle = `rgba(34, 211, 238, ${al})`;
        ctx.lineWidth = 2;
        ctx.stroke();
      }
    }
    const lines = Math.floor(4 + p * 8);
    for (let i = 0; i < lines; i++) {
      const prog = (t * (2.5 + p * 3) + i * 2.3) % 1;
      const side = i % 2 === 0 ? -1 : 1;
      const x = cx + side * ps * (0.34 + 0.22 * (((i * 7) % 5) / 5));
      const ys = cy + ps * 0.35 - prog * ps * 0.85;
      ctx.strokeStyle = `rgba(34, 211, 238, ${0.45 * p * Math.sin(prog * Math.PI)})`;
      ctx.lineWidth = 1.8;
      ctx.beginPath();
      ctx.moveTo(x, ys);
      ctx.lineTo(x, ys - ps * (0.1 + 0.16 * p));
      ctx.stroke();
    }
    ctx.restore();
  }

  _drawLaptopAccessory(ctx, cx, cy, ps, t) {
    const dt = t - this.lastStrikeAt;
    const bounce = dt < 0.08 ? -2.2 : 0;
    const ox = cx + ps * 0.25;
    const oy = cy + ps * 0.28 + bounce;
    ctx.save();
    ctx.translate(ox, oy);
    ctx.fillStyle = "#BDBDBD";
    ctx.beginPath();
    ctx.moveTo(-19, 8); ctx.lineTo(15, 8); ctx.lineTo(19, 12); ctx.lineTo(-15, 12); ctx.closePath();
    ctx.fill();
    const lg = ctx.createLinearGradient(-14, -10, 14, 8);
    lg.addColorStop(0, "#E6E6E6");
    lg.addColorStop(1, "#A3A3A3");
    ctx.fillStyle = lg;
    ctx.beginPath();
    ctx.moveTo(-15, -10); ctx.lineTo(13, -10); ctx.lineTo(16, 8); ctx.lineTo(-12, 8); ctx.closePath();
    ctx.fill();
    ctx.fillStyle = "#22D3EE";
    ctx.beginPath();
    ctx.arc(0.5, -1, 2.5, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();
  }

  _drawMusicBack(ctx, cx, cy, ps, t) {
    const p = this.intensity;
    if (p <= 0.02) return;
    const bars = 15;
    const totalW = ps * 0.96;
    const gap = 3;
    const barW = (totalW - (bars - 1) * gap) / bars;
    const sx = cx - totalW / 2;
    const baseY = cy + ps * 0.38;
    const cols = ["255,82,173", "191,92,255", "92,143,255", "46,230,245", "77,242,158", "255,204,56"];
    ctx.save();
    ctx.globalCompositeOperation = "lighter";
    for (let i = 0; i < bars; i++) {
      const bias = 1 - Math.abs(i / (bars - 1) - 0.5) * 0.85;
      const wave = 0.32 + 0.68 * Math.abs(Math.sin(t * (6.2 + (i % 5) * 1.5) + i * 0.65));
      const bh = Math.max(4, ps * 0.38 * p * wave * bias);
      const bx = sx + i * (barW + gap);
      const rgb = cols[i % cols.length];
      ctx.fillStyle = `rgba(${rgb}, 0.88)`;
      ctx.beginPath();
      ctx.roundRect(bx, baseY - bh, barW, bh, barW / 2);
      ctx.fill();
      ctx.fillStyle = `rgba(${rgb}, 0.24)`;
      ctx.beginPath();
      ctx.roundRect(bx, baseY + 2, barW, bh * 0.35, barW / 2);
      ctx.fill();
    }
    ctx.restore();
  }

  _drawSakura(ctx, cx, cy, ps, t, isFront) {
    const p = this.intensity;
    if (p > 0.04) {
      ctx.save();
      ctx.globalCompositeOperation = "lighter";
      const cnt = Math.round(6 + p * 10);
      const sp = 1.5 + p * 2.6;
      for (let i = 0; i < cnt; i++) {
        const ang = t * sp + (i * Math.PI * 2) / cnt;
        if ((Math.sin(ang) >= 0) !== isFront) continue;
        const ox = Math.cos(ang) * ps * (0.44 + 0.1 * p);
        const oy = Math.sin(ang) * ps * 0.18;
        this._drawStar(ctx, cx + ox, cy + oy - ox * 0.24, (2.8 + 2.4 * p) * 1.6, i % 2 === 0 ? "rgba(255,148,199,0.75)" : "rgba(255,230,133,0.75)");
      }
      ctx.restore();
    }
    for (const pt of this.petals) {
      if (pt.isFront !== isFront) continue;
      const pr = Math.min(1, pt.age / pt.life);
      const al = Math.min(1, pr / 0.15) * (1 - Math.pow(pr, 1.6));
      if (al <= 0.03) continue;
      const px = cx + pt.x * ps, py = cy + pt.y * ps, sz = pt.size * ps;
      if (pt.isStar) {
        this._drawStar(ctx, px, py, sz * 0.9, `rgba(255,235,158,${al})`);
      } else {
        ctx.save();
        ctx.translate(px, py);
        ctx.rotate(pt.spin);
        ctx.scale(Math.max(0.28, Math.abs(Math.cos(pt.age * 4.2 + pt.tumble))), 1);
        ctx.fillStyle = `rgba(255, 168, 204, ${al})`;
        ctx.beginPath();
        ctx.moveTo(0, sz * 0.5);
        ctx.bezierCurveTo(-sz * 0.52, sz * 0.18, -sz * 0.44, -sz * 0.34, -sz * 0.14, -sz * 0.48);
        ctx.lineTo(0, -sz * 0.34);
        ctx.lineTo(sz * 0.14, -sz * 0.48);
        ctx.bezierCurveTo(sz * 0.44, -sz * 0.34, sz * 0.52, sz * 0.18, 0, sz * 0.5);
        ctx.fill();
        ctx.restore();
      }
    }
  }

  _drawStar(ctx, x, y, r, color) {
    const inn = r * 0.24;
    ctx.fillStyle = color;
    ctx.beginPath();
    ctx.moveTo(x, y - r);
    ctx.quadraticCurveTo(x + inn, y - inn, x + r, y);
    ctx.quadraticCurveTo(x + inn, y + inn, x, y + r);
    ctx.quadraticCurveTo(x - inn, y + inn, x - r, y);
    ctx.quadraticCurveTo(x - inn, y - inn, x, y - r);
    ctx.fill();
  }

  _drawAlchemyBack(ctx, cx, cy, ps, t) {
    const p = this.intensity;
    const baseY = cy + ps * 0.36;
    ctx.save();
    ctx.globalCompositeOperation = "lighter";
    if (p > 0.03) {
      const al = Math.min(1, 0.32 + 0.65 * p);
      const rx = ps * (0.42 + 0.14 * p);
      const ry = rx * 0.32;
      ctx.strokeStyle = `rgba(34, 211, 238, ${0.75 * al})`;
      ctx.lineWidth = 1.8;
      ctx.beginPath();
      ctx.ellipse(cx, baseY, rx, ry, 0, 0, Math.PI * 2);
      ctx.stroke();

      for (let tri = 0; tri < 2; tri++) {
        ctx.beginPath();
        for (let v = 0; v < 3; v++) {
          const ang = t * (tri === 0 ? 1.1 : -1.1) + (tri * Math.PI) / 3 + (v * Math.PI * 2) / 3;
          const px = cx + Math.cos(ang) * rx * 0.85;
          const py = baseY + Math.sin(ang) * ry * 0.85;
          if (v === 0) ctx.moveTo(px, py);
          else ctx.lineTo(px, py);
        }
        ctx.closePath();
        ctx.strokeStyle = `rgba(115, 242, 230, ${0.5 * al})`;
        ctx.lineWidth = 1.2;
        ctx.stroke();
      }
    }
    for (const b of this.bubbles) if (!b.isFront) this._drawBubble(ctx, cx, cy, ps, b);
    ctx.restore();
  }

  _drawAlchemyFront(ctx, cx, cy, ps) {
    ctx.save();
    ctx.globalCompositeOperation = "lighter";
    for (const b of this.bubbles) if (b.isFront) this._drawBubble(ctx, cx, cy, ps, b);
    ctx.restore();
  }

  _drawBubble(ctx, cx, cy, ps, b) {
    const pr = Math.min(1, b.age / b.life);
    const al = Math.min(1, pr / 0.15) * (1 - Math.pow(pr, 1.8));
    if (al <= 0.03) return;
    const x = cx + b.x * ps, y = cy + b.y * ps, r = Math.max(2.5, b.radius * ps);
    const hues = ["34,211,238", "110,231,183", "184,122,255", "255,140,217", "20,184,166"];
    const rgb = hues[b.hue % hues.length];
    const rg = ctx.createRadialGradient(x, y, r * 0.2, x, y, r);
    rg.addColorStop(0, "rgba(0,0,0,0)");
    rg.addColorStop(1, `rgba(${rgb}, ${0.65 * al})`);
    ctx.fillStyle = rg;
    ctx.beginPath();
    ctx.arc(x, y, r, 0, Math.PI * 2);
    ctx.fill();
    ctx.strokeStyle = `rgba(${rgb}, ${0.85 * al})`;
    ctx.lineWidth = 1.2;
    ctx.stroke();
    ctx.fillStyle = `rgba(255,255,255,${0.85 * al})`;
    ctx.beginPath();
    ctx.arc(x - r * 0.38, y - r * 0.38, r * 0.22, 0, Math.PI * 2);
    ctx.fill();
  }

  _drawNightLamp(ctx, cx, cy, ps, t, isFront) {
    ctx.save();
    ctx.globalCompositeOperation = "lighter";
    if (!isFront) {
      const gr = ps * 0.68 * (0.94 + 0.06 * Math.sin(t * 1.8));
      const rg = ctx.createRadialGradient(cx, cy + ps * 0.08, 6, cx, cy + ps * 0.08, gr);
      rg.addColorStop(0, "rgba(255, 209, 92, 0.28)");
      rg.addColorStop(0.55, "rgba(255, 143, 41, 0.10)");
      rg.addColorStop(1, "rgba(0,0,0,0)");
      ctx.fillStyle = rg;
      ctx.beginPath();
      ctx.arc(cx, cy + ps * 0.08, gr, 0, Math.PI * 2);
      ctx.fill();
    }
    const start = isFront ? 4 : 0;
    const end = isFront ? 8 : 4;
    for (let i = start; i < end; i++) {
      const seed = i * 1.41;
      const fx = cx + Math.cos(t * 0.75 + seed * 2.1) * ps * (0.42 + 0.12 * Math.sin(seed * 2.3));
      const fy = cy + Math.sin(t * 1.05 + seed * 1.7) * ps * (0.28 + 0.1 * Math.cos(seed * 1.9)) - 6;
      const tw = 0.35 + 0.65 * Math.pow(0.5 + 0.5 * Math.sin(t * 2.8 + seed * 3.1), 1.6);
      const g = ctx.createRadialGradient(fx, fy, 0.5, fx, fy, 10);
      g.addColorStop(0, `rgba(255, 237, 115, ${0.55 * tw})`);
      g.addColorStop(1, "rgba(0,0,0,0)");
      ctx.fillStyle = g;
      ctx.beginPath();
      ctx.arc(fx, fy, 10, 0, Math.PI * 2);
      ctx.fill();
      ctx.fillStyle = `rgba(255, 252, 217, ${tw})`;
      ctx.beginPath();
      ctx.arc(fx, fy, 2, 0, Math.PI * 2);
      ctx.fill();
    }
    ctx.restore();
  }

  _drawBurstText(ctx, cx, cy, item, now) {
    const p = Math.min(1, Math.max(0, (now - item.bornAt) / Math.max(0.1, item.lifetime)));
    const eased = 1 - Math.pow(1 - p, 2);
    const x = cx + item.startX + item.driftX * eased;
    const y = cy + item.startY + item.riseY * eased;
    const alpha = p < 0.65 ? 1 : 1 - (p - 0.65) / 0.35;

    ctx.save();
    ctx.globalAlpha = Math.max(0, alpha);

    if (item.style === "gildedWeibei") {
      // ④ Classical Weibei / Kai Calligraphy + B · Antique Gilded (#FFEAB3 -> #E5AC44 -> #B97318)
      const pop = p < 0.18 ? 0.9 + 0.14 * (p / 0.18) : 1.04 - 0.04 * Math.min(1, (p - 0.18) / 0.82);
      const sz = Math.round(18 * item.scale);
      ctx.translate(x, y);
      ctx.scale(pop, pop);
      ctx.font = `700 ${sz}px "Weibei SC", "STWeiBei", "STKaiti", "KaiTi", "BiauKai", "DFKai-SB", "Songti SC", serif`;
      ctx.textAlign = "center";
      ctx.textBaseline = "middle";

      const grad = ctx.createLinearGradient(0, -sz * 0.55, 0, sz * 0.55);
      grad.addColorStop(0, "#FFEAB3");
      grad.addColorStop(0.52, "#E5AC44");
      grad.addColorStop(1, "#B97318");

      ctx.shadowColor = "rgba(0, 0, 0, 0.58)";
      ctx.shadowBlur = 3;
      ctx.shadowOffsetY = 1.2;
      ctx.fillStyle = grad;
      ctx.fillText(item.text, 0, 0);

      ctx.shadowColor = "rgba(229, 172, 68, 0.52)";
      ctx.shadowBlur = 9;
      ctx.shadowOffsetY = 0;
      ctx.fillText(item.text, 0, 0);
    } else {
      const sz = Math.round(13.5 * item.scale);
      ctx.font = `700 ${sz}px "Segoe UI", system-ui, sans-serif`;
      ctx.textAlign = "center";
      ctx.textBaseline = "middle";
      ctx.shadowColor = "rgba(0,0,0,0.38)";
      ctx.shadowBlur = 3;
      ctx.fillStyle = item.color;
      ctx.fillText(item.text, x, y);
    }
    ctx.restore();
  }

  _drawConfetti(ctx, cx, cy, now) {
    const dt = Math.max(0, now - this.confettiBornAt);
    const fade = dt < 1.9 ? 1 : Math.max(0, 1 - (dt - 1.9) / 0.8);
    const g = 210;
    for (const pc of this.confettiPieces) {
      const x = cx + pc.startX + pc.vx * dt * 0.65;
      const y = cy - 20 + pc.vy * dt + 0.5 * g * dt * dt;
      ctx.save();
      ctx.globalAlpha = fade;
      ctx.translate(x, y);
      ctx.rotate(pc.spin * dt);
      ctx.scale(Math.max(0.25, Math.abs(Math.cos(pc.spin * dt * 1.3))), 1);
      ctx.fillStyle = pc.color;
      ctx.fillRect(-pc.w / 2, -pc.h / 2, pc.w, pc.h);
      ctx.restore();
    }
  }
}

export const PetVFX = new PetVFXController();
