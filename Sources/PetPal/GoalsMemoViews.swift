import SwiftUI

// MARK: - 长期规划（总览看板 + 目标卡片 + 年度时间轴 + 月历视图）

enum GoalsViewMode: String, CaseIterable, Identifiable {
    case overview, cards, timeline, calendar
    var id: String { rawValue }
}

struct GoalsView: View {
    @ObservedObject var store = PlannerStore.shared
    @LocalState private var mode: GoalsViewMode = .cards
    @LocalState private var showCompleted = false
    @LocalState private var jumpGoalID: UUID? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(L("tab.goals")).font(.title2.bold())
                    Text(L("goal.subtitle")).font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Picker("", selection: $mode) {
                    Label(L("goal.view.overview"), systemImage: "square.grid.2x2").tag(GoalsViewMode.overview)
                    Label(L("goal.view.cards"), systemImage: "rectangle.grid.1x2").tag(GoalsViewMode.cards)
                    Label(L("goal.view.timeline"), systemImage: "chart.bar.xaxis").tag(GoalsViewMode.timeline)
                    Label(L("goal.view.calendar"), systemImage: "calendar").tag(GoalsViewMode.calendar)
                }
                .pickerStyle(.segmented).labelsHidden().frame(width: 360)

                Button {
                    AIAssistantBridge.shared.targetGoalID = nil
                    AIAssistantBridge.shared.prefillPrompt = ""
                    AIAssistantBridge.shared.mode = "planner"
                    PanelState.shared.tab = .aiAssistant
                } label: {
                    Label(L("goal.aiCreate"), systemImage: "sparkles")
                }
                .buttonStyle(.bordered)
                .tint(.purple)

                Button {
                    withAnimation {
                        let id = store.addGoal()
                        mode = .cards
                        jumpGoalID = id
                    }
                } label: {
                    Label(L("goal.new"), systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(.horizontal, 24).padding(.top, 20).padding(.bottom, 12)

            Divider()

            switch mode {
            case .overview:
                GoalsOverviewView(
                    onSelectGoal: { targetID, isCompleted in
                        if isCompleted { showCompleted = true }
                        store.modifyGoal(targetID) { $0.collapsed = false }
                        mode = .cards
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                            jumpGoalID = targetID
                        }
                    },
                    onCreateGoalInDimension: { dimID in
                        let id = store.addGoal(dimensionID: dimID)
                        mode = .cards
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                            jumpGoalID = id
                        }
                    }
                )
            case .cards:
                cardsBody
            case .timeline:
                GoalTimelineView()
            case .calendar:
                GoalCalendarView()
            }
        }
    }

    private var cardsBody: some View {
        let active = store.data.goals.filter { !$0.completed }
        let finished = store.data.goals.filter { $0.completed }

        return ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if !store.data.goals.isEmpty {
                        GoalsTopSummaryCard { targetID, isCompleted in
                            if isCompleted { showCompleted = true }
                            store.modifyGoal(targetID) { $0.collapsed = false }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.03) {
                                withAnimation { proxy.scrollTo(targetID, anchor: .top) }
                            }
                        }
                    }

                    LifeDimensionsBoardCard(
                        onSelectGoal: { targetID, isCompleted in
                            if isCompleted { showCompleted = true }
                            store.modifyGoal(targetID) { $0.collapsed = false }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.03) {
                                withAnimation { proxy.scrollTo(targetID, anchor: .top) }
                            }
                        },
                        onCreateGoalInDimension: { dimID in
                            let id = store.addGoal(dimensionID: dimID)
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                                withAnimation { proxy.scrollTo(id, anchor: .top) }
                            }
                        }
                    )

                    if active.isEmpty {
                        EmptyHint(text: L("goal.empty"), icon: "mountain.2")
                    }
                    ForEach(active) { g in
                        GoalCard(goalID: g.id).id(g.id)
                    }

                    if !finished.isEmpty {
                        DisclosureGroup(isExpanded: $showCompleted) {
                            ForEach(finished) { g in
                                GoalCard(goalID: g.id).id(g.id)
                            }
                        } label: {
                            SectionHeader(title: L("goal.completed"), count: finished.count, color: .green)
                        }
                    }
                }
                .padding(24)
            }
            .onAppear {
                if let target = jumpGoalID {
                    DispatchQueue.main.async {
                        withAnimation { proxy.scrollTo(target, anchor: .top) }
                        jumpGoalID = nil
                    }
                }
            }
            .onChange(of: jumpGoalID) { _, target in
                guard let target else { return }
                withAnimation { proxy.scrollTo(target, anchor: .top) }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { jumpGoalID = nil }
            }
        }
    }
}

// MARK: - ⓪ 长期规划顶部总览（直接在最上方列出所有具体长期规划，并按打卡天数衡量进度）

struct GoalsTopSummaryCard: View {
    @ObservedObject var store = PlannerStore.shared
    let onSelect: (UUID, Bool) -> Void

    var body: some View {
        let allGoals = store.data.goals
        let activeGoals = allGoals.filter { !$0.completed }
        let pool = activeGoals.isEmpty ? allGoals : activeGoals
        let sumChecked = pool.reduce(0) { $0 + store.checkInStats(for: $1).checkedDays }
        let sumTotal = pool.reduce(0) { $0 + store.checkInStats(for: $1).totalDays }
        let avgPct: Int = {
            guard !pool.isEmpty else { return 0 }
            let avg = pool.reduce(0.0) { $0 + store.checkInStats(for: $1).progress } / Double(pool.count)
            return Int((avg * 100).rounded())
        }()

        let allCollapsed = allGoals.allSatisfy(\.collapsed)

        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Label(L("goal.topSummaryTitle", allGoals.count), systemImage: "list.bullet.clipboard")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(L("goal.topSummarySub", sumChecked, sumTotal, avgPct))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        store.setAllGoalsCollapsed(!allCollapsed)
                    }
                } label: {
                    Label(allCollapsed ? L("goal.expandAll") : L("goal.collapseAll"),
                          systemImage: allCollapsed ? "rectangle.expand.vertical" : "rectangle.compress.vertical")
                }
                .controlSize(.small)
                .buttonStyle(.bordered)
            }

            VStack(spacing: 7) {
                ForEach(allGoals) { g in
                    let stats = store.checkInStats(for: g)
                    let pct = Int((stats.progress * 100).rounded())
                    Button {
                        onSelect(g.id, g.completed)
                    } label: {
                        HStack(spacing: 10) {
                            Circle()
                                .fill(g.completed ? Color.green : g.color)
                                .frame(width: 10, height: 10)

                            Text(g.title.isEmpty ? L("goal.untitled") : g.title)
                                .font(.callout.weight(.medium))
                                .foregroundStyle(.primary)
                                .strikethrough(g.completed)
                                .lineLimit(1)
                                .frame(minWidth: 120, maxWidth: 220, alignment: .leading)

                            if let dim = store.dimension(for: g.dimensionID) {
                                Text("\(dim.icon) \(dim.displayName)")
                                    .font(.caption2.weight(.medium))
                                    .padding(.horizontal, 6).padding(.vertical, 2)
                                    .background(Capsule().fill(dim.color.opacity(0.14)))
                                    .foregroundStyle(dim.color)
                                    .lineLimit(1)
                            }

                            ProgressView(value: stats.progress)
                                .tint(g.completed ? .green : g.color)

                            Text(L("goal.checkInProgressTag", stats.checkedDays, stats.totalDays))
                                .font(.caption.monospacedDigit().weight(.medium))
                                .foregroundStyle(.secondary)
                                .frame(width: 108, alignment: .trailing)

                            Text("\(pct)%")
                                .font(.callout.bold().monospacedDigit())
                                .foregroundStyle(g.completed ? .green : g.color)
                                .frame(width: 44, alignment: .trailing)

                            Image(systemName: "arrow.down.right")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill((g.completed ? Color.green : g.color).opacity(0.06))
                        )
                    }
                    .buttonStyle(.plain)
                    .onDrag {
                        NSItemProvider(object: "goal:\(g.id.uuidString)" as NSString)
                    }
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(nsColor: .controlBackgroundColor).opacity(0.65)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.secondary.opacity(0.18), lineWidth: 1))
    }
}

