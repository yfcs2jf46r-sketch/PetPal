// Refined Cutout Studio & Local Smart Background Removal for PetPal Windows

export class CutoutStudioController {
  constructor({ onChange }) {
    this.onChange = onChange || (() => {});
    this.sourceCanvas = document.createElement("canvas"); // 1:1 Original (post-ROI crop)
    this.workCanvas = document.createElement("canvas");   // Editable Cutout RGBA
    this.undoStack = [];
    this.redoStack = [];
    this.maxHistory = 35;

    this.tool = "eraser"; // 'eraser' | 'restore' | 'wand' | 'lassoKeep' | 'lassoErase' | 'pan'
    this.brushSize = 24;
    this.tolerance = 32;
    this.contiguous = true;
    this.showGhost = true;
    this.zoom = 1.0;
    this.panX = 0;
    this.panY = 0;
    this.hasImage = false;
  }

  async loadFromDataUrl(dataUrl, autoCutout = true) {
    const img = await loadImage(dataUrl);
    const maxDim = 768;
    const scale = Math.min(1, maxDim / Math.max(img.width, img.height));
    const w = Math.max(32, Math.round(img.width * scale));
    const h = Math.max(32, Math.round(img.height * scale));

    this.sourceCanvas.width = w;
    this.sourceCanvas.height = h;
    const sctx = this.sourceCanvas.getContext("2d", { willReadFrequently: true });
    sctx.clearRect(0, 0, w, h);
    sctx.drawImage(img, 0, 0, w, h);

    this.workCanvas.width = w;
    this.workCanvas.height = h;
    const wctx = this.workCanvas.getContext("2d", { willReadFrequently: true });
    wctx.clearRect(0, 0, w, h);
    wctx.drawImage(this.sourceCanvas, 0, 0);

    this.undoStack = [];
    this.redoStack = [];
    this.zoom = 1.0;
    this.panX = 0;
    this.panY = 0;
    this.hasImage = true;

    if (autoCutout) {
      this.autoRemoveBackground();
    } else {
      this._pushUndoSnapshot();
      this.onChange();
    }
  }

  _pushUndoSnapshot() {
    if (!this.hasImage) return;
    const ctx = this.workCanvas.getContext("2d", { willReadFrequently: true });
    const snap = ctx.getImageData(0, 0, this.workCanvas.width, this.workCanvas.height);
    this.undoStack.push(snap);
    if (this.undoStack.length > this.maxHistory) this.undoStack.shift();
    this.redoStack = [];
  }

  undo() {
    if (this.undoStack.length <= 1) return;
    const cur = this.undoStack.pop();
    this.redoStack.push(cur);
    const prev = this.undoStack[this.undoStack.length - 1];
    this.workCanvas.getContext("2d").putImageData(prev, 0, 0);
    this.onChange();
  }

  redo() {
    if (!this.redoStack.length) return;
    const next = this.redoStack.pop();
    this.undoStack.push(next);
    this.workCanvas.getContext("2d").putImageData(next, 0, 0);
    this.onChange();
  }

  resetToOriginal() {
    if (!this.hasImage) return;
    const wctx = this.workCanvas.getContext("2d");
    wctx.clearRect(0, 0, this.workCanvas.width, this.workCanvas.height);
    wctx.drawImage(this.sourceCanvas, 0, 0);
    this._pushUndoSnapshot();
    this.onChange();
  }

  // Crop ROI rectangle (normalized 0..1) on original & re-run smart cutout
  cropNormalizedRect(nx, ny, nw, nh) {
    if (!this.hasImage || nw < 0.04 || nh < 0.04) return;
    const sw = this.sourceCanvas.width;
    const sh = this.sourceCanvas.height;
    const rx = Math.max(0, Math.round(nx * sw));
    const ry = Math.max(0, Math.round(ny * sh));
    const rw = Math.min(sw - rx, Math.max(16, Math.round(nw * sw)));
    const rh = Math.min(sh - ry, Math.max(16, Math.round(nh * sh)));

    const tmp = document.createElement("canvas");
    tmp.width = rw;
    tmp.height = rh;
    tmp.getContext("2d").drawImage(this.sourceCanvas, rx, ry, rw, rh, 0, 0, rw, rh);

    this.sourceCanvas.width = rw;
    this.sourceCanvas.height = rh;
    this.sourceCanvas.getContext("2d").drawImage(tmp, 0, 0);

    this.workCanvas.width = rw;
    this.workCanvas.height = rh;
    this.workCanvas.getContext("2d").drawImage(tmp, 0, 0);

    this.undoStack = [];
    this.redoStack = [];
    this.autoRemoveBackground();
  }

