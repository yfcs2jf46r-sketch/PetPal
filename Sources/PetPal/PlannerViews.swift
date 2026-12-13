import SwiftUI
import AppKit

// MARK: - 通用组件

struct TaskRow: View {
    let task: TaskItem
    var showDay = true
    var compact = false
    @ObservedObject var store = PlannerStore.shared
    @LocalState private var showEditor = false

    private var accent: Color { store.color(for: task) }

    var body: some View {
        HStack(spacing: 6) {
            // 左侧彩色紧急程度条：点击可直接切换紧急程度颜色
            Menu {
                ForEach(TaskUrgency.ordered) { u in
                    Button {
                        store.setUrgency(task.id, u)
                    } label: {
                        Label { Text(u.title) } icon: { Image(nsImage: u.menuIcon) }
                    }
                }
                if task.goalID != nil && task.urgencyColor != nil {
                    Divider()
                    Button(L("urg.followGoal")) { store.setUrgency(task.id, nil) }
                }
            } label: {
                RoundedRectangle(cornerRadius: 2.5)
                    .fill(task.done ? Color.secondary.opacity(0.3) : accent)
                    .frame(width: 5, height: compact ? 16 : 20)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help(L("urg.hint"))

            Button { withAnimation(.easeOut(duration: 0.2)) { store.toggle(task.id) } } label: {
                Image(systemName: task.done ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: compact ? 14 : 16))
                    .foregroundStyle(task.done ? Color.green : accent)
            }
            .buttonStyle(.plain)

            if let sm = task.startMinute {
                Text(Day.formatTime(sm))
                    .font(.caption.monospacedDigit().weight(.medium))
                    .foregroundStyle(task.done ? .secondary : accent)
                    .padding(.horizontal, 5).padding(.vertical, 1)
                    .background(Capsule().fill(accent.opacity(0.12)))
            }

            // 用 Text 显示，避免 TextField 拦截拖拽手势；点右侧时钟/编辑可改标题与时间
            Text(task.title)
                .font(compact ? .callout : .body)
                .strikethrough(task.done)
                .foregroundStyle(task.done ? .secondary : .primary)
                .lineLimit(compact ? 2 : 3)
                .frame(maxWidth: .infinity, alignment: .leading)

            if let gid = task.goalID, let g = store.goal(gid), !compact {
                Text(g.title.isEmpty ? L("goal.untitled") : g.title)
                    .font(.caption2)
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(Capsule().fill(g.color.opacity(0.16)))
                    .foregroundStyle(g.color)
                    .lineLimit(1)
            }
            if showDay, let d = task.day {
                Text(Day.label(d))
                    .font(.caption)
                    .foregroundStyle(d < Day.today && !task.done ? Color.red : .secondary)
            }
            if let rid = task.recurringID {
                HStack(spacing: 2) {
                    Image(systemName: "repeat")
                    if !compact, let rec = store.recurring(for: rid) {
                        Text(rec.rule.summary)
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
                .help(store.recurring(for: rid)?.rule.summary ?? "")
            }
            if task.effectiveUrgency == .critical && !task.done {
                Image(systemName: "flag.fill").font(.caption2).foregroundStyle(.red)
            }
            Button { showEditor = true } label: {
                Image(systemName: "clock")
                    .font(.caption)
                    .foregroundStyle(.secondary.opacity(0.75))
            }
            .buttonStyle(.plain)
            .help(L("task.editTime"))
            .popover(isPresented: $showEditor) {
                TaskEditPopover(taskID: task.id, dismiss: { showEditor = false })
            }
        }
        .padding(.vertical, compact ? 3 : 4)
        .padding(.horizontal, 4)
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { showEditor = true }
        .contextMenu { TaskMenu(task: task, openEditor: { showEditor = true }) }
        .draggable(task.id.uuidString) {
            HStack(spacing: 6) {
                Circle().fill(accent).frame(width: 8, height: 8)
                Text(task.title).font(.callout.weight(.medium)).lineLimit(1)
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .windowBackgroundColor)).shadow(radius: 4))
        }
    }
}

struct TaskMenu: View {
    let task: TaskItem
    var openEditor: (() -> Void)? = nil
    @ObservedObject var store = PlannerStore.shared

    var body: some View {
        if let openEditor {
            Button(L("task.editTime")) { openEditor() }
            Divider()
        }
        Button(L("task.doToday")) { store.modify(task.id) { $0.day = Day.today } }
        Button(L("task.doTomorrow")) { store.modify(task.id) { $0.day = Day.offset(1) } }
        Button(L("task.doThisWeek")) {
            store.modify(task.id) {
                $0.day = nil
                $0.startMinute = nil
                $0.weekKey = Day.mondayKey()
            }
        }
        Button(L("task.noDate")) { store.modify(task.id) { $0.day = nil; $0.weekKey = nil; $0.startMinute = nil } }
        Divider()
        Menu(L("task.urgency")) {
            ForEach(TaskUrgency.ordered) { u in
                Button {
                    store.setUrgency(task.id, u)
                } label: {
                    Label { Text(u.title) } icon: { Image(nsImage: u.menuIcon) }
                }
            }
            if task.goalID != nil && task.urgencyColor != nil {
                Divider()
                Button(L("urg.followGoal")) { store.setUrgency(task.id, nil) }
            }
        }
        Menu(L("task.linkGoal")) {
            Button(L("task.noGoal")) { store.modify(task.id) { $0.goalID = nil } }
            ForEach(store.data.goals.filter { !$0.completed }) { g in
                Button(g.title.isEmpty ? L("goal.untitled") : g.title) { store.modify(task.id) { $0.goalID = g.id } }
            }
        }
        Divider()
        Button(L("common.delete"), role: .destructive) { store.delete(task.id) }
    }
}

/// 轻量弹窗：本地草稿编辑标题、日期、具体时间、时长、优先级、关联目标，点确定后再保存（不会中途关闭弹窗）
struct TaskEditPopover: View {
    let taskID: UUID
    var dismiss: () -> Void = {}
    @ObservedObject var store = PlannerStore.shared
    @LocalState private var loaded = false
    @LocalState private var title = ""
    @LocalState private var hasDate = false
    @LocalState private var dateValue = Date()
    @LocalState private var hasTime = false
    @LocalState private var hour = 9
    @LocalState private var minute = 0
    @LocalState private var duration = 60
    @LocalState private var urgency: TaskUrgency = .high
    @LocalState private var useGoalDefaultColor = false
    @LocalState private var goalID: UUID? = nil