enum GoalOverviewSort: String, CaseIterable, Identifiable {
    case manual, deadline, progressDesc
    var id: String { rawValue }
    var title: String { L("goal.ov.sort.\(rawValue)") }
}

struct GoalsOverviewView: View {
    @ObservedObject var store = PlannerStore.shared
    let onSelectGoal: (UUID, Bool) -> Void
    let onCreateGoalInDimension: (String) -> Void

    @LocalState private var includeCompleted = true
    @LocalState private var sortMode: GoalOverviewSort = .manual

    var body: some View {
        let allGoals = store.data.goals
        let activeGoals = allGoals.filter { !$0.completed }
        let doneGoalsCount = allGoals.count - activeGoals.count

        let avgProgress: Double = {
            let pool = activeGoals.isEmpty ? allGoals : activeGoals
            guard !pool.isEmpty else { return 0 }
            let sum = pool.reduce(0.0) { $0 + store.progress($1) }
            return sum / Double(pool.count)
        }()

        let totalCheckInDays = allGoals.reduce(0) { $0 + store.checkInStats(for: $1).totalDays }
        let doneCheckInDays = allGoals.reduce(0) { $0 + store.checkInStats(for: $1).checkedDays }
        let totalMilestones = allGoals.reduce(0) { $0 + $1.milestones.count }
        let doneMilestones = allGoals.reduce(0) { $0 + $1.milestones.filter(\.done).count }
        let goalIDs = Set(allGoals.map(\.id))
        let activeHabitsCount = store.data.recurringTasks.filter { $0.active && ($0.goalID.map(goalIDs.contains) ?? false) }.count

        let displayedGoals: [Goal] = {
            let base = includeCompleted ? allGoals : activeGoals
            switch sortMode {
            case .manual:
                return base.sorted { a, b in
                    if a.completed != b.completed { return !a.completed }
                    return false
                }
            case .deadline:
                return base.sorted { a, b in
                    if a.completed != b.completed { return !a.completed }
                    return a.effectiveEnd < b.effectiveEnd
                }
            case .progressDesc:
                return base.sorted { a, b in
                    if a.completed != b.completed { return !a.completed }
                    return store.progress(a) > store.progress(b)
                }
            }
        }()

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // 人生看重维度均衡看板（含雷达图 + 自由增删改维度）
                LifeDimensionsBoardCard(
                    onSelectGoal: onSelectGoal,
                    onCreateGoalInDimension: onCreateGoalInDimension
                )

                // 最上方直接列出所有具体长期规划及打卡天数进度
                HStack(spacing: 12) {
                    Text(L("goal.ov.listTitle", displayedGoals.count))
                        .font(.headline)
                    Spacer()
                    Toggle(L("goal.ov.showCompleted"), isOn: $includeCompleted)
                        .toggleStyle(.checkbox)
                        .font(.callout)
                    Picker(L("goal.ov.sortLabel"), selection: $sortMode) {
                        ForEach(GoalOverviewSort.allCases) { s in
                            Text(s.title).tag(s)
                        }
                    }
                    .frame(width: 190)
                    .controlSize(.small)
                }

                if displayedGoals.isEmpty {
                    EmptyHint(text: L("goal.empty"), icon: "mountain.2")
                } else {
                    VStack(spacing: 10) {
                        ForEach(displayedGoals) { g in
                            GoalOverviewRow(goal: g) {
                                onSelectGoal(g.id, g.completed)
                            }
                        }
                    }
                }

                // 底部汇总统计卡（按打卡天数统计总体进度）
                HStack(spacing: 12) {
                    OverviewMetricCard(
                        title: L("goal.ov.activeGoals"),
                        value: "\(activeGoals.count)",
                        subtitle: L("goal.ov.achievedSub", doneGoalsCount),
                        icon: "mountain.2.fill",
                        color: .orange
                    )
                    OverviewMetricCard(
                        title: L("goal.ov.avgProgress"),
                        value: "\(Int((avgProgress * 100).rounded()))%",
                        subtitle: L("goal.ov.totalGoalsSub", allGoals.count),
                        icon: "chart.pie.fill",
                        color: .blue,
                        progress: avgProgress
                    )
                    OverviewMetricCard(
                        title: L("goal.ov.checkInDaysTitle"),
                        value: "\(doneCheckInDays) / \(totalCheckInDays)",
                        subtitle: L("goal.ov.habitsSub", activeHabitsCount),
                        icon: "calendar.badge.checkmark",
                        color: .green,
                        progress: totalCheckInDays > 0 ? Double(doneCheckInDays) / Double(totalCheckInDays) : nil
                    )
                    OverviewMetricCard(
                        title: L("goal.milestones"),
                        value: "\(doneMilestones) / \(totalMilestones)",
                        subtitle: L("goal.ov.milestonesSub"),
                        icon: "flag.checkered",
                        color: .purple,
                        progress: totalMilestones > 0 ? Double(doneMilestones) / Double(totalMilestones) : nil
                    )
                }
            }
            .padding(24)
        }
    }
}

private struct OverviewMetricCard: View {
    let title: String
    let value: String
    let subtitle: String
    let icon: String
    let color: Color
    var progress: Double? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(title, systemImage: icon)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(color)
                Spacer()
            }
            Text(value)
                .font(.title2.bold())
                .monospacedDigit()
            if let progress {
                ProgressView(value: min(1, max(0, progress)))
                    .tint(color)
            }
            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 12).fill(color.opacity(0.08)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(color.opacity(0.18), lineWidth: 1))
    }
}

private struct GoalOverviewRow: View {
    let goal: Goal
    let onOpen: () -> Void
    @ObservedObject var store = PlannerStore.shared
    @LocalState private var hovering = false