  // Smart corner/border background flood matting + soft alpha anti-alias feathering
  autoRemoveBackground(seedPointNorm = null) {
    if (!this.hasImage) return;
    const w = this.sourceCanvas.width;
    const h = this.sourceCanvas.height;
    const sctx = this.sourceCanvas.getContext("2d", { willReadFrequently: true });
    const imgData = sctx.getImageData(0, 0, w, h);
    const d = imgData.data;

    // If image already has significant transparency, keep it as-is
    let transparentCount = 0;
    for (let i = 3; i < d.length; i += 16) {
      if (d[i] < 40) transparentCount++;
    }
    if (transparentCount > (w * h) / 32 && !seedPointNorm) {
      this.workCanvas.getContext("2d").putImageData(imgData, 0, 0);
      this._pushUndoSnapshot();
      this.onChange();
      return;
    }

    if (seedPointNorm) {
      // Point-click foreground subject isolation: keep contiguous foreground cluster around clicked point & remove border background
      this._isolateSubjectAroundPoint(imgData, Math.round(seedPointNorm.x * (w - 1)), Math.round(seedPointNorm.y * (h - 1)));
    } else {
      // Sample border pixels to find dominant background colors & flood-fill inward
      const visited = new Uint8Array(w * h);
      const queue = new Int32Array(w * h);
      let qHead = 0;
      let qTail = 0;

      const corners = [
        0,
        w - 1,
        (h - 1) * w,
        (h - 1) * w + (w - 1),
        Math.floor(w / 2),
        (h - 1) * w + Math.floor(w / 2)
      ];
      const bgColors = corners.map((idx) => [d[idx * 4], d[idx * 4 + 1], d[idx * 4 + 2]]);
      const tolSq = Math.pow(38, 2) * 3;

      const matchesBg = (idx) => {
        const r = d[idx * 4], g = d[idx * 4 + 1], b = d[idx * 4 + 2];
        for (const [br, bg, bb] of bgColors) {
          const dist = (r - br) * (r - br) + (g - bg) * (g - bg) + (b - bb) * (b - bb);
          if (dist <= tolSq) return true;
        }
        return false;
      };

      const enqueueBorder = (x, y) => {
        const idx = y * w + x;
        if (!visited[idx] && matchesBg(idx)) {
          visited[idx] = 1;
          queue[qTail++] = idx;
        }
      };

      for (let x = 0; x < w; x++) {
        enqueueBorder(x, 0);
        enqueueBorder(x, h - 1);
      }
      for (let y = 0; y < h; y++) {
        enqueueBorder(0, y);
        enqueueBorder(w - 1, y);
      }

      while (qHead < qTail) {
        const idx = queue[qHead++];
        d[idx * 4 + 3] = 0;
        const x = idx % w;
        const y = (idx - x) / w;
        if (x > 0 && !visited[idx - 1] && matchesBg(idx - 1)) { visited[idx - 1] = 1; queue[qTail++] = idx - 1; }
        if (x < w - 1 && !visited[idx + 1] && matchesBg(idx + 1)) { visited[idx + 1] = 1; queue[qTail++] = idx + 1; }
        if (y > 0 && !visited[idx - w] && matchesBg(idx - w)) { visited[idx - w] = 1; queue[qTail++] = idx - w; }
        if (y < h - 1 && !visited[idx + w] && matchesBg(idx + w)) { visited[idx + w] = 1; queue[qTail++] = idx + w; }
      }
    }

    this.workCanvas.getContext("2d").putImageData(imgData, 0, 0);
    this.defringe(false);
    this._pushUndoSnapshot();
    this.onChange();
  }

