// PetPal Official Website Interactive Script (Works 100% on both local file:// and https:// GitHub Pages)
(function () {
  "use strict";

  // 1. Theme & Bilingual Switcher
  let lang = "zh";
  const langBtn = document.getElementById("lang-btn");
  const themeBtn = document.getElementById("theme-btn");

  themeBtn.addEventListener("click", () => {
    const html = document.documentElement;
    const next = html.getAttribute("data-theme") === "light" ? "dark" : "light";
    html.setAttribute("data-theme", next);
    themeBtn.textContent = next === "light" ? "🌙" : "☀️";
    drawBentoRadar();
  });

  langBtn.addEventListener("click", () => {
    lang = lang === "zh" ? "en" : "zh";
    langBtn.textContent = lang === "zh" ? "EN" : "中文";
    document.querySelectorAll("[data-zh]").forEach((el) => {
      el.textContent = el.getAttribute(lang === "zh" ? "data-zh" : "data-en");
    });
    const inp = document.getElementById("hero-type-input");
    if (inp) inp.placeholder = inp.getAttribute(lang === "zh" ? "data-ph-zh" : "data-ph-en");
    applyOSHighlight();
  });

  // 2. Smart OS Detection for Primary Download CTA
  function detectVisitorOS() {
    const ua = navigator.userAgent || "";
    const plat = navigator.platform || "";
    if (/iPhone|iPad|iPod/i.test(ua) || (plat === "MacIntel" && navigator.maxTouchPoints > 1)) return "ios";
    if (/Android/i.test(ua)) return "android";
    if (/Win/i.test(plat) || /Windows/i.test(ua)) return "win";
    return "mac";
  }

  function applyOSHighlight() {
    const os = detectVisitorOS();
    const btn = document.getElementById("primary-dl-btn");
    const ico = document.getElementById("primary-dl-icon");
    const txt = document.getElementById("primary-dl-text");
    const map = {
      mac: {
        icon: "🍎",
        zh: "下载 macOS 桌面版 (v0.2.0)",
        en: "Download for macOS (v0.2.0)",
        href: "https://github.com/yfcs2jf46r-sketch/PetPal/releases",
        chip: "chip-mac",
        card: "dl-card-mac"
      },
      win: {
        icon: "🪟",
        zh: "下载 Windows 桌面版 (v0.2.0)",
        en: "Download for Windows (v0.2.0)",
        href: "https://github.com/yfcs2jf46r-sketch/PetPal/releases",
        chip: "chip-win",
        card: "dl-card-win"
      },
      ios: {
        icon: "📱",
        zh: "立即开启 iPhone 手机版",
        en: "Launch iPhone App Now",
        href: "./app.html",
        chip: "chip-ios",
        card: "dl-card-ios"
      },
      android: {
        icon: "🤖",
        zh: "立即安装 Android 手机版",
        en: "Install Android App Now",
        href: "./app.html",
        chip: "chip-and",
        card: "dl-card-and"
      }
    };
    const cfg = map[os] || map.mac;
    ico.textContent = cfg.icon;
    txt.textContent = lang === "zh" ? cfg.zh : cfg.en;
    btn.href = cfg.href;

    document.querySelectorAll(".os-chip").forEach((c) => c.classList.remove("detected"));
    document.getElementById(cfg.chip)?.classList.add("detected");

    document.querySelectorAll(".dl-card").forEach((c) => {
      c.classList.remove("recommended");
      c.querySelector(".rec-ribbon")?.remove();
    });
    const recCard = document.getElementById(cfg.card);
    if (recCard) {
      recCard.classList.add("recommended");
      const rib = document.createElement("span");
      rib.className = "rec-ribbon";
      rib.textContent = lang === "zh" ? "当前设备推荐" : "For Your Device";
      recCard.appendChild(rib);
    }
  }
  applyOSHighlight();

  // 3. Live 1-Second Ticking Project DDL Countdowns (Hero + Bento Card)
  const heroDeadline = Date.now() + (2 * 86400 + 14 * 3600 + 28 * 60 + 19) * 1000;
  const bentoDeadline = Date.now() + (1 * 86400 + 8 * 3600 + 42 * 60 + 15) * 1000;

  function fmtCD(targetMs) {
    const sec = Math.max(0, Math.floor((targetMs - Date.now()) / 1000));
    const d = Math.floor(sec / 86400);
    const h = String(Math.floor((sec % 86400) / 3600)).padStart(2, "0");
    const m = String(Math.floor((sec % 3600) / 60)).padStart(2, "0");
    const s = String(sec % 60).padStart(2, "0");
    return `${String(d).padStart(2, "0")}d ${h}:${m}:${s}`;
  }
  setInterval(() => {
    const hEl = document.getElementById("hero-ddl-clock");
    const bEl = document.getElementById("bento-ddl-timer");
    if (hEl) hEl.textContent = fmtCD(heroDeadline);
    if (bEl) bEl.textContent = fmtCD(bentoDeadline);
  }, 1000);

  // 4. Interactive Check-in Heatmap & 8-Axis Life Balance Radar inside Bento Card 4
  const hmChecks = Array.from({ length: 28 }, (_, i) => i < 21 && i !== 4 && i !== 11 ? 1 : (i === 23 || i === 25 ? 1 : 0));
  const hmEl = document.getElementById("demo-hm");
  const hmStat = document.getElementById("demo-hm-stat");

  function renderDemoHeatmap() {
    if (!hmEl) return;
    const cnt = hmChecks.reduce((a, b) => a + b, 0);
    const pct = Math.round((cnt / 28) * 100);
    hmStat.textContent = lang === "zh" ? `${cnt} / 28 天 (${pct}%)` : `${cnt} / 28 days (${pct}%)`;
    hmEl.innerHTML = hmChecks
      .map((on, idx) => `<div class="demo-hm-sq ${on ? "on" : ""}" data-hmi="${idx}" title="Day ${idx + 1}"></div>`)
      .join("");
    hmEl.querySelectorAll(".demo-hm-sq").forEach((sq) => {
      sq.onclick = () => {
        const i = Number(sq.dataset.hmi);
        hmChecks[i] = hmChecks[i] ? 0 : 1;
        renderDemoHeatmap();
        drawBentoRadar();
      };
    });
  }

  function drawBentoRadar() {
    const cv = document.getElementById("bento-radar");
    if (!cv) return;
    const ctx = cv.getContext("2d");
    ctx.clearRect(0, 0, 140, 130);
    const cx = 70, cy = 66, r = 44;
    const icons = ["✨", "💼", "🎨", "🏃", "📚", "💰", "❤️", "🏡"];
    const baseProg = hmChecks.reduce((a, b) => a + b, 0) / 28;
    const vals = [0.78, 0.9, 0.72, baseProg, 0.85, 0.65, 0.82, 0.76];
    const isLight = document.documentElement.getAttribute("data-theme") === "light";

    ctx.strokeStyle = isLight ? "rgba(0,0,0,0.14)" : "rgba(255,255,255,0.16)";
    ctx.lineWidth = 1;
    for (const f of [0.35, 0.68, 1]) {
      ctx.beginPath();
      for (let i = 0; i < 8; i++) {
        const a = (i / 8) * Math.PI * 2 - Math.PI / 2;
        if (i === 0) ctx.moveTo(cx + Math.cos(a) * r * f, cy + Math.sin(a) * r * f);
        else ctx.lineTo(cx + Math.cos(a) * r * f, cy + Math.sin(a) * r * f);
      }
      ctx.closePath();
      ctx.stroke();
    }

    ctx.beginPath();
    for (let i = 0; i < 8; i++) {
      const a = (i / 8) * Math.PI * 2 - Math.PI / 2;
      const px = cx + Math.cos(a) * r * vals[i];
      const py = cy + Math.sin(a) * r * vals[i];
      if (i === 0) ctx.moveTo(px, py);
      else ctx.lineTo(px, py);
      ctx.font = "11px sans-serif";
      ctx.textAlign = "center";
      ctx.textBaseline = "middle";
      ctx.fillText(icons[i], cx + Math.cos(a) * (r + 14), cy + Math.sin(a) * (r + 14));
    }
    ctx.closePath();
    ctx.fillStyle = "rgba(255, 138, 43, 0.30)";
    ctx.fill();
    ctx.strokeStyle = "#FF8A2B";
    ctx.lineWidth = 2;
    ctx.stroke();
  }
  renderDemoHeatmap();
  drawBentoRadar();

  // ==========================================================================
  // 5. LIVE 60FPS HERO PET VFX PLAYGROUND (Contour Fire + Glazed Wooden Fish + Thunder + Sakura + Confetti)
  // ==========================================================================
  const backCv = document.getElementById("hero-cv-back");
  const frontCv = document.getElementById("hero-cv-front");
  const petEmojiEl = document.getElementById("hero-pet-emoji");
  const petBox = document.getElementById("hero-pet-box");
  const bubbleEl = document.getElementById("hero-bubble");
  const kpmEl = document.getElementById("hero-kpm");
  const soundBtn = document.getElementById("hero-sound-btn");

  const BIN = 72;
  let currentEmoji = "🐱";
  let vfxTheme = "fire";
  let soundOn = false;
  let merit = 0;
  let combo = 0;
  let intensity = 0.28; // Start with gentle welcoming starfire sparks!
  let lastStrike = performance.now() / 1000;
  let timestamps = [];
  let sparks = [];
  let wisps = [];
  let bursts = [];
  let confetti = [];
  let confettiAt = 0;
  let contourRadii = new Float32Array(BIN).fill(0.35);
  let rimPts = [];

  let audioCtx = null;
  function playWoodTap() {
    if (!soundOn) return;
    try {
      if (!audioCtx) audioCtx = new (window.AudioContext || window.webkitAudioContext)();
      if (audioCtx.state === "suspended") audioCtx.resume();
      const now = audioCtx.currentTime;
      const osc = audioCtx.createOscillator();
      const g = audioCtx.createGain();
      osc.type = "sine";
      osc.frequency.setValueAtTime(760, now);
      osc.frequency.exponentialRampToValueAtTime(510, now + 0.065);
      g.gain.setValueAtTime(0.22, now);
      g.gain.exponentialRampToValueAtTime(0.001, now + 0.095);
      osc.connect(g);
      g.connect(audioCtx.destination);
      osc.start(now);
      osc.stop(now + 0.1);
    } catch (_e) {}
  }

  soundBtn.onclick = () => {
    soundOn = !soundOn;
    soundBtn.textContent = soundOn ? "🔊" : "🔇";
    soundBtn.classList.toggle("active", soundOn);
  };

  // Sample real emoji silhouette contour on 56x56 offscreen canvas!
  function sampleEmojiContour(emoji) {
    const G = 56;
    const c = document.createElement("canvas");
    c.width = G; c.height = G;
    const x = c.getContext("2d", { willReadFrequently: true });
    x.font = `40px "Apple Color Emoji", "Segoe UI Emoji", sans-serif`;
    x.textAlign = "center"; x.textBaseline = "middle";
    x.fillText(emoji, G / 2, G / 2 + 2);
    const d = x.getImageData(0, 0, G, G).data;
    const solid = (ix, iy) => ix >= 0 && ix < G && iy >= 0 && iy < G && d[(iy * G + ix) * 4 + 3] > 36;
    const maxR = new Float32Array(BIN);
    const rims = [];
    let minY = 0.4, maxY = -0.4;
    const edges = [];
    for (let iy = 0; iy < G; iy++) {
      for (let ix = 0; ix < G; ix++) {
        if (!solid(ix, iy)) continue;
        if (!solid(ix - 1, iy) || !solid(ix + 1, iy) || !solid(ix, iy - 1) || !solid(ix, iy + 1)) {
          const px = (ix + 0.5) / G - 0.5;
          const py = (iy + 0.5) / G - 0.5;
          edges.push({ px, py });
          if (py < minY) minY = py;
          if (py > maxY) maxY = py;
        }
      }
    }
    const span = Math.max(0.2, maxY - minY);
    for (const e of edges) {
      let a = Math.atan2(e.py, e.px);
      if (a < 0) a += Math.PI * 2;
      const b = Math.floor((a / (Math.PI * 2)) * BIN) % BIN;
      const dist = Math.hypot(e.px, e.py);
      if (dist > maxR[b]) maxR[b] = dist;
      const len = Math.max(0.01, dist);
      rims.push({ x: e.px, y: e.py, nx: e.px / len, ny: e.py / len, h: (maxY - e.py) / span });
    }
    for (let i = 0; i < BIN; i++) if (maxR[i] < 0.08) maxR[i] = 0.33;
    for (let p = 0; p < 2; p++) {
      const cp = Float32Array.from(maxR);
      for (let i = 0; i < BIN; i++) {
        maxR[i] = cp[(i - 1 + BIN) % BIN] * 0.22 + cp[i] * 0.56 + cp[(i + 1) % BIN] * 0.22;
      }
    }
    contourRadii = maxR;
    rimPts = rims.length ? rims : [{ x: 0, y: 0.3, nx: 0, ny: 1, h: 0 }];
  }
  sampleEmojiContour(currentEmoji);

  function spawnSpark(pow, maxH) {
    const pool = rimPts.filter((p) => p.h <= maxH);
    const pt = (pool.length ? pool : rimPts)[Math.floor(Math.random() * (pool.length || rimPts.length))];
    const sp = 0.3 + 0.8 * pow;
    sparks.push({
      x: pt.x + pt.nx * 0.02,
      y: pt.y + pt.ny * 0.02,
      vx: pt.nx * (0.1 + Math.random() * 0.24) * sp + (Math.random() * 0.3 - 0.15),
      vy: -(0.3 + Math.random() * 0.55) * sp,
      age: 0,
      life: 0.55 + Math.random() * 0.65,
      size: 0.015 + Math.random() * 0.018,
      seed: Math.random() * 20,
      front: Math.random() < 0.65
    });
  }

  function spawnWisp(pow, maxH) {
    const pool = rimPts.filter((p) => p.h <= maxH);
    const pt = (pool.length ? pool : rimPts)[Math.floor(Math.random() * (pool.length || rimPts.length))];
    wisps.push({
      x: pt.x + pt.nx * 0.02,
      y: pt.y + pt.ny * 0.02,
      vx: pt.nx * 0.08,
      vy: -(0.24 + Math.random() * 0.35) * (0.6 + 0.8 * pow),
      age: 0,
      life: 0.4 + Math.random() * 0.35,
      w: (0.06 + Math.random() * 0.06) * (0.6 + 0.7 * pow),
      h: (0.15 + Math.random() * 0.18) * (0.55 + 0.85 * pow),
      seed: Math.random() * 20
    });
  }

  function recordStroke() {
    const now = performance.now() / 1000;
    combo = now - lastStrike > 2.4 ? 1 : combo + 1;
    lastStrike = now;
    timestamps.push(now);
    timestamps = timestamps.filter((t) => now - t <= 3.0);
    const kpm = Math.round((timestamps.length / 3.0) * 60);
    intensity = Math.min(1, intensity * 0.3 + Math.min(1, kpm / 190) * 0.7);
    kpmEl.textContent = `${kpm} KPM · x${combo}`;

    if (vfxTheme === "fire") {
      const rh = Math.min(1, 0.35 + intensity * 0.8);
      for (let i = 0; i < 6; i++) spawnSpark(Math.max(0.2, intensity), rh);
      for (let i = 0; i < 2; i++) spawnWisp(Math.max(0.2, intensity), rh);
    } else if (vfxTheme === "woodenFish") {
      const crit = intensity > 0.75 && combo % 15 === 0;
      merit += crit ? 99 : 1;
      playWoodTap();
      bursts.push({
        text: crit ? (lang === "zh" ? "✨ 功德暴击 +99" : "✨ Merit +99!") : (lang === "zh" ? "功德 +1" : "Merit +1"),
        x: 48 + (Math.random() * 18 - 9),
        y: -8,
        dx: Math.random() * 18 - 8,
        dy: crit ? -84 : -58,
        born: now,
        life: crit ? 1.3 : 0.95,
        scale: crit ? 1.2 : 1.0
      });
      kpmEl.textContent = `${kpm} KPM · ${lang === "zh" ? "功德" : "Merit"} ${merit}`;
    } else if (vfxTheme === "confetti") {
      fireConfetti();
    }
  }

  function fireConfetti() {
    const cols = ["#EF4444", "#F97316", "#FACC15", "#22C55E", "#06B6D4", "#3B82F6", "#A855F7", "#EC4899"];
    confetti = Array.from({ length: 42 }, (_, i) => ({
      c: cols[i % cols.length],
      sx: Math.random() * 60 - 30,
      vx: Math.random() * 240 - 120,
      vy: -90 - Math.random() * 110,
      sp: Math.random() * 14 - 7,
      w: 5 + Math.random() * 4,
      h: 8 + Math.random() * 5
    }));
    confettiAt = performance.now() / 1000;
  }

  // Controls binding
  document.querySelectorAll("#hero-avatars .av-btn").forEach((b) => {
    b.onclick = () => {
      document.querySelectorAll("#hero-avatars .av-btn").forEach((x) => x.classList.remove("active"));
      b.classList.add("active");
      currentEmoji = b.dataset.em;
      petEmojiEl.textContent = currentEmoji;
      sampleEmojiContour(currentEmoji);
      recordStroke();
    };
  });

  document.querySelectorAll("#hero-vfx-tabs .vfx-pill").forEach((b) => {
    b.onclick = () => {
      document.querySelectorAll("#hero-vfx-tabs .vfx-pill").forEach((x) => x.classList.remove("active"));
      b.classList.add("active");
      vfxTheme = b.dataset.vfx;
      if (vfxTheme === "confetti") {
        fireConfetti();
      } else {
        for (let i = 0; i < 7; i++) setTimeout(recordStroke, i * 75);
      }
    };
  });

  const petSayLinesZh = ["摸摸头，今天也要闪闪发光呀 ❤️", "有我在，DDL 一个都不会漏掉！🐾", "敲击键盘，看我为你燃起烈火 🔥", "木鱼一响，烦恼退散，功德圆满 ✨"];
  const petSayLinesEn = ["Purr~ Let's make today awesome! ❤️", "I'll watch every DDL for you! 🐾", "Type faster and watch me blaze! 🔥", "Tap the wooden fish for peace & merit ✨"];
  let petSayIdx = 0;

  petBox.onclick = () => {
    const arr = lang === "zh" ? petSayLinesZh : petSayLinesEn;
    bubbleEl.textContent = arr[petSayIdx++ % arr.length];
    recordStroke();
  };

  let simTimer = null;
  document.getElementById("hero-burst-btn").onclick = () => {
    if (simTimer) clearInterval(simTimer);
    if (vfxTheme === "confetti") fireConfetti();
    let n = 0;
    simTimer = setInterval(() => {
      recordStroke();
      if (++n >= 30) clearInterval(simTimer);
    }, 75);
  };

  window.addEventListener("keydown", (e) => {
    if (!e.repeat) recordStroke();
  });
  document.getElementById("hero-type-input").addEventListener("input", () => recordStroke());

  // 60fps Dual-Layer Hero Render Loop
  let lastSec = performance.now() / 1000;
  let sparkAcc = 0;

  function tickHero(ms) {
    const t = ms / 1000;
    const dt = Math.min(0.05, Math.max(0.001, t - lastSec));
    lastSec = t;

    // Gentle decay back to ambient sparks when idle
    timestamps = timestamps.filter((x) => t - x <= 3.0);
    if (!timestamps.length) {
      const floorP = vfxTheme === "fire" ? 0.12 : 0.16;
      intensity = Math.max(floorP, intensity * 0.96);
    }

    // Pet idle breathing
    const sy = 1 + 0.028 * Math.sin(t * 2.6);
    const sx = 1 - 0.014 * Math.sin(t * 2.6);
    petEmojiEl.style.transform = `scale(${sx}, ${sy})`;

    const ps = 128;
    const cx = 135, cy = 135;
    const bctx = backCv.getContext("2d");
    const fctx = frontCv.getContext("2d");
    bctx.clearRect(0, 0, 270, 270);
    fctx.clearRect(0, 0, 270, 270);

    if (vfxTheme === "fire") {
      sparkAcc += (7 + 55 * Math.pow(intensity, 1.3)) * dt;
      while (sparkAcc >= 1) {
        sparkAcc -= 1;
        spawnSpark(intensity, Math.min(1, 0.3 + intensity * 0.85));
      }

      sparks = sparks.filter((s) => {
        s.age += dt;
        if (s.age >= s.life) return false;
        s.vx += (Math.sin(s.y * 9 - t * 6.5 + s.seed) * 0.7 - s.x * 0.35) * dt;
        s.vy -= (0.65 + 0.9 * intensity) * dt;
        s.x += s.vx * dt;
        s.y += s.vy * dt;
        return true;
      });
      wisps = wisps.filter((w) => {
        w.age += dt;
        if (w.age >= w.life) return false;
        w.x += (w.vx + Math.sin(w.age * 10 + w.seed) * 0.25 - w.x * 0.5) * dt;
        w.y += w.vy * dt;
        return true;
      });

      bctx.save();
      bctx.globalCompositeOperation = "lighter";
      const gr = ps * (0.42 + 0.44 * intensity);
      const rg = bctx.createRadialGradient(cx, cy + 8, 10, cx, cy + 8, gr);
      rg.addColorStop(0, `rgba(255, 108, 16, ${0.14 + 0.32 * intensity})`);
      rg.addColorStop(1, "rgba(0,0,0,0)");
      bctx.fillStyle = rg;
      bctx.beginPath(); bctx.arc(cx, cy + 8, gr, 0, Math.PI * 2); bctx.fill();

      if (intensity > 0.15) {
        const cp = Math.min(1, (intensity - 0.15) / 0.85);
        drawFlameCorona(bctx, cx, cy, ps, t, cp, 0.06 + 0.18 * cp, 0.05 + 0.22 * cp, 1.0, 0, `rgba(242, 56, 8, ${0.38 + 0.38 * cp})`);
        drawFlameCorona(bctx, cx, cy, ps, t * 1.18, cp, 0.04 + 0.12 * cp, 0.03 + 0.15 * cp, 1.35, 2.1, `rgba(255, 168, 28, ${0.42 + 0.42 * cp})`);
        drawFlameCorona(bctx, cx, cy, ps, t * 1.35, cp, 0.018 + 0.05 * cp, 0.015 + 0.07 * cp, 1.7, 4.2, `rgba(255, 242, 178, ${0.28 + 0.45 * cp})`);
      }

      for (const w of wisps) {
        const p = w.age / w.life;
        const al = Math.min(1, p / 0.2) * Math.pow(1 - p, 1.2) * 0.85;
        const wx = cx + w.x * ps, wy = cy + w.y * ps;
        const ww = w.w * ps * (1 - 0.4 * p), wh = w.h * ps;
        const bend = Math.sin(w.age * 10 + w.seed) * ww * 0.8;
        bctx.fillStyle = p < 0.4 ? `rgba(255, 210, 80, ${al})` : `rgba(255, 90, 15, ${al})`;
        bctx.beginPath();
        bctx.moveTo(wx, wy + wh * 0.3);
        bctx.quadraticCurveTo(wx - ww, wy, wx + bend, wy - wh * 0.65);
        bctx.quadraticCurveTo(wx + ww, wy, wx, wy + wh * 0.3);
        bctx.fill();
      }
      for (const s of sparks) if (!s.front) drawSpark(bctx, cx, cy, ps, s);
      bctx.restore();

      fctx.save();
      fctx.globalCompositeOperation = "lighter";
      for (const s of sparks) if (s.front) drawSpark(fctx, cx, cy, ps, s);
      fctx.restore();
    } else if (vfxTheme === "woodenFish") {
      // Glazed 5-color lotus nimbus + natural camphor wood & walnut stand
      const glazed = [[255, 219, 117], [255, 158, 92], [245, 122, 158], [117, 224, 204], [143, 199, 255], [255, 219, 117]];
      bctx.save();
      bctx.globalCompositeOperation = "lighter";
      const haloR = ps * (0.45 + 0.08 * intensity) * (1 + 0.025 * Math.sin(t * 2.4));
      for (let i = 0; i < 8; i++) {
        const ba = t * 0.35 + (i * Math.PI * 2) / 8;
        const sp = (Math.PI / 8) * 0.86;
        const tipR = haloR * (1.18 + 0.04 * Math.sin(t * 3 + i));
        const rgb = glazed[i % 5];
        bctx.fillStyle = `rgba(${rgb.join(",")}, 0.22)`;
        bctx.beginPath();
        bctx.moveTo(cx + Math.cos(ba - sp) * haloR * 0.92, cy + Math.sin(ba - sp) * haloR * 0.92);
        bctx.quadraticCurveTo(cx + Math.cos(ba) * tipR, cy + Math.sin(ba) * tipR, cx + Math.cos(ba + sp) * haloR * 0.92, cy + Math.sin(ba + sp) * haloR * 0.92);
        bctx.fill();
      }
      if (bctx.createConicGradient) {
        for (const [lw, op] of [[13, 0.25], [5, 0.48], [1.8, 0.88]]) {
          const cg = bctx.createConicGradient(t * 0.6, cx, cy);
          glazed.forEach((rgb, i) => cg.addColorStop(i / 5, `rgba(${rgb.join(",")}, ${op})`));
          bctx.strokeStyle = cg;
          bctx.lineWidth = lw;
          bctx.beginPath(); bctx.arc(cx, cy, haloR, 0, Math.PI * 2); bctx.stroke();
        }
      }
      bctx.restore();

      // Foreground Wooden Fish on Dark Walnut Stand
      const dtHit = t - lastStrike;
      const hitAng = ((24 + (dtHit < 0.12 ? (1 - dtHit / 0.12) * -40 : 0)) * Math.PI) / 180;
      const ox = cx + 48, oy = cy + 32;
      fctx.save();
      fctx.translate(ox, oy);
      fctx.fillStyle = "#5C3D24";
      fctx.beginPath();
      fctx.moveTo(-17, 9.5); fctx.quadraticCurveTo(0, 11, 17, 9.5); fctx.lineTo(14.5, 15); fctx.lineTo(-14.5, 15); fctx.closePath();
      fctx.fill();
      const wg = fctx.createRadialGradient(-5, -6, 2, 0, 0, 26);
      wg.addColorStop(0, "#E0C294"); wg.addColorStop(0.5, "#BD9161"); wg.addColorStop(1, "#634226");
      fctx.fillStyle = wg;
      fctx.beginPath(); fctx.ellipse(0, 0, 18, 12.5, 0, 0, Math.PI * 2); fctx.fill();
      fctx.strokeStyle = "#361F0F"; fctx.lineWidth = 2.3; fctx.lineCap = "round";
      fctx.beginPath(); fctx.moveTo(-15, 2); fctx.quadraticCurveTo(-4, 5, 6, 1); fctx.stroke();
      fctx.fillStyle = "#361F0F"; fctx.beginPath(); fctx.arc(6.2, 1, 2.6, 0, Math.PI * 2); fctx.fill();

      fctx.translate(21, -15); fctx.rotate(hitAng);
      fctx.fillStyle = "#8C633D"; fctx.fillRect(-18, -1.4, 18, 2.8);
      fctx.fillStyle = "#AD8559"; fctx.beginPath(); fctx.ellipse(-20, 0, 5.2, 4.2, 0, 0, Math.PI * 2); fctx.fill();
      fctx.restore();
    } else if (vfxTheme === "lightning") {
      bctx.save();
      bctx.globalCompositeOperation = "lighter";
      const seed = Math.floor(t * 18);
      const arcs = Math.max(3, Math.round(3 + intensity * 5));
      for (let a = 0; a < arcs; a++) {
        const sb = Math.floor(seed * 7 + a * (BIN / arcs)) % BIN;
        bctx.beginPath();
        for (let s = 0; s <= 12; s++) {
          const jit = Math.sin(seed * 13.7 + a * 31 + s * 17) * (0.04 + 0.08 * intensity) * Math.sin((s / 12) * Math.PI);
          const idx = (sb + s) % BIN;
          const ang = (idx / BIN) * Math.PI * 2;
          const r = (contourRadii[idx] + 0.04 + jit) * ps;
          const px = cx + Math.cos(ang) * r, py = cy + Math.sin(ang) * r;
          if (s === 0) bctx.moveTo(px, py); else bctx.lineTo(px, py);
        }
        for (const [col, lw] of [["rgba(140,64,255,0.45)", 6], ["rgba(34,211,238,0.85)", 2.6], ["#fff", 1.1]]) {
          bctx.strokeStyle = col; bctx.lineWidth = lw; bctx.stroke();
        }
      }
      bctx.restore();
    } else if (vfxTheme === "sakura") {
      for (let i = 0; i < 12; i++) {
        const ang = t * (1.5 + intensity * 2) + (i * Math.PI * 2) / 12;
        const target = Math.sin(ang) >= 0 ? fctx : bctx;
        const ox = Math.cos(ang) * ps * 0.48;
        const oy = Math.sin(ang) * ps * 0.19 - ox * 0.22;
        target.save();
        target.translate(cx + ox, cy + oy);
        target.rotate(t * 3 + i);
        target.fillStyle = i % 2 === 0 ? "rgba(255,158,204,0.88)" : "rgba(255,232,145,0.88)";
        target.beginPath(); target.ellipse(0, 0, 5.5, 3.2, 0, 0, Math.PI * 2); target.fill();
        target.restore();
      }
    }

    // Gilded Weibei/Kai Calligraphy Bursts ("功德 +1")
    bursts = bursts.filter((b) => {
      const p = (t - b.born) / b.life;
      if (p >= 1) return false;
      const eased = 1 - Math.pow(1 - p, 2);
      const bx = cx + b.x + b.dx * eased;
      const by = cy + b.y + b.dy * eased;
      const al = p < 0.65 ? 1 : 1 - (p - 0.65) / 0.35;
      fctx.save();
      fctx.globalAlpha = al;
      const sz = Math.round(18 * b.scale);
      fctx.font = `700 ${sz}px "Weibei SC", "STKaiti", "KaiTi", serif`;
      fctx.textAlign = "center";
      const g = fctx.createLinearGradient(bx, by - 10, bx, by + 10);
      g.addColorStop(0, "#FFEAB3");
      g.addColorStop(0.52, "#E5AC44");
      g.addColorStop(1, "#B97318");
      fctx.shadowColor = "rgba(229, 172, 68, 0.55)";
      fctx.shadowBlur = 8;
      fctx.fillStyle = g;
      fctx.fillText(b.text, bx, by);
      fctx.restore();
      return true;
    });

    // Confetti shower
    if (confetti.length) {
      const dtc = t - confettiAt;
      if (dtc > 2.6) confetti = [];
      else {
        const fade = dtc < 1.8 ? 1 : 1 - (dtc - 1.8) / 0.8;
        for (const pc of confetti) {
          const x = cx + pc.sx + pc.vx * dtc * 0.6;
          const y = cy - 20 + pc.vy * dtc + 0.5 * 210 * dtc * dtc;
          fctx.save();
          fctx.globalAlpha = Math.max(0, fade);
          fctx.translate(x, y);
          fctx.rotate(pc.sp * dtc);
          fctx.fillStyle = pc.c;
          fctx.fillRect(-pc.w / 2, -pc.h / 2, pc.w, pc.h);
          fctx.restore();
        }
      }
    }

    requestAnimationFrame(tickHero);
  }

  function drawFlameCorona(ctx, cx, cy, ps, t, cov, rAmp, upLift, fScale, phase, fill) {
    const thr = 1.0 - Math.min(1, cov * 1.15) * 2.15;
    const pts = [];
    for (let k = 0; k < BIN; k++) {
      const a = (k / BIN) * Math.PI * 2;
      const sinA = Math.sin(a), cosA = Math.cos(a);
      const env = Math.min(1, Math.max(0, (sinA - thr) / 0.55));
      const cl = sinA * 4.2 * fScale + t * (6.8 + 5 * cov) + phase;
      const raw = Math.max(0, 0.52 + 0.27 * Math.sin(cl + cosA * 2.4) + 0.13 * Math.sin(cl * 1.9 - a * 4 + 1.3) + 0.08 * Math.sin(cl * 3.3 + a * 7 - t * 4));
      const tg = Math.pow(raw, 1.55) * env;
      const r = contourRadii[k] + rAmp * (0.22 * env + 1.05 * tg);
      const px = Math.cos(a) * r + Math.sin(t * 7.5 + sinA * 5 + phase) * 0.02 * tg;
      const py = Math.sin(a) * r - upLift * tg * Math.max(0.15, 0.65 - 0.5 * sinA);
      pts.push({ x: cx + px * ps, y: cy + py * ps });
    }
    ctx.beginPath();
    ctx.moveTo((pts[BIN - 1].x + pts[0].x) * 0.5, (pts[BIN - 1].y + pts[0].y) * 0.5);
    for (let i = 0; i < BIN; i++) {
      const c = pts[i], n = pts[(i + 1) % BIN];
      ctx.quadraticCurveTo(c.x, c.y, (c.x + n.x) * 0.5, (c.y + n.y) * 0.5);
    }
    ctx.closePath();
    ctx.fillStyle = fill;
    ctx.fill();
  }

  function drawSpark(ctx, cx, cy, ps, s) {
    const p = s.age / s.life;
    const al = Math.min(1, p / 0.14) * Math.pow(1 - p, 0.85) * (0.55 + 0.45 * Math.sin(s.age * 20 + s.seed));
    if (al <= 0.03) return;
    const x = cx + s.x * ps, y = cy + s.y * ps;
    const tx = cx + (s.x - s.vx * 0.055) * ps, ty = cy + (s.y - s.vy * 0.055) * ps;
    const r = Math.max(1.3, s.size * ps * (1 - 0.3 * p));
    ctx.strokeStyle = `rgba(255, 132, 24, ${al * 0.85})`;
    ctx.lineWidth = r * 1.3;
    ctx.lineCap = "round";
    ctx.beginPath(); ctx.moveTo(tx, ty); ctx.lineTo(x, y); ctx.stroke();

    const rg = ctx.createRadialGradient(x, y, 0.2, x, y, r * 3.2);
    rg.addColorStop(0, `rgba(255, 160, 40, ${al * 0.65})`);
    rg.addColorStop(1, "rgba(0,0,0,0)");
    ctx.fillStyle = rg;
    ctx.beginPath(); ctx.arc(x, y, r * 3.2, 0, Math.PI * 2); ctx.fill();

    ctx.fillStyle = `rgba(255, 248, 208, ${Math.min(1, al * 1.2)})`;
    ctx.beginPath(); ctx.arc(x, y, r * 0.78, 0, Math.PI * 2); ctx.fill();
  }

  requestAnimationFrame(tickHero);
})();