    private let durations = [5, 10, 15, 20, 25, 30, 45, 60, 90, 120, 180]
    private let quickHours = [9, 11, 14, 16, 20]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("task.scheduleTitle")).font(.headline)

            TextField("", text: $title)
                .textFieldStyle(.roundedBorder)

            Toggle(L("task.setDate"), isOn: Binding(
                get: { hasDate },
                set: { on in
                    hasDate = on
                    if !on { hasTime = false }
                }
            ))

            if hasDate {
                HStack(spacing: 6) {
                    DatePicker("", selection: $dateValue, displayedComponents: .date)
                        .labelsHidden().datePickerStyle(.field)
                    Button(L("day.today")) { dateValue = Date() }.controlSize(.small)
                    Button(L("day.tomorrow")) {
                        dateValue = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()
                    }.controlSize(.small)
                }
            }

            Toggle(L("task.setTime"), isOn: Binding(
                get: { hasTime },
                set: { on in
                    hasTime = on
                    if on && !hasDate {
                        hasDate = true
                        dateValue = Date()
                    }
                }
            ))

            if hasTime {
                HStack(spacing: 6) {
                    Text(L("task.startTime")).frame(width: 64, alignment: .leading)
                    Picker("", selection: $hour) {
                        ForEach(0..<24, id: \.self) { h in Text(String(format: "%02d", h)).tag(h) }
                    }
                    .labelsHidden().frame(width: 64)
                    Text(":")
                    Picker("", selection: $minute) {
                        ForEach(0..<60, id: \.self) { m in
                            Text(String(format: "%02d", m)).tag(m)
                        }
                    }
                    .labelsHidden().frame(width: 64)
                }

                // 快捷时间点
                HStack(spacing: 4) {
                    ForEach(quickHours, id: \.self) { qh in
                        Button(String(format: "%02d:00", qh)) {
                            hour = qh; minute = 0
                        }
                        .controlSize(.mini)
                        .buttonStyle(.bordered)
                    }
                }

                HStack(spacing: 6) {
                    Text(L("task.duration")).frame(width: 64, alignment: .leading)
                    Picker("", selection: $duration) {
                        ForEach(durations, id: \.self) { d in Text(Day.formatHours(d)).tag(d) }
                    }
                    .labelsHidden().frame(width: 140)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(L("task.urgency"))
                    Spacer()
                    Text(useGoalDefaultColor ? L("urg.followGoal") : urgency.title)
                        .font(.caption)
                        .foregroundStyle(useGoalDefaultColor ? .secondary : urgency.color)
                }
                UrgencySwatchPicker(selected: $urgency, useGoalDefault: $useGoalDefaultColor, hasGoal: goalID != nil)
            }

            HStack(spacing: 6) {
                Text(L("task.linkGoal")).frame(width: 64, alignment: .leading)
                Picker("", selection: $goalID) {
                    Text(L("task.noGoal")).tag(UUID?.none)
                    ForEach(store.data.goals.filter { !$0.completed }) { g in
                        Text(g.title.isEmpty ? L("goal.untitled") : g.title).tag(Optional(g.id))
                    }
                }
                .labelsHidden()
            }

            HStack {
                Button(L("common.delete"), role: .destructive) {
                    dismiss()
                    store.delete(taskID)
                }
                Spacer()
                Button(L("common.cancel")) { dismiss() }
                Button(L("common.save")) { save() }
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(14)
        .frame(width: 300)
        .onAppear { load() }
    }

    private func load() {
        guard !loaded, let task = store.data.tasks.first(where: { $0.id == taskID }) else { return }
        loaded = true
        title = task.title
        if let dk = task.day, let d = Day.date(dk) {
            hasDate = true
            dateValue = d
        } else {
            hasDate = false
            dateValue = Date()
        }
        if let sm = task.startMinute {
            hasTime = true
            hour = sm / 60
            minute = sm % 60
        } else {
            hasTime = false
            let nextMin = (Day.nowMinute + 2) % (24 * 60)
            hour = nextMin / 60
            minute = nextMin % 60
        }
        duration = task.durationMinutes
        goalID = task.goalID
        if let uc = task.urgencyColor, let u = TaskUrgency(rawValue: uc) {
            urgency = u
            useGoalDefaultColor = false
        } else if task.goalID != nil {
            urgency = task.effectiveUrgency
            useGoalDefaultColor = true
        } else {
            urgency = task.effectiveUrgency
            useGoalDefaultColor = false
        }
    }

    private func save() {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        dismiss()
        store.modify(taskID) {
            if !trimmed.isEmpty { $0.title = trimmed }
            $0.day = hasDate ? Day.key(dateValue) : nil
            $0.startMinute = (hasDate && hasTime) ? (hour * 60 + minute) : nil
            $0.durationMinutes = duration
            $0.goalID = goalID
            if useGoalDefaultColor && goalID != nil {
                $0.urgencyColor = nil
            } else {
                $0.urgencyColor = urgency.rawValue
                $0.priority = urgency.legacyPriority
            }
        }
    }
}

/// 6 色紧急程度色板选择器
struct UrgencySwatchPicker: View {
    @Binding var selected: TaskUrgency
    @Binding var useGoalDefault: Bool
    var hasGoal = false

    var body: some View {
        HStack(spacing: 8) {
            ForEach(TaskUrgency.ordered) { u in
                let isSelected = !useGoalDefault && selected == u
                Button {
                    selected = u
                    useGoalDefault = false
                } label: {
                    ZStack {
                        Circle()
                            .fill(u.color)
                            .frame(width: 22, height: 22)
                        if isSelected {
                            Image(systemName: "checkmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.white)
                        }
                    }
                    .overlay(
                        Circle()
                            .stroke(Color.primary.opacity(isSelected ? 0.55 : 0), lineWidth: 2)
                            .frame(width: 26, height: 26)
                    )
                }
                .buttonStyle(.plain)
                .help(u.title)
            }
            if hasGoal {
                Button(L("urg.followGoalShort")) {
                    useGoalDefault = true
                }
                .controlSize(.mini)
                .buttonStyle(.bordered)
                .tint(useGoalDefault ? .accentColor : .secondary)
            }
            Spacer(minLength: 0)
        }
    }
}

/// 添加栏旁边的快捷紧急色圆点菜单
struct UrgencyQuickMenu: View {
    @Binding var urgency: TaskUrgency

    var body: some View {
        Menu {
            ForEach(TaskUrgency.ordered) { u in
                Button {
                    urgency = u
                } label: {
                    Label { Text(u.title) } icon: { Image(nsImage: u.menuIcon) }
                }
            }
        } label: {
            Circle()
                .fill(urgency.color)
                .frame(width: 14, height: 14)
                .padding(4)
                .background(Circle().fill(urgency.color.opacity(0.15)))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(urgency.title)
    }
}

/// 右侧可折叠待办池（未安排日期的待办，可直接拖进今日时间轴或本周某一天）
struct BacklogSidebar: View {
    var showMoveToAnytime = true
    var targetWeekKey: String? = nil
    @ObservedObject var store = PlannerStore.shared
    @LocalState private var targeted = false
    @LocalState private var newUrgency: TaskUrgency = .high

    var body: some View {
        let items = store.someday
        let openCount = items.filter { !$0.done }.count
        let hasDone = items.contains { $0.done }

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(L("backlog.title"), systemImage: "tray")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                if hasDone {
                    Button(L("backlog.clearDone")) {
                        withAnimation { store.data.tasks.removeAll { $0.day == nil && $0.weekKey == nil && $0.done } }
                    }
                    .buttonStyle(.link).font(.caption2)
                }
                Text("\(openCount)").font(.caption).foregroundStyle(.secondary)
            }

