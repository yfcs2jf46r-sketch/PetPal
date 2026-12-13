import SwiftUI

// MARK: - 项目 DDL 独立模块（紧迫度分区 + 秒级实时倒计时 + 子步骤一键派发今日/本周 + 桌宠倒计时角标）

enum DDLFilterMode: String, CaseIterable, Identifiable {
    case active, urgent72h, week7d, completed
    var id: String { rawValue }
    var title: String { L("ddl.filter.\(rawValue)") }
}

struct ProjectDDLView: View {
    @ObservedObject var store = PlannerStore.shared
    @AppStorage(Settings.ddlAlertEnabled) private var alertEnabled = true
    @LocalState private var filter: DDLFilterMode = .active
    @LocalState private var newTitle = ""
    @LocalState private var newCategory = ""
    @LocalState private var newDueDate: Date = PlannerStore.defaultDDLDueDate(daysFromNow: 3)
    @LocalState private var newUrgency: TaskUrgency = .critical
    @LocalState private var showCompletedArchive = false

    var body: some View {
        let now = Date()
        let allActive = store.data.projectDDLs
            .filter { !$0.completed }
            .sorted { $0.dueDate < $1.dueDate }
        let allCompleted = store.data.projectDDLs
            .filter(\.completed)
            .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }

        let heroDDL = store.pinnedCountdownDDL ?? allActive.first

        let urgentList = allActive.filter { $0.dueDate.timeIntervalSince(now) <= 72 * 3600 }
        let weekList = allActive.filter {
            let t = $0.dueDate.timeIntervalSince(now)
            return t > 72 * 3600 && t <= 7 * 86400
        }
        let laterList = allActive.filter { $0.dueDate.timeIntervalSince(now) > 7 * 86400 }

        VStack(alignment: .leading, spacing: 0) {
            // 顶部标题与控制栏
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(L("tab.ddl")).font(.title2.bold())
                    Text(L("ddl.subtitle")).font(.callout).foregroundStyle(.secondary)
                }
                Spacer()

                Toggle(isOn: $alertEnabled) {
                    Label(L("ddl.petAlertToggle"), systemImage: alertEnabled ? "bell.badge.fill" : "bell.slash")
                        .font(.caption)
                }
                .toggleStyle(.button)
                .tint(alertEnabled ? .orange : .secondary)
                .controlSize(.small)
                .help(L("ddl.petAlertHint"))

