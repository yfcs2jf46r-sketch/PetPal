// PetPal Data Store, Date/Timeline Math, System Calendar (.ics), AI Goal Coach & 24-Style AI Image Generator
import { L, setLanguageSetting } from "./i18n.js";

export const URGENCY_COLORS = [
  { id: 0, hex: "#FF8A2B", nameKey: "color.0" }, // Orange (normal)
  { id: 1, hex: "#EF4444", nameKey: "color.1" }, // Red (urgent)
  { id: 2, hex: "#F59E0B", nameKey: "color.2" }, // Amber
  { id: 3, hex: "#3B82F6", nameKey: "color.3" }, // Blue
  { id: 4, hex: "#10B981", nameKey: "color.4" }, // Green
  { id: 5, hex: "#8B5CF6", nameKey: "color.5" }  // Purple
];

export const PRESET_EMOJIS = ["🐱", "🐶", "🐰", "🐼", "🦊", "🐹", "🐧", "🐻", "🐥", "🐲", "🦄", "🐙"];

export const MOOD_OPTIONS = ["😄", "🙂", "😐", "😫", "🔥"];

export const DEFAULT_DIMENSIONS = [
  { id: "dim-appearance", emoji: "✨", titleKey: "dim.default.appearance", customTitle: "", colorIdx: 5, order: 0 },
  { id: "dim-career", emoji: "💼", titleKey: "dim.default.career", customTitle: "", colorIdx: 3, order: 1 },
  { id: "dim-hobby", emoji: "🎨", titleKey: "dim.default.hobby", customTitle: "", colorIdx: 0, order: 2 },
  { id: "dim-health", emoji: "🏃", titleKey: "dim.default.health", customTitle: "", colorIdx: 4, order: 3 },
  { id: "dim-mind", emoji: "📚", titleKey: "dim.default.mind", customTitle: "", colorIdx: 2, order: 4 },
  { id: "dim-finance", emoji: "💰", titleKey: "dim.default.finance", customTitle: "", colorIdx: 1, order: 5 },
  { id: "dim-social", emoji: "❤️", titleKey: "dim.default.social", customTitle: "", colorIdx: 5, order: 6 },
  { id: "dim-lifestyle", emoji: "🏡", titleKey: "dim.default.lifestyle", customTitle: "", colorIdx: 4, order: 7 }
];

export const AI_ART_STYLES = [
  // 可爱萌系
  { id: "chibiSticker", cat: "cute", emoji: "🏷️", prompt: "chibi die-cut sticker style, thick clean outline, adorable big eyes, expressive, full body centered on solid pure white background" },
  { id: "plushie", cat: "cute", emoji: "🧸", prompt: "soft fluffy felt plush toy style, cozy wool texture, cute rounded proportions, studio lighting, full body centered on solid pure white background" },
  { id: "blindBox3D", cat: "cute", emoji: "🎁", prompt: "Pop Mart 3D vinyl blind-box toy render, smooth matte clay & glossy eyes, cute chibi proportions, Octane render, full body on pure white background" },
  { id: "claymation", cat: "cute", emoji: "🫧", prompt: "handmade stop-motion polymer clay figurine, tactile soft edges, charming pastel tones, full body centered on pure white background" },
  { id: "crayonBook", cat: "cute", emoji: "🖍️", prompt: "warm children's picture book illustration, soft oil pastel & colored pencil texture, gentle and cute, full body on pure white background" },
  { id: "mochiMinimal", cat: "cute", emoji: "🍡", prompt: "ultra-cute minimal kawaii doodle mascot, soft mochi round body, clean pastel flat fill, smooth lines, full body on pure white background" },
  // 动漫二次元
  { id: "ghibli", cat: "anime", emoji: "🌿", prompt: "Studio Ghibli inspired hand-painted anime character design, warm nostalgic watercolor cel shading, expressive, full body on pure white background" },
  { id: "celAnime", cat: "anime", emoji: "⚡", prompt: "modern Japanese anime key visual character, crisp cel shading, vibrant highlights, dynamic cute pose, full body centered on pure white background" },
  { id: "pixel16bit", cat: "anime", emoji: "👾", prompt: "crisp 32-bit retro pixel art sprite mascot, clean pixel cluster edges, vibrant palette, RPG companion pet, full body on pure white background" },
  { id: "gameConcept", cat: "anime", emoji: "🗡️", prompt: "fantasy RPG companion creature concept art, stylized hand-painted PBR texture, glowing accents, full body centered on pure white background" },
  { id: "americanToon", cat: "anime", emoji: "🎬", prompt: "classic Saturday morning cartoon mascot style, bold expressive linework, rubber-hose charm, vibrant colors, full body on pure white background" },
  { id: "comicPop", cat: "anime", emoji: "💥", prompt: "pop-art comic book illustration, halftone dot shading, bold ink contours, lively colors, full body centered on pure white background" },
  // 艺术插画
  { id: "watercolor", cat: "art", emoji: "🎨", prompt: "delicate transparent watercolor illustration, soft pigment bloom, artistic brush strokes, charming mascot, full body on pure white background" },
  { id: "inkWash", cat: "art", emoji: "🖌️", prompt: "traditional Chinese ink-wash & light mineral color painting (Shuimo), poetic brush strokes, cute spirit animal, full body on pure white background" },
  { id: "oilImpasto", cat: "art", emoji: "🖼️", prompt: "rich impressionist oil painting with visible impasto brush strokes, warm golden light, adorable pet portrait full body on pure white background" },
  { id: "ukiyoe", cat: "art", emoji: "🌊", prompt: "Japanese Ukiyo-e woodblock print aesthetic, decorative wave & cloud motifs, refined mineral pigments, cute mascot on pure white background" },
  { id: "paperCut", cat: "art", emoji: "✂️", prompt: "layered 3D paper-cut craft diorama style, crisp paper shadows, harmonious color layers, cute animal mascot full body on pure white background" },
  { id: "stainedGlass", cat: "art", emoji: " stained", prompt: "luminous stained-glass mosaic illustration, jewel-tone translucent segments with golden lead lines, cute creature on pure white background" },
  // 潮流幻想
  { id: "cyberNeon", cat: "cyber", emoji: "🌃", prompt: "cyberpunk futuristic mecha-pet companion, sleek translucent armor with cyan and magenta neon accents, full body on pure white background" },
  { id: "pixarFur", cat: "cyber", emoji: "✨", prompt: "Pixar / Disney 3D animated movie character, ultra-detailed soft groom fur, expressive eyes, warm rim light, full body on pure white background" },
  { id: "crystalGlass", cat: "cyber", emoji: "💎", prompt: "translucent iridescent crystal glass figurine, rainbow refraction caustics, magical fantasy mascot, full body on pure white background" },
  { id: "steampunk", cat: "cyber", emoji: "⚙️", prompt: "adorable steampunk clockwork pet with tiny brass goggles and miniature gears, warm vintage tones, full body on pure white background" },
  { id: "vaporwave", cat: "cyber", emoji: "🌅", prompt: "dreamy pastel vaporwave holographic aesthetic, iridescent pink-teal gradient sheen, cute mascot full body on pure white background" },
  { id: "realisticStudio", cat: "cyber", emoji: "📷", prompt: "ultra-detailed studio pet photography, sharp Canon 85mm lens, adorable pose, natural softbox lighting, full body isolated on pure white background" }
];