            HStack(spacing: 4) {
                UrgencyQuickMenu(urgency: $newUrgency)
                QuickAddField(placeholder: L("backlog.add"), compact: true) {
                    store.addTask($0, day: nil, urgencyColor: newUrgency.rawValue)
                }
            }

            if items.isEmpty {
                EmptyHint(text: L("backlog.empty"), icon: "tray")
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 4) {
                        ForEach(items) { t in
                            BacklogItemRow(task: t, showMoveToAnytime: showMoveToAnytime, targetWeekKey: targetWeekKey)
                        }
                    }
                }
            }

            Spacer(minLength: 0)
            Text(L("backlog.dragHint")).font(.caption2).foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(width: 230)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.5))
        .overlay(Rectangle().stroke(targeted ? Color.accentColor : .clear, lineWidth: 2))
        .dropDestination(for: String.self) { ids, _ in
            for s in ids {
                if let id = UUID(uuidString: s) {
                    store.modify(id) { $0.day = nil; $0.weekKey = nil; $0.startMinute = nil }
                }
            }
            return true
        } isTargeted: { targeted = $0 }
    }
}

struct BacklogItemRow: View {
    let task: TaskItem
    var showMoveToAnytime = true
    var targetWeekKey: String? = nil
    @ObservedObject var store = PlannerStore.shared
    @LocalState private var hoverArrow = false

    var body: some View {
        let tipText = targetWeekKey != nil ? L("backlog.moveWeekAnytime") : L("backlog.moveAnytime")
        HStack(spacing: 4) {
            TaskRow(task: task, showDay: false, compact: true)
            if showMoveToAnytime || targetWeekKey != nil {
                Button {
                    withAnimation {
                        if let wk = targetWeekKey {
                            store.modify(task.id) { $0.day = nil; $0.startMinute = nil; $0.weekKey = wk }
                        } else {
                            store.modify(task.id) { $0.day = Day.today; $0.startMinute = nil }
                        }
                    }
                } label: {
                    Image(systemName: hoverArrow ? "arrow.left.circle.fill" : "arrow.left.circle")
                        .foregroundStyle(.orange)
                }
                .buttonStyle(.plain)
                .help(tipText)
                .onHover { hoverArrow = $0 }
                .overlay(alignment: .trailing) {
                    if hoverArrow {
                        Text(tipText)
                            .font(.system(size: 10, weight: .medium))
                            .fixedSize()
                            .padding(.horizontal, 6).padding(.vertical, 3)
                            .background(Capsule().fill(Color.black.opacity(0.84)))
                            .foregroundStyle(.white)
                            .offset(x: -22)
                            .allowsHitTesting(false)
                            .zIndex(50)
                    }
                }
            }
        }
        .padding(.vertical, 2)
        .background(RoundedRectangle(cornerRadius: 6).fill(Color.secondary.opacity(0.05)))
    }
}

struct QuickAddField: View {
    let placeholder: String
    var compact = false
    let onAdd: (String) -> Void
    @LocalState private var text = ""

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "plus.circle.fill").foregroundStyle(.orange)
            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
                .font(compact ? .callout : .body)
                .onSubmit {
                    onAdd(text)
                    text = ""
                }
        }
        .padding(compact ? 6 : 10)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.08)))
    }
}

struct ProgressRing: View {
    let done: Int
    let total: Int
    var size: CGFloat = 52

    var body: some View {
        let p = total == 0 ? 0 : Double(done) / Double(total)
        ZStack {
            Circle().stroke(Color.secondary.opacity(0.15), lineWidth: 5)
            Circle().trim(from: 0, to: p)
                .stroke(p >= 1 ? Color.green : Color.orange, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut, value: p)
            Text("\(done)/\(total)").font(.caption.bold()).monospacedDigit()
        }
        .frame(width: size, height: size)
    }
}

struct SectionHeader: View {
    let title: String
    var count: Int? = nil
    var color: Color = .secondary
    var body: some View {
        HStack(spacing: 6) {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(color)
            if let count { Text("\(count)").font(.caption).foregroundStyle(.secondary) }
        }
        .padding(.top, 4)
    }
}

struct EmptyHint: View {
    let text: String
    var icon = "sparkles"
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
            Text(text)
        }
        .font(.callout)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.vertical, 14)
    }
}

// MARK: - 今日计划（时间轴 + 全天区 + 可折叠待办池）

struct TodayView: View {
    @ObservedObject var store = PlannerStore.shared
    @ObservedObject var sysCal = SystemCalendarManager.shared
    @AppStorage("showBacklogToday") var showBacklog = true
    @AppStorage("todayScheduleStyle") var scheduleStyle = "timeline"   // "timeline" | "clock"
    @LocalState private var newHour = -1   // -1 表示全天，否则为整点小时
    @LocalState private var newDuration = 60
    @LocalState private var newUrgency: TaskUrgency = .high
    @LocalState private var allDayDropTarget = false
    @LocalState private var recurringDropTarget = false
    @LocalState private var showRecurringManager = false
    @LocalState private var showSectionRecurring = false
    @LocalState private var jumpNowTick = 0
    @AppStorage("todayTimelinePinned") var timelinePinned = true

