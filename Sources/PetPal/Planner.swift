import Foundation
import AppKit
import SwiftUI

// MARK: - 任务紧急程度与颜色标签

enum TaskUrgency: Int, Codable, CaseIterable, Identifiable {
    case critical = 4   // 红：非常紧急
    case high = 3       // 橙：重要偏急
    case medium = 2     // 黄：中等注意
    case focus = 5      // 紫：重点关注
    case normal = 1     // 蓝：常规事项
    case low = 0        // 绿：轻松不急

    static let ordered: [TaskUrgency] = [.critical, .high, .medium, .focus, .normal, .low]
    var id: Int { rawValue }

    var title: String {
        switch self {
        case .critical: return L("urg.critical")
        case .high: return L("urg.high")
        case .medium: return L("urg.medium")
        case .focus: return L("urg.focus")
        case .normal: return L("urg.normal")
        case .low: return L("urg.low")
        }
    }

    var rank: Int {
        switch self {
        case .critical: return 5
        case .high: return 4
        case .medium: return 3
        case .focus: return 3
        case .normal: return 2
        case .low: return 1
        }
    }

    var legacyPriority: Int {
        switch self {
        case .critical: return 2
        case .low: return 0
        default: return 1
        }
    }

    var color: Color {
        switch self {
        case .critical: return .red
        case .high: return .orange
        case .medium: return Color(red: 0.88, green: 0.62, blue: 0.0)
        case .focus: return .purple
        case .normal: return .blue
        case .low: return Color(red: 0.15, green: 0.66, blue: 0.50)
        }
    }

    var nsColor: NSColor {
        switch self {
        case .critical: return .systemRed
        case .high: return .systemOrange
        case .medium: return NSColor(calibratedRed: 0.88, green: 0.62, blue: 0.0, alpha: 1.0)
        case .focus: return .systemPurple
        case .normal: return .systemBlue
        case .low: return NSColor(calibratedRed: 0.15, green: 0.66, blue: 0.50, alpha: 1.0)
        }
    }

    /// 供 macOS 原生菜单使用的彩色圆点图标（isTemplate=false 保持真实色彩）
    var menuIcon: NSImage {
        let size = NSSize(width: 12, height: 12)
        let img = NSImage(size: size, flipped: false) { rect in
            self.nsColor.setFill()
            NSBezierPath(ovalIn: rect.insetBy(dx: 1, dy: 1)).fill()
            return true
        }
        img.isTemplate = false
        return img
    }
}

// MARK: - 数据模型（向后兼容旧版 planner.json）

struct TaskItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var done = false
    var doneAt: Date? = nil
    var createdAt = Date()
    var day: String? = nil          // 计划日期 yyyy-MM-dd；nil 表示未排到具体某天
    var weekKey: String? = nil      // 若排入某周的「本周随心办」，记录该周周一 yyyy-MM-dd；nil 表示在待办池或已排到具体某天
    var startMinute: Int? = nil     // 当天开始时间（距 00:00 分钟数，如 540 = 09:00）；nil 表示全天
    var durationMinutes: Int = 60   // 预计时长（分钟）
    var priority: Int = 1           // 0 低 · 1 普通 · 2 高（兼容旧字段）
    var urgencyColor: Int? = nil    // 用户选择的紧急程度颜色（TaskUrgency.rawValue）
    var goalID: UUID? = nil         // 关联的长期目标
    var recurringID: UUID? = nil    // 若由周期任务自动生成，记录来源模板 ID
    var ddlID: UUID? = nil          // 若由项目 DDL 派发，记录所属项目 DDL ID
    var ddlSubtaskID: UUID? = nil   // 若由项目 DDL 子步骤派发，记录对应子步骤 ID

    init(id: UUID = UUID(), title: String, done: Bool = false, doneAt: Date? = nil,
         createdAt: Date = Date(), day: String? = nil, weekKey: String? = nil, startMinute: Int? = nil,
         durationMinutes: Int = 60, priority: Int = 1, urgencyColor: Int? = nil,
         goalID: UUID? = nil, recurringID: UUID? = nil, ddlID: UUID? = nil, ddlSubtaskID: UUID? = nil) {
        self.id = id; self.title = title; self.done = done; self.doneAt = doneAt
        self.createdAt = createdAt; self.day = day; self.weekKey = day == nil ? weekKey : nil
        self.startMinute = startMinute
        self.durationMinutes = durationMinutes; self.priority = priority
        self.urgencyColor = urgencyColor; self.goalID = goalID; self.recurringID = recurringID
        self.ddlID = ddlID; self.ddlSubtaskID = ddlSubtaskID
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decode(String.self, forKey: .title)
        done = try c.decodeIfPresent(Bool.self, forKey: .done) ?? false
        doneAt = try c.decodeIfPresent(Date.self, forKey: .doneAt)
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        day = try c.decodeIfPresent(String.self, forKey: .day)
        let wk = try c.decodeIfPresent(String.self, forKey: .weekKey)
        weekKey = day == nil ? wk : nil
        startMinute = try c.decodeIfPresent(Int.self, forKey: .startMinute)
        durationMinutes = try c.decodeIfPresent(Int.self, forKey: .durationMinutes) ?? 60
        priority = try c.decodeIfPresent(Int.self, forKey: .priority) ?? 1
        urgencyColor = try c.decodeIfPresent(Int.self, forKey: .urgencyColor)
        goalID = try c.decodeIfPresent(UUID.self, forKey: .goalID)
        recurringID = try c.decodeIfPresent(UUID.self, forKey: .recurringID)
        ddlID = try c.decodeIfPresent(UUID.self, forKey: .ddlID)
        ddlSubtaskID = try c.decodeIfPresent(UUID.self, forKey: .ddlSubtaskID)
    }

    var effectiveUrgency: TaskUrgency {
        if let uc = urgencyColor, let u = TaskUrgency(rawValue: uc) { return u }
        switch priority {
        case 2: return .critical
        case 0: return .low
        default: return .high
        }
    }

    var endMinute: Int? { startMinute.map { min(24 * 60, $0 + max(5, durationMinutes)) } }
}

struct Milestone: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var done = false
    var targetDate: Date? = nil

    init(id: UUID = UUID(), title: String, done: Bool = false, targetDate: Date? = nil) {
        self.id = id; self.title = title; self.done = done; self.targetDate = targetDate
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decode(String.self, forKey: .title)
        done = try c.decodeIfPresent(Bool.self, forKey: .done) ?? false
        targetDate = try c.decodeIfPresent(Date.self, forKey: .targetDate)
    }
}

/// 长期规划看重的人生维度（内置 8 大精选维度，支持用户自由增删改与排序）
struct LifeDimension: Codable, Identifiable, Equatable {
    var id: String
    var customName: String = ""
    var icon: String
    var colorIndex: Int