export function uid() {
  return (crypto.randomUUID ? crypto.randomUUID() : "id-" + Math.random().toString(36).slice(2) + Date.now().toString(36));
}

// MARK: - Date & Day Helpers

export const Day = {
  format(date) {
    const y = date.getFullYear();
    const m = String(date.getMonth() + 1).padStart(2, "0");
    const d = String(date.getDate()).padStart(2, "0");
    return `${y}-${m}-${d}`;
  },
  get today() {
    return this.format(new Date());
  },
  parse(str) {
    const [y, m, d] = (str || "").split("-").map(Number);
    if (!y || !m || !d) return new Date();
    return new Date(y, m - 1, d, 0, 0, 0, 0);
  },
  addDays(str, delta) {
    const dt = this.parse(str);
    dt.setDate(dt.getDate() + delta);
    return this.format(dt);
  },
  daysBetween(startStr, endStr) {
    const a = this.parse(startStr);
    const b = this.parse(endStr);
    return Math.round((b.getTime() - a.getTime()) / 86400000);
  },
  mondayOf(dateOrStr) {
    const dt = typeof dateOrStr === "string" ? this.parse(dateOrStr) : new Date(dateOrStr);
    dt.setHours(0, 0, 0, 0);
    const day = dt.getDay(); // 0=Sun, 1=Mon..6=Sat
    const diff = day === 0 ? -6 : 1 - day;
    dt.setDate(dt.getDate() + diff);
    return this.format(dt);
  },
  weekdayMon1(str) {
    const d = this.parse(str).getDay();
    return d === 0 ? 7 : d; // 1=Mon ... 7=Sun
  },
  formatTime(min) {
    if (min == null) return "";
    const clamped = Math.max(0, Math.min(1440, Math.round(min)));
    const h = Math.floor(clamped / 60);
    const m = clamped % 60;
    return `${String(h).padStart(2, "0")}:${String(m).padStart(2, "0")}`;
  },
  nowMinutes() {
    const n = new Date();
    return n.getHours() * 60 + n.getMinutes();
  }
};

export function colorHex(idx) {
  const found = URGENCY_COLORS.find((c) => c.id === Number(idx));
  return found ? found.hex : URGENCY_COLORS[0].hex;
}

// MARK: - Countdown Formatter for Project DDLs

export function formatDDLCountdown(dueDateMs, nowMs = Date.now(), compact = false) {
  const diffSec = Math.floor((dueDateMs - nowMs) / 1000);
  const isOverdue = diffSec < 0;
  const abs = Math.abs(diffSec);
  const days = Math.floor(abs / 86400);
  const hrs = Math.floor((abs % 86400) / 3600);
  const mins = Math.floor((abs % 3600) / 60);
  const secs = abs % 60;
  const hhmmss = `${String(hrs).padStart(2, "0")}:${String(mins).padStart(2, "0")}:${String(secs).padStart(2, "0")}`;

  let text;
  if (compact) {
    if (days > 0) text = `${isOverdue ? "-" : ""}${days}d ${String(hrs).padStart(2, "0")}:${String(mins).padStart(2, "0")}`;
    else text = `${isOverdue ? "-" : ""}${hhmmss}`;
  } else {
    if (days > 0) text = `${isOverdue ? L("ddl.overduePrefix") + " " : ""}${days}d ${hhmmss}`;
    else text = `${isOverdue ? L("ddl.overduePrefix") + " " : ""}${hhmmss}`;
  }
  return { text, isOverdue, diffSec, days, hrs, mins, secs };
}

