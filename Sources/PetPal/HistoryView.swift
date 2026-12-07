import SwiftUI
import AppKit

enum HistoryFilter: String, CaseIterable, Identifiable {
    case all, completedOnly, hasUnfinished
    var id: String { rawValue }
}

/// 历史每天的待办清单归档 + 每日心情与复盘随笔
struct HistoryView: View {
    @ObservedObject var store = PlannerStore.shared
    @LocalState private var selectedDay: String? = nil
    @LocalState private var search = ""
    @LocalState private var filter: HistoryFilter = .all
    @LocalState private var copiedFeedback = false

    static let moodOptions: [(emoji: String, key: String)] = [
        ("😄", "review.mood.happy"),
        ("🔥", "review.mood.focused"),
        ("🙂", "review.mood.calm"),
        ("😌", "review.mood.relaxed"),
        ("😴", "review.mood.tired"),
        ("🌧", "review.mood.stressed"),
    ]

    /// 把每个任务与复盘随笔归属到对应日期（始终保留今天，方便随时写今日复盘）
    private var groupedByDay: [(day: String, tasks: [TaskItem])] {
        let today = Day.today
        let q = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        var map: [String: [TaskItem]] = [:]

        if filter == .all && q.isEmpty {
            map[today] = []
        }

        for (dayKey, rev) in store.data.dailyReviews where dayKey <= today && !rev.isEmpty {
            if q.isEmpty || rev.content.lowercased().contains(q) {
                map[dayKey, default: []] = map[dayKey] ?? []
            }
        }

        for t in store.data.tasks {
            let bucket: String?
            if let d = t.day, d <= today {
                bucket = d
            } else if t.day == nil, t.done, let da = t.doneAt {
                bucket = Day.key(da)
            } else {
                bucket = nil
            }
            guard let key = bucket else { continue }
            let reviewMatches = !q.isEmpty && (store.data.dailyReviews[key]?.content.lowercased().contains(q) ?? false)
            if !q.isEmpty && !t.title.lowercased().contains(q) && !reviewMatches { continue }
            map[key, default: []].append(t)
        }

        let sortedKeys = map.keys.sorted(by: >)
        return sortedKeys.compactMap { k in
            let items = (map[k] ?? []).sorted { a, b in
                if a.done != b.done { return a.done }
                return (a.startMinute ?? 9999) < (b.startMinute ?? 9999)
            }
            switch filter {
            case .all:
                return (k, items)
            case .completedOnly:
                let doneItems = items.filter(\.done)
                return doneItems.isEmpty ? nil : (k, doneItems)
            case .hasUnfinished:
                let openItems = items.filter { !$0.done }
                return openItems.isEmpty ? nil : (k, openItems)
            }
        }
    }