                Picker("", selection: $filter) {
                    ForEach(DDLFilterMode.allCases) { m in
                        Text(m.title).tag(m)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 290)
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .padding(.bottom, 12)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // 1. 顶部焦点实时跳秒倒计时大屏卡
                    if let hero = heroDDL, filter != .completed {
                        DDLHeroCountdownCard(ddl: hero)
                    }

                    // 2. 快速新建项目 DDL 栏
                    quickCreateBar

                    // 3. 按紧迫度分区呈现
                    switch filter {
                    case .active:
                        if allActive.isEmpty {
                            EmptyHint(text: L("ddl.empty"), icon: "hourglass")
                        } else {
                            if !urgentList.isEmpty {
                                ddlSection(title: L("ddl.sec.urgent"), count: urgentList.count, color: .red, items: urgentList)
                            }
                            if !weekList.isEmpty {
                                ddlSection(title: L("ddl.sec.week"), count: weekList.count, color: .orange, items: weekList)
                            }
                            if !laterList.isEmpty {
                                ddlSection(title: L("ddl.sec.later"), count: laterList.count, color: .blue, items: laterList)
                            }
                        }

                        if !allCompleted.isEmpty {
                            DisclosureGroup(isExpanded: $showCompletedArchive) {
                                VStack(spacing: 12) {
                                    ForEach(allCompleted) { item in
                                        ProjectDDLCard(ddlID: item.id)
                                    }
                                }
                                .padding(.top, 8)
                            } label: {
                                SectionHeader(title: L("ddl.sec.done"), count: allCompleted.count, color: .green)
                            }
                        }

                    case .urgent72h:
                        if urgentList.isEmpty {
                            EmptyHint(text: L("ddl.emptyUrgent"), icon: "checkmark.shield")
                        } else {
                            ddlSection(title: L("ddl.sec.urgent"), count: urgentList.count, color: .red, items: urgentList)
                        }

                    case .week7d:
                        let within7 = urgentList + weekList
                        if within7.isEmpty {
                            EmptyHint(text: L("ddl.emptyWeek"), icon: "calendar.badge.checkmark")
                        } else {
                            ddlSection(title: L("ddl.sec.within7"), count: within7.count, color: .orange, items: within7)
                        }

                    case .completed:
                        if allCompleted.isEmpty {
                            EmptyHint(text: L("ddl.emptyDone"), icon: "archivebox")
                        } else {
                            ddlSection(title: L("ddl.sec.done"), count: allCompleted.count, color: .green, items: allCompleted)
                        }
                    }
                }
                .padding(24)
            }
        }
    }

    private var quickCreateBar: some View {
        HStack(spacing: 8) {
            UrgencyQuickMenu(urgency: $newUrgency)

            TextField(L("ddl.newTitlePlaceholder"), text: $newTitle)
                .textFieldStyle(.roundedBorder)
                .onSubmit { createNewDDL() }

            TextField(L("ddl.categoryPlaceholder"), text: $newCategory)
                .textFieldStyle(.roundedBorder)
                .frame(width: 115)
                .onSubmit { createNewDDL() }

            DatePicker("", selection: $newDueDate, displayedComponents: [.date, .hourAndMinute])
                .labelsHidden()
                .datePickerStyle(.field)
                .fixedSize()

            Menu {
                Button(L("ddl.presetTonight")) {
                    newDueDate = PlannerStore.defaultDDLDueDate(daysFromNow: 0)
                }
                Button(L("ddl.presetTomorrow")) {
                    newDueDate = PlannerStore.defaultDDLDueDate(daysFromNow: 1)
                }
                Button(L("ddl.preset3Days")) {
                    newDueDate = PlannerStore.defaultDDLDueDate(daysFromNow: 3)
                }
                Button(L("ddl.preset7Days")) {
                    newDueDate = PlannerStore.defaultDDLDueDate(daysFromNow: 7)
                }
                Button(L("ddl.preset14Days")) {
                    newDueDate = PlannerStore.defaultDDLDueDate(daysFromNow: 14)
                }
                Button(L("ddl.preset30Days")) {
                    newDueDate = PlannerStore.defaultDDLDueDate(daysFromNow: 30)
                }
            } label: {
                Image(systemName: "clock.arrow.circlepath")
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help(L("ddl.quickDueTip"))

            Button {
                createNewDDL()
            } label: {
                Label(L("ddl.addBtn"), systemImage: "plus")
            }
            .buttonStyle(.borderedProminent)
            .disabled(newTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.secondary.opacity(0.06)))
    }

    @ViewBuilder
    private func ddlSection(title: String, count: Int, color: Color, items: [ProjectDDL]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: title, count: count, color: color)
            ForEach(items) { item in
                ProjectDDLCard(ddlID: item.id)
            }
        }
    }

    private func createNewDDL() {
        let trimmed = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        withAnimation {
            _ = store.addDDL(
                title: trimmed,
                category: newCategory.trimmingCharacters(in: .whitespacesAndNewlines),
                dueDate: newDueDate,
                urgencyColor: newUrgency.rawValue
            )
            newTitle = ""
            if filter == .completed { filter = .active }
        }
    }
}

// MARK: - 顶部焦点实时跳秒倒计时横幅