    var body: some View {
        let stats = store.checkInStats(for: goal)
        let p = stats.progress
        let linked = store.tasks(for: goal.id)
        let doneLinked = linked.filter(\.done).count
        let recurrings = store.recurringTasks(for: goal.id).filter(\.active)
        let doneMilestones = goal.milestones.filter(\.done).count
        let nextMilestone = goal.milestones.first(where: { !$0.done })
        let activity = store.activityCounts(for: goal.id)
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let startDay = cal.startOfDay(for: goal.effectiveStart)
        let endDay = max(startDay, cal.startOfDay(for: goal.effectiveEnd))
        let totalSpanDays = max(1, (cal.dateComponents([.day], from: startDay, to: endDay).day ?? 0) + 1)

        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 10) {
                // 第一行：颜色圆点 + 标题 + 日期区间 + 状态/剩余天数胶囊 + 大号百分比
                HStack(spacing: 10) {
                    Circle().fill(goal.color).frame(width: 12, height: 12)

                    Text(goal.title.isEmpty ? L("goal.untitled") : goal.title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .strikethrough(goal.completed)
                        .lineLimit(1)

                    if let dim = store.dimension(for: goal.dimensionID) {
                        Text("\(dim.icon) \(dim.displayName)")
                            .font(.caption2.weight(.medium))
                            .padding(.horizontal, 7).padding(.vertical, 2)
                            .background(Capsule().fill(dim.color.opacity(0.14)))
                            .foregroundStyle(dim.color)
                    }

                    Text("\(Day.format(startDay, "yyyyMMMd")) → \(Day.format(endDay, "yyyyMMMd"))（\(totalSpanDays)\(L("goal.daysUnit"))）")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    if goal.completed {
                        Text(L("goal.completed"))
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 7).padding(.vertical, 2)
                            .background(Capsule().fill(Color.green.opacity(0.16)))
                            .foregroundStyle(.green)
                    } else if let target = goal.targetDate {
                        let remain = cal.dateComponents([.day], from: today, to: cal.startOfDay(for: target)).day ?? 0
                        Text(remain >= 0 ? L("goal.daysLeft", remain) : L("goal.overdueDays", -remain))
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 7).padding(.vertical, 2)
                            .background(Capsule().fill((remain < 0 ? Color.red : goal.color).opacity(0.14)))
                            .foregroundStyle(remain < 0 ? .red : goal.color)
                    }

                    Spacer()

                    Text(L("goal.checkInProgressTag", stats.checkedDays, stats.totalDays))
                        .font(.caption.monospacedDigit().weight(.medium))
                        .foregroundStyle(.secondary)

                    Text("\(Int((p * 100).rounded()))%")
                        .font(.title3.bold().monospacedDigit())
                        .foregroundStyle(goal.completed ? .green : goal.color)

                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }

                // 第二行：总体进度条
                ProgressView(value: p)
                    .tint(goal.completed ? .green : goal.color)

                // 第三行：细分指标 + 下一里程碑 + 近 14 天活跃缩略条
                HStack(spacing: 14) {
                    Label("\(L("goal.milestones")) \(doneMilestones)/\(goal.milestones.count)", systemImage: "flag")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if let nxt = nextMilestone, !nxt.title.isEmpty {
                        Text(L("goal.ov.nextMilestone", nxt.title))
                            .font(.caption)
                            .foregroundStyle(goal.color)
                            .lineLimit(1)
                    }

                    Label("\(L("rec.short")) \(recurrings.count)", systemImage: "repeat")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Label(L("goal.linkedTasks", doneLinked, linked.count), systemImage: "checkmark.circle")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Spacer()

                    // 近 14 天推进缩略点阵（一眼看出近期是否有在持续推进）
                    HStack(spacing: 3) {
                        Text(L("goal.ov.recent14"))
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                        ForEach(0..<14, id: \.self) { offset in
                            let d = cal.date(byAdding: .day, value: -(13 - offset), to: today) ?? today
                            let c = activity[Day.key(d)] ?? 0
                            RoundedRectangle(cornerRadius: 2)
                                .fill(c > 0 ? goal.color.opacity(c >= 2 ? 1.0 : 0.6) : Color.secondary.opacity(0.16))
                                .frame(width: 8, height: 8)
                                .help("\(Day.format(d, "MMMd")): \(c)")
                        }
                    }
                }

                if !goal.why.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(goal.why)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(goal.color.opacity(hovering ? 0.11 : 0.055))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(goal.color.opacity(hovering ? 0.45 : 0.22), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

// MARK: - ① 目标卡片（含打卡热力图）

struct GoalCard: View {
    let goalID: UUID
    @ObservedObject var store = PlannerStore.shared
    @LocalState private var showNewRecurring = false
    @LocalState private var editingRecurring: RecurringTask? = nil
    @LocalState private var showFutureRecurring = false
    @LocalState private var showAllCompletedLinked = false

    var body: some View {
        if let g = store.goal(goalID) {
            let stats = store.checkInStats(for: g)
            let p = stats.progress
            let linked = store.tasks(for: g.id)
            let recurrings = store.recurringTasks(for: g.id)
            let activity = store.activityCounts(for: g.id)

            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            store.modifyGoal(g.id) { $0.collapsed.toggle() }
                        }
                    } label: {
                        Image(systemName: g.collapsed ? "chevron.right" : "chevron.down")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(Color.secondary.opacity(0.12)))
                    }
                    .buttonStyle(.plain)
                    .help(g.collapsed ? L("goal.expandCard") : L("goal.collapseCard"))

                    Menu {
                        ForEach(Goal.palette.indices, id: \.self) { i in
                            Button { store.modifyGoal(g.id) { $0.colorIndex = i } } label: {
                                Text("●").foregroundStyle(Goal.palette[i])
                            }
                        }
                    } label: {
                        Circle().fill(g.color).frame(width: 14, height: 14)
                    }
                    .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()

                    TextField(L("goal.titlePlaceholder"), text: store.goalBinding(g.id, \.title, default: ""))
                        .textFieldStyle(.plain)
                        .font(.title3.weight(.semibold))

                    GoalDimensionPickerPill(goalID: g.id, currentDimensionID: g.dimensionID)

                    Spacer()

                    if g.collapsed {
                        HStack(spacing: 6) {
                            Text(L("goal.checkInProgressTag", stats.checkedDays, stats.totalDays))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                            Text("\(Int((p * 100).rounded()))%")
                                .font(.caption.bold().monospacedDigit())
                                .padding(.horizontal, 7).padding(.vertical, 2)
                                .background(Capsule().fill(g.color.opacity(0.15)))
                                .foregroundStyle(g.color)
                        }
                    }

                    // 起止日期
                    HStack(spacing: 4) {
                        DatePicker("", selection: Binding(
                            get: { g.effectiveStart },
                            set: { v in
                                store.modifyGoal(g.id) { goal in
                                    goal.startDate = v
                                    if let t = goal.targetDate, Calendar.current.startOfDay(for: v) > Calendar.current.startOfDay(for: t) {
                                        goal.targetDate = v
                                    }
                                }
                            }
                        ), displayedComponents: .date)
                        .labelsHidden().datePickerStyle(.field).fixedSize()
                        Text("→").foregroundStyle(.secondary)
                        if let target = g.targetDate {
                            DatePicker("", selection: Binding(
                                get: { target },
                                set: { v in
                                    store.modifyGoal(g.id) { goal in
                                        let s = Calendar.current.startOfDay(for: goal.effectiveStart)
                                        goal.targetDate = Calendar.current.startOfDay(for: v) < s ? s : v
                                    }
                                }
                            ), displayedComponents: .date)
                            .labelsHidden().datePickerStyle(.field).fixedSize()
                            Button { store.modifyGoal(g.id) { $0.targetDate = nil } } label: {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        } else {
                            Button { store.modifyGoal(g.id) {
                                $0.targetDate = Calendar.current.date(byAdding: .day, value: 29, to: Calendar.current.startOfDay(for: g.effectiveStart))
                            } } label: { Label(L("goal.setDeadline"), systemImage: "calendar") }
                                .controlSize(.small)
                        }
                    }

                    Button {
                        AIAssistantBridge.shared.openForGoal(g)
                    } label: {
                        Label(L("goal.aiBreakdownShort"), systemImage: "sparkles")
                    }
                    .controlSize(.small)
                    .buttonStyle(.bordered)
                    .tint(.purple)

                    Menu {
                        Button(g.collapsed ? L("goal.expandCard") : L("goal.collapseCard")) {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                store.modifyGoal(g.id) { $0.collapsed.toggle() }
                            }
                        }
                        Button(L("goal.aiBreakdown")) {
                            AIAssistantBridge.shared.openForGoal(g)
                        }
                        Divider()
                        Button(g.completed ? L("goal.reopen") : L("goal.markDone")) {
                            store.modifyGoal(g.id) { $0.completed.toggle() }
                            if !g.completed { PetModel.shared.celebrateGoal() }
                        }
                        Divider()
                        Button(L("common.delete"), role: .destructive) { withAnimation { store.deleteGoal(g.id) } }
                    } label: { Image(systemName: "ellipsis.circle") }
                        .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                }