// MARK: - Recurrence Matching

export function matchesRecurrence(rule, dayStr, createdDayStr) {
  if (!rule || !rule.type) return false;
  if (createdDayStr && dayStr < createdDayStr) return false;
  const wd = Day.weekdayMon1(dayStr); // 1=Mon .. 7=Sun
  switch (rule.type) {
    case "daily":
      return true;
    case "weekdays":
      return wd >= 1 && wd <= 5;
    case "weekends":
      return wd >= 6;
    case "weekly":
      return Array.isArray(rule.weekdays) && rule.weekdays.includes(wd);
    case "interval": {
      const step = Math.max(1, Number(rule.everyDays) || 2);
      const anchor = rule.anchorDay || createdDayStr || Day.today;
      const diff = Day.daysBetween(anchor, dayStr);
      return diff >= 0 && diff % step === 0;
    }
    default:
      return false;
  }
}

// MARK: - Simple .ics Parser for System Calendar Sync

export function parseIcsEventsForDay(icsText, dayStr) {
  if (!icsText) return [];
  const target = Day.parse(dayStr);
  const y = target.getFullYear();
  const m = String(target.getMonth() + 1).padStart(2, "0");
  const d = String(target.getDate()).padStart(2, "0");
  const prefix = `${y}${m}${d}`;

  const events = [];
  const blocks = icsText.split("BEGIN:VEVENT").slice(1);
  for (const raw of blocks) {
    const body = raw.split("END:VEVENT")[0] || "";
    const unfolded = body.replace(/\r?\n[ \t]/g, "");
    const lines = unfolded.split(/\r?\n/);
    let summary = "";
    let dtStart = "";
    let dtEnd = "";
    let uidVal = "";
    for (const ln of lines) {
      if (ln.startsWith("SUMMARY")) summary = ln.split(":").slice(1).join(":").trim();
      else if (ln.startsWith("DTSTART")) dtStart = ln.split(":").pop().trim();
      else if (ln.startsWith("DTEND")) dtEnd = ln.split(":").pop().trim();
      else if (ln.startsWith("UID")) uidVal = ln.split(":").slice(1).join(":").trim();
    }
    if (!dtStart) continue;
    const parsedStart = parseIcsDateTime(dtStart);
    if (!parsedStart) continue;
    if (Day.format(parsedStart) !== dayStr && !dtStart.startsWith(prefix)) continue;

    const startMin = parsedStart.getHours() * 60 + parsedStart.getMinutes();
    let duration = 60;
    const parsedEnd = parseIcsDateTime(dtEnd);
    if (parsedEnd) {
      const diff = Math.round((parsedEnd.getTime() - parsedStart.getTime()) / 60000);
      if (diff > 5 && diff <= 1440) duration = diff;
    }
    events.push({
      id: uidVal || `ics-${summary}-${startMin}`,
      title: summary || L("syscal.untitled"),
      startMinute: startMin,
      duration: Math.max(15, duration),
      isAllDay: dtStart.length === 8
    });
  }
  return events.sort((a, b) => a.startMinute - b.startMinute);
}

function parseIcsDateTime(val) {
  if (!val) return null;
  const m = /^(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2})?(Z)?)?/.exec(val);
  if (!m) return null;
  const [, yr, mo, da, hh = "09", mm = "00", ss = "00", isUtc] = m;
  if (isUtc === "Z") {
    return new Date(Date.UTC(+yr, +mo - 1, +da, +hh, +mm, +ss));
  }
  return new Date(+yr, +mo - 1, +da, +hh, +mm, +ss);
}

// MARK: - Overlapping 24h Timeline Layout (Side-by-Side Columns)

export function layoutTimelineBlocks(items) {
  const sorted = [...items].sort((a, b) => (a.startMinute ?? 0) - (b.startMinute ?? 0));
  const placed = [];
  let cluster = [];
  let clusterEnd = -1;

  const flushCluster = () => {
    if (!cluster.length) return;
    const cols = [];
    for (const item of cluster) {
      const s = item.startMinute ?? 0;
      const e = s + Math.max(15, item.duration || 45);
      let colIdx = cols.findIndex((endMin) => endMin <= s);
      if (colIdx === -1) {
        colIdx = cols.length;
        cols.push(e);
      } else {
        cols[colIdx] = e;
      }
      item._col = colIdx;
    }
    const totalCols = Math.max(1, cols.length);
    for (const item of cluster) {
      placed.push({ ...item, col: item._col, totalCols });
    }
    cluster = [];
  };

  for (const raw of sorted) {
    const item = { ...raw };
    const s = item.startMinute ?? 0;
    const e = s + Math.max(15, item.duration || 45);
    if (cluster.length > 0 && s >= clusterEnd) {
      flushCluster();
      clusterEnd = -1;
    }
    cluster.push(item);
    clusterEnd = Math.max(clusterEnd, e);
  }
  flushCluster();
  return placed;
}

// MARK: - Singleton Reactive Store