  _isolateSubjectAroundPoint(imgData, sx, sy) {
    const w = imgData.width;
    const h = imgData.height;
    const d = imgData.data;
    // First remove border background, then keep only the connected foreground component containing (sx, sy)
    const borderBg = [d[0], d[1], d[2]];
    const tolSq = 40 * 40 * 3;
    const visitedBg = new Uint8Array(w * h);
    const q = new Int32Array(w * h);
    let qh = 0, qt = 0;
    const tryBg = (idx) => {
      if (visitedBg[idx]) return;
      const dr = d[idx * 4] - borderBg[0], dg = d[idx * 4 + 1] - borderBg[1], db = d[idx * 4 + 2] - borderBg[2];
      if (dr * dr + dg * dg + db * db <= tolSq) {
        visitedBg[idx] = 1;
        q[qt++] = idx;
      }
    };
    for (let x = 0; x < w; x++) { tryBg(x); tryBg((h - 1) * w + x); }
    for (let y = 0; y < h; y++) { tryBg(y * w); tryBg(y * w + w - 1); }
    while (qh < qt) {
      const idx = q[qh++];
      d[idx * 4 + 3] = 0;
      const x = idx % w, y = (idx - x) / w;
      if (x > 0) tryBg(idx - 1);
      if (x < w - 1) tryBg(idx + 1);
      if (y > 0) tryBg(idx - w);
      if (y < h - 1) tryBg(idx + w);
    }

    const seedIdx = Math.max(0, Math.min(w * h - 1, sy * w + sx));
    if (d[seedIdx * 4 + 3] === 0) return;
    const keep = new Uint8Array(w * h);
    qh = 0; qt = 0;
    keep[seedIdx] = 1;
    q[qt++] = seedIdx;
    while (qh < qt) {
      const idx = q[qh++];
      const x = idx % w, y = (idx - x) / w;
      const check = (nIdx) => {
        if (!keep[nIdx] && d[nIdx * 4 + 3] > 20) {
          keep[nIdx] = 1;
          q[qt++] = nIdx;
        }
      };
      if (x > 0) check(idx - 1);
      if (x < w - 1) check(idx + 1);
      if (y > 0) check(idx - w);
      if (y < h - 1) check(idx + w);
    }
    for (let i = 0; i < w * h; i++) {
      if (!keep[i]) d[i * 4 + 3] = 0;
    }
  }

  // Soft Eraser & 1:1 Source Restore Brush stroke
  paintStroke(x0, y0, x1, y1, mode /* 'eraser' | 'restore' */) {
    if (!this.hasImage) return;
    const ctx = this.workCanvas.getContext("2d");
    const r = Math.max(2, this.brushSize / 2);
    const dist = Math.hypot(x1 - x0, y1 - y0);
    const steps = Math.max(1, Math.ceil(dist / Math.max(1, r * 0.35)));

    for (let i = 0; i <= steps; i++) {
      const t = i / steps;
      const cx = x0 + (x1 - x0) * t;
      const cy = y0 + (y1 - y0) * t;

      if (mode === "eraser") {
        ctx.save();
        ctx.globalCompositeOperation = "destination-out";
        const g = ctx.createRadialGradient(cx, cy, r * 0.25, cx, cy, r);
        g.addColorStop(0, "rgba(0,0,0,1)");
        g.addColorStop(1, "rgba(0,0,0,0)");
        ctx.fillStyle = g;
        ctx.beginPath();
        ctx.arc(cx, cy, r, 0, Math.PI * 2);
        ctx.fill();
        ctx.restore();
      } else {
        ctx.save();
        ctx.beginPath();
        ctx.arc(cx, cy, r * 0.85, 0, Math.PI * 2);
        ctx.clip();
        ctx.globalCompositeOperation = "source-over";
        ctx.drawImage(this.sourceCanvas, 0, 0);
        ctx.restore();
      }
    }
  }

  finishStroke() {
    this._pushUndoSnapshot();
    this.onChange();
  }

  // Magic Wand erase (contiguous flood or global color match)
  magicWandAt(px, py) {
    if (!this.hasImage) return;
    const w = this.workCanvas.width;
    const h = this.workCanvas.height;
    const x0 = Math.round(px);
    const y0 = Math.round(py);
    if (x0 < 0 || x0 >= w || y0 < 0 || y0 >= h) return;

    const ctx = this.workCanvas.getContext("2d", { willReadFrequently: true });
    const img = ctx.getImageData(0, 0, w, h);
    const d = img.data;
    const seed = (y0 * w + x0) * 4;
    if (d[seed + 3] === 0) return;

    const sr = d[seed], sg = d[seed + 1], sb = d[seed + 2];
    const tolSq = this.tolerance * this.tolerance * 3;
    const match = (idx) => {
      const o = idx * 4;
      if (d[o + 3] === 0) return false;
      const dr = d[o] - sr, dg = d[o + 1] - sg, db = d[o + 2] - sb;
      return dr * dr + dg * dg + db * db <= tolSq;
    };

    if (this.contiguous) {
      const vis = new Uint8Array(w * h);
      const q = new Int32Array(w * h);
      let qh = 0, qt = 0;
      const sIdx = y0 * w + x0;
      vis[sIdx] = 1;
      q[qt++] = sIdx;
      while (qh < qt) {
        const idx = q[qh++];
        d[idx * 4 + 3] = 0;
        const x = idx % w, y = (idx - x) / w;
        if (x > 0 && !vis[idx - 1] && match(idx - 1)) { vis[idx - 1] = 1; q[qt++] = idx - 1; }
        if (x < w - 1 && !vis[idx + 1] && match(idx + 1)) { vis[idx + 1] = 1; q[qt++] = idx + 1; }
        if (y > 0 && !vis[idx - w] && match(idx - w)) { vis[idx - w] = 1; q[qt++] = idx - w; }
        if (y < h - 1 && !vis[idx + w] && match(idx + w)) { vis[idx + w] = 1; q[qt++] = idx + w; }
      }
    } else {
      for (let i = 0; i < w * h; i++) {
        if (match(i)) d[i * 4 + 3] = 0;
      }
    }

    ctx.putImageData(img, 0, 0);
    this._pushUndoSnapshot();
    this.onChange();
  }