                if !g.collapsed {
                TextField(L("goal.why"), text: store.goalBinding(g.id, \.why, default: ""), axis: .vertical)
                    .textFieldStyle(.plain)
                    .foregroundStyle(.secondary)
                    .lineLimit(1...4)

                HStack(spacing: 10) {
                    ProgressView(value: p).tint(g.color)
                    Text(L("goal.checkInProgressTag", stats.checkedDays, stats.totalDays))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    Text("\(Int((p * 100).rounded()))%").font(.caption.bold()).monospacedDigit().frame(width: 40, alignment: .trailing)
                    if let target = g.targetDate, !g.completed {
                        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()),
                                                                   to: Calendar.current.startOfDay(for: target)).day ?? 0
                        Text(days >= 0 ? L("goal.daysLeft", days) : L("goal.overdueDays", -days))
                            .font(.caption)
                            .foregroundStyle(days < 0 ? Color.red : .secondary)
                    }
                }

                // 打卡热力图（方块数严格等于目标设置的天数）
                GoalHeatmapView(goal: g, counts: activity) { newDays in
                    let clamped = min(1095, max(1, newDays))
                    store.modifyGoal(g.id) { goal in
                        let start = Calendar.current.startOfDay(for: goal.effectiveStart)
                        goal.startDate = start
                        goal.targetDate = Calendar.current.date(byAdding: .day, value: clamped - 1, to: start)
                    }
                }

                // 里程碑（支持选日期，自动同步到时间轴和月历）
                VStack(alignment: .leading, spacing: 4) {
                    Text(L("goal.milestones")).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    ForEach(g.milestones) { m in
                        HStack(spacing: 8) {
                            Button {
                                store.modifyGoal(g.id) { goal in
                                    if let i = goal.milestones.firstIndex(where: { $0.id == m.id }) { goal.milestones[i].done.toggle() }
                                }
                                if !m.done { PetModel.shared.celebrateTask(allDone: false) }
                            } label: {
                                Image(systemName: m.done ? "checkmark.square.fill" : "square")
                                    .foregroundStyle(m.done ? g.color : .secondary)
                            }
                            .buttonStyle(.plain)

                            TextField("", text: Binding(
                                get: { store.goal(g.id)?.milestones.first { $0.id == m.id }?.title ?? "" },
                                set: { v in store.modifyGoal(g.id) { goal in
                                    if let i = goal.milestones.firstIndex(where: { $0.id == m.id }) { goal.milestones[i].title = v }
                                } }))
                                .textFieldStyle(.plain)
                                .strikethrough(m.done)

                            if let md = m.targetDate {
                                DatePicker("", selection: Binding(
                                    get: { md },
                                    set: { v in store.modifyGoal(g.id) { goal in
                                        if let i = goal.milestones.firstIndex(where: { $0.id == m.id }) { goal.milestones[i].targetDate = v }
                                    } }
                                ), displayedComponents: .date)
                                .labelsHidden().datePickerStyle(.field).fixedSize()
                                Button { store.modifyGoal(g.id) { goal in
                                    if let i = goal.milestones.firstIndex(where: { $0.id == m.id }) { goal.milestones[i].targetDate = nil }
                                } } label: { Image(systemName: "xmark.circle").font(.caption).foregroundStyle(.secondary) }
                                .buttonStyle(.plain)
                            } else {
                                Button { store.modifyGoal(g.id) { goal in
                                    if let i = goal.milestones.firstIndex(where: { $0.id == m.id }) { goal.milestones[i].targetDate = Date() }
                                } } label: { Image(systemName: "calendar.badge.plus").font(.caption).foregroundStyle(.secondary) }
                                .buttonStyle(.plain)
                                .help(L("goal.setDeadline"))
                            }

                            Button { store.modifyGoal(g.id) { $0.milestones.removeAll { $0.id == m.id } } } label: {
                                Image(systemName: "minus.circle").foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    QuickAddField(placeholder: L("goal.addMilestone"), compact: true) { text in
                        let t = text.trimmingCharacters(in: .whitespaces)
                        guard !t.isEmpty else { return }
                        store.modifyGoal(g.id) { $0.milestones.append(Milestone(title: t)) }
                    }
                }

                // 周期性待办（每天 / 工作日 / 周末 / 指定周几 / 每隔 N 天）
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Label(L("rec.section"), systemImage: "repeat")
                            .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        Spacer()
                        Button { showNewRecurring = true } label: {
                            Label(L("rec.add"), systemImage: "plus")
                        }
                        .controlSize(.small)
                        .popover(isPresented: $showNewRecurring) {
                            RecurringTaskPopover(goalID: g.id, existing: nil, dismiss: { showNewRecurring = false })
                        }
                    }

                    if !recurrings.isEmpty {
                        ForEach(recurrings) { rec in
                            HStack(spacing: 8) {
                                Image(systemName: "repeat")
                                    .font(.caption)
                                    .foregroundStyle(rec.active ? g.color : .secondary)
                                Text(rec.title)
                                    .font(.callout)
                                    .foregroundStyle(rec.active ? .primary : .secondary)
                                    .lineLimit(1)
                                Text(rec.rule.summary)
                                    .font(.caption2.weight(.medium))
                                    .padding(.horizontal, 6).padding(.vertical, 2)
                                    .background(Capsule().fill(g.color.opacity(rec.active ? 0.16 : 0.08)))
                                    .foregroundStyle(rec.active ? g.color : .secondary)
                                if let sm = rec.startMinute {
                                    Text(Day.formatTime(sm))
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                                if !rec.active {
                                    Text(L("rec.paused")).font(.caption2).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button { editingRecurring = rec } label: {
                                    Image(systemName: "slider.horizontal.3").font(.caption).foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 8).padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 7).fill(Color(nsColor: .controlBackgroundColor).opacity(0.55)))
                        }
                    }
                }
                .popover(isPresented: Binding(
                    get: { editingRecurring != nil },
                    set: { if !$0 { editingRecurring = nil } }
                )) {
                    if let rec = editingRecurring {
                        RecurringTaskPopover(goalID: g.id, existing: rec, dismiss: { editingRecurring = nil })
                    }
                }

                // 关联待办（完整列出一次性待办 + 周期生成的具体待办与已完成项）
                let weekHorizon = Day.offset(7)
                let openNear = linked
                    .filter { !$0.done && ($0.recurringID == nil || ($0.day ?? "") <= weekHorizon) }
                    .sorted { ($0.day ?? "9999-99-99", -$0.priority) < ($1.day ?? "9999-99-99", -$1.priority) }
                let openFuture = linked
                    .filter { !$0.done && $0.recurringID != nil && ($0.day ?? "") > weekHorizon }
                    .sorted { ($0.day ?? "") < ($1.day ?? "") }
                let doneLinked = linked
                    .filter(\.done)
                    .sorted { ($0.doneAt ?? .distantPast) > ($1.doneAt ?? .distantPast) }

                VStack(alignment: .leading, spacing: 5) {
                    Text(L("goal.linkedTasks", doneLinked.count, linked.count))
                        .font(.caption.weight(.semibold)).foregroundStyle(.secondary)

                    ForEach(openNear) { TaskRow(task: $0, showDay: true, compact: true) }

                    if !openFuture.isEmpty {
                        DisclosureGroup(isExpanded: $showFutureRecurring) {
                            ForEach(openFuture) { TaskRow(task: $0, showDay: true, compact: true) }
                        } label: {
                            Text(L("goal.futureRecurring", openFuture.count))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if !doneLinked.isEmpty {
                        let previewDone = showAllCompletedLinked ? doneLinked : Array(doneLinked.prefix(5))
                        ForEach(previewDone) { TaskRow(task: $0, showDay: true, compact: true) }
                        if doneLinked.count > 5 {
                            Button(showAllCompletedLinked ? L("goal.showLessDone") : L("goal.showMoreDone", doneLinked.count - 5)) {
                                withAnimation { showAllCompletedLinked.toggle() }
                            }
                            .buttonStyle(.link)
                            .font(.caption)
                        }
                    }

                    QuickAddField(placeholder: L("goal.addTask"), compact: true) { text in
                        store.addTask(text, day: nil, goalID: g.id)
                    }
                }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, g.collapsed ? 11 : 16)
            .background(RoundedRectangle(cornerRadius: 14).fill(g.color.opacity(0.06)))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(g.color.opacity(0.25)))
            .opacity(g.completed ? 0.7 : 1)
        }
    }
}