class PlannerStoreClass extends EventTarget {
  constructor() {
    super();
    this.settings = {};
    this.petImageDataUrl = null;
    this.data = {
      tasks: [],           // One-off & weekly tasks
      recurringTasks: [],  // Recurring templates with completedDays: []
      goals: [],
      lifeDimensions: [...DEFAULT_DIMENSIONS],
      projectDDLs: [],
      memos: [],
      dailyReviews: {},    // { "YYYY-MM-DD": { mood: "🙂", note: "" } }
      screenTime: {        // { days: { "YYYY-MM-DD": { total: 0, breaks: 0, apps: {} } } }
        days: {}
      }
    };
    this.continuousSeconds = 0;
    this.isAway = false;
    this.calendarEventsToday = [];
    this._remindedTaskKeys = new Set();
    this._remindedDDLKeys = new Set();
    this._remindedCalKeys = new Set();
    this._saveTimer = null;
  }

  async init(enableTimers = false) {
    const boot = await window.petpalAPI.loadBootstrap();
    this.settings = boot.settings || {};
    this.petImageDataUrl = boot.petImageDataUrl || null;
    setLanguageSetting(this.settings.appLanguage || "system");

    if (boot.storeData) {
      this._hydrate(boot.storeData);
    } else {
      this._seedWelcomeData();
      await this.saveNow();
    }

    this.refreshCalendarEvents();

    window.petpalAPI.onBroadcast((msg) => {
      if (msg.type === "store-reloaded") {
        this.reloadFromDisk();
      } else if (msg.type === "settings-updated") {
        const prevLang = this.settings.appLanguage;
        this.settings = msg.payload || this.settings;
        if (this.settings.appLanguage !== prevLang) {
          setLanguageSetting(this.settings.appLanguage || "system");
        }
        this.refreshCalendarEvents();
        this.emitChange();
      } else if (msg.type === "pet-image-updated") {
        this.petImageDataUrl = msg.payload?.petImageDataUrl || null;
        if (msg.payload?.presetEmoji) this.settings.petEmoji = msg.payload.presetEmoji;
        this.emitChange();
      }
    });

    if (enableTimers) {
      window.petpalAPI.onActiveAppTick(({ appName }) => {
        this._tickScreenTime(appName);
      });
      setInterval(() => {
        this.checkUpcomingReminders();
      }, 10000);
    }

    this.emitChange();
  }

  async reloadFromDisk() {
    const boot = await window.petpalAPI.loadBootstrap();
    if (boot.storeData) this._hydrate(boot.storeData);
    this.settings = boot.settings || this.settings;
    this.petImageDataUrl = boot.petImageDataUrl || null;
    this.refreshCalendarEvents();
    this.emitChange();
  }

  _hydrate(d) {
    this.data.tasks = Array.isArray(d.tasks) ? d.tasks : [];
    this.data.recurringTasks = Array.isArray(d.recurringTasks) ? d.recurringTasks : [];
    this.data.goals = Array.isArray(d.goals) ? d.goals : [];
    this.data.lifeDimensions = Array.isArray(d.lifeDimensions) && d.lifeDimensions.length > 0
      ? d.lifeDimensions
      : [...DEFAULT_DIMENSIONS];
    this.data.projectDDLs = Array.isArray(d.projectDDLs) ? d.projectDDLs : [];
    this.data.memos = Array.isArray(d.memos) ? d.memos : [];
    this.data.dailyReviews = d.dailyReviews && typeof d.dailyReviews === "object" ? d.dailyReviews : {};
    this.data.screenTime = d.screenTime && d.screenTime.days ? d.screenTime : { days: {} };
  }

  _seedWelcomeData() {
    const today = Day.today;
    this.data.lifeDimensions = [...DEFAULT_DIMENSIONS];
    const goalId = uid();
    this.data.goals = [
      {
        id: goalId,
        title: "每天专注进步 30 分钟",
        note: "积跬步以至千里",
        colorIdx: 0,
        dimensionId: "dim-mind",
        startDay: today,
        targetDays: 30,
        checkedDays: [today],
        milestones: [
          { id: uid(), title: "坚持完成第 1 周打卡", done: false },
          { id: uid(), title: "完成月度复盘总结", done: false }
        ],
        collapsed: false,
        order: 0
      }
    ];
    this.data.tasks = [
      {
        id: uid(),
        title: "体验 PetPal 桌面宠物与特效工坊 ✨",
        day: today,
        weekKey: null,
        startMinute: Math.min(1320, Math.max(480, Math.floor(Day.nowMinutes() / 30) * 30)),
        duration: 45,
        done: false,
        colorIdx: 0,
        goalId,
        ddlId: null,
        ddlSubtaskId: null
      },
      {
        id: uid(),
        title: "右键桌面宠物切换一次「烈焰燃魂」或「赛博木鱼」",
        day: today,
        weekKey: null,
        startMinute: null,
        duration: 30,
        done: false,
        colorIdx: 4,
        goalId: null,
        ddlId: null,
        ddlSubtaskId: null
      }
    ];
  }

  emitChange() {
    this.dispatchEvent(new CustomEvent("change"));
  }

  scheduleSave() {
    this.emitChange();
    if (this._saveTimer) clearTimeout(this._saveTimer);
    this._saveTimer = setTimeout(() => this.saveNow(), 180);
  }

  async saveNow() {
    if (this._saveTimer) {
      clearTimeout(this._saveTimer);
      this._saveTimer = null;
    }
    await window.petpalAPI.saveStore(this.data);
  }

  async updateSettings(patch) {
    this.settings = await window.petpalAPI.saveSettings(patch);
    if (patch.appLanguage) setLanguageSetting(patch.appLanguage);
    if ("sysCalendarEnabled" in patch || "sysCalendarIcsContent" in patch || "sysCalendarIcsUrl" in patch) {
      await this.refreshCalendarEvents();
    }
    this.emitChange();
  }