private struct DDLHeroCountdownCard: View {
    let ddl: ProjectDDL
    @ObservedObject var store = PlannerStore.shared

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1.0)) { ctx in
            let now = ctx.date
            let diff = Int(ddl.dueDate.timeIntervalSince(now))
            let isOverdue = diff < 0
            let absSec = abs(diff)
            let days = absSec / 86400
            let hours = (absSec % 86400) / 3600
            let mins = (absSec % 3600) / 60
            let secs = absSec % 60
            let accent: Color = isOverdue ? .red : ddl.color
            let doneSteps = ddl.subtasks.filter(\.done).count

            HStack(spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Label(
                            isOverdue ? L("ddl.heroOverdue") : (ddl.pinnedCountdown ? L("ddl.heroPinned") : L("ddl.heroNearest")),
                            systemImage: isOverdue ? "exclamationmark.triangle.fill" : "hourglass"
                        )
                        .font(.caption.weight(.bold))
                        .foregroundStyle(accent)

                        if !ddl.category.isEmpty {
                            Text(ddl.category)
                                .font(.caption2.weight(.medium))
                                .padding(.horizontal, 7).padding(.vertical, 2)
                                .background(Capsule().fill(accent.opacity(0.15)))
                                .foregroundStyle(accent)
                        }
                    }

                    Text(ddl.title.isEmpty ? L("ddl.untitled") : ddl.title)
                        .font(.title3.bold())
                        .lineLimit(1)

                    HStack(spacing: 12) {
                        Label(Day.format(ddl.dueDate, "yyyyMMMdEEEHm"), systemImage: "calendar.badge.clock")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        if !ddl.subtasks.isEmpty {
                            Text(L("ddl.stepSummary", doneSteps, ddl.subtasks.count))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }

                    if !ddl.subtasks.isEmpty {
                        ProgressView(value: ddl.stepProgress)
                            .tint(accent)
                            .frame(maxWidth: 320)
                    }
                }

                Spacer()

                // 翻页钟风格实时跳秒倒计时块
                HStack(spacing: 6) {
                    if isOverdue {
                        Text(L("ddl.overdueTag"))
                            .font(.caption.bold())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7).padding(.vertical, 4)
                            .background(RoundedRectangle(cornerRadius: 6).fill(Color.red))
                    }
                    CountdownDigitBox(value: String(format: "%02d", days), unit: L("ddl.unit.day"), color: accent)
                    Text(":").font(.headline.bold()).foregroundStyle(accent.opacity(0.7))
                    CountdownDigitBox(value: String(format: "%02d", hours), unit: L("ddl.unit.hour"), color: accent)
                    Text(":").font(.headline.bold()).foregroundStyle(accent.opacity(0.7))
                    CountdownDigitBox(value: String(format: "%02d", mins), unit: L("ddl.unit.min"), color: accent)
                    Text(":").font(.headline.bold()).foregroundStyle(accent.opacity(0.7))
                    CountdownDigitBox(value: String(format: "%02d", secs), unit: L("ddl.unit.sec"), color: accent)
                }

                Button {
                    store.togglePinDDLCountdown(ddl.id)
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: ddl.pinnedCountdown ? "pin.fill" : "pin")
                            .font(.system(size: 14, weight: .semibold))
                        Text(ddl.pinnedCountdown ? L("ddl.pinnedShort") : L("ddl.pinToPetShort"))
                            .font(.system(size: 10, weight: .medium))
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 9).fill(ddl.pinnedCountdown ? Color.orange.opacity(0.2) : Color.secondary.opacity(0.1)))
                    .foregroundStyle(ddl.pinnedCountdown ? .orange : .secondary)
                }
                .buttonStyle(.plain)
                .help(L("ddl.pinToPetTip"))
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(
                        LinearGradient(
                            colors: [accent.opacity(0.13), accent.opacity(0.04)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(accent.opacity(0.35), lineWidth: 1.2))
        }
    }
}

private struct CountdownDigitBox: View {
    let value: String
    let unit: String
    let color: Color

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 20, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(color)
            Text(unit)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .frame(width: 46, height: 48)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .controlBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(color.opacity(0.25), lineWidth: 1))
    }
}

// MARK: - 单个项目 DDL 卡片

struct ProjectDDLCard: View {
    let ddlID: UUID
    @ObservedObject var store = PlannerStore.shared
    @LocalState private var dispatchedTip: String? = nil

    var body: some View {
        if let item = store.ddl(ddlID) {
            let accent = item.completed ? Color.green : item.color
            let doneSteps = item.subtasks.filter(\.done).count

            VStack(alignment: .leading, spacing: 10) {
                // 第一行：折叠 + 完成勾选 + 紧急度色点 + 标题 + 分类 + 精确截止时间 + 实时倒计时 + 钉到桌宠
                HStack(spacing: 9) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            store.modifyDDL(item.id) { $0.collapsed.toggle() }
                        }
                    } label: {
                        Image(systemName: item.collapsed ? "chevron.right" : "chevron.down")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 20, height: 20)
                            .background(Circle().fill(Color.secondary.opacity(0.12)))
                    }
                    .buttonStyle(.plain)

                    Button {
                        withAnimation { store.toggleDDLCompleted(item.id) }
                    } label: {
                        Image(systemName: item.completed ? "checkmark.seal.fill" : "circle")
                            .font(.system(size: 18))
                            .foregroundStyle(item.completed ? .green : accent)
                    }
                    .buttonStyle(.plain)
                    .help(item.completed ? L("ddl.reopen") : L("ddl.markDelivered"))