    static let palette: [Color] = [.pink, .blue, .purple, .green, .indigo, .orange, .red, .teal]
    static let iconOptions: [String] = [
        "✨", "💼", "🎨", "🏃", "📚", "💰", "❤️", "🌍",
        "🧠", "🎵", "🏋️", "🧘", "👗", "💻", "🎓", "🏠",
        "🌱", "✈️", "📷", "🍳", "🏆", "🐾", "☀️", "🎯"
    ]

    static let builtInIDs: Set<String> = [
        "appearance", "career", "hobbies", "health",
        "mind", "finance", "relationships", "lifestyle"
    ]

    static let defaults: [LifeDimension] = [
        LifeDimension(id: "appearance", icon: "✨", colorIndex: 0),
        LifeDimension(id: "career", icon: "💼", colorIndex: 1),
        LifeDimension(id: "hobbies", icon: "🎨", colorIndex: 2),
        LifeDimension(id: "health", icon: "🏃", colorIndex: 3),
        LifeDimension(id: "mind", icon: "📚", colorIndex: 4),
        LifeDimension(id: "finance", icon: "💰", colorIndex: 5),
        LifeDimension(id: "relationships", icon: "❤️", colorIndex: 6),
        LifeDimension(id: "lifestyle", icon: "🌍", colorIndex: 7),
    ]

    var color: Color { Self.palette[abs(colorIndex) % Self.palette.count] }

    var displayName: String {
        let trimmed = customName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        if Self.builtInIDs.contains(id) { return L("dim.\(id)") }
        return L("dim.untitled")
    }
}

struct Goal: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var why: String = ""
    var dimensionID: String? = nil
    var startDate: Date? = nil
    var targetDate: Date? = nil
    var milestones: [Milestone] = []
    var colorIndex = 0
    var completed = false
    var collapsed = false
    var createdAt = Date()

    static let palette: [Color] = [.orange, .blue, .green, .purple, .pink, .teal]
    var color: Color { Goal.palette[colorIndex % Goal.palette.count] }
    var effectiveStart: Date { startDate ?? createdAt }
    var effectiveEnd: Date {
        targetDate ?? Calendar.current.date(byAdding: .month, value: 3, to: effectiveStart) ?? effectiveStart
    }

    init(id: UUID = UUID(), title: String, why: String = "", dimensionID: String? = nil,
         startDate: Date? = Date(), targetDate: Date? = nil, milestones: [Milestone] = [],
         colorIndex: Int = 0, completed: Bool = false, collapsed: Bool = false, createdAt: Date = Date()) {
        self.id = id; self.title = title; self.why = why; self.dimensionID = dimensionID
        self.startDate = startDate; self.targetDate = targetDate; self.milestones = milestones
        self.colorIndex = colorIndex; self.completed = completed; self.collapsed = collapsed
        self.createdAt = createdAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decode(String.self, forKey: .title)
        why = try c.decodeIfPresent(String.self, forKey: .why) ?? ""
        dimensionID = try c.decodeIfPresent(String.self, forKey: .dimensionID)
        startDate = try c.decodeIfPresent(Date.self, forKey: .startDate)
        targetDate = try c.decodeIfPresent(Date.self, forKey: .targetDate)
        milestones = try c.decodeIfPresent([Milestone].self, forKey: .milestones) ?? []
        colorIndex = try c.decodeIfPresent(Int.self, forKey: .colorIndex) ?? 0
        completed = try c.decodeIfPresent(Bool.self, forKey: .completed) ?? false
        collapsed = try c.decodeIfPresent(Bool.self, forKey: .collapsed) ?? false
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
    }
}

struct Memo: Codable, Identifiable, Equatable {
    var id = UUID()
    var title = ""
    var body = ""
    var pinned = false
    var updatedAt = Date()

    var displayTitle: String {
        if !title.trimmingCharacters(in: .whitespaces).isEmpty { return title }
        let first = body.split(separator: "\n").first.map(String.init) ?? ""
        return first.isEmpty ? L("memo.untitled") : first
    }
}

enum RecurrenceKind: String, Codable, CaseIterable, Identifiable {
    case daily, weekdays, weekends, weekly, everyNDays
    var id: String { rawValue }
    var title: String { L("rec.kind.\(rawValue)") }
}

struct RecurrenceRule: Codable, Equatable {
    var kind: RecurrenceKind = .daily
    var weekdays: [Int] = [1, 3, 5]     // 1=周一 ... 7=周日（仅 .weekly 使用）
    var interval: Int = 2               // 每隔 N 天（仅 .everyNDays 使用）
    var anchorDay: String = Day.today   // 起始基准日 yyyy-MM-dd

    /// 判断某天是否符合该周期规则
    func matches(dayKey: String) -> Bool {
        guard dayKey >= anchorDay, let d = Day.date(dayKey) else { return false }
        let cal = Day.mondayCalendar
        // Apple weekday: 1=Sun, 2=Mon... → 转为 1=Mon...7=Sun
        let wd = ((cal.component(.weekday, from: d) + 5) % 7) + 1
        switch kind {
        case .daily: return true
        case .weekdays: return wd <= 5
        case .weekends: return wd >= 6
        case .weekly: return weekdays.contains(wd)
        case .everyNDays:
            guard let anchor = Day.date(anchorDay) else { return false }
            let diff = cal.dateComponents([.day], from: anchor, to: d).day ?? 0
            return diff >= 0 && diff % max(2, interval) == 0
        }
    }

    var summary: String {
        switch kind {
        case .daily: return L("rec.kind.daily")
        case .weekdays: return L("rec.kind.weekdays")
        case .weekends: return L("rec.kind.weekends")
        case .weekly:
            let syms = Day.weekdaySymbols()
            let names = weekdays.sorted().compactMap { $0 >= 1 && $0 <= 7 ? syms[$0 - 1] : nil }
            return names.isEmpty ? L("rec.kind.weekly") : names.joined(separator: "·")
        case .everyNDays:
            return L("rec.everySummary", max(2, interval))
        }
    }
}

struct RecurringTask: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var goalID: UUID? = nil
    var rule: RecurrenceRule = RecurrenceRule()
    var startMinute: Int? = nil
    var durationMinutes: Int = 30
    var priority: Int = 1
    var urgencyColor: Int? = nil
    var active: Bool = true
    var generatedDays: Set<String> = []
}

struct DailyReview: Codable, Equatable {
    var mood: String = ""
    var content: String = ""
    var updatedAt = Date()

    var isEmpty: Bool {
        mood.isEmpty && content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

/// 项目 DDL 拆分子步骤（支持一键派发到今日计划或本周随心办，勾选状态双向同步）
struct DDLSubtask: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var done: Bool = false
    var linkedTaskID: UUID? = nil
}

/// 项目硬截止 DDL（精确到日期与时刻、实时倒计时、拆分子步骤派发、桌面宠物临期预警）
struct ProjectDDL: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var category: String = ""
    var note: String = ""
    var dueDate: Date
    var urgencyColor: Int = TaskUrgency.critical.rawValue
    var subtasks: [DDLSubtask] = []
    var completed: Bool = false
    var completedAt: Date? = nil
    var pinnedCountdown: Bool = false
    var collapsed: Bool = false
    var createdAt: Date = Date()