  async refreshCalendarEvents() {
    if (!this.settings.sysCalendarEnabled) {
      this.calendarEventsToday = [];
      return;
    }
    let ics = this.settings.sysCalendarIcsContent || "";
    if (this.settings.sysCalendarIcsUrl) {
      try {
        ics = await window.petpalAPI.httpRequest({ url: this.settings.sysCalendarIcsUrl });
      } catch (_e) {}
    }
    this.calendarEventsToday = parseIcsEventsForDay(ics, Day.today);
    this.emitChange();
  }

  // MARK: - Tasks & Recurring Queries

  tasksForDay(dayStr) {
    const normal = this.data.tasks.filter((t) => t.day === dayStr);
    const recurring = this.data.recurringTasks
      .filter((rt) => matchesRecurrence(rt.rule, dayStr, rt.createdDay))
      .map((rt) => ({
        id: `rec::${rt.id}::${dayStr}`,
        recurringId: rt.id,
        isRecurring: true,
        rule: rt.rule,
        title: rt.title,
        day: dayStr,
        startMinute: rt.startMinute ?? null,
        duration: rt.duration || 45,
        done: Array.isArray(rt.completedDays) && rt.completedDays.includes(dayStr),
        colorIdx: rt.colorIdx ?? 0,
        goalId: rt.goalId || null
      }));
    return [...normal, ...recurring];
  }

  get todayAll() {
    return this.tasksForDay(Day.today);
  }
  get todayPending() {
    return this.todayAll.filter((t) => !t.done);
  }
  get todayDone() {
    return this.todayAll.filter((t) => t.done);
  }
  get backlogPool() {
    return this.data.tasks.filter((t) => !t.day && !t.weekKey && !t.done);
  }
  weeklyAnytimeTasks(mondayStr) {
    return this.data.tasks.filter((t) => !t.day && t.weekKey === mondayStr);
  }

  get currentAndNext() {
    const nowM = Day.nowMinutes();
    const scheduled = this.todayPending
      .filter((t) => t.startMinute != null)
      .sort((a, b) => a.startMinute - b.startMinute);
    let current = null;
    let next = null;
    for (const t of scheduled) {
      const end = t.startMinute + (t.duration || 45);
      if (t.startMinute <= nowM && nowM < end) current = t;
      else if (t.startMinute > nowM && !next) next = t;
    }
    return { current, next };
  }

  addTask({ title, day = Day.today, weekKey = null, startMinute = null, duration = 45, colorIdx = 0, goalId = null, ddlId = null, ddlSubtaskId = null }) {
    const clean = (title || "").trim();
    if (!clean) return null;
    const item = {
      id: uid(),
      title: clean,
      day,
      weekKey,
      startMinute,
      duration,
      done: false,
      colorIdx,
      goalId,
      ddlId,
      ddlSubtaskId,
      createdAt: Date.now()
    };
    this.data.tasks.push(item);
    this.scheduleSave();
    return item;
  }

  addRecurringTask({ title, rule, startMinute = null, duration = 45, colorIdx = 0, goalId = null }) {
    const clean = (title || "").trim();
    if (!clean) return null;
    const rt = {
      id: uid(),
      title: clean,
      rule: rule || { type: "daily" },
      startMinute,
      duration,
      colorIdx,
      goalId,
      createdDay: Day.today,
      completedDays: []
    };
    this.data.recurringTasks.push(rt);
    this.scheduleSave();
    return rt;
  }

  toggleTask(id) {
    let becameDone = false;
    if (String(id).startsWith("rec::")) {
      const [, recId, dayStr] = String(id).split("::");
      const rt = this.data.recurringTasks.find((r) => r.id === recId);
      if (!rt) return;
      rt.completedDays = Array.isArray(rt.completedDays) ? rt.completedDays : [];
      const idx = rt.completedDays.indexOf(dayStr);
      if (idx >= 0) {
        rt.completedDays.splice(idx, 1);
      } else {
        rt.completedDays.push(dayStr);
        becameDone = true;
        if (rt.goalId) this.markGoalCheckIn(rt.goalId, dayStr, true);
      }
    } else {
      const t = this.data.tasks.find((x) => x.id === id);
      if (!t) return;
      t.done = !t.done;
      becameDone = t.done;
      if (t.done && t.goalId) {
        this.markGoalCheckIn(t.goalId, t.day || Day.today, true);
      }
      // 2-way sync with Project DDL subtask!
      if (t.ddlId && t.ddlSubtaskId) {
        const ddl = this.data.projectDDLs.find((d) => d.id === t.ddlId);
        const sub = ddl?.subtasks?.find((s) => s.id === t.ddlSubtaskId);
        if (sub) sub.done = t.done;
      }
    }

    this.scheduleSave();
    if (becameDone) {
      const allTodayDone = this.todayAll.length > 0 && this.todayPending.length === 0;
      window.petpalAPI.broadcastEvent("celebrate-task", { allDone: allTodayDone });
    }
  }

  updateTask(id, patch) {
    if (String(id).startsWith("rec::")) {
      const [, recId] = String(id).split("::");
      const rt = this.data.recurringTasks.find((r) => r.id === recId);
      if (rt) Object.assign(rt, patch);
    } else {
      const t = this.data.tasks.find((x) => x.id === id);
      if (t) Object.assign(t, patch);
    }
    this.scheduleSave();
  }