                    Menu {
                        ForEach(TaskUrgency.ordered) { u in
                            Button {
                                store.modifyDDL(item.id) { $0.urgencyColor = u.rawValue }
                            } label: {
                                Label { Text(u.title) } icon: { Image(nsImage: u.menuIcon) }
                            }
                        }
                    } label: {
                        Circle().fill(item.color).frame(width: 11, height: 11)
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()

                    TextField(L("ddl.untitled"), text: store.ddlBinding(item.id, \.title, default: ""))
                        .textFieldStyle(.plain)
                        .font(.headline)
                        .strikethrough(item.completed)

                    TextField(L("ddl.categoryTag"), text: store.ddlBinding(item.id, \.category, default: ""))
                        .textFieldStyle(.roundedBorder)
                        .font(.caption)
                        .frame(width: 88)

                    Spacer(minLength: 6)

                    // 截止日期+时刻选择器
                    DatePicker(
                        "",
                        selection: Binding(
                            get: { item.dueDate },
                            set: { v in store.modifyDDL(item.id) { $0.dueDate = v } }
                        ),
                        displayedComponents: [.date, .hourAndMinute]
                    )
                    .labelsHidden()
                    .datePickerStyle(.field)
                    .fixedSize()

                    // 卡片右侧实时跳秒倒计时胶囊
                    if item.completed {
                        Text(L("ddl.deliveredBadge"))
                            .font(.caption.bold())
                            .padding(.horizontal, 9).padding(.vertical, 4)
                            .background(Capsule().fill(Color.green.opacity(0.16)))
                            .foregroundStyle(.green)
                    } else {
                        DDLInlineLiveCountdown(dueDate: item.dueDate, baseColor: item.color)

                        Button {
                            store.togglePinDDLCountdown(item.id)
                        } label: {
                            Image(systemName: item.pinnedCountdown ? "pin.fill" : "pin")
                                .font(.caption)
                                .foregroundStyle(item.pinnedCountdown ? .orange : .secondary)
                                .frame(width: 24, height: 24)
                                .background(Circle().fill(item.pinnedCountdown ? Color.orange.opacity(0.16) : Color.secondary.opacity(0.1)))
                        }
                        .buttonStyle(.plain)
                        .help(L("ddl.pinToPetTip"))
                    }

                    Menu {
                        Button(item.completed ? L("ddl.reopen") : L("ddl.markDelivered")) {
                            withAnimation { store.toggleDDLCompleted(item.id) }
                        }
                        if !item.completed {
                            Button(item.pinnedCountdown ? L("ddl.unpinFromPet") : L("ddl.pinToPetMenu")) {
                                store.togglePinDDLCountdown(item.id)
                            }
                        }
                        Divider()
                        Button(L("common.delete"), role: .destructive) {
                            withAnimation { store.deleteDDL(item.id) }
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                }

                if !item.collapsed {
                    // 备注说明
                    TextField(L("ddl.notePlaceholder"), text: store.ddlBinding(item.id, \.note, default: ""), axis: .vertical)
                        .textFieldStyle(.plain)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(1...3)

                    // 子步骤进度条
                    if !item.subtasks.isEmpty {
                        HStack(spacing: 8) {
                            ProgressView(value: item.stepProgress)
                                .tint(accent)
                            Text(L("ddl.stepSummary", doneSteps, item.subtasks.count))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                            if let tip = dispatchedTip {
                                Text(tip)
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(.green)
                            }
                        }
                    }

                    // 拆分子步骤清单 + 一键派发到今日/本周
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(item.subtasks) { sub in
                            DDLSubtaskRow(
                                ddl: item,
                                subtask: sub,
                                onDispatched: { msg in
                                    dispatchedTip = msg
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                                        if dispatchedTip == msg { dispatchedTip = nil }
                                    }
                                }
                            )
                        }

                        if !item.completed {
                            QuickAddField(placeholder: L("ddl.addStepPlaceholder"), compact: true) { stepTitle in
                                store.addDDLSubtask(ddlID: item.id, title: stepTitle)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, item.collapsed ? 10 : 14)
            .background(RoundedRectangle(cornerRadius: 12).fill(accent.opacity(0.055)))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(accent.opacity(0.24), lineWidth: 1))
            .opacity(item.completed ? 0.72 : 1.0)
        }
    }
}