/// 新建 / 编辑周期性待办弹窗
struct RecurringTaskPopover: View {
    let defaultGoalID: UUID?
    let existing: RecurringTask?
    let dismiss: () -> Void
    @ObservedObject var store = PlannerStore.shared

    @LocalState private var loaded = false
    @LocalState private var title = ""
    @LocalState private var selectedGoalID: UUID? = nil
    @LocalState private var kind: RecurrenceKind = .daily
    @LocalState private var weekdays: Set<Int> = [1, 3, 5]
    @LocalState private var interval = 2
    @LocalState private var hasTime = false
    @LocalState private var hour = 9
    @LocalState private var minute = 0
    @LocalState private var duration = 30
    @LocalState private var urgency: TaskUrgency = .high
    @LocalState private var useGoalDefaultColor = true
    @LocalState private var active = true

    private let durations = [5, 10, 15, 20, 30, 45, 60, 90, 120]

    init(goalID: UUID?, existing: RecurringTask?, dismiss: @escaping () -> Void) {
        self.defaultGoalID = goalID
        self.existing = existing
        self.dismiss = dismiss
    }

    var body: some View {
        let syms = Day.weekdaySymbols()
        VStack(alignment: .leading, spacing: 12) {
            Text(existing == nil ? L("rec.newTitle") : L("rec.editTitle")).font(.headline)

            TextField(L("rec.titlePlaceholder"), text: $title)
                .textFieldStyle(.roundedBorder)

            if !store.data.goals.filter({ !$0.completed }).isEmpty {
                Picker(L("task.linkGoal"), selection: $selectedGoalID) {
                    Text(L("task.noGoal")).tag(UUID?.none)
                    ForEach(store.data.goals.filter { !$0.completed }) { g in
                        Text(g.title.isEmpty ? L("goal.untitled") : g.title).tag(Optional(g.id))
                    }
                }
            }

            Picker(L("rec.frequency"), selection: $kind) {
                ForEach(RecurrenceKind.allCases) { k in
                    Text(k.title).tag(k)
                }
            }

            if kind == .weekly {
                HStack(spacing: 6) {
                    ForEach(1...7, id: \.self) { wd in
                        let selected = weekdays.contains(wd)
                        Button {
                            if selected {
                                if weekdays.count > 1 { weekdays.remove(wd) }
                            } else {
                                weekdays.insert(wd)
                            }
                        } label: {
                            Text(syms[wd - 1])
                                .font(.caption2.weight(.semibold))
                                .frame(width: 32, height: 28)
                                .background(Circle().fill(selected ? Color.orange : Color.secondary.opacity(0.14)))
                                .foregroundStyle(selected ? .white : .primary)
                        }
                        .buttonStyle(.plain)
                    }
                }
            } else if kind == .everyNDays {
                Stepper(value: $interval, in: 2...30) {
                    Text(L("rec.everyLabel", interval))
                }
            }

            Divider()

            Toggle(L("rec.fixedTime"), isOn: $hasTime)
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
                HStack(spacing: 6) {
                    Text(L("task.duration")).frame(width: 64, alignment: .leading)
                    Picker("", selection: $duration) {
                        ForEach(durations, id: \.self) { d in Text(Day.formatHours(d)).tag(d) }
                    }
                    .labelsHidden().frame(width: 140)
                }
            } else {
                Text(L("rec.anytimeHint")).font(.caption).foregroundStyle(.secondary)
            }

            if existing != nil {
                Toggle(L("rec.active"), isOn: $active)
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(L("task.urgency"))
                    Spacer()
                    Text((useGoalDefaultColor && selectedGoalID != nil) ? L("urg.followGoal") : urgency.title)
                        .font(.caption)
                        .foregroundStyle((useGoalDefaultColor && selectedGoalID != nil) ? .secondary : urgency.color)
                }
                UrgencySwatchPicker(selected: $urgency, useGoalDefault: $useGoalDefaultColor, hasGoal: selectedGoalID != nil)
            }

            HStack {
                if let ex = existing {
                    Button(L("common.delete"), role: .destructive) {
                        dismiss()
                        store.deleteRecurring(ex.id)
                    }
                }
                Spacer()
                Button(L("common.cancel")) { dismiss() }
                Button(L("common.save")) { save() }
                    .buttonStyle(.borderedProminent)
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(14)
        .frame(width: 310)
        .onAppear { load() }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        selectedGoalID = existing?.goalID ?? defaultGoalID
        guard let ex = existing else { return }
        title = ex.title
        kind = ex.rule.kind
        weekdays = Set(ex.rule.weekdays.isEmpty ? [1, 3, 5] : ex.rule.weekdays)
        interval = max(2, ex.rule.interval)
        if let sm = ex.startMinute {
            hasTime = true
            hour = sm / 60
            minute = sm % 60
        }
        if let uc = ex.urgencyColor, let u = TaskUrgency(rawValue: uc) {
            urgency = u
            useGoalDefaultColor = false
        } else {
            useGoalDefaultColor = ex.goalID != nil
        }
        duration = ex.durationMinutes
        active = ex.active
    }

    private func save() {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let rule = RecurrenceRule(
            kind: kind,
            weekdays: Array(weekdays).sorted(),
            interval: interval,
            anchorDay: existing?.rule.anchorDay ?? Day.today
        )
        let chosenUrgencyColor: Int? = (useGoalDefaultColor && selectedGoalID != nil) ? nil : urgency.rawValue
        let rec = RecurringTask(
            id: existing?.id ?? UUID(),
            title: trimmed,
            goalID: selectedGoalID,
            rule: rule,
            startMinute: hasTime ? (hour * 60 + minute) : nil,
            durationMinutes: duration,
            priority: chosenUrgencyColor.flatMap(TaskUrgency.init(rawValue:))?.legacyPriority ?? (existing?.priority ?? 1),
            urgencyColor: chosenUrgencyColor,
            active: active,
            generatedDays: existing?.generatedDays ?? []
        )
        dismiss()
        store.saveRecurring(rec)
    }
}