    var effectiveUrgency: TaskUrgency {
        TaskUrgency(rawValue: urgencyColor) ?? .critical
    }

    var color: Color { effectiveUrgency.color }

    var stepProgress: Double {
        if completed { return 1.0 }
        guard !subtasks.isEmpty else { return 0 }
        return Double(subtasks.filter(\.done).count) / Double(subtasks.count)
    }

    /// 格式化剩余倒计时文案（compact=true 用于桌面宠物悬浮角标）
    static func formatCountdown(to due: Date, now: Date = Date(), compact: Bool = false) -> (text: String, isOverdue: Bool) {
        let diff = Int(due.timeIntervalSince(now))
        if diff < 0 {
            let absSec = abs(diff)
            let d = absSec / 86400
            let h = (absSec % 86400) / 3600
            let m = (absSec % 3600) / 60
            if compact {
                return (d > 0 ? L("ddl.overdueCompactD", d) : L("ddl.overdueCompactH", max(1, h)), true)
            }
            return (d > 0 ? L("ddl.overdueDH", d, h) : L("ddl.overdueHM", h, m), true)
        }
        let d = diff / 86400
        let h = (diff % 86400) / 3600
        let m = (diff % 3600) / 60
        let s = diff % 60
        if compact {
            if d > 0 { return (L("ddl.compactDH", d, h), false) }
            return (String(format: "%02d:%02d:%02d", h, m, s), false)
        }
        if d >= 7 {
            return (L("ddl.remainDHM", d, h, m), false)
        } else if d > 0 {
            return (String(format: "%@ %02d:%02d:%02d", L("ddl.daysPrefix", d), h, m, s), false)
        } else {
            return (String(format: "%02d:%02d:%02d", h, m, s), false)
        }
    }
}

struct PlannerData: Codable {
    var tasks: [TaskItem] = []
    var goals: [Goal] = []
    var dimensions: [LifeDimension] = LifeDimension.defaults
    var projectDDLs: [ProjectDDL] = []
    var memos: [Memo] = []
    var weekFocus: [String: String] = [:]   // 周一日期 -> 本周重点
    var recurringTasks: [RecurringTask] = []
    var dailyReviews: [String: DailyReview] = [:]   // yyyy-MM-dd -> 每日复盘随笔

    init(tasks: [TaskItem] = [], goals: [Goal] = [], dimensions: [LifeDimension] = LifeDimension.defaults,
         projectDDLs: [ProjectDDL] = [], memos: [Memo] = [], weekFocus: [String: String] = [:],
         recurringTasks: [RecurringTask] = [], dailyReviews: [String: DailyReview] = [:]) {
        self.tasks = tasks; self.goals = goals; self.dimensions = dimensions
        self.projectDDLs = projectDDLs; self.memos = memos
        self.weekFocus = weekFocus; self.recurringTasks = recurringTasks
        self.dailyReviews = dailyReviews
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        tasks = try c.decodeIfPresent([TaskItem].self, forKey: .tasks) ?? []
        goals = try c.decodeIfPresent([Goal].self, forKey: .goals) ?? []
        dimensions = try c.decodeIfPresent([LifeDimension].self, forKey: .dimensions) ?? LifeDimension.defaults
        projectDDLs = try c.decodeIfPresent([ProjectDDL].self, forKey: .projectDDLs) ?? []
        memos = try c.decodeIfPresent([Memo].self, forKey: .memos) ?? []
        weekFocus = try c.decodeIfPresent([String: String].self, forKey: .weekFocus) ?? [:]
        recurringTasks = try c.decodeIfPresent([RecurringTask].self, forKey: .recurringTasks) ?? []
        dailyReviews = try c.decodeIfPresent([String: DailyReview].self, forKey: .dailyReviews) ?? [:]
    }
}

// MARK: - 日期与时间工具

enum Day {
    private static let fmt: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    /// 以周一为每周第一天的日历（用于工作日/整周与月历）
    static var mondayCalendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2
        return c
    }

    static func key(_ d: Date) -> String { fmt.string(from: d) }
    static func date(_ k: String) -> Date? { fmt.date(from: k) }
    static var today: String { key(Date()) }
    static func offset(_ n: Int) -> String {
        key(Calendar.current.date(byAdding: .day, value: n, to: Date()) ?? Date())
    }

    static var nowMinute: Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    static func formatTime(_ minute: Int) -> String {
        String(format: "%02d:%02d", minute / 60, minute % 60)
    }

    static func formatHours(_ minutes: Int) -> String {
        if minutes < 60 { return "\(minutes)m" }
        let h = Double(minutes) / 60.0
        return minutes % 60 == 0 ? "\(minutes / 60)h" : String(format: "%.1fh", h)
    }

    /// 某一周的日期（周一为起点；workdaysOnly=true 返回周一至周五）
    static func weekDays(offset: Int, workdaysOnly: Bool = false) -> [Date] {
        let cal = mondayCalendar
        let thisWeekStart = cal.dateInterval(of: .weekOfYear, for: Date())?.start ?? Date()
        let start = cal.date(byAdding: .day, value: offset * 7, to: thisWeekStart) ?? thisWeekStart
        let count = workdaysOnly ? 5 : 7
        return (0..<count).compactMap { cal.date(byAdding: .day, value: $0, to: start) }
    }

    /// 某日期所在周的周一 key（yyyy-MM-dd）
    static func mondayKey(for date: Date = Date()) -> String {
        let start = mondayCalendar.dateInterval(of: .weekOfYear, for: date)?.start ?? date
        return key(start)
    }

    /// 某日期所在周相对本周的偏移周数（0 为本周）
    static func weekOffset(for date: Date) -> Int {
        let cal = mondayCalendar
        let thisWeekStart = cal.dateInterval(of: .weekOfYear, for: Date())?.start ?? Date()
        let targetWeekStart = cal.dateInterval(of: .weekOfYear, for: date)?.start ?? date
        let days = cal.dateComponents([.day], from: thisWeekStart, to: targetWeekStart).day ?? 0
        return days / 7
    }

    /// 某日期所在月相对本月的偏移月数（0 为本月）
    static func monthOffset(for date: Date) -> Int {
        let cal = mondayCalendar
        let nowComps = cal.dateComponents([.year, .month], from: Date())
        let targetComps = cal.dateComponents([.year, .month], from: date)
        guard let y0 = nowComps.year, let m0 = nowComps.month,
              let y1 = targetComps.year, let m1 = targetComps.month else { return 0 }
        return (y1 - y0) * 12 + (m1 - m0)
    }

    /// 某月的月历格子（周一到周日，包含前后补齐的日期）
    static func monthGrid(offset: Int) -> (monthStart: Date, days: [Date]) {
        let cal = mondayCalendar
        let now = Date()
        let comps = cal.dateComponents([.year, .month], from: now)
        let thisMonth = cal.date(from: comps) ?? now
        let monthStart = cal.date(byAdding: .month, value: offset, to: thisMonth) ?? thisMonth
        let range = cal.range(of: .day, in: .month, for: monthStart) ?? (1..<31)
        let firstWeekday = cal.component(.weekday, from: monthStart) // 1=Sun, 2=Mon...
        let leading = (firstWeekday + 5) % 7                          // 距周一的天数
        let totalCells = ((leading + range.count + 6) / 7) * 7
        let gridStart = cal.date(byAdding: .day, value: -leading, to: monthStart) ?? monthStart
        let days = (0..<totalCells).compactMap { cal.date(byAdding: .day, value: $0, to: gridStart) }
        return (monthStart, days)
    }

    /// 周一到周日的短名称（按当前语言）
    static func weekdaySymbols() -> [String] {
        let f = DateFormatter()
        f.locale = L10n.locale
        let syms = f.shortWeekdaySymbols ?? ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
        return Array(syms[1...6]) + [syms[0]]
    }

    static func format(_ d: Date, _ template: String) -> String {
        let f = DateFormatter()
        f.locale = L10n.locale
        f.setLocalizedDateFormatFromTemplate(template)
        return f.string(from: d)
    }

    static func label(_ k: String) -> String {
        switch k {
        case today: return L("day.today")
        case offset(1): return L("day.tomorrow")
        case offset(-1): return L("day.yesterday")
        default: return date(k).map { format($0, "MMMd") } ?? k
        }
    }
}