    var body: some View {
        let pending = store.todayPending
        let done = store.todayDone
        let allDay = store.allDayTasks(on: Day.today)
        let recurringToday = store.recurringDayTasks(on: Day.today)
        let timed = store.timedTasks(on: Day.today)
        let sysAllDay = sysCal.allDayEvents(on: Day.today)
        let sysTimed = sysCal.timedEvents(on: Day.today)
        let totalMinutes = store.scheduledMinutes(on: Day.today)

        HStack(spacing: 0) {
            GeometryReader { pageGeo in
            ScrollViewReader { pageProxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // 头部
                    HStack(alignment: .center, spacing: 12) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(L("tab.today")).font(.title2.bold())
                            HStack(spacing: 10) {
                                Text(Day.format(Date(), "yyyyMMMMdEEEE")).foregroundStyle(.secondary)
                                if totalMinutes > 0 {
                                    Label(L("today.scheduled", Day.formatHours(totalMinutes)), systemImage: "clock")
                                        .font(.caption)
                                        .foregroundStyle(totalMinutes >= 7 * 60 ? Color.red : .orange)
                                }
                            }
                        }
                        Spacer()
                        ProgressRing(done: done.count, total: done.count + pending.count, size: 48)
                        Button {
                            sysCal.isEnabled.toggle()
                        } label: {
                            Label(L("syscal.toggle"), systemImage: sysCal.isEnabled ? "calendar.badge.checkmark" : "calendar")
                        }
                        .controlSize(.small)
                        .fixedSize()
                        .tint(sysCal.isEnabled ? .teal : .secondary)
                        Button { showRecurringManager = true } label: {
                            Label("\(L("rec.short")) (\(store.data.recurringTasks.filter(\.active).count))", systemImage: "repeat")
                        }
                        .controlSize(.small)
                        .fixedSize()
                        .popover(isPresented: $showRecurringManager) { RecurringManagerPopover() }
                        Button { withAnimation { showBacklog.toggle() } } label: {
                            Label(L("backlog.title"), systemImage: "sidebar.right")
                        }
                        .controlSize(.small)
                        .fixedSize()
                    }

                    if sysCal.isEnabled && sysCal.isDenied {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                            Text(L("syscal.denied")).font(.caption)
                            Button(L("syscal.openPrivacy")) { sysCal.openSystemPrivacySettings() }
                                .buttonStyle(.link).font(.caption)
                        }
                    }

                    if !sysAllDay.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(sysAllDay) { ev in
                                    HStack(spacing: 4) {
                                        Image(systemName: "calendar").font(.caption2).foregroundStyle(ev.color)
                                        Text(ev.title).font(.caption.weight(.medium))
                                        if !ev.calendarTitle.isEmpty {
                                            Text("· \(ev.calendarTitle)").font(.caption2).foregroundStyle(.secondary)
                                        }
                                    }
                                    .padding(.horizontal, 8).padding(.vertical, 4)
                                    .background(Capsule().fill(ev.color.opacity(0.14)))
                                }
                            }
                        }
                    }

                    // 快捷添加（可选颜色紧急度、全天或指定时间）
                    HStack(spacing: 8) {
                        UrgencyQuickMenu(urgency: $newUrgency)
                        QuickAddField(placeholder: L("today.add")) { title in
                            store.addTask(title, day: Day.today,
                                          startMinute: newHour >= 0 ? newHour * 60 : nil,
                                          durationMinutes: newDuration,
                                          urgencyColor: newUrgency.rawValue)
                        }
                        Picker("", selection: $newHour) {
                            Text(L("today.allDay")).tag(-1)
                            ForEach(0..<24, id: \.self) { h in Text(String(format: "%02d:00", h)).tag(h) }
                        }
                        .labelsHidden().frame(width: 96)
                        if newHour >= 0 {
                            Picker("", selection: $newDuration) {
                                ForEach([5, 10, 15, 30, 45, 60, 90, 120], id: \.self) { m in Text(Day.formatHours(m)).tag(m) }
                            }
                            .labelsHidden().frame(width: 72)
                        }
                    }

                    // 全天 / 随时可做（仅普通随心办，不含周期性待办）
                    VStack(alignment: .leading, spacing: 4) {
                        SectionHeader(title: L("today.allDaySection"), count: allDay.count)
                        if allDay.isEmpty {
                            Text(L("today.allDayEmpty")).font(.caption).foregroundStyle(.secondary).padding(.vertical, 4)
                        } else {
                            ForEach(allDay) { TaskRow(task: $0, showDay: false) }
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.05)))
                    .overlay(RoundedRectangle(cornerRadius: 10)
                        .stroke(allDayDropTarget ? Color.accentColor : .clear, lineWidth: 2))
                    .dropDestination(for: String.self) { ids, _ in
                        for s in ids {
                            if let id = UUID(uuidString: s) {
                                store.modify(id) { $0.day = Day.today; $0.startMinute = nil }
                            }
                        }
                        return true
                    } isTargeted: { allDayDropTarget = $0 }

                    // 周期性待办专属栏
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            SectionHeader(title: L("rec.section"), count: recurringToday.count, color: .orange)
                            Spacer()
                            Button { showSectionRecurring = true } label: {
                                Label(L("rec.add"), systemImage: "plus")
                            }
                            .controlSize(.mini)
                            .buttonStyle(.borderless)
                            .popover(isPresented: $showSectionRecurring) { RecurringManagerPopover() }
                        }
                        if recurringToday.isEmpty {
                            Text(L("today.recurringEmpty")).font(.caption).foregroundStyle(.secondary).padding(.vertical, 4)
                        } else {
                            ForEach(recurringToday) { TaskRow(task: $0, showDay: false) }
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.orange.opacity(0.05)))
                    .overlay(RoundedRectangle(cornerRadius: 10)
                        .stroke(recurringDropTarget ? Color.accentColor : Color.orange.opacity(0.18), lineWidth: 1))
                    .dropDestination(for: String.self) { ids, _ in
                        for s in ids {
                            if let id = UUID(uuidString: s) {
                                store.modify(id) { $0.day = Day.today; $0.startMinute = nil }
                            }
                        }
                        return true
                    } isTargeted: { recurringDropTarget = $0 }

                    // 日程区域：可切换「时间轴」或「钟表」视图
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            SectionHeader(title: scheduleStyle == "clock" ? L("today.clock") : L("today.timeline"), count: timed.count)
                            Spacer()
                            if scheduleStyle == "timeline" {
                                Text(L("today.timelineHint")).font(.caption).foregroundStyle(.secondary)
                                    .lineLimit(1).truncationMode(.tail).layoutPriority(-1)
                                Button {
                                    jumpNowTick += 1
                                } label: {
                                    Label(L("today.jumpNow"), systemImage: "location")
                                }
                                .controlSize(.small)
                                .fixedSize()
                                Button {
                                    withAnimation { timelinePinned.toggle() }
                                } label: {
                                    Image(systemName: timelinePinned
                                          ? "arrow.up.and.down.text.horizontal"
                                          : "rectangle.expand.vertical")
                                }
                                .controlSize(.small)
                                .help(timelinePinned ? L("today.timelineScrollPinned") : L("today.timelineScrollPage"))
                            }
                            Picker("", selection: $scheduleStyle) {
                                Label(L("today.view.timeline"), systemImage: "list.bullet.indent").tag("timeline")
                                Label(L("today.view.clock"), systemImage: "clock").tag("clock")
                            }
                            .pickerStyle(.segmented).labelsHidden().frame(width: 170)
                        }
                        if scheduleStyle == "clock" {
                            ClockScheduleView(day: Day.today, tasks: timed, systemEvents: sysTimed)
                        } else if timelinePinned {
                            // 时间轴独立滚动：在时间轴里滑只滚时间轴，在其它区域滑则整页滚动
                            ScrollViewReader { tlProxy in
                                ScrollView(.vertical) {
                                    DayTimelineView(day: Day.today, tasks: timed, systemEvents: sysTimed)
                                        .padding(.top, 8).padding(.bottom, 12).padding(.trailing, 4)
                                }
                                .frame(height: max(320, pageGeo.size.height - 70))
                                .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.03)))
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.15), lineWidth: 1))
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                                .onAppear {
                                    let curH = max(0, (Day.nowMinute / 60) - 1)
                                    DispatchQueue.main.async { tlProxy.scrollTo("hour-\(curH)", anchor: .top) }
                                }
                                .onChange(of: jumpNowTick) { _, _ in
                                    let curH = max(0, (Day.nowMinute / 60) - 1)
                                    withAnimation { tlProxy.scrollTo("hour-\(curH)", anchor: .top) }
                                }
                            }
                        } else {
                            DayTimelineView(day: Day.today, tasks: timed, systemEvents: sysTimed)
                                .onChange(of: jumpNowTick) { _, _ in
                                    guard !timelinePinned else { return }
                                    let curH = max(0, (Day.nowMinute / 60) - 1)
                                    withAnimation { pageProxy.scrollTo("hour-\(curH)", anchor: .top) }
                                }
                        }
                    }
                }
                .padding(20)
            }
            }
            }

            if showBacklog {
                Divider()
                BacklogSidebar()
            }
        }
    }
}