/// 在「今日计划」和「本周计划」顶部直接管理全部周期性待办的轻量面板
struct RecurringManagerPopover: View {
    @ObservedObject var store = PlannerStore.shared
    @LocalState private var showNew = false
    @LocalState private var editing: RecurringTask? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(L("rec.section"), systemImage: "repeat").font(.headline)
                Spacer()
                Button { showNew = true } label: {
                    Label(L("rec.add"), systemImage: "plus")
                }
                .controlSize(.small)
                .popover(isPresented: $showNew) {
                    RecurringTaskPopover(goalID: nil, existing: nil, dismiss: { showNew = false })
                }
            }

            if store.data.recurringTasks.isEmpty {
                Text(L("rec.empty"))
                    .font(.callout).foregroundStyle(.secondary)
                    .padding(.vertical, 12)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(store.data.recurringTasks) { rec in
                            let color = rec.goalID.flatMap { store.goal($0)?.color } ?? .orange
                            HStack(spacing: 8) {
                                Circle().fill(rec.active ? color : .secondary).frame(width: 8, height: 8)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(rec.title)
                                        .font(.callout.weight(.medium))
                                        .foregroundStyle(rec.active ? .primary : .secondary)
                                    HStack(spacing: 6) {
                                        Text(rec.rule.summary)
                                            .font(.caption2)
                                            .foregroundStyle(color)
                                        if let sm = rec.startMinute {
                                            Text(Day.formatTime(sm)).font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                                        }
                                        if let gid = rec.goalID, let g = store.goal(gid) {
                                            Text(g.title.isEmpty ? L("goal.untitled") : g.title)
                                                .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                                        }
                                    }
                                }
                                Spacer()
                                Button { editing = rec } label: {
                                    Image(systemName: "slider.horizontal.3").font(.caption)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(8)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.06)))
                        }
                    }
                }
                .frame(maxHeight: 260)
                .popover(isPresented: Binding(
                    get: { editing != nil },
                    set: { if !$0 { editing = nil } }
                )) {
                    if let rec = editing {
                        RecurringTaskPopover(goalID: rec.goalID, existing: rec, dismiss: { editing = nil })
                    }
                }
            }
        }
        .padding(14)
        .frame(width: 320)
    }
}

/// 目标专属打卡热力图：方块数严格等于该目标设置的天数（从起始日到截止日每天 1 格，支持直接输入或快选天数）
struct GoalHeatmapView: View {
    let goal: Goal
    let counts: [String: Int]
    let onSetDays: (Int) -> Void

    @LocalState private var daysText = ""
    private let dayPresets = [7, 14, 21, 30, 60, 90, 180, 365]
    private static let maxRenderDays = 1095   // 最多直接渲染 3 年（1095 格）

    private var startDay: Date {
        Calendar.current.startOfDay(for: goal.effectiveStart)
    }

    private var totalDays: Int {
        let cal = Calendar.current
        let end = max(startDay, cal.startOfDay(for: goal.effectiveEnd))
        let diff = cal.dateComponents([.day], from: startDay, to: end).day ?? 0
        return max(1, diff + 1)
    }

    var body: some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let days = totalDays
        let renderCount = min(Self.maxRenderDays, days)
        let totalDone = counts.values.reduce(0, +)
        let checkedDays = (0..<renderCount).reduce(0) { acc, idx in
            guard let d = cal.date(byAdding: .day, value: idx, to: startDay) else { return acc }
            return acc + ((counts[Day.key(d)] ?? 0) > 0 ? 1 : 0)
        }

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(L("goal.heatmapCustom")).font(.caption.weight(.semibold)).foregroundStyle(.secondary)

                // 直接输入或点选目标天数（自动同步截止日期与方块数）
                HStack(spacing: 3) {
                    TextField("", text: $daysText)
                        .textFieldStyle(.roundedBorder)
                        .font(.caption.monospacedDigit())
                        .multilineTextAlignment(.center)
                        .frame(width: 48)
                        .onSubmit { commitDaysText() }
                        .onChange(of: daysText) { _, txt in
                            let digits = txt.filter(\.isNumber)
                            if digits != txt { daysText = digits }
                        }
                    Text(L("goal.daysUnit")).font(.caption).foregroundStyle(.secondary)

                    Menu {
                        ForEach(dayPresets, id: \.self) { preset in
                            Button(L("goal.presetDays", preset)) {
                                daysText = "\(preset)"
                                onSetDays(preset)
                            }
                        }
                    } label: {
                        Image(systemName: "chevron.down.circle")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                }
                .onAppear { daysText = "\(days)" }
                .onChange(of: days) { _, newVal in
                    if Int(daysText) != newVal { daysText = "\(newVal)" }
                }

                if Int(daysText) != nil && Int(daysText) != days {
                    Button(L("common.save")) { commitDaysText() }
                        .controlSize(.mini)
                        .buttonStyle(.borderedProminent)
                }

                Spacer()

                Text(L("goal.heatmapProgress", checkedDays, days, totalDone))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 13, maximum: 15), spacing: 4)],
                      alignment: .leading,
                      spacing: 4) {
                ForEach(0..<renderCount, id: \.self) { idx in
                    let date = cal.date(byAdding: .day, value: idx, to: startDay) ?? startDay
                    let k = Day.key(date)
                    let n = counts[k] ?? 0
                    GoalHeatmapCell(
                        dayIndex: idx + 1,
                        totalDays: days,
                        date: date,
                        count: n,
                        isToday: date == today,
                        isFuture: date > today,
                        color: goal.color
                    )
                }
            }

            if days > Self.maxRenderDays {
                Text(L("goal.heatmapTruncated", Self.maxRenderDays, days))
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .controlBackgroundColor).opacity(0.55)))
    }

    private func commitDaysText() {
        if let v = Int(daysText), v >= 1 {
            let clamped = min(Self.maxRenderDays, max(1, v))
            daysText = "\(clamped)"
            onSetDays(clamped)
        } else {
            daysText = "\(totalDays)"
        }
    }
}

private struct GoalHeatmapCell: View {
    let dayIndex: Int
    let totalDays: Int
    let date: Date
    let count: Int
    let isToday: Bool
    let isFuture: Bool
    let color: Color

    var body: some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(fillColor)
            .frame(width: 13, height: 13)
            .overlay(
                RoundedRectangle(cornerRadius: 3)
                    .stroke(borderColor, lineWidth: isToday ? 1.6 : 0.75)
            )
            .help(tooltip)
    }

    private var fillColor: Color {
        if count > 0 {
            switch count {
            case 1: return color.opacity(0.45)
            case 2: return color.opacity(0.72)
            default: return color
            }
        }
        if isFuture {
            return Color.secondary.opacity(0.06)
        }
        return Color.secondary.opacity(0.16)
    }

    private var borderColor: Color {
        if isToday { return color }
        if count > 0 { return color.opacity(0.35) }
        return Color.secondary.opacity(isFuture ? 0.18 : 0.12)
    }

    private var tooltip: String {
        let dateStr = Day.format(date, "MMMd")
        return L("goal.heatmapCellTip", dayIndex, totalDays, dateStr, count)
    }
}

// MARK: - ② 目标时间轴（从本月起滚动，支持 3/6/12 个月缩放，跨年不断裂、绝不重叠）

struct GoalTimelineView: View {
    @ObservedObject var store = PlannerStore.shared
    @LocalState private var monthSpan = 6       // 3 / 6 / 12 个月视野
    @LocalState private var startOffset = 0     // 相对本月的起始月偏移