  // Polygon Lasso Keep or Lasso Erase
  applyLasso(points, keepInside = true) {
    if (!this.hasImage || points.length < 3) return;
    const ctx = this.workCanvas.getContext("2d");
    ctx.save();
    ctx.beginPath();
    ctx.moveTo(points[0].x, points[0].y);
    for (let i = 1; i < points.length; i++) ctx.lineTo(points[i].x, points[i].y);
    ctx.closePath();
    ctx.globalCompositeOperation = keepInside ? "destination-in" : "destination-out";
    ctx.fillStyle = "#000";
    ctx.fill();
    ctx.restore();
    this._pushUndoSnapshot();
    this.onChange();
  }

  // 1-Click Defringe: erode 1px bright halo fringe on alpha boundary
  defringe(recordUndo = true) {
    if (!this.hasImage) return;
    const w = this.workCanvas.width;
    const h = this.workCanvas.height;
    const ctx = this.workCanvas.getContext("2d", { willReadFrequently: true });
    const img = ctx.getImageData(0, 0, w, h);
    const d = img.data;
    const origAlpha = new Uint8ClampedArray(w * h);
    for (let i = 0; i < w * h; i++) origAlpha[i] = d[i * 4 + 3];

    for (let y = 1; y < h - 1; y++) {
      for (let x = 1; x < w - 1; x++) {
        const idx = y * w + x;
        const a = origAlpha[idx];
        if (a === 0) continue;
        const minNeighbor = Math.min(
          origAlpha[idx - 1],
          origAlpha[idx + 1],
          origAlpha[idx - w],
          origAlpha[idx + w]
        );
        if (minNeighbor < 30) {
          d[idx * 4 + 3] = Math.round(a * 0.42);
        } else if (minNeighbor < 160) {
          d[idx * 4 + 3] = Math.round(a * 0.80);
        }
      }
    }
    ctx.putImageData(img, 0, 0);
    if (recordUndo) {
      this._pushUndoSnapshot();
      this.onChange();
    }
  }

  // Export tightly trimmed transparent PNG data URL
  exportTrimmedDataUrl() {
    if (!this.hasImage) return null;
    const w = this.workCanvas.width;
    const h = this.workCanvas.height;
    const ctx = this.workCanvas.getContext("2d", { willReadFrequently: true });
    const d = ctx.getImageData(0, 0, w, h).data;
    let minX = w, minY = h, maxX = 0, maxY = 0, found = false;
    for (let y = 0; y < h; y++) {
      for (let x = 0; x < w; x++) {
        if (d[(y * w + x) * 4 + 3] > 15) {
          found = true;
          if (x < minX) minX = x;
          if (x > maxX) maxX = x;
          if (y < minY) minY = y;
          if (y > maxY) maxY = y;
        }
      }
    }
    if (!found) return this.workCanvas.toDataURL("image/png");
    const pad = 6;
    minX = Math.max(0, minX - pad);
    minY = Math.max(0, minY - pad);
    maxX = Math.min(w - 1, maxX + pad);
    maxY = Math.min(h - 1, maxY + pad);
    const tw = maxX - minX + 1;
    const th = maxY - minY + 1;
    const out = document.createElement("canvas");
    out.width = tw;
    out.height = th;
    out.getContext("2d").drawImage(this.workCanvas, minX, minY, tw, th, 0, 0, tw, th);
    return out.toDataURL("image/png");
  }
}

function loadImage(src) {
  return new Promise((resolve, reject) => {
    const img = new Image();
    img.onload = () => resolve(img);
    img.onerror = reject;
    img.src = src;
  });
}