/// 00:00 – 24:00 全天 24h 时间轴：每小时 12 个 5 分钟小格，支持 5 分钟精度拖入排期、点击添加、当前时间红线
struct DayTimelineView: View {
    let day: String
    let tasks: [TaskItem]
    var systemEvents: [SystemCalendarEvent] = []
    @ObservedObject var store = PlannerStore.shared
    @LocalState private var hoverDropMinute: Int? = nil
    @LocalState private var addingMinute: Int? = nil
    @LocalState private var addingTitle = ""

    private let startHour = 0
    private let endHour = 24
    private let slotHeight: CGFloat = 10          // 每 5 分钟 = 10pt → 1 小时 = 120pt
    private var hourHeight: CGFloat { slotHeight * 12 }

    var body: some View {
        let totalHeight = CGFloat(endHour - startHour) * hourHeight

        ZStack(alignment: .topLeading) {
            // 每小时 12 个 5 分钟小格
            VStack(spacing: 0) {
                ForEach(startHour..<endHour, id: \.self) { h in
                    HStack(alignment: .top, spacing: 8) {
                        // 左侧时间刻度（整点 + 半点）
                        ZStack(alignment: .topTrailing) {
                            Text(String(format: "%02d:00", h))
                                .font(.caption.monospacedDigit().weight(.medium))
                                .foregroundStyle(.secondary)
                                .offset(y: -6)
                            Text(":30")
                                .font(.system(size: 9).monospacedDigit())
                                .foregroundStyle(.tertiary)
                                .offset(y: slotHeight * 6 - 5)
                        }
                        .frame(width: 44, height: hourHeight, alignment: .topTrailing)

                        // 右侧 12 个 5 分钟格子
                        VStack(spacing: 0) {
                            ForEach(0..<12, id: \.self) { slot in
                                let m = h * 60 + slot * 5
                                let lineColor: Color = slot == 0
                                    ? Color.secondary.opacity(0.32)
                                    : (slot == 6 ? Color.secondary.opacity(0.2) : Color.secondary.opacity(0.08))
                                let lineHeight: CGFloat = slot == 0 ? 1 : 0.5

                                Rectangle()
                                    .fill(hoverDropMinute == m ? Color.accentColor.opacity(0.22) : Color.clear)
                                    .frame(height: slotHeight)
                                    .overlay(alignment: .top) {
                                        Rectangle().fill(lineColor).frame(height: lineHeight)
                                    }
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        addingMinute = m
                                        addingTitle = ""
                                    }
                                    .dropDestination(for: String.self) { ids, _ in
                                        for s in ids {
                                            if let id = UUID(uuidString: s) {
                                                store.modify(id) { $0.day = day; $0.startMinute = m }
                                            }
                                        }
                                        return true
                                    } isTargeted: { targeted in
                                        if targeted { hoverDropMinute = m }
                                        else if hoverDropMinute == m { hoverDropMinute = nil }
                                    }
                            }
                        }
                    }
                    .frame(height: hourHeight)
                    .id("hour-\(h)")
                }
            }

            // 拖放悬停提示条
            if let hm = hoverDropMinute {
                let y = CGFloat(hm - startHour * 60) / 5.0 * slotHeight
                Text(L("today.dropHere", Day.formatTime(hm)))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8).padding(.vertical, 2)
                    .background(Capsule().fill(Color.accentColor))
                    .padding(.leading, 56)
                    .offset(y: max(0, y - 4))
                    .allowsHitTesting(false)
            }

            // 点击某 5 分钟格后的快捷输入框
            if let am = addingMinute {
                let y = CGFloat(am - startHour * 60) / 5.0 * slotHeight
                HStack(spacing: 6) {
                    TextField(L("today.addAtHour", Day.formatTime(am)), text: $addingTitle)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit { commitAdd(minute: am) }
                    Button(L("common.cancel")) { addingMinute = nil }.controlSize(.small)
                }
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .windowBackgroundColor)).shadow(radius: 4))
                .padding(.leading, 56).padding(.trailing, 8)
                .offset(y: max(0, y))
                .zIndex(20)
            }

            // 彩色时间块（高度严格与时长成正比，PetPal 任务与系统日历事件自动并排分列）
            let lanes = CalendarLayout.combinedLanes(tasks: tasks, systemEvents: systemEvents)
            GeometryReader { geo in
                let gap: CGFloat = 4
                let availW = max(60, geo.size.width)
                ForEach(systemEvents) { ev in
                    if let sm = ev.startMinute {
                        let lane = lanes["cal:\(ev.id)"] ?? EventLane(col: 0, colCount: 1)
                        let colW = (availW - gap * CGFloat(lane.colCount - 1)) / CGFloat(lane.colCount)
                        let xOffset = CGFloat(lane.col) * (colW + gap)
                        SystemCalendarTimelineBlock(event: ev, startHour: startHour, hourHeight: hourHeight)
                            .frame(width: max(40, colW))
                            .offset(x: xOffset, y: max(0, CGFloat(sm - startHour * 60) / 60.0 * hourHeight))
                    }
                }
                ForEach(tasks) { t in
                    if t.startMinute != nil {
                        let lane = lanes["task:\(t.id.uuidString)"] ?? EventLane(col: 0, colCount: 1)
                        let colW = (availW - gap * CGFloat(lane.colCount - 1)) / CGFloat(lane.colCount)
                        let xOffset = CGFloat(lane.col) * (colW + gap)
                        TimelineBlock(task: t, startHour: startHour, endHour: endHour, hourHeight: hourHeight)
                            .frame(width: max(40, colW))
                            .offset(x: xOffset)
                    }
                }
            }
            .padding(.leading, 56)
            .padding(.trailing, 8)

            // 当前时间红线（仅当天显示）
            if day == Day.today {
                TimelineView(.periodic(from: .now, by: 60)) { _ in
                    let now = Day.nowMinute
                    if now >= startHour * 60 && now <= endHour * 60 {
                        let y = CGFloat(now - startHour * 60) / 60.0 * hourHeight
                        HStack(spacing: 0) {
                            Circle().fill(Color.red).frame(width: 7, height: 7)
                            Rectangle().fill(Color.red).frame(height: 1.5)
                        }
                        .padding(.leading, 48)
                        .offset(y: y - 3.5)
                        .allowsHitTesting(false)
                    }
                }
            }
        }
        .frame(height: totalHeight)
        .padding(.vertical, 6)
    }

    private func commitAdd(minute: Int) {
        let t = addingTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if !t.isEmpty { store.addTask(t, day: day, startMinute: minute, durationMinutes: 30) }
        addingMinute = nil
        addingTitle = ""
    }
}