    private var rangeStart: Date {
        let cal = Calendar.current
        let comps = cal.dateComponents([.year, .month], from: Date())
        let thisMonth = cal.date(from: comps) ?? Date()
        return cal.date(byAdding: .month, value: startOffset, to: thisMonth) ?? thisMonth
    }

    private var rangeEnd: Date {
        Calendar.current.date(byAdding: .month, value: monthSpan, to: rangeStart) ?? rangeStart
    }

    private var monthStarts: [Date] {
        (0..<monthSpan).compactMap { Calendar.current.date(byAdding: .month, value: $0, to: rangeStart) }
    }

    private func fraction(_ d: Date) -> CGFloat {
        let total = rangeEnd.timeIntervalSince(rangeStart)
        guard total > 0 else { return 0 }
        return CGFloat(d.timeIntervalSince(rangeStart) / total)
    }

    var body: some View {
        let goals = store.data.goals
        let months = monthStarts
        let todayFrac = fraction(Date())

        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // 顶部控制栏：视野缩放（3/6/12个月）+ 翻月
                HStack(spacing: 10) {
                    if let first = months.first, let last = months.last {
                        Text("\(Day.format(first, "yyyyMMM")) – \(Day.format(last, "yyyyMMM"))")
                            .font(.headline)
                    }
                    Spacer()
                    Picker("", selection: $monthSpan) {
                        Text(L("timeline.months", 3)).tag(3)
                        Text(L("timeline.months", 6)).tag(6)
                        Text(L("timeline.months", 12)).tag(12)
                    }
                    .pickerStyle(.segmented).labelsHidden().frame(width: 190)

                    HStack(spacing: 4) {
                        Button { startOffset -= 1 } label: { Image(systemName: "chevron.left") }
                        Button(L("day.today")) { startOffset = 0 }.disabled(startOffset == 0)
                        Button { startOffset += 1 } label: { Image(systemName: "chevron.right") }
                    }
                    .controlSize(.small)
                }

                if goals.isEmpty {
                    EmptyHint(text: L("goal.empty"), icon: "chart.bar.xaxis")
                } else {
                    // 月份标尺（全宽显示，不再挤成一团）
                    HStack(spacing: 0) {
                        ForEach(months, id: \.self) { m in
                            let isJan = Calendar.current.component(.month, from: m) == 1
                            Text(Day.format(m, isJan ? "yyMMM" : "MMM"))
                                .font(.caption.weight(isJan ? .bold : .medium))
                                .foregroundStyle(isJan ? .primary : .secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.leading, 4)
                                .overlay(alignment: .leading) {
                                    Rectangle().fill(Color.secondary.opacity(0.25)).frame(width: 1)
                                }
                        }
                    }
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.06)))

                    // 每个目标一张独立清晰的进度条卡片
                    VStack(spacing: 12) {
                        ForEach(goals) { g in
                            GoalTimelineRow(goal: g, monthCount: monthSpan,
                                            todayFrac: todayFrac, fraction: fraction)
                        }
                    }
                }
            }
            .padding(24)
        }
    }
}

struct GoalTimelineRow: View {
    let goal: Goal
    let monthCount: Int
    let todayFrac: CGFloat
    let fraction: (Date) -> CGFloat
    @ObservedObject var store = PlannerStore.shared

    var body: some View {
        let p = store.progress(goal)
        let rawS = fraction(goal.effectiveStart)
        let rawE = fraction(goal.effectiveEnd)
        let visible = rawE >= 0 && rawS <= 1
        let s = max(0, min(1, rawS))
        let e = max(s + 0.02, min(1, rawE))
        let datedMilestones = goal.milestones.filter { $0.targetDate != nil }

        VStack(alignment: .leading, spacing: 8) {
            // 第一行：目标名 + 起止日期 + 完成度
            HStack(spacing: 8) {
                Circle().fill(goal.color).frame(width: 10, height: 10)
                Text(goal.title.isEmpty ? L("goal.untitled") : goal.title)
                    .font(.callout.weight(.semibold))
                    .lineLimit(1)
                Text("\(Day.format(goal.effectiveStart, "MMMd")) → \(Day.format(goal.effectiveEnd, "MMMd"))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(Int(p * 100))%")
                    .font(.caption.bold().monospacedDigit())
                    .foregroundStyle(goal.color)
            }

            // 第二行：全宽时间轴轨道（带月份网格 + 今日红线 + 彩色进度条 + 里程碑圆点）
            GeometryReader { geo in
                let w = geo.size.width
                ZStack(alignment: .leading) {
                    // 轨道底色
                    RoundedRectangle(cornerRadius: 7)
                        .fill(Color.secondary.opacity(0.08))
                        .frame(height: 26)

                    // 月份分隔竖线
                    ForEach(1..<monthCount, id: \.self) { m in
                        Rectangle()
                            .fill(Color.secondary.opacity(0.15))
                            .frame(width: 1, height: 26)
                            .offset(x: w * CGFloat(m) / CGFloat(monthCount))
                    }

                    // 目标彩色进度条
                    if visible {
                        let barW = max(18, w * (e - s))
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 6)
                                .fill(goal.color.opacity(0.24))
                            RoundedRectangle(cornerRadius: 6)
                                .fill(goal.color.opacity(0.88))
                                .frame(width: barW * p)
                        }
                        .frame(width: barW, height: 18)
                        .offset(x: w * s)
                    } else {
                        Text(L("timeline.outOfRange"))
                            .font(.caption2).foregroundStyle(.secondary)
                            .padding(.leading, 8)
                    }

                    // 里程碑标记点
                    ForEach(datedMilestones) { m in
                        if let md = m.targetDate {
                            let mf = fraction(md)
                            if mf >= 0 && mf <= 1 {
                                Circle()
                                    .fill(m.done ? Color.green : Color.white)
                                    .overlay(Circle().stroke(goal.color, lineWidth: 2))
                                    .frame(width: 10, height: 10)
                                    .offset(x: w * mf - 5)
                                    .help("\(m.title) (\(Day.format(md, "MMMd")))")
                            }
                        }
                    }

                    // 今日红色标记线
                    if todayFrac >= 0 && todayFrac <= 1 {
                        Rectangle()
                            .fill(Color.red)
                            .frame(width: 2, height: 30)
                            .offset(x: w * todayFrac - 1)
                    }
                }
            }
            .frame(height: 30)

            // 若有带日期的里程碑，在下方整齐列出，绝不重叠
            if !datedMilestones.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(datedMilestones) { m in
                            if let md = m.targetDate {
                                HStack(spacing: 4) {
                                    Image(systemName: m.done ? "checkmark.circle.fill" : "diamond.fill")
                                        .font(.system(size: 9))
                                        .foregroundStyle(m.done ? Color.green : goal.color)
                                    Text("\(Day.format(md, "MMMd")) \(m.title)")
                                        .font(.caption2)
                                        .strikethrough(m.done)
                                }
                                .padding(.horizontal, 7).padding(.vertical, 3)
                                .background(Capsule().fill(goal.color.opacity(0.1)))
                            }
                        }
                    }
                }
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12).fill(goal.color.opacity(0.05)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(goal.color.opacity(0.2)))
    }
}

// MARK: - ③ 月历视图

struct GoalCalendarView: View {
    @ObservedObject var store = PlannerStore.shared
    @LocalState private var monthOffset = 0
    @LocalState private var selectedDay = Day.today

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