  deleteTask(id) {
    if (String(id).startsWith("rec::")) {
      const [, recId] = String(id).split("::");
      this.data.recurringTasks = this.data.recurringTasks.filter((r) => r.id !== recId);
    } else {
      this.data.tasks = this.data.tasks.filter((x) => x.id !== id);
    }
    this.scheduleSave();
  }

  // MARK: - Project DDLs (Urgency Grouping, Pinned Countdown, 2-Way Subtask Dispatch)

  get pinnedCountdownDDL() {
    return this.data.projectDDLs.find((d) => d.pinned && !d.completed) || null;
  }

  get nearestActiveDDL() {
    const active = this.data.projectDDLs.filter((d) => !d.completed).sort((a, b) => a.dueDate - b.dueDate);
    return active[0] || null;
  }

  addProjectDDL({ title, dueDate, note = "", colorIdx = 1, goalId = null, pinned = false }) {
    const clean = (title || "").trim();
    if (!clean) return null;
    if (pinned) this.data.projectDDLs.forEach((d) => (d.pinned = false));
    const ddl = {
      id: uid(),
      title: clean,
      dueDate: Number(dueDate) || Date.now() + 3 * 86400000,
      note,
      colorIdx,
      goalId,
      pinned,
      completed: false,
      completedAt: null,
      subtasks: []
    };
    this.data.projectDDLs.push(ddl);
    this.scheduleSave();
    return ddl;
  }

  togglePinDDL(ddlId) {
    for (const d of this.data.projectDDLs) {
      if (d.id === ddlId) d.pinned = !d.pinned;
      else d.pinned = false;
    }
    this.scheduleSave();
  }

  toggleDDLCompleted(ddlId) {
    const d = this.data.projectDDLs.find((x) => x.id === ddlId);
    if (!d) return;
    d.completed = !d.completed;
    d.completedAt = d.completed ? Date.now() : null;
    if (d.completed) d.pinned = false;
    this.scheduleSave();
    if (d.completed) {
      window.petpalAPI.broadcastEvent("celebrate-goal", {});
    }
  }

  addDDLSubtask(ddlId, title) {
    const d = this.data.projectDDLs.find((x) => x.id === ddlId);
    const clean = (title || "").trim();
    if (!d || !clean) return;
    d.subtasks = d.subtasks || [];
    d.subtasks.push({ id: uid(), title: clean, done: false, dispatchedTaskId: null });
    this.scheduleSave();
  }

  toggleDDLSubtask(ddlId, subId) {
    const d = this.data.projectDDLs.find((x) => x.id === ddlId);
    const s = d?.subtasks?.find((x) => x.id === subId);
    if (!s) return;
    s.done = !s.done;
    // Sync linked task
    for (const t of this.data.tasks) {
      if (t.ddlId === ddlId && t.ddlSubtaskId === subId) {
        t.done = s.done;
      }
    }
    this.scheduleSave();
  }

  dispatchDDLSubtask(ddlId, subId, target /* 'today' | 'week' */) {
    const d = this.data.projectDDLs.find((x) => x.id === ddlId);
    const s = d?.subtasks?.find((x) => x.id === subId);
    if (!d || !s) return;
    let existing = this.data.tasks.find((t) => t.ddlId === ddlId && t.ddlSubtaskId === subId);
    if (existing) {
      if (target === "today") {
        existing.day = Day.today;
        existing.weekKey = null;
      } else {
        existing.day = null;
        existing.weekKey = Day.mondayOf(new Date());
      }
    } else {
      existing = this.addTask({
        title: `[${d.title}] ${s.title}`,
        day: target === "today" ? Day.today : null,
        weekKey: target === "week" ? Day.mondayOf(new Date()) : null,
        colorIdx: d.colorIdx ?? 1,
        goalId: d.goalId || null,
        ddlId: d.id,
        ddlSubtaskId: s.id
      });
      existing.done = Boolean(s.done);
    }
    s.dispatchedTarget = target;
    this.scheduleSave();
  }

  deleteProjectDDL(ddlId) {
    this.data.projectDDLs = this.data.projectDDLs.filter((d) => d.id !== ddlId);
    this.scheduleSave();
  }

  // MARK: - Long-Term Goals & Life Focus Dimensions

  dimensionTitle(dim) {
    if (dim.customTitle && dim.customTitle.trim()) return dim.customTitle.trim();
    return dim.titleKey ? L(dim.titleKey) : "Dimension";
  }

  goalCheckInStats(goal) {
    const totalDays = Math.max(1, Number(goal.targetDays) || 30);
    const start = goal.startDay || Day.today;
    const end = Day.addDays(start, totalDays - 1);
    const checkedSet = new Set(Array.isArray(goal.checkedDays) ? goal.checkedDays : []);
    // Count check-ins within configured window (or total unique checked days capped at totalDays)
    let checkedCount = 0;
    for (const d of checkedSet) {
      if (d >= start && d <= end) checkedCount++;
    }
    checkedCount = Math.min(totalDays, Math.max(checkedCount, Math.min(totalDays, checkedSet.size)));
    const progress = Math.min(1, checkedCount / totalDays);
    return { checkedDays: checkedCount, totalDays, progress };
  }