struct TimelineBlock: View {
    let task: TaskItem
    let startHour: Int
    let endHour: Int
    let hourHeight: CGFloat
    @ObservedObject var store = PlannerStore.shared
    @LocalState private var showEditor = false
    @LocalState private var topDeltaMin = 0      // 拖动顶边时的临时偏移（分钟）
    @LocalState private var bottomDeltaMin = 0   // 拖动底边时的临时偏移（分钟）
    @LocalState private var hovering = false
    @LocalState private var resizing = false

    private var baseStart: Int { task.startMinute ?? startHour * 60 }
    private var baseEnd: Int { min(endHour * 60, baseStart + max(5, task.durationMinutes)) }

    private var previewStart: Int {
        let minStart = startHour * 60
        let maxStart = baseEnd - 5
        return min(maxStart, max(minStart, baseStart + topDeltaMin))
    }

    private var previewEnd: Int {
        let minEnd = previewStart + 5
        let maxEnd = endHour * 60
        return min(maxEnd, max(minEnd, baseEnd + bottomDeltaMin))
    }

    private var previewDuration: Int { max(5, previewEnd - previewStart) }

    /// 吸附到 5 分钟刻度
    private func snap5(_ dy: CGFloat) -> Int {
        let raw = Double(dy / hourHeight) * 60.0
        return Int((raw / 5.0).rounded()) * 5
    }

    var body: some View {
        let color = store.color(for: task)
        let top = CGFloat(previewStart - startHour * 60) / 60.0 * hourHeight
        // 高度严格与分钟数成正比（5m ≈ 9pt，15m ≈ 29pt，30m ≈ 59pt，60m ≈ 119pt）
        let height = max(9, CGFloat(previewDuration) / 60.0 * hourHeight - 1)
        let rangeText = "\(Day.formatTime(previewStart))–\(Day.formatTime(previewEnd))"
        let tiny = previewDuration <= 10
        let handleH: CGFloat = tiny ? 3 : 6

        ZStack(alignment: .top) {
            // 中间主体区：点击编辑、拖动整个块移动时间
            HStack(spacing: tiny ? 4 : 8) {
                Button { withAnimation { store.toggle(task.id) } } label: {
                    Image(systemName: task.done ? "checkmark.circle.fill" : "circle")
                        .font(tiny ? .system(size: 9) : .callout)
                        .foregroundStyle(task.done ? Color.green : color)
                }
                .buttonStyle(.plain)

                if previewDuration >= 25 {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(task.title)
                                .font(.callout.weight(.medium))
                                .strikethrough(task.done)
                                .foregroundStyle(task.done ? .secondary : .primary)
                                .lineLimit(1)
                            if let gid = task.goalID, let g = store.goal(gid) {
                                Text(g.title.isEmpty ? L("goal.untitled") : g.title)
                                    .font(.caption2)
                                    .padding(.horizontal, 5).padding(.vertical, 1)
                                    .background(Capsule().fill(g.color.opacity(0.2)))
                                    .foregroundStyle(g.color)
                                    .lineLimit(1)
                            }
                        }
                        Text("\(rangeText) · \(Day.formatHours(previewDuration))")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(resizing ? color : .secondary)
                    }
                } else {
                    Text(task.title)
                        .font(tiny ? .system(size: 9, weight: .medium) : .caption.weight(.medium))
                        .strikethrough(task.done)
                        .foregroundStyle(task.done ? .secondary : .primary)
                        .lineLimit(1)
                }

                Spacer()

                if previewDuration < 25 {
                    Text("\(rangeText) (\(Day.formatHours(previewDuration)))")
                        .font(tiny ? .system(size: 8).monospacedDigit() : .caption2.monospacedDigit())
                        .foregroundStyle(resizing ? color : .secondary)
                }
            }
            .padding(.horizontal, tiny ? 6 : 10)
            .padding(.vertical, tiny ? 0 : 2)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: tiny ? 4 : 7).fill(color.opacity(task.done ? 0.08 : (resizing ? 0.26 : 0.16))))
            .overlay(alignment: .leading) {
                RoundedRectangle(cornerRadius: 2).fill(task.done ? .secondary : color).frame(width: 4)
            }
            .overlay(RoundedRectangle(cornerRadius: tiny ? 4 : 7).stroke(resizing ? color : .clear, lineWidth: 1.5))
            .contentShape(Rectangle())
            .onTapGesture { showEditor = true }
            .popover(isPresented: $showEditor) {
                TaskEditPopover(taskID: task.id, dismiss: { showEditor = false })
            }
            .contextMenu { TaskMenu(task: task, openEditor: { showEditor = true }) }
            .draggable(task.id.uuidString) {
                HStack(spacing: 6) {
                    Circle().fill(color).frame(width: 8, height: 8)
                    Text(task.title).font(.callout.weight(.medium)).lineLimit(1)
                }
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .windowBackgroundColor)).shadow(radius: 4))
            }

            // 顶部 & 底部边缘拖拽区（按 5 分钟吸附）
            VStack(spacing: 0) {
                ResizeHandle(color: color, visible: (hovering || resizing) && !tiny, height: handleH)
                    .gesture(
                        DragGesture(minimumDistance: 2, coordinateSpace: .global)
                            .onChanged { v in
                                resizing = true
                                topDeltaMin = snap5(v.translation.height)
                            }
                            .onEnded { _ in
                                let finalStart = previewStart
                                let finalDur = previewDuration
                                topDeltaMin = 0
                                resizing = false
                                store.modify(task.id) {
                                    $0.startMinute = finalStart
                                    $0.durationMinutes = finalDur
                                }
                            }
                    )

                Spacer(minLength: 0)

                ResizeHandle(color: color, visible: hovering || resizing, height: handleH)
                    .gesture(
                        DragGesture(minimumDistance: 2, coordinateSpace: .global)
                            .onChanged { v in
                                resizing = true
                                bottomDeltaMin = snap5(v.translation.height)
                            }
                            .onEnded { _ in
                                let finalDur = previewDuration
                                bottomDeltaMin = 0
                                resizing = false
                                store.modify(task.id) {
                                    $0.durationMinutes = finalDur
                                }
                            }
                    )
            }
        }
        .frame(height: height)
        .offset(y: max(0, top))
        .onHover { hovering = $0 }
    }
}

/// 时间块上下边缘的拖拽手柄（悬停时切换为上下缩放光标）
struct ResizeHandle: View {
    let color: Color
    let visible: Bool
    var height: CGFloat = 6