    var body: some View {
        let grid = Day.monthGrid(offset: monthOffset)
        let currentMonth = Calendar.current.component(.month, from: grid.monthStart)
        let weekdays = Day.weekdaySymbols()
        let dayTasks = store.tasks(on: selectedDay)
        let dayEvents = store.goalEvents(on: selectedDay)

        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(Day.format(grid.monthStart, "yyyyMMMM")).font(.title3.bold())
                    Spacer()
                    HStack(spacing: 4) {
                        Button { monthOffset -= 1 } label: { Image(systemName: "chevron.left") }
                        Button(L("cal.thisMonth")) { monthOffset = 0; selectedDay = Day.today }
                        Button { monthOffset += 1 } label: { Image(systemName: "chevron.right") }
                    }
                }

                // 星期表头（周一到周日）
                LazyVGrid(columns: columns, spacing: 4) {
                    ForEach(weekdays, id: \.self) { w in
                        Text(w).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                    }
                }

                // 日期格子
                LazyVGrid(columns: columns, spacing: 4) {
                    ForEach(grid.days, id: \.self) { date in
                        CalendarDayCell(date: date, currentMonth: currentMonth,
                                        selectedDay: $selectedDay)
                    }
                }

                // 选中日期的详情面板
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(Day.label(selectedDay)).font(.headline)
                        if let d = Day.date(selectedDay) {
                            Text(Day.format(d, "yyyyMMMMdEEEE")).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    if !dayEvents.isEmpty {
                        ForEach(Array(dayEvents.enumerated()), id: \.offset) { _, ev in
                            HStack(spacing: 6) {
                                Image(systemName: ev.isDeadline ? "flag.fill" : "diamond.fill")
                                    .foregroundStyle(ev.goal.color)
                                Text(ev.isDeadline ? L("cal.deadline", ev.label) : L("cal.milestone", ev.label))
                                    .font(.callout.weight(.medium))
                            }
                        }
                    }
                    ForEach(dayTasks) { TaskRow(task: $0, showDay: false) }
                    QuickAddField(placeholder: L("cal.addTask"), compact: true) { title in
                        store.addTask(title, day: selectedDay)
                    }
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.secondary.opacity(0.05)))
            }
            .padding(24)
        }
        .onChange(of: monthOffset) { _, newOffset in
            let days = Day.monthGrid(offset: newOffset).days.map(Day.key)
            store.materializeRecurring(for: days)
        }
    }
}

// MARK: - 备忘录

struct CalendarDayCell: View {
    let date: Date
    let currentMonth: Int
    @Binding var selectedDay: String
    @ObservedObject var store = PlannerStore.shared

    var body: some View {
        let k = Day.key(date)
        let inMonth = Calendar.current.component(.month, from: date) == currentMonth
        let isToday = k == Day.today
        let isSelected = k == selectedDay
        let tasks = store.tasks(on: k)
        let events = store.goalEvents(on: k)
        let dayNum = Calendar.current.component(.day, from: date)
        let bgColor: Color = isSelected
            ? Color.accentColor.opacity(0.1)
            : Color.secondary.opacity(inMonth ? 0.05 : 0.02)

        Button { selectedDay = k } label: {
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text("\(dayNum)")
                        .font(.caption.weight(isToday ? .bold : .regular))
                        .foregroundStyle(isToday ? Color.white : (inMonth ? Color.primary : Color.secondary.opacity(0.45)))
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(Capsule().fill(isToday ? Color.orange : Color.clear))
                    Spacer()
                    if let first = events.first {
                        Image(systemName: "flag.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(first.goal.color)
                    }
                }
                if let first = events.first {
                    Text(first.label)
                        .font(.system(size: 9, weight: .semibold))
                        .lineLimit(1)
                        .padding(.horizontal, 4).padding(.vertical, 1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 3).fill(first.goal.color.opacity(0.22)))
                        .foregroundStyle(first.goal.color)
                }
                ForEach(tasks.prefix(2)) { t in
                    let c = store.color(for: t)
                    HStack(spacing: 3) {
                        Circle().fill(t.done ? Color.green : c).frame(width: 4, height: 4)
                        Text(t.title).font(.system(size: 9)).lineLimit(1)
                            .strikethrough(t.done)
                            .foregroundStyle(t.done ? .secondary : .primary)
                    }
                }
                if tasks.count > 2 {
                    Text("+\(tasks.count - 2)").font(.system(size: 8)).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(5)
            .frame(height: 76, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 8).fill(bgColor))
            .overlay(RoundedRectangle(cornerRadius: 8)
                .stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
    }
}

struct MemoView: View {
    @ObservedObject var store = PlannerStore.shared
    @LocalState private var selected: UUID? = nil
    @LocalState private var search = ""

    private var memos: [Memo] {
        let q = search.trimmingCharacters(in: .whitespaces).lowercased()
        return store.data.memos
            .filter { q.isEmpty || $0.title.lowercased().contains(q) || $0.body.lowercased().contains(q) }
            .sorted { ($0.pinned ? 1 : 0, $0.updatedAt) > ($1.pinned ? 1 : 0, $1.updatedAt) }
    }

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 8) {
                HStack {
                    Text(L("tab.memo")).font(.title3.bold())
                    Spacer()
                    Button { selected = store.addMemo() } label: { Image(systemName: "square.and.pencil") }
                        .help(L("memo.new"))
                }
                TextField(L("memo.search"), text: $search).textFieldStyle(.roundedBorder)
                List(selection: $selected) {
                    ForEach(memos) { m in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 4) {
                                if m.pinned { Image(systemName: "pin.fill").font(.caption2).foregroundStyle(.orange) }
                                Text(m.displayTitle).font(.body.weight(.medium)).lineLimit(1)
                            }
                            Text(Day.format(m.updatedAt, "MMMdHHmm")).font(.caption).foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 2)
                        .tag(m.id)
                        .contextMenu {
                            Button(m.pinned ? L("memo.unpin") : L("memo.pin")) { store.togglePin(m.id) }
                            Button(L("common.delete"), role: .destructive) {
                                if selected == m.id { selected = nil }
                                store.deleteMemo(m.id)
                            }
                        }
                    }
                }
                .listStyle(.inset)
                .overlay {
                    if memos.isEmpty { Text(L("memo.empty")).font(.callout).foregroundStyle(.secondary) }
                }
            }
            .padding(12)
            .frame(width: 250)

            Divider()

            if let id = selected, let memo = store.data.memos.first(where: { $0.id == id }) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        TextField(L("memo.titlePlaceholder"), text: store.memoBinding(id, \.title))
                            .textFieldStyle(.plain)
                            .font(.title2.bold())
                        Button { store.togglePin(id) } label: {
                            Image(systemName: memo.pinned ? "pin.fill" : "pin")
                        }
                        .buttonStyle(.borderless).help(memo.pinned ? L("memo.unpin") : L("memo.pin"))
                        Button { selected = nil; store.deleteMemo(id) } label: { Image(systemName: "trash") }
                            .buttonStyle(.borderless).help(L("common.delete"))
                    }
                    Text(Day.format(memo.updatedAt, "yyyyMMMdHHmm")).font(.caption).foregroundStyle(.secondary)
                    TextEditor(text: store.memoBinding(id, \.body))
                        .font(.body)
                        .scrollContentBackground(.hidden)
                }
                .padding(20)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "note.text").font(.system(size: 40)).foregroundStyle(.tertiary)
                    Button(L("memo.new")) { selected = store.addMemo() }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}