private struct DDLInlineLiveCountdown: View {
    let dueDate: Date
    let baseColor: Color

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1.0)) { ctx in
            let res = ProjectDDL.formatCountdown(to: dueDate, now: ctx.date, compact: false)
            let c: Color = res.isOverdue ? .red : baseColor
            HStack(spacing: 4) {
                Image(systemName: res.isOverdue ? "exclamationmark.circle.fill" : "timer")
                    .font(.caption2)
                Text(res.text)
                    .font(.caption.bold().monospacedDigit())
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(Capsule().fill(c.opacity(0.15)))
            .foregroundStyle(c)
        }
    }
}

private struct DDLSubtaskRow: View {
    let ddl: ProjectDDL
    let subtask: DDLSubtask
    let onDispatched: (String) -> Void
    @ObservedObject var store = PlannerStore.shared

    var body: some View {
        let linkedTask: TaskItem? = subtask.linkedTaskID.flatMap { tid in
            store.data.tasks.first { $0.id == tid }
        }

        HStack(spacing: 8) {
            Button {
                withAnimation { store.toggleDDLSubtask(ddlID: ddl.id, subtaskID: subtask.id) }
            } label: {
                Image(systemName: subtask.done ? "checkmark.square.fill" : "square")
                    .foregroundStyle(subtask.done ? ddl.color : .secondary)
            }
            .buttonStyle(.plain)

            TextField(
                "",
                text: Binding(
                    get: { subtask.title },
                    set: { val in
                        store.modifyDDL(ddl.id) { proj in
                            if let idx = proj.subtasks.firstIndex(where: { $0.id == subtask.id }) {
                                proj.subtasks[idx].title = val
                            }
                        }
                    }
                )
            )
            .textFieldStyle(.plain)
            .font(.callout)
            .strikethrough(subtask.done)
            .foregroundStyle(subtask.done ? .secondary : .primary)

            // 若已派发到今日或本周，展示当前排期徽章（点击可直接跳转对应页面）
            if let lt = linkedTask {
                if let dk = lt.day {
                    Button {
                        PanelState.shared.tab = (dk == Day.today) ? .today : .week
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: dk == Day.today ? "sun.max.fill" : "calendar")
                                .font(.system(size: 9))
                            Text(dk == Day.today ? L("day.today") : (Day.date(dk).map { Day.format($0, "MMMd") } ?? dk))
                                .font(.caption2.weight(.medium))
                        }
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Capsule().fill(Color.orange.opacity(0.15)))
                        .foregroundStyle(.orange)
                    }
                    .buttonStyle(.plain)
                } else if lt.weekKey != nil {
                    Button {
                        PanelState.shared.tab = .week
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "sparkles.rectangle.stack")
                                .font(.system(size: 9))
                            Text(L("week.anytimeTitle"))
                                .font(.caption2.weight(.medium))
                        }
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Capsule().fill(Color.teal.opacity(0.15)))
                        .foregroundStyle(.teal)
                    }
                    .buttonStyle(.plain)
                }
            }

            if !subtask.done {
                // 一键派发到「今日计划」或「本周随心办」
                Button {
                    store.dispatchDDLSubtask(ddlID: ddl.id, subtaskID: subtask.id, toToday: true)
                    onDispatched(L("ddl.dispatchedToday"))
                } label: {
                    Text(L("ddl.sendToday"))
                        .font(.caption2.weight(.medium))
                }
                .controlSize(.mini)
                .buttonStyle(.bordered)
                .help(L("ddl.sendTodayTip"))

                Button {
                    store.dispatchDDLSubtask(ddlID: ddl.id, subtaskID: subtask.id, toToday: false)
                    onDispatched(L("ddl.dispatchedWeek"))
                } label: {
                    Text(L("ddl.sendWeek"))
                        .font(.caption2.weight(.medium))
                }
                .controlSize(.mini)
                .buttonStyle(.bordered)
                .help(L("ddl.sendWeekTip"))
            }

            Button {
                withAnimation { store.deleteDDLSubtask(ddlID: ddl.id, subtaskID: subtask.id) }
            } label: {
                Image(systemName: "xmark.circle")
                    .font(.caption)
                    .foregroundStyle(.secondary.opacity(0.7))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 7).fill(Color(nsColor: .controlBackgroundColor).opacity(0.5)))
    }
}