    var body: some View {
        let groups = groupedByDay
        let totalDays = groups.count
        let totalTasks = groups.reduce(0) { $0 + $1.tasks.count }
        let totalDone = groups.reduce(0) { $0 + $1.tasks.filter(\.done).count }
        let activeDay = selectedDay.flatMap { sel in groups.first { $0.day == sel } } ?? groups.first

        VStack(spacing: 0) {
            // 顶部汇总 + 搜索筛选
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("tab.history")).font(.title2.bold())
                    Text(L("history.summary", totalDays, totalDone, totalTasks))
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                TextField(L("history.search"), text: $search)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 180)
                Picker("", selection: $filter) {
                    Text(L("history.filter.all")).tag(HistoryFilter.all)
                    Text(L("history.filter.done")).tag(HistoryFilter.completedOnly)
                    Text(L("history.filter.unfinished")).tag(HistoryFilter.hasUnfinished)
                }
                .pickerStyle(.segmented).labelsHidden().frame(width: 220)
            }
            .padding(.horizontal, 20).padding(.vertical, 14)

            Divider()

            if groups.isEmpty {
                EmptyHint(text: L("history.empty"), icon: "archivebox")
                    .frame(maxHeight: .infinity)
            } else {
                HStack(spacing: 0) {
                    // 左侧：日期列表（展示心情表情与随笔图标）
                    List(groups, id: \.day, selection: Binding(
                        get: { activeDay?.day },
                        set: { selectedDay = $0 }
                    )) { g in
                        let done = g.tasks.filter(\.done).count
                        let total = g.tasks.count
                        let ratio = total == 0 ? 0 : Double(done) / Double(total)
                        let rev = store.review(for: g.day)
                        let hasNote = !rev.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 5) {
                                if !rev.mood.isEmpty {
                                    Text(rev.mood).font(.callout)
                                }
                                Text(dayTitle(g.day)).font(.callout.weight(.semibold))
                                if hasNote {
                                    Image(systemName: "book.closed.fill")
                                        .font(.system(size: 10))
                                        .foregroundStyle(.orange)
                                }
                                Spacer()
                                if total > 0 {
                                    Text("\(done)/\(total)")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(done == total ? Color.green : .secondary)
                                }
                            }
                            if total > 0 {
                                ProgressView(value: ratio)
                                    .tint(done == total ? .green : .orange)
                                    .scaleEffect(y: 0.7)
                            }
                        }
                        .padding(.vertical, 4)
                        .tag(g.day)
                    }
                    .listStyle(.inset)
                    .frame(width: 240)

                    Divider()

                    // 右侧：选中日期的复盘随笔 + 完整清单
                    if let current = activeDay {
                        dayDetail(day: current.day, tasks: current.tasks)
                    }
                }
            }
        }
    }

    private func dayDetail(day: String, tasks: [TaskItem]) -> some View {
        let doneTasks = tasks.filter(\.done)
        let openTasks = tasks.filter { !$0.done }
        let mins = tasks.filter { $0.startMinute != nil }.reduce(0) { $0 + $1.durationMinutes }
        let rev = store.review(for: day)
        let contentBinding = store.reviewContentBinding(for: day)

        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(dayFullTitle(day)).font(.title3.bold())
                        if mins > 0 {
                            Label(L("today.scheduled", Day.formatHours(mins)), systemImage: "clock")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Button {
                        copyMarkdown(day: day, tasks: tasks, review: rev)
                    } label: {
                        Label(copiedFeedback ? L("history.copied") : L("history.copyMd"),
                              systemImage: copiedFeedback ? "checkmark" : "doc.on.doc")
                    }
                    .controlSize(.small)
                    ProgressRing(done: doneTasks.count, total: tasks.count, size: 46)
                }

                // 每日复盘随笔卡片
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label(L("review.title"), systemImage: "book.pages")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.orange)
                        Spacer()
                        if contentBinding.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Button {
                                contentBinding.wrappedValue = L("review.templateBody")
                            } label: {
                                Label(L("review.insertTemplate"), systemImage: "sparkles")
                            }
                            .controlSize(.mini)
                            .buttonStyle(.bordered)
                        }
                    }

                    // 心情选择栏
                    HStack(spacing: 8) {
                        Text(L("review.moodLabel")).font(.caption).foregroundStyle(.secondary)
                        ForEach(Self.moodOptions, id: \.emoji) { opt in
                            let selected = rev.mood == opt.emoji
                            Button {
                                store.setReviewMood(opt.emoji, for: day)
                                if !selected {
                                    PetModel.shared.jumpCount += 1
                                    PetModel.shared.emit(opt.emoji, count: 2)
                                }
                            } label: {
                                HStack(spacing: 3) {
                                    Text(opt.emoji)
                                    if selected {
                                        Text(L(opt.key)).font(.caption2.weight(.medium))
                                    }
                                }
                                .padding(.horizontal, selected ? 8 : 6)
                                .padding(.vertical, 4)
                                .background(
                                    Capsule().fill(selected ? Color.orange.opacity(0.22) : Color.secondary.opacity(0.08))
                                )
                                .overlay(
                                    Capsule().stroke(selected ? Color.orange : Color.clear, lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                            .help(L(opt.key))
                        }
                        Spacer(minLength: 0)
                    }

                    // 多行随笔输入框
                    ZStack(alignment: .topLeading) {
                        TextEditor(text: contentBinding)
                            .font(.body)
                            .scrollContentBackground(.hidden)
                            .padding(6)
                        if contentBinding.wrappedValue.isEmpty {
                            Text(L("review.placeholder"))
                                .foregroundStyle(.tertiary)
                                .padding(.horizontal, 11).padding(.vertical, 8)
                                .allowsHitTesting(false)
                        }
                    }
                    .frame(minHeight: 96, maxHeight: 190)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .textBackgroundColor)))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.orange.opacity(0.25)))
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.orange.opacity(0.05)))

                if !doneTasks.isEmpty {
                    SectionHeader(title: L("history.doneSection"), count: doneTasks.count, color: .green)
                    ForEach(doneTasks) { t in
                        historyRow(t, showMoveToday: false)
                    }
                }

                if !openTasks.isEmpty {
                    SectionHeader(title: L("history.unfinishedSection"), count: openTasks.count, color: .orange)
                    ForEach(openTasks) { t in
                        historyRow(t, showMoveToday: day != Day.today)
                    }
                }
            }
            .padding(22)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func historyRow(_ task: TaskItem, showMoveToday: Bool) -> some View {
        let c = store.color(for: task)
        return HStack(spacing: 8) {
            Button { withAnimation { store.toggle(task.id) } } label: {
                Image(systemName: task.done ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(task.done ? Color.green : c)
            }
            .buttonStyle(.plain)

            if let sm = task.startMinute, let em = task.endMinute {
                Text("\(Day.formatTime(sm))–\(Day.formatTime(em))")
                    .font(.caption.monospacedDigit())
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(Capsule().fill(c.opacity(0.14)))
                    .foregroundStyle(c)
            }

            Text(task.title)
                .strikethrough(task.done)
                .foregroundStyle(task.done ? .secondary : .primary)

            if let gid = task.goalID, let g = store.goal(gid) {
                Text(g.title.isEmpty ? L("goal.untitled") : g.title)
                    .font(.caption2)
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(Capsule().fill(g.color.opacity(0.16)))
                    .foregroundStyle(g.color)
            }

            Spacer()

            if showMoveToday {
                Button(L("task.doToday")) {
                    withAnimation { store.modify(task.id) { $0.day = Day.today } }
                }
                .controlSize(.small)
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.05)))
        .contextMenu { TaskMenu(task: task) }
    }

    private func dayTitle(_ k: String) -> String {
        if k == Day.today { return L("day.today") }
        if k == Day.offset(-1) { return L("day.yesterday") }
        return Day.date(k).map { Day.format($0, "MMMdEEE") } ?? k
    }

    private func dayFullTitle(_ k: String) -> String {
        Day.date(k).map { Day.format($0, "yyyyMMMMdEEEE") } ?? k
    }

    private func copyMarkdown(day: String, tasks: [TaskItem], review: DailyReview) {
        let moodPart = review.mood.isEmpty ? "" : " \(review.mood)"
        var lines = ["## \(day)\(moodPart)"]
        let trimmedNote = review.content.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedNote.isEmpty {
            lines.append("")
            lines.append(trimmedNote)
            lines.append("")
        }
        for t in tasks {
            let box = t.done ? "[x]" : "[ ]"
            let time = t.startMinute.map { " \(Day.formatTime($0))" } ?? ""
            lines.append("- \(box)\(time) \(t.title)")
        }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(lines.joined(separator: "\n"), forType: .string)
        copiedFeedback = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { copiedFeedback = false }
    }
}