    var body: some View {
        ZStack {
            Color.clear
            if visible {
                Capsule()
                    .fill(color.opacity(0.75))
                    .frame(width: 28, height: 2.5)
            }
        }
        .frame(height: height)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .onHover { inside in
            if inside { NSCursor.resizeUpDown.push() } else { NSCursor.pop() }
        }
    }
}

// MARK: - 本周计划（周一至周五 / 整周切换 + 负载提示 + 可折叠待办池）

struct WeekView: View {
    @ObservedObject var store = PlannerStore.shared
    @AppStorage("weekWorkdaysOnly") var workdaysOnly = true
    @AppStorage("showBacklogWeek") var showBacklog = true
    @LocalState private var weekOffset = 0
    @LocalState private var showRecurringManager = false
    @LocalState private var showWeekPicker = false
    @LocalState private var anytimeUrgency: TaskUrgency = .high
    @LocalState private var anytimeTargeted = false

    var body: some View {
        let days = Day.weekDays(offset: weekOffset, workdaysOnly: workdaysOnly)
        let allWeekDays = Day.weekDays(offset: weekOffset, workdaysOnly: false)
        let mondayDate = allWeekDays.first ?? Date()
        let mondayKey = Day.key(mondayDate)
        let keys = days.map(Day.key)
        let weekTasks = store.data.tasks.filter { t in t.day.map(keys.contains) ?? false }
        let weekAnytime = store.weekAnytimeTasks(weekKey: mondayKey)
        let totalCount = weekTasks.count + weekAnytime.count
        let doneCount = weekTasks.filter(\.done).count + weekAnytime.filter(\.done).count

        HStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // 第 1 行：标题 + 进度环 + 周期/待办池按钮
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(L("tab.week")).font(.title2.bold())
                            if let f = days.first, let l = days.last {
                                Text("\(Day.format(f, "MMMd")) – \(Day.format(l, "MMMd"))")
                                    .font(.callout).foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        ProgressRing(done: doneCount, total: totalCount, size: 42)
                        Button { showRecurringManager = true } label: {
                            Label(L("rec.short"), systemImage: "repeat")
                        }
                        .controlSize(.small)
                        .popover(isPresented: $showRecurringManager) { RecurringManagerPopover() }
                        Button { withAnimation { showBacklog.toggle() } } label: {
                            Label(L("backlog.title"), systemImage: "sidebar.right")
                        }
                        .controlSize(.small)
                    }

                    // 第 2 行：5天/7天切换 + 上一周/本周/下一周
                    HStack(spacing: 10) {
                        Picker("", selection: $workdaysOnly) {
                            Text(L("week.workdays")).tag(true)
                            Text(L("week.fullWeek")).tag(false)
                        }
                        .pickerStyle(.segmented).labelsHidden().frame(width: 180)
                        Spacer()
                        HStack(spacing: 4) {
                            Button { weekOffset -= 1 } label: { Image(systemName: "chevron.left") }
                            Button { showWeekPicker = true } label: {
                                Label(L("week.pickWeek"), systemImage: "calendar")
                            }
                            .popover(isPresented: $showWeekPicker) {
                                WeekPickerPopover(weekOffset: $weekOffset, dismiss: { showWeekPicker = false })
                            }
                            Button(L("week.thisWeek")) { weekOffset = 0 }.disabled(weekOffset == 0)
                            Button { weekOffset += 1 } label: { Image(systemName: "chevron.right") }
                        }
                        .controlSize(.small)
                    }

                    // 第 3 行：左侧「本周重点」 + 右侧「本周随心办」（可勾选、可与每日分栏及待办池双向拖拽）
                    HStack(alignment: .top, spacing: 14) {
                        VStack(alignment: .leading, spacing: 6) {
                            Label(L("week.focus"), systemImage: "scope")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.orange)
                            let focusBinding = store.focusBinding(weekStart: mondayDate)
                            ZStack(alignment: .topLeading) {
                                TextEditor(text: focusBinding)
                                    .font(.body)
                                    .scrollContentBackground(.hidden)
                                    .padding(6)
                                if focusBinding.wrappedValue.isEmpty {
                                    Text(L("week.focusPlaceholder"))
                                        .foregroundStyle(.tertiary)
                                        .padding(.horizontal, 11).padding(.vertical, 6)
                                        .allowsHitTesting(false)
                                }
                            }
                            .frame(minHeight: 96, maxHeight: 150)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .textBackgroundColor).opacity(0.65)))
                        }
                        .padding(10)
                        .frame(minWidth: 260, maxWidth: 380, alignment: .topLeading)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.orange.opacity(0.07)))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.orange.opacity(0.2), lineWidth: 1))

                        // 本周随心办（这周想做、暂不限定周几的待办，可直接勾选或拖入下方任意一天）
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Label(L("week.anytimeTitle"), systemImage: "sparkles.rectangle.stack")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.teal)
                                Text("\(weekAnytime.filter { !$0.done }.count)")
                                    .font(.caption.monospacedDigit())
                                    .padding(.horizontal, 6).padding(.vertical, 1)
                                    .background(Capsule().fill(Color.teal.opacity(0.15)))
                                    .foregroundStyle(.teal)
                                Spacer()
                                Text(L("week.anytimeHint"))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }

                            HStack(spacing: 6) {
                                UrgencyQuickMenu(urgency: $anytimeUrgency)
                                QuickAddField(placeholder: L("week.anytimeAdd"), compact: true) { title in
                                    store.addTask(title, day: nil, weekKey: mondayKey, urgencyColor: anytimeUrgency.rawValue)
                                }
                            }

                            if weekAnytime.isEmpty {
                                Text(L("week.anytimeEmpty"))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .padding(.vertical, 8)
                            } else {
                                VStack(alignment: .leading, spacing: 2) {
                                    ForEach(weekAnytime) { t in
                                        TaskRow(task: t, showDay: false, compact: true)
                                    }
                                }
                            }
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, minHeight: 132, alignment: .topLeading)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.teal.opacity(0.06)))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(anytimeTargeted ? Color.accentColor : Color.teal.opacity(0.22),
                                        lineWidth: anytimeTargeted ? 2 : 1)
                        )
                        .dropDestination(for: String.self) { ids, _ in
                            for s in ids {
                                if let id = UUID(uuidString: s) {
                                    store.modify(id) {
                                        $0.day = nil
                                        $0.startMinute = nil
                                        $0.weekKey = mondayKey
                                    }
                                }
                            }
                            return true
                        } isTargeted: { anytimeTargeted = $0 }
                    }

                    // 每天分栏：窗口窄时保持舒适列宽并横向滚动，绝不挤压错乱
                    ScrollView(.horizontal, showsIndicators: true) {
                        HStack(alignment: .top, spacing: 10) {
                            ForEach(days, id: \.self) { d in DayColumn(date: d) }
                        }
                        .padding(.bottom, 8)
                    }

                    Text(L("week.dragHint")).font(.caption).foregroundStyle(.secondary)
                }
                .padding(20)
            }

            if showBacklog {
                Divider()
                BacklogSidebar(showMoveToAnytime: false, targetWeekKey: mondayKey)
            }
        }
        .onChange(of: weekOffset) { _, newOffset in
            let nextDays = Day.weekDays(offset: newOffset, workdaysOnly: false).map(Day.key)
            store.materializeRecurring(for: nextDays)
        }
    }
}