  addGoal({ title, note = "", colorIdx = 0, dimensionId = null, startDay = Day.today, targetDays = 30 }) {
    const clean = (title || "").trim();
    if (!clean) return null;
    const g = {
      id: uid(),
      title: clean,
      note,
      colorIdx,
      dimensionId,
      startDay,
      targetDays: Math.max(1, Number(targetDays) || 30),
      checkedDays: [],
      milestones: [],
      collapsed: false,
      order: this.data.goals.length
    };
    this.data.goals.push(g);
    this.scheduleSave();
    return g;
  }

  markGoalCheckIn(goalId, dayStr = Day.today, forceOn = null) {
    const g = this.data.goals.find((x) => x.id === goalId);
    if (!g) return;
    g.checkedDays = Array.isArray(g.checkedDays) ? g.checkedDays : [];
    const idx = g.checkedDays.indexOf(dayStr);
    if (forceOn === true) {
      if (idx === -1) g.checkedDays.push(dayStr);
    } else if (forceOn === false) {
      if (idx >= 0) g.checkedDays.splice(idx, 1);
    } else {
      if (idx >= 0) g.checkedDays.splice(idx, 1);
      else g.checkedDays.push(dayStr);
    }
    const stats = this.goalCheckInStats(g);
    this.scheduleSave();
    if (stats.checkedDays === stats.totalDays) {
      window.petpalAPI.broadcastEvent("celebrate-goal", {});
    }
  }

  // MARK: - Memos & Daily Reviews

  addMemo(title, content = "") {
    const item = {
      id: uid(),
      title: (title || "").trim() || L("memo.untitled"),
      content: content || "",
      pinned: false,
      updatedAt: Date.now()
    };
    this.data.memos.unshift(item);
    this.scheduleSave();
    return item;
  }

  getReview(dayStr = Day.today) {
    return this.data.dailyReviews[dayStr] || { mood: "🙂", note: "" };
  }

  setReview(dayStr, patch) {
    const cur = this.getReview(dayStr);
    this.data.dailyReviews[dayStr] = { ...cur, ...patch, updatedAt: Date.now() };
    this.scheduleSave();
  }

  appendJournalThought(text) {
    const clean = (text || "").trim();
    if (!clean) return;
    const now = new Date();
    const stamp = `${String(now.getHours()).padStart(2, "0")}:${String(now.getMinutes()).padStart(2, "0")}`;
    const cur = this.getReview(Day.today);
    const line = `[${stamp}] ${clean}`;
    this.setReview(Day.today, { note: cur.note ? `${cur.note}\n${line}` : line });
  }

  // MARK: - Screen Time & Reminders

  _tickScreenTime(appName) {
    const today = Day.today;
    if (!this.data.screenTime.days[today]) {
      this.data.screenTime.days[today] = { total: 0, breaks: 0, apps: {} };
    }
    const rec = this.data.screenTime.days[today];
    rec.total += 1;
    this.continuousSeconds += 1;
    if (appName) {
      rec.apps[appName] = (rec.apps[appName] || 0) + 1;
    }

    const limitSec = Math.max(1, Number(this.settings.reminderMinutes) || 45) * 60;
    if (this.continuousSeconds > 0 && this.continuousSeconds % limitSec === 0) {
      const mins = Math.round(this.continuousSeconds / 60);
      window.petpalAPI.broadcastEvent("remind-break", { minutes: mins });
      window.petpalAPI.notifySystem("PetPal", L("pet.remind", mins));
    }

    if (rec.total % 30 === 0) {
      window.petpalAPI.saveStore(this.data);
    }
  }

  markBreakTaken() {
    const today = Day.today;
    if (!this.data.screenTime.days[today]) {
      this.data.screenTime.days[today] = { total: 0, breaks: 0, apps: {} };
    }
    this.data.screenTime.days[today].breaks += 1;
    this.continuousSeconds = 0;
    this.scheduleSave();
    window.petpalAPI.broadcastEvent("praise-break", {});
  }

  checkUpcomingReminders() {
    const nowM = Day.nowMinutes();
    const today = Day.today;

    // 1. Scheduled Today tasks (5 min before & on-time)
    for (const t of this.todayPending) {
      if (t.startMinute == null) continue;
      const diff = t.startMinute - nowM;
      if (diff === 5 || diff === 0) {
        const key = `${today}:${t.id}:${diff}`;
        if (!this._remindedTaskKeys.has(key)) {
          this._remindedTaskKeys.add(key);
          window.petpalAPI.broadcastEvent("remind-task", { task: t, inMinutes: diff });
          window.petpalAPI.notifySystem("PetPal", `${Day.formatTime(t.startMinute)} ${t.title}`);
        }
      }
    }

    // 2. System Calendar (.ics) meetings (5 min before)
    for (const ev of this.calendarEventsToday) {
      if (ev.isAllDay) continue;
      const diff = ev.startMinute - nowM;
      if (diff === 5 || diff === 0) {
        const key = `cal:${today}:${ev.id}:${diff}`;
        if (!this._remindedCalKeys.has(key)) {
          this._remindedCalKeys.add(key);
          window.petpalAPI.broadcastEvent("remind-task", {
            task: { id: ev.id, title: `📅 ${ev.title}`, startMinute: ev.startMinute },
            inMinutes: diff
          });
          window.petpalAPI.notifySystem("PetPal", `${Day.formatTime(ev.startMinute)} ${ev.title}`);
        }
      }
    }

    // 3. Project DDLs (3d, 1d, 3h, due-now)
    const nowMs = Date.now();
    for (const ddl of this.data.projectDDLs) {
      if (ddl.completed) continue;
      const remSec = Math.floor((ddl.dueDate - nowMs) / 1000);
      let stage = null;
      if (remSec <= 0 && remSec > -120) stage = "due";
      else if (remSec <= 3 * 3600 && remSec > 3 * 3600 - 90) stage = "3h";
      else if (remSec <= 86400 && remSec > 86400 - 90) stage = "1d";
      else if (remSec <= 3 * 86400 && remSec > 3 * 86400 - 90) stage = "3d";
      if (stage) {
        const key = `ddl:${ddl.id}:${stage}`;
        if (!this._remindedDDLKeys.has(key)) {
          this._remindedDDLKeys.add(key);
          const cd = formatDDLCountdown(ddl.dueDate, nowMs, true);
          window.petpalAPI.broadcastEvent("remind-ddl", { ddl, stage, remainText: cd.text });
          window.petpalAPI.notifySystem("PetPal DDL", `${ddl.title} (${cd.text})`);
        }
      }
    }
  }
}