// MARK: - 重叠日程分列算法（时间轴左右并排 / 钟表视图同心分轨）

struct EventLane {
    let col: Int        // 第几列（0-based）
    let colCount: Int   // 所在重叠簇的总列数
}

enum CalendarLayout {
    struct Span { let key: String; let start: Int; let end: Int }

    static func computeLanes(spans rawSpans: [Span]) -> [String: EventLane] {
        let spans = rawSpans.sorted { a, b in
            if a.start != b.start { return a.start < b.start }
            return a.end > b.end
        }
        var clusters: [[Span]] = []
        var cur: [Span] = []
        var curMaxEnd = -1
        for sp in spans {
            if cur.isEmpty || sp.start < curMaxEnd {
                cur.append(sp)
                curMaxEnd = max(curMaxEnd, sp.end)
            } else {
                clusters.append(cur)
                cur = [sp]
                curMaxEnd = sp.end
            }
        }
        if !cur.isEmpty { clusters.append(cur) }

        var result: [String: EventLane] = [:]
        for cluster in clusters {
            var colEnds: [Int] = []
            var assigned: [(String, Int)] = []
            for sp in cluster {
                if let idx = colEnds.firstIndex(where: { $0 <= sp.start }) {
                    colEnds[idx] = sp.end
                    assigned.append((sp.key, idx))
                } else {
                    colEnds.append(sp.end)
                    assigned.append((sp.key, colEnds.count - 1))
                }
            }
            let total = max(1, colEnds.count)
            for (k, col) in assigned {
                result[k] = EventLane(col: col, colCount: total)
            }
        }
        return result
    }

    static func lanes(for tasks: [TaskItem]) -> [UUID: EventLane] {
        let spans = tasks.compactMap { t -> Span? in
            guard let s = t.startMinute else { return nil }
            let e = max(s + 5, t.endMinute ?? (s + 30))
            return Span(key: t.id.uuidString, start: s, end: e)
        }
        let raw = computeLanes(spans: spans)
        var out: [UUID: EventLane] = [:]
        for (k, v) in raw { if let u = UUID(uuidString: k) { out[u] = v } }
        return out
    }

    /// 同时把 PetPal 任务与 macOS 系统日历事件纳入并排分列计算，互不遮挡
    static func combinedLanes(tasks: [TaskItem], systemEvents: [SystemCalendarEvent]) -> [String: EventLane] {
        var spans: [Span] = tasks.compactMap { t in
            guard let s = t.startMinute else { return nil }
            return Span(key: "task:\(t.id.uuidString)", start: s, end: max(s + 5, t.endMinute ?? (s + 30)))
        }
        for ev in systemEvents {
            guard let s = ev.startMinute else { continue }
            spans.append(Span(key: "cal:\(ev.id)", start: s, end: max(s + 5, ev.endMinute ?? (s + 30))))
        }
        return computeLanes(spans: spans)
    }
}

// MARK: - 存储与查询

final class PlannerStore: ObservableObject {
    static let shared = PlannerStore()
    private static let file = "planner.json"

    @Published var data: PlannerData { didSet { scheduleSave() } }
    private var saveWork: DispatchWorkItem?
    private var notifiedTasks: Set<String> = []   // "yyyy-MM-dd:<uuid>" 当天已提醒的定时任务
    private var lastMaterializedDay: String = ""

    private init() {
        data = Storage.load(PlannerData.self, from: Self.file) ?? PlannerData()
        materializeRecurring()
    }