struct DayColumn: View {
    let date: Date
    @ObservedObject var store = PlannerStore.shared
    @LocalState private var targeted = false

    var body: some View {
        let key = Day.key(date)
        let isToday = key == Day.today
        let tasks = store.tasks(on: key)
        let mins = store.scheduledMinutes(on: key)
        let overloaded = mins >= 7 * 60

        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Text(Day.format(date, "EEE")).font(.headline)
                Text(Day.format(date, "Md")).font(.caption).foregroundStyle(.secondary)
                Spacer()
                if mins > 0 {
                    Text(Day.formatHours(mins))
                        .font(.caption2.monospacedDigit().weight(.semibold))
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(Capsule().fill((overloaded ? Color.red : Color.orange).opacity(0.15)))
                        .foregroundStyle(overloaded ? Color.red : .orange)
                }
                if isToday {
                    Circle().fill(Color.orange).frame(width: 7, height: 7)
                }
            }
            ForEach(tasks) { TaskRow(task: $0, showDay: false, compact: true) }
            QuickAddField(placeholder: L("week.add"), compact: true) { store.addTask($0, day: key) }
            Spacer(minLength: 0)
        }
        .padding(10)
        .frame(width: 176, alignment: .topLeading)
        .frame(minHeight: 280, alignment: .top)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(isToday ? Color.orange.opacity(0.07) : Color.secondary.opacity(0.05))
        )
        .overlay(RoundedRectangle(cornerRadius: 10)
            .stroke(targeted ? Color.accentColor : (isToday ? Color.orange.opacity(0.5) : .clear), lineWidth: 2))
        .dropDestination(for: String.self) { ids, _ in
            for s in ids { if let id = UUID(uuidString: s) { store.modify(id) { $0.day = key } } }
            return true
        } isTargeted: { targeted = $0 }
    }
}

/// 日历式周选择器：按月历展示每周一行，点击任意周行或日期即可直接跳转
struct WeekPickerPopover: View {
    @Binding var weekOffset: Int
    let dismiss: () -> Void
    @ObservedObject var store = PlannerStore.shared
    @LocalState private var monthOffset = 0
    @LocalState private var loaded = false
    @LocalState private var hoveredWeekOffset: Int? = nil

    var body: some View {
        let grid = Day.monthGrid(offset: monthOffset)
        let currentMonth = Calendar.current.component(.month, from: grid.monthStart)
        let weekdays = Day.weekdaySymbols()
        let rows: [[Date]] = stride(from: 0, to: grid.days.count, by: 7).map {
            Array(grid.days[$0..<min($0 + 7, grid.days.count)])
        }

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(Day.format(grid.monthStart, "yyyyMMMM"))
                    .font(.headline)
                Spacer()
                HStack(spacing: 4) {
                    Button { monthOffset -= 1 } label: { Image(systemName: "chevron.left") }
                    Button(L("week.thisWeek")) {
                        weekOffset = 0
                        dismiss()
                    }
                    Button { monthOffset += 1 } label: { Image(systemName: "chevron.right") }
                }
                .controlSize(.small)
            }

            // 星期表头（周一到周日）
            HStack(spacing: 4) {
                ForEach(weekdays, id: \.self) { w in
                    Text(w)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }

            // 按周分行的日历格子
            VStack(spacing: 4) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    if let firstDay = row.first {
                        let rowOffset = Day.weekOffset(for: firstDay)
                        let isSelected = rowOffset == weekOffset
                        let isHovered = hoveredWeekOffset == rowOffset

                        Button {
                            weekOffset = rowOffset
                            dismiss()
                        } label: {
                            HStack(spacing: 4) {
                                ForEach(row, id: \.self) { date in
                                    let k = Day.key(date)
                                    let inMonth = Calendar.current.component(.month, from: date) == currentMonth
                                    let isToday = k == Day.today
                                    let hasTasks = !store.tasks(on: k).isEmpty

                                    VStack(spacing: 2) {
                                        Text("\(Calendar.current.component(.day, from: date))")
                                            .font(.caption.weight(isToday ? .bold : .regular).monospacedDigit())
                                            .foregroundStyle(
                                                isToday ? Color.white :
                                                    (inMonth ? Color.primary : Color.secondary.opacity(0.4))
                                            )
                                            .frame(width: 22, height: 22)
                                            .background(Circle().fill(isToday ? Color.orange : Color.clear))
                                        Circle()
                                            .fill(hasTasks ? Color.orange : Color.clear)
                                            .frame(width: 4, height: 4)
                                    }
                                    .frame(maxWidth: .infinity)
                                }
                            }
                            .padding(.vertical, 3).padding(.horizontal, 4)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(isSelected ? Color.orange.opacity(0.22) :
                                            (isHovered ? Color.accentColor.opacity(0.12) : Color.clear))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(isSelected ? Color.orange : Color.clear, lineWidth: 1.5)
                            )
                        }
                        .buttonStyle(.plain)
                        .onHover { inside in
                            if inside { hoveredWeekOffset = rowOffset }
                            else if hoveredWeekOffset == rowOffset { hoveredWeekOffset = nil }
                        }
                    }
                }
            }

            Text(L("week.pickHint"))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(width: 280)
        .onAppear {
            guard !loaded else { return }
            loaded = true
            if let anchor = Day.weekDays(offset: weekOffset, workdaysOnly: true).first {
                monthOffset = Day.monthOffset(for: anchor)
            }
        }
    }
}

/// macOS 系统日历事件在时间轴上的只读展示块
struct SystemCalendarTimelineBlock: View {
    let event: SystemCalendarEvent
    let startHour: Int
    let hourHeight: CGFloat

    var body: some View {
        let sm = event.startMinute ?? 0
        let em = event.endMinute ?? (sm + 30)
        let dur = max(5, em - sm)
        let height = max(14, CGFloat(dur) / 60.0 * hourHeight - 1)
        let range = "\(Day.formatTime(sm))–\(Day.formatTime(em))"

        HStack(spacing: 6) {
            Image(systemName: "calendar")
                .font(.caption2)
                .foregroundStyle(event.color)

            if dur >= 25 {
                VStack(alignment: .leading, spacing: 1) {
                    Text(event.title)
                        .font(.callout.weight(.medium))
                        .lineLimit(1)
                    Text("\(range) · \(event.calendarTitle)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            } else {
                Text("\(event.title) (\(range))")
                    .font(.caption)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: height)
        .background(RoundedRectangle(cornerRadius: 7).fill(event.color.opacity(0.11)))
        .overlay(
            RoundedRectangle(cornerRadius: 7)
                .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                .foregroundStyle(event.color.opacity(0.6))
        )
        .help("🗓 \(event.title) · \(range)")
    }
}