export const PlannerStore = new PlannerStoreClass();

// MARK: - AI Goal Coach Client & 24-Style AI Pet Image Generator

export const AI_PORTAL_URLS = {
  zhipu: "https://open.bigmodel.cn/",
  siliconflow: "https://cloud.siliconflow.cn/",
  openai: "https://platform.openai.com/api-keys",
  gemini: "https://aistudio.google.com/app/apikey"
};

export async function callAIChatLLM({ messages, provider, settings }) {
  const keys = await window.petpalAPI.getKeys();
  const key = (keys[provider] || "").trim();
  if (!key) throw new Error(L("err.noKey"));

  if (provider === "gemini") {
    const model = settings.geminiChatModel || "gemini-2.5-flash";
    const url = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent?key=${encodeURIComponent(key)}`;
    const contents = messages.map((m) => ({
      role: m.role === "assistant" ? "model" : "user",
      parts: [{ text: m.content }]
    }));
    const raw = await window.petpalAPI.httpRequest({
      url,
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: { contents }
    });
    const json = JSON.parse(raw);
    return json?.candidates?.[0]?.content?.parts?.[0]?.text || "";
  }

  let endpoint = "https://open.bigmodel.cn/api/paas/v4/chat/completions";
  let model = settings.zhipuChatModel || "glm-4-flash";
  if (provider === "siliconflow") {
    endpoint = "https://api.siliconflow.cn/v1/chat/completions";
    model = settings.siliconChatModel || "Qwen/Qwen2.5-7B-Instruct";
  } else if (provider === "openai") {
    const base = (settings.openAIBaseURL || "https://api.openai.com/v1").replace(/\/+$/, "");
    endpoint = `${base}/chat/completions`;
    model = settings.openAIChatModel || "gpt-4o-mini";
  }

  const raw = await window.petpalAPI.httpRequest({
    url: endpoint,
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${key}`
    },
    body: { model, messages, temperature: 0.7 }
  });
  const json = JSON.parse(raw);
  return json?.choices?.[0]?.message?.content || "";
}

export async function generateAIPetImage({ prompt, styleId, provider, settings }) {
  const keys = await window.petpalAPI.getKeys();
  const key = (keys[provider] || "").trim();
  if (!key) throw new Error(L("err.noKey"));

  const styleObj = AI_ART_STYLES.find((s) => s.id === styleId) || AI_ART_STYLES[0];
  const fullPrompt = `${prompt}, ${styleObj.prompt}, no background clutter, single cute pet mascot character`;

  if (provider === "gemini") {
    const model = settings.geminiImageModel || "imagen-3.0-generate-002";
    const url = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:predict?key=${encodeURIComponent(key)}`;
    const raw = await window.petpalAPI.httpRequest({
      url,
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: {
        instances: [{ prompt: fullPrompt }],
        parameters: { sampleCount: 1, aspectRatio: "1:1" }
      }
    });
    const json = JSON.parse(raw);
    const b64 = json?.predictions?.[0]?.bytesBase64Encoded;
    if (!b64) throw new Error("Empty image response from Gemini");
    return `data:image/png;base64,${b64}`;
  }

  let endpoint = "https://open.bigmodel.cn/api/paas/v4/images/generations";
  let model = settings.zhipuImageModel || "cogview-3-flash";
  const payload = { model, prompt: fullPrompt, size: "1024x1024" };

  if (provider === "siliconflow") {
    endpoint = "https://api.siliconflow.cn/v1/images/generations";
    model = settings.siliconImageModel || "Kwai-Kolors/Kolors";
    payload.model = model;
    payload.image_size = "1024x1024";
  } else if (provider === "openai") {
    const base = (settings.openAIBaseURL || "https://api.openai.com/v1").replace(/\/+$/, "");
    endpoint = `${base}/images/generations`;
    payload.model = settings.openAIImageModel || "dall-e-3";
    payload.response_format = "b64_json";
  }

  const raw = await window.petpalAPI.httpRequest({
    url: endpoint,
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${key}`
    },
    body: payload
  });
  const json = JSON.parse(raw);
  const item = json?.data?.[0] || json?.images?.[0];
  if (item?.b64_json) return `data:image/png;base64,${item.b64_json}`;
  const imgUrl = item?.url;
  if (!imgUrl) throw new Error("No image URL returned");
  return await window.petpalAPI.fetchImageAsDataUrl(imgUrl);
}