    private func scheduleSave() {
        saveWork?.cancel()
        let w = DispatchWorkItem { [weak self] in
            guard let self else { return }
            Storage.save(self.data, to: Self.file)
        }
        saveWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: w)
    }

    func saveNow() {
        saveWork?.cancel()
        Storage.save(data, to: Self.file)
    }

    // MARK: 任务查询
    private func sorted(_ items: [TaskItem]) -> [TaskItem] {
        items.sorted { a, b in
            if a.done != b.done { return !a.done }
            switch (a.startMinute, b.startMinute) {
            case let (x?, y?) where x != y: return x < y
            case (_?, nil): return true
            case (nil, _?): return false
            default: break
            }
            let ra = a.effectiveUrgency.rank, rb = b.effectiveUrgency.rank
            if ra != rb { return ra > rb }
            return a.createdAt < b.createdAt
        }
    }

    func tasks(on day: String) -> [TaskItem] { sorted(data.tasks.filter { $0.day == day }) }
    func timedTasks(on day: String) -> [TaskItem] {
        data.tasks.filter { $0.day == day && $0.startMinute != nil }
            .sorted { ($0.startMinute ?? 0) < ($1.startMinute ?? 0) }
    }
    func allDayTasks(on day: String) -> [TaskItem] {
        sorted(data.tasks.filter { $0.day == day && $0.startMinute == nil && $0.recurringID == nil })
    }
    func recurringDayTasks(on day: String) -> [TaskItem] {
        sorted(data.tasks.filter { $0.day == day && $0.startMinute == nil && $0.recurringID != nil })
    }
    func scheduledMinutes(on day: String) -> Int {
        data.tasks.filter { $0.day == day && $0.startMinute != nil }.reduce(0) { $0 + $1.durationMinutes }
    }

    var overdue: [TaskItem] {
        let t = Day.today
        return sorted(data.tasks.filter { !$0.done && ($0.day.map { $0 < t } ?? false) })
    }
    var todayPending: [TaskItem] { tasks(on: Day.today).filter { !$0.done } }
    var todayDone: [TaskItem] { tasks(on: Day.today).filter { $0.done } }
    var someday: [TaskItem] { sorted(data.tasks.filter { $0.day == nil && $0.weekKey == nil }) }
    func weekAnytimeTasks(weekKey: String) -> [TaskItem] {
        sorted(data.tasks.filter { $0.day == nil && $0.weekKey == weekKey })
    }
    func tasks(for goal: UUID) -> [TaskItem] { data.tasks.filter { $0.goalID == goal } }
    func goal(_ id: UUID) -> Goal? { data.goals.first { $0.id == id } }

    func color(for task: TaskItem) -> Color {
        if let uc = task.urgencyColor, let u = TaskUrgency(rawValue: uc) { return u.color }
        if let gid = task.goalID, let g = goal(gid) { return g.color }
        return task.effectiveUrgency.color
    }

    /// 今日当前正在进行 / 下一项定时任务（供宠物迷你浮窗使用）
    var currentAndNext: (current: TaskItem?, next: TaskItem?) {
        let now = Day.nowMinute
        let timed = timedTasks(on: Day.today).filter { !$0.done }
        let current = timed.first { t in
            guard let s = t.startMinute, let e = t.endMinute else { return false }
            return s <= now && now < e
        }
        let next = timed.first { ($0.startMinute ?? 0) > now && $0.id != current?.id }
        return (current, next)
    }

    /// 检查即将开始（提前 5 分钟预告、提前 1 分钟预告 + 到点准时提醒）的今日定时任务
    func checkUpcomingSchedule() {
        let today = Day.today
        if lastMaterializedDay != today { materializeRecurring() }

        let nowDate = Date()
        let comps = Calendar.current.dateComponents([.hour, .minute, .second], from: nowDate)
        let nowSec = (comps.hour ?? 0) * 3600 + (comps.minute ?? 0) * 60 + (comps.second ?? 0)

        for t in timedTasks(on: today) where !t.done {
            guard let s = t.startMinute else { continue }
            let targetSec = s * 60
            let remainSec = targetSec - nowSec
            let ageSec = nowDate.timeIntervalSince(t.createdAt)

            // 1. 到点准时提醒（0 ~ -120 秒窗口，到点必报）
            if remainSec <= 0 && remainSec >= -120 {
                let nowTag = "\(today):\(t.id.uuidString):\(s):now"
                if !notifiedTasks.contains(nowTag) {
                    notifiedTasks.insert(nowTag)
                    PetModel.shared.remindScheduledTask(t, inMinutes: 0)
                    Notifier.send(title: L("notify.scheduleTitle"),
                                  body: L("notify.scheduleBody", Day.formatTime(s), t.title))
                    break
                }
            }
            // 2. 提前 1 分钟即将开始提醒（剩余 45~60 秒，且创建已超过 15 秒，避免刚保存瞬间立刻弹窗）
            else if remainSec <= 60 && remainSec >= 45 && ageSec >= 15 {
                let min1Tag = "\(today):\(t.id.uuidString):\(s):1m"
                if !notifiedTasks.contains(min1Tag) {
                    notifiedTasks.insert(min1Tag)
                    PetModel.shared.remindScheduledTask(t, inMinutes: 1)
                    Notifier.send(title: L("notify.scheduleTitle"),
                                  body: L("notify.scheduleBody", Day.formatTime(s), t.title))
                    break
                }
            }
            // 3. 提前 5 分钟预告（剩余 285~300 秒，且创建已超过 60 秒）
            else if remainSec <= 300 && remainSec >= 285 && ageSec >= 60 {
                let min5Tag = "\(today):\(t.id.uuidString):\(s):5m"
                if !notifiedTasks.contains(min5Tag) {
                    notifiedTasks.insert(min5Tag)
                    PetModel.shared.remindScheduledTask(t, inMinutes: 5)
                    Notifier.send(title: L("notify.scheduleTitle"),
                                  body: L("notify.scheduleBody", Day.formatTime(s), t.title))
                    break
                }
            }
        }
    }

    /// 某目标在各天的完成次数（用于打卡热力图）
    func activityCounts(for goalID: UUID) -> [String: Int] {
        var counts: [String: Int] = [:]
        for t in data.tasks where t.goalID == goalID && t.done {
            let k = t.doneAt.map(Day.key) ?? t.day ?? Day.key(t.createdAt)
            counts[k, default: 0] += 1
        }
        return counts
    }

    /// 某天对应的目标截止日或里程碑（用于月历视图）
    func goalEvents(on day: String) -> [(goal: Goal, label: String, isDeadline: Bool)] {
        var out: [(Goal, String, Bool)] = []
        for g in data.goals {
            if let td = g.targetDate, Day.key(td) == day {
                out.append((g, g.title.isEmpty ? L("goal.untitled") : g.title, true))
            }
            for m in g.milestones {
                if let md = m.targetDate, Day.key(md) == day {
                    out.append((g, m.title, false))
                }
            }
        }
        return out
    }

    // MARK: 任务操作
    func addTask(_ title: String, day: String?, weekKey: String? = nil, startMinute: Int? = nil, durationMinutes: Int = 60,
                 priority: Int = 1, urgencyColor: Int? = nil, goalID: UUID? = nil) {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        let prio = urgencyColor.flatMap(TaskUrgency.init(rawValue:))?.legacyPriority ?? priority
        data.tasks.append(TaskItem(title: t, day: day, weekKey: day == nil ? weekKey : nil, startMinute: startMinute,
                                   durationMinutes: durationMinutes, priority: prio,
                                   urgencyColor: urgencyColor, goalID: goalID))
    }

    func setUrgency(_ id: UUID, _ urgency: TaskUrgency?) {
        modify(id) {
            $0.urgencyColor = urgency?.rawValue
            if let u = urgency { $0.priority = u.legacyPriority }
        }
    }

    func toggle(_ id: UUID) {
        guard let i = data.tasks.firstIndex(where: { $0.id == id }) else { return }
        data.tasks[i].done.toggle()
        let isDone = data.tasks[i].done
        data.tasks[i].doneAt = isDone ? Date() : nil
        // 若关联了项目 DDL 的子步骤，双向同步完成状态
        if let did = data.tasks[i].ddlID, let sid = data.tasks[i].ddlSubtaskID,
           let di = data.projectDDLs.firstIndex(where: { $0.id == did }),
           let si = data.projectDDLs[di].subtasks.firstIndex(where: { $0.id == sid }) {
            data.projectDDLs[di].subtasks[si].done = isDone
        }
        if isDone {
            let wasToday = data.tasks[i].day == Day.today
            let allDone = wasToday && todayPending.isEmpty
            PetModel.shared.celebrateTask(allDone: allDone)
        }
    }

    func modify(_ id: UUID, _ change: (inout TaskItem) -> Void) {
        guard let i = data.tasks.firstIndex(where: { $0.id == id }) else { return }
        change(&data.tasks[i])
        // 一旦排到具体某一天，自动脱离「本周随心办」池
        if data.tasks[i].day != nil {
            data.tasks[i].weekKey = nil
        }
    }

    func delete(_ id: UUID) {
        for di in data.projectDDLs.indices {
            for si in data.projectDDLs[di].subtasks.indices where data.projectDDLs[di].subtasks[si].linkedTaskID == id {
                data.projectDDLs[di].subtasks[si].linkedTaskID = nil
            }
        }
        data.tasks.removeAll { $0.id == id }
    }

    func titleBinding(_ id: UUID) -> Binding<String> {
        Binding(get: { self.data.tasks.first { $0.id == id }?.title ?? "" },
                set: { v in self.modify(id) { $0.title = v } })
    }

    // MARK: 目标与人生维度
    @discardableResult
    func addGoal(dimensionID: String? = nil) -> UUID {
        let start = Calendar.current.startOfDay(for: Date())
        let end = Calendar.current.date(byAdding: .day, value: 29, to: start)
        let colorIdx: Int = {
            if let did = dimensionID, let dim = dimension(for: did) {
                return dim.colorIndex % Goal.palette.count
            }
            return data.goals.count
        }()
        let g = Goal(title: "", dimensionID: dimensionID, startDate: start, targetDate: end, colorIndex: colorIdx)
        data.goals.insert(g, at: 0)
        return g.id
    }

    func dimension(for id: String?) -> LifeDimension? {
        guard let id else { return nil }
        return data.dimensions.first { $0.id == id }
    }

    func goals(in dimensionID: String?) -> [Goal] {
        data.goals.filter { $0.dimensionID == dimensionID }
    }

    func dimensionStats(_ dimensionID: String) -> (goals: [Goal], checkedDays: Int, totalDays: Int, progress: Double) {
        let gs = data.goals.filter { $0.dimensionID == dimensionID }
        guard !gs.isEmpty else { return ([], 0, 0, 0) }
        var checked = 0
        var total = 0
        var progSum = 0.0
        for g in gs {
            let st = checkInStats(for: g)
            checked += st.checkedDays
            total += st.totalDays
            progSum += st.progress
        }
        return (gs, checked, total, progSum / Double(gs.count))
    }

    func addDimension(name: String, icon: String, colorIndex: Int) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let ic = icon.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "✨" : icon.trimmingCharacters(in: .whitespacesAndNewlines)
        data.dimensions.append(LifeDimension(id: UUID().uuidString, customName: trimmed, icon: ic, colorIndex: colorIndex))
    }

    func restoreBuiltInDimension(_ preset: LifeDimension) {
        guard !data.dimensions.contains(where: { $0.id == preset.id }) else { return }
        data.dimensions.append(preset)
    }

    func modifyDimension(_ id: String, _ change: (inout LifeDimension) -> Void) {
        guard let i = data.dimensions.firstIndex(where: { $0.id == id }) else { return }
        change(&data.dimensions[i])
    }

    func moveDimension(from idx: Int, offset: Int) {
        let dest = idx + offset
        guard data.dimensions.indices.contains(idx), data.dimensions.indices.contains(dest) else { return }
        data.dimensions.swapAt(idx, dest)
    }

    func reorderDimension(fromID: String, toID: String) {
        guard fromID != toID,
              let fromIdx = data.dimensions.firstIndex(where: { $0.id == fromID }),
              let toIdx = data.dimensions.firstIndex(where: { $0.id == toID }) else { return }
        let item = data.dimensions.remove(at: fromIdx)
        data.dimensions.insert(item, at: toIdx)
    }

    func deleteDimension(_ id: String) {
        data.dimensions.removeAll { $0.id == id }
        for i in data.goals.indices where data.goals[i].dimensionID == id {
            data.goals[i].dimensionID = nil
        }
    }

    func resetDefaultDimensions() {
        data.dimensions = LifeDimension.defaults
    }

    func modifyGoal(_ id: UUID, _ change: (inout Goal) -> Void) {
        guard let i = data.goals.firstIndex(where: { $0.id == id }) else { return }
        change(&data.goals[i])
    }

    func setAllGoalsCollapsed(_ collapsed: Bool) {
        for i in data.goals.indices {
            data.goals[i].collapsed = collapsed
        }
    }

    func deleteGoal(_ id: UUID) {
        data.goals.removeAll { $0.id == id }
        data.recurringTasks.removeAll { $0.goalID == id }
        for i in data.tasks.indices where data.tasks[i].goalID == id { data.tasks[i].goalID = nil }
    }

    // MARK: 项目 DDL（倒计时、子步骤派发今日/本周、桌面宠物临期预警）

    static func defaultDDLDueDate(daysFromNow: Int = 3) -> Date {
        let cal = Calendar.current
        let base = cal.date(byAdding: .day, value: daysFromNow, to: cal.startOfDay(for: Date())) ?? Date()
        return cal.date(bySettingHour: 23, minute: 59, second: 0, of: base) ?? base
    }

    var pinnedCountdownDDL: ProjectDDL? {
        data.projectDDLs
            .filter { !$0.completed && $0.pinnedCountdown }
            .sorted { $0.dueDate < $1.dueDate }
            .first
    }

    var nearestActiveDDL: ProjectDDL? {
        data.projectDDLs
            .filter { !$0.completed }
            .sorted { $0.dueDate < $1.dueDate }
            .first
    }

    @discardableResult
    func addDDL(title: String = "", category: String = "", dueDate: Date? = nil,
                urgencyColor: Int = TaskUrgency.critical.rawValue) -> UUID {
        let item = ProjectDDL(
            title: title,
            category: category,
            dueDate: dueDate ?? Self.defaultDDLDueDate(daysFromNow: 3),
            urgencyColor: urgencyColor,
            pinnedCountdown: data.projectDDLs.filter({ !$0.completed }).isEmpty
        )
        data.projectDDLs.insert(item, at: 0)
        return item.id
    }

    func ddl(_ id: UUID) -> ProjectDDL? {
        data.projectDDLs.first { $0.id == id }
    }

    func modifyDDL(_ id: UUID, _ change: (inout ProjectDDL) -> Void) {
        guard let i = data.projectDDLs.firstIndex(where: { $0.id == id }) else { return }
        change(&data.projectDDLs[i])
    }

    func ddlBinding<T>(_ id: UUID, _ path: WritableKeyPath<ProjectDDL, T>, default def: T) -> Binding<T> {
        Binding(get: { self.ddl(id)?[keyPath: path] ?? def },
                set: { v in self.modifyDDL(id) { $0[keyPath: path] = v } })
    }

    func toggleDDLCompleted(_ id: UUID) {
        guard let i = data.projectDDLs.firstIndex(where: { $0.id == id }) else { return }
        data.projectDDLs[i].completed.toggle()
        if data.projectDDLs[i].completed {
            data.projectDDLs[i].completedAt = Date()
            data.projectDDLs[i].pinnedCountdown = false
            PetModel.shared.celebrateGoal()
        } else {
            data.projectDDLs[i].completedAt = nil
        }
    }

    func togglePinDDLCountdown(_ id: UUID) {
        guard let i = data.projectDDLs.firstIndex(where: { $0.id == id }) else { return }
        let newState = !data.projectDDLs[i].pinnedCountdown
        for idx in data.projectDDLs.indices {
            data.projectDDLs[idx].pinnedCountdown = (idx == i) ? newState : false
        }
    }

    func deleteDDL(_ id: UUID) {
        data.projectDDLs.removeAll { $0.id == id }
        for i in data.tasks.indices where data.tasks[i].ddlID == id {
            data.tasks[i].ddlID = nil
            data.tasks[i].ddlSubtaskID = nil
        }
    }

    func addDDLSubtask(ddlID: UUID, title: String) {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, let i = data.projectDDLs.firstIndex(where: { $0.id == ddlID }) else { return }
        data.projectDDLs[i].subtasks.append(DDLSubtask(title: t))
    }

    func toggleDDLSubtask(ddlID: UUID, subtaskID: UUID) {
        guard let di = data.projectDDLs.firstIndex(where: { $0.id == ddlID }),
              let si = data.projectDDLs[di].subtasks.firstIndex(where: { $0.id == subtaskID }) else { return }
        data.projectDDLs[di].subtasks[si].done.toggle()
        let isDone = data.projectDDLs[di].subtasks[si].done
        if let tid = data.projectDDLs[di].subtasks[si].linkedTaskID,
           let ti = data.tasks.firstIndex(where: { $0.id == tid }) {
            data.tasks[ti].done = isDone
            data.tasks[ti].doneAt = isDone ? Date() : nil
        }
        if isDone {
            PetModel.shared.celebrateTask(allDone: false)
        }
    }

    func deleteDDLSubtask(ddlID: UUID, subtaskID: UUID) {
        guard let di = data.projectDDLs.firstIndex(where: { $0.id == ddlID }),
              let si = data.projectDDLs[di].subtasks.firstIndex(where: { $0.id == subtaskID }) else { return }
        let linkedID = data.projectDDLs[di].subtasks[si].linkedTaskID
        data.projectDDLs[di].subtasks.remove(at: si)
        if let tid = linkedID, let ti = data.tasks.firstIndex(where: { $0.id == tid }) {
            data.tasks[ti].ddlSubtaskID = nil
        }
    }

    /// 一键将项目 DDL 子步骤派发到「今日计划」或「本周随心办」
    func dispatchDDLSubtask(ddlID: UUID, subtaskID: UUID, toToday: Bool) {
        guard let di = data.projectDDLs.firstIndex(where: { $0.id == ddlID }),
              let si = data.projectDDLs[di].subtasks.firstIndex(where: { $0.id == subtaskID }) else { return }
        let proj = data.projectDDLs[di]
        let sub = proj.subtasks[si]
        let prefix = proj.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let fullTitle = prefix.isEmpty ? sub.title : "[\(prefix)] \(sub.title)"

        if let existingID = sub.linkedTaskID,
           let ti = data.tasks.firstIndex(where: { $0.id == existingID }) {
            if toToday {
                data.tasks[ti].day = Day.today
                data.tasks[ti].weekKey = nil
            } else {
                data.tasks[ti].day = nil
                data.tasks[ti].startMinute = nil
                data.tasks[ti].weekKey = Day.mondayKey()
            }
            data.tasks[ti].title = fullTitle
            return
        }

        let prio = proj.effectiveUrgency.legacyPriority
        let newTask = TaskItem(
            title: fullTitle,
            done: sub.done,
            doneAt: sub.done ? Date() : nil,
            day: toToday ? Day.today : nil,
            weekKey: toToday ? nil : Day.mondayKey(),
            urgencyColor: proj.urgencyColor,
            ddlID: proj.id,
            ddlSubtaskID: sub.id
        )
        let _ = prio
        data.tasks.append(newTask)
        data.projectDDLs[di].subtasks[si].linkedTaskID = newTask.id
    }

    /// 每秒巡检即将到期的项目 DDL（剩 3 天 / 剩 1 天 / 剩 3 小时 / 到点截止），触发桌面宠物预警
    func checkUpcomingDDLs() {
        guard UserDefaults.standard.bool(forKey: Settings.ddlAlertEnabled) else { return }
        let now = Date()
        var notified = Set(UserDefaults.standard.stringArray(forKey: "notifiedDDLStages") ?? [])
        var dirty = false

        let active = data.projectDDLs
            .filter { !$0.completed }
            .sorted { $0.dueDate < $1.dueDate }

        for ddl in active {
            let remain = ddl.dueDate.timeIntervalSince(now)
            let age = now.timeIntervalSince(ddl.createdAt)
            let dueStamp = Int(ddl.dueDate.timeIntervalSince1970)

            let stage: String? = {
                if remain <= 0 && remain >= -300 {
                    return "due"
                } else if age >= 30 && remain > 0 && remain <= 3 * 3600 {
                    return "3h"
                } else if age >= 30 && remain > 3 * 3600 && remain <= 24 * 3600 {
                    return "1d"
                } else if age >= 30 && remain > 24 * 3600 && remain <= 72 * 3600 {
                    return "3d"
                }
                return nil
            }()

            guard let st = stage else { continue }
            let key = "\(ddl.id.uuidString):\(dueStamp):\(st)"
            guard !notified.contains(key) else { continue }

            notified.insert(key)
            dirty = true
            let cd = ProjectDDL.formatCountdown(to: ddl.dueDate, now: now, compact: false).text
            PetModel.shared.remindDDL(ddl, stage: st, remainText: cd)
            let title = ddl.title.isEmpty ? L("ddl.untitled") : ddl.title
            Notifier.send(
                title: L("notify.ddlTitle"),
                body: st == "due" ? L("pet.ddlDueNow", title) : L("notify.ddlBody", title, cd)
            )
            break
        }

        if dirty {
            // 控制缓存大小
            let trimmed = Array(notified.suffix(300))
            UserDefaults.standard.set(trimmed, forKey: "notifiedDDLStages")
        }
    }

    // MARK: 周期性待办
    func recurringTasks(for goalID: UUID) -> [RecurringTask] {
        data.recurringTasks.filter { $0.goalID == goalID }
    }

    func saveRecurring(_ item: RecurringTask) {
        let today = Day.today
        if let i = data.recurringTasks.firstIndex(where: { $0.id == item.id }) {
            // 修改规则时，清理掉今天起尚未完成的旧自动实例，再按新规则重新生成
            data.tasks.removeAll { $0.recurringID == item.id && !$0.done && ($0.day ?? "") >= today }
            var updated = item
            updated.generatedDays = updated.generatedDays.filter { $0 < today }
            data.recurringTasks[i] = updated
        } else {
            data.recurringTasks.append(item)
        }
        materializeRecurring(force: true)
    }

    func toggleRecurringActive(_ id: UUID) {
        guard let i = data.recurringTasks.firstIndex(where: { $0.id == id }) else { return }
        data.recurringTasks[i].active.toggle()
        if data.recurringTasks[i].active { materializeRecurring(force: true) }
    }

    func deleteRecurring(_ id: UUID) {
        let today = Day.today
        data.recurringTasks.removeAll { $0.id == id }
        // 移除未来尚未完成的自动生成实例，保留历史已完成记录
        data.tasks.removeAll { $0.recurringID == id && !$0.done && ($0.day ?? "") >= today }
    }

    func recurring(for id: UUID) -> RecurringTask? {
        data.recurringTasks.first { $0.id == id }
    }

    /// 为今天起未来 30 天自动生成尚未生成的周期性待办实例
    func materializeRecurring(force: Bool = false) {
        let today = Day.today
        if !force && lastMaterializedDay == today { return }
        lastMaterializedDay = today
        let horizon = (0..<30).map { Day.offset($0) }
        materializeRecurring(for: horizon)
    }

    /// 按需为指定日期列表（如切换到未来某周或某月）补齐周期性待办实例
    func materializeRecurring(for days: [String]) {
        let today = Day.today
        let targetDays = days.filter { $0 >= today }
        guard !targetDays.isEmpty else { return }
        var changed = false

        for idx in data.recurringTasks.indices {
            guard data.recurringTasks[idx].active else { continue }
            if let gid = data.recurringTasks[idx].goalID, goal(gid)?.completed == true { continue }
            for d in targetDays {
                guard !data.recurringTasks[idx].generatedDays.contains(d) else { continue }
                guard data.recurringTasks[idx].rule.matches(dayKey: d) else { continue }
                let rec = data.recurringTasks[idx]
                let exists = data.tasks.contains { $0.recurringID == rec.id && $0.day == d }
                if !exists {
                    data.tasks.append(TaskItem(
                        title: rec.title,
                        day: d,
                        startMinute: rec.startMinute,
                        durationMinutes: rec.durationMinutes,
                        priority: rec.priority,
                        urgencyColor: rec.urgencyColor,
                        goalID: rec.goalID,
                        recurringID: rec.id
                    ))
                }
                data.recurringTasks[idx].generatedDays.insert(d)
                changed = true
            }
        }
        if changed { scheduleSave() }
    }

    /// 按「已打卡天数 / 目标设定总天数」衡量长期目标进度
    func checkInStats(for g: Goal) -> (checkedDays: Int, totalDays: Int, progress: Double) {
        let cal = Calendar.current
        let start = cal.startOfDay(for: g.effectiveStart)
        let end = max(start, cal.startOfDay(for: g.effectiveEnd))
        let totalDays = max(1, (cal.dateComponents([.day], from: start, to: end).day ?? 0) + 1)
        let startKey = Day.key(start)
        let endKey = Day.key(end)
        let counts = activityCounts(for: g.id)
        let checkedDays = min(totalDays, counts.filter { $0.value > 0 && $0.key >= startKey && $0.key <= endKey }.count)
        let pct = g.completed ? 1.0 : (Double(checkedDays) / Double(totalDays))
        return (checkedDays, totalDays, pct)
    }

    func progress(_ g: Goal) -> Double {
        checkInStats(for: g).progress
    }

    func goalBinding<T>(_ id: UUID, _ path: WritableKeyPath<Goal, T>, default def: T) -> Binding<T> {
        Binding(get: { self.goal(id)?[keyPath: path] ?? def },
                set: { v in self.modifyGoal(id) { $0[keyPath: path] = v } })
    }

    // MARK: 备忘录
    @discardableResult
    func addMemo() -> UUID {
        let m = Memo()
        data.memos.insert(m, at: 0)
        return m.id
    }

    func memoBinding(_ id: UUID, _ path: WritableKeyPath<Memo, String>) -> Binding<String> {
        Binding(get: { self.data.memos.first { $0.id == id }?[keyPath: path] ?? "" },
                set: { v in
                    guard let i = self.data.memos.firstIndex(where: { $0.id == id }) else { return }
                    self.data.memos[i][keyPath: path] = v
                    self.data.memos[i].updatedAt = Date()
                })
    }

    func togglePin(_ id: UUID) {
        guard let i = data.memos.firstIndex(where: { $0.id == id }) else { return }
        data.memos[i].pinned.toggle()
    }

    func deleteMemo(_ id: UUID) { data.memos.removeAll { $0.id == id } }

    // MARK: 本周重点 & 每日复盘随笔
    func focusBinding(weekStart: Date) -> Binding<String> {
        let k = Day.key(weekStart)
        return Binding(get: { self.data.weekFocus[k] ?? "" },
                       set: { self.data.weekFocus[k] = $0 })
    }

    func review(for day: String) -> DailyReview {
        data.dailyReviews[day] ?? DailyReview()
    }

    func setReviewMood(_ mood: String, for day: String) {
        var r = data.dailyReviews[day] ?? DailyReview()
        r.mood = (r.mood == mood) ? "" : mood
        r.updatedAt = Date()
        if r.isEmpty { data.dailyReviews.removeValue(forKey: day) }
        else { data.dailyReviews[day] = r }
    }

    func reviewContentBinding(for day: String) -> Binding<String> {
        Binding(
            get: { self.data.dailyReviews[day]?.content ?? "" },
            set: { text in
                var r = self.data.dailyReviews[day] ?? DailyReview()
                r.content = text
                r.updatedAt = Date()
                if r.isEmpty { self.data.dailyReviews.removeValue(forKey: day) }
                else { self.data.dailyReviews[day] = r }
            }
        )
    }

    func appendJournalEntry(_ text: String, for day: String = Day.today) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var r = data.dailyReviews[day] ?? DailyReview()
        let stamp = Day.formatTime(Day.nowMinute)
        let line = "[\(stamp)] \(trimmed)"
        r.content = r.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? line
            : r.content + "\n" + line
        r.updatedAt = Date()
        data.dailyReviews[day] = r
    }
}
