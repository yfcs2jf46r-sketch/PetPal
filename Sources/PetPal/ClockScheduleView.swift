import SwiftUI

enum ClockDialMode: String, CaseIterable, Identifiable {
    case hours24, am12, pm12
    var id: String { rawValue }
    var title: String { L("clock.mode.\(rawValue)") }
}

/// 钟表视图：在圆形表盘上以彩色扇形展示今日定时日程，支持 24h / 上午 / 下午切换、实时指针、点击扇区编辑
struct ClockScheduleView: View {
    let day: String
    let tasks: [TaskItem]
    var systemEvents: [SystemCalendarEvent] = []
    @ObservedObject var store = PlannerStore.shared
    @AppStorage("clockDialMode") var dialModeRaw = ClockDialMode.hours24.rawValue
    @LocalState private var hoveredID: UUID? = nil
    @LocalState private var editingTaskID: UUID? = nil

    private var dialMode: ClockDialMode { ClockDialMode(rawValue: dialModeRaw) ?? .hours24 }

    private var rangeMinutes: (start: Int, end: Int) {
        switch dialMode {
        case .hours24: return (0, 24 * 60)
        case .am12: return (0, 12 * 60)
        case .pm12: return (12 * 60, 24 * 60)
        }
    }

    private func angle(for minute: Int) -> Angle {
        let r = rangeMinutes
        let span = Double(r.end - r.start)
        let frac = Double(minute - r.start) / span
        return .degrees(frac * 360.0 - 90.0)
    }

    private func visibleTasks() -> [(task: TaskItem, s: Int, e: Int)] {
        let r = rangeMinutes
        return tasks.compactMap { t in
            guard let sm = t.startMinute, let em = t.endMinute else { return nil }
            let cs = max(r.start, sm)
            let ce = min(r.end, em)
            guard ce > cs else { return nil }
            return (t, cs, ce)
        }
    }

    /// 把表盘上的局部坐标 (x, y) 转成对应的分钟数（若不在环形轨道内则返回 nil）
    private func minuteAt(point: CGPoint, center: CGPoint, innerR: CGFloat, outerR: CGFloat) -> Int? {
        let dx = point.x - center.x
        let dy = point.y - center.y
        let dist = hypot(dx, dy)
        guard dist >= innerR && dist <= outerR else { return nil }
        // atan2: 3点钟为0，顺时针增加；加 pi/2 让 12点钟为 0
        var rad = atan2(dy, dx) + .pi / 2
        if rad < 0 { rad += 2 * .pi }
        let frac = rad / (2 * .pi)
        let r = rangeMinutes
        return r.start + Int((frac * Double(r.end - r.start)).rounded())
    }

    private func hitTask(at point: CGPoint, items: [(task: TaskItem, s: Int, e: Int)],
                         lanes: [UUID: EventLane],
                         center: CGPoint, innerR: CGFloat, outerR: CGFloat) -> UUID? {
        guard let m = minuteAt(point: point, center: center, innerR: innerR, outerR: outerR) else { return nil }
        let dist = hypot(point.x - center.x, point.y - center.y)
        let ringOuter = outerR - 9
        let ringSpan = max(1, ringOuter - innerR)
        for item in items where m >= item.s && m < item.e {
            let lane = lanes[item.task.id] ?? EventLane(col: 0, colCount: 1)
            let r0 = innerR + ringSpan * CGFloat(lane.col) / CGFloat(lane.colCount)
            let r1 = innerR + ringSpan * CGFloat(lane.col + 1) / CGFloat(lane.colCount)
            if dist >= r0 && dist <= r1 { return item.task.id }
        }
        return items.first { m >= $0.s && m < $0.e }?.task.id
    }

    var body: some View {
        let items = visibleTasks()
        let lanes = CalendarLayout.lanes(for: items.map(\.task))

        VStack(spacing: 14) {
            HStack {
                Picker("", selection: $dialModeRaw) {
                    ForEach(ClockDialMode.allCases) { m in
                        Text(m.title).tag(m.rawValue)
                    }
                }
                .pickerStyle(.segmented).labelsHidden().frame(width: 240)
                Spacer()
                Text(L("clock.hint")).font(.caption).foregroundStyle(.secondary)
            }

            // 表盘主体
            TimelineView(.periodic(from: .now, by: 30)) { _ in
                let dialSize: CGFloat = 340
                let center = CGPoint(x: dialSize / 2, y: dialSize / 2)
                let outerR: CGFloat = dialSize * 0.41
                let innerR: CGFloat = dialSize * 0.16

                ZStack {
                    // 底盘圆环
                    Circle()
                        .fill(Color(nsColor: .controlBackgroundColor).opacity(0.65))
                        .frame(width: outerR * 2 + 34, height: outerR * 2 + 34)
                        .shadow(color: .black.opacity(0.06), radius: 8, y: 2)

                    Circle()
                        .stroke(Color.secondary.opacity(0.18), lineWidth: 1)
                        .frame(width: outerR * 2, height: outerR * 2)

                    // 刻度线（24h 每小时 4 格=15m，12h 每小时 12 格=5m）
                    Canvas { ctx, size in
                        let c = CGPoint(x: size.width / 2, y: size.height / 2)
                        let ticks = dialMode == .hours24 ? 96 : 144
                        let majorEvery = dialMode == .hours24 ? 4 : 12
                        for i in 0..<ticks {
                            let rad = (Double(i) / Double(ticks) * 2 * .pi) - .pi / 2
                            let isMajor = i % majorEvery == 0
                            let isHalf = !isMajor && (i % (majorEvery / 2) == 0)
                            let len: CGFloat = isMajor ? 8 : (isHalf ? 5 : 3)
                            let p1 = CGPoint(x: c.x + cos(rad) * (outerR - len), y: c.y + sin(rad) * (outerR - len))
                            let p2 = CGPoint(x: c.x + cos(rad) * outerR, y: c.y + sin(rad) * outerR)
                            var path = Path()
                            path.move(to: p1); path.addLine(to: p2)
                            ctx.stroke(path, with: .color(.secondary.opacity(isMajor ? 0.55 : (isHalf ? 0.3 : 0.15))),
                                       lineWidth: isMajor ? 1.4 : 0.7)
                        }
                    }
                    .frame(width: dialSize, height: dialSize)

                    // 小时数字
                    let hourCount = dialMode == .hours24 ? 24 : 12
                    ForEach(0..<hourCount, id: \.self) { i in
                        let rad = (Double(i) / Double(hourCount) * 2 * .pi) - .pi / 2
                        let labelR = outerR + 14
                        let labelText: String = {
                            if dialMode == .hours24 { return "\(i)" }
                            if dialMode == .am12 { return i == 0 ? "12" : "\(i)" }
                            return i == 0 ? "12" : "\(i + 12)"
                        }()
                        let isCardinal = dialMode == .hours24 ? (i % 6 == 0) : (i % 3 == 0)
                        Text(labelText)
                            .font(.system(size: isCardinal ? 11 : 9, weight: isCardinal ? .bold : .regular).monospacedDigit())
                            .foregroundStyle(isCardinal ? .primary : .secondary)
                            .position(x: center.x + cos(rad) * labelR, y: center.y + sin(rad) * labelR)
                    }

                    // 系统日历事件扇形区（虚线边框）
                    let rBounds = rangeMinutes
                    ForEach(systemEvents) { ev in
                        if let sm = ev.startMinute, let em = ev.endMinute {
                            let cs = max(rBounds.start, sm)
                            let ce = min(rBounds.end, em)
                            if ce > cs {
                                let a1 = angle(for: cs)
                                let a2 = angle(for: ce)
                                ClockWedge(innerRadius: innerR, outerRadius: outerR - 9, startAngle: a1, endAngle: a2)
                                    .fill(ev.color.opacity(0.20))
                                    .overlay {
                                        ClockWedge(innerRadius: innerR, outerRadius: outerR - 9, startAngle: a1, endAngle: a2)
                                            .stroke(ev.color.opacity(0.75), style: StrokeStyle(lineWidth: 1, dash: [4, 2]))
                                    }
                                    .frame(width: dialSize, height: dialSize)
                                    .allowsHitTesting(false)
                            }
                        }
                    }

                    // 任务彩色扇形区（重叠事件自动径向分轨，互不遮挡）
                    ForEach(items, id: \.task.id) { item in
                        let a1 = angle(for: item.s)
                        let a2 = angle(for: item.e)
                        let color = store.color(for: item.task)
                        let isHover = hoveredID == item.task.id
                        let midRad = (a1.radians + a2.radians) / 2
                        let spanDeg = a2.degrees - a1.degrees
                        let lane = lanes[item.task.id] ?? EventLane(col: 0, colCount: 1)
                        let ringSpan = (outerR - 9) - innerR
                        let r0 = innerR + ringSpan * CGFloat(lane.col) / CGFloat(lane.colCount) + (lane.col > 0 ? 1.5 : 0)
                        let r1 = innerR + ringSpan * CGFloat(lane.col + 1) / CGFloat(lane.colCount) - (lane.col + 1 < lane.colCount ? 1.5 : 0)

                        ClockWedge(innerRadius: r0, outerRadius: r1, startAngle: a1, endAngle: a2)
                            .fill(color.opacity(item.task.done ? 0.18 : (isHover ? 0.55 : 0.36)))
                            .overlay {
                                ClockWedge(innerRadius: r0, outerRadius: r1, startAngle: a1, endAngle: a2)
                                    .stroke(color.opacity(item.task.done ? 0.4 : 0.9), lineWidth: isHover ? 2 : 1)
                            }
                            .frame(width: dialSize, height: dialSize)
                            .allowsHitTesting(false)

                        // 扇形较宽时直接标上任务简称
                        if spanDeg >= 16 {
                            let textR = (r0 + r1) / 2
                            Text(item.task.title)
                                .font(.system(size: lane.colCount > 1 ? 8 : 10, weight: .semibold))
                                .lineLimit(1)
                                .frame(maxWidth: lane.colCount > 1 ? 48 : 68)
                                .foregroundStyle(item.task.done ? .secondary : .primary)
                                .position(x: center.x + cos(midRad) * textR, y: center.y + sin(midRad) * textR)
                                .allowsHitTesting(false)
                        }
                    }

                    // 当前时间红色指针（仅当天且在当前表盘范围内）
                    if day == Day.today {
                        let now = Day.nowMinute
                        let r = rangeMinutes
                        if now >= r.start && now <= r.end {
                            let rad = angle(for: now).radians
                            Path { p in
                                p.move(to: center)
                                p.addLine(to: CGPoint(x: center.x + cos(rad) * (outerR - 6),
                                                      y: center.y + sin(rad) * (outerR - 6)))
                            }
                            .stroke(Color.red, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                            .frame(width: dialSize, height: dialSize)
                            .allowsHitTesting(false)
                        }
                    }

                    // 中心圆盘：显示当前时间或悬停任务详情
                    Circle()
                        .fill(Color(nsColor: .windowBackgroundColor))
                        .frame(width: innerR * 2, height: innerR * 2)
                        .shadow(color: .black.opacity(0.08), radius: 3)

                    VStack(spacing: 2) {
                        if let hid = hoveredID, let ht = tasks.first(where: { $0.id == hid }),
                           let sm = ht.startMinute, let em = ht.endMinute {
                            Text(Day.formatTime(sm))
                                .font(.caption2.bold().monospacedDigit())
                                .foregroundStyle(store.color(for: ht))
                            Text(ht.title)
                                .font(.system(size: 10, weight: .medium))
                                .lineLimit(2)
                                .multilineTextAlignment(.center)
                                .frame(width: innerR * 1.7)
                            Text(Day.formatHours(em - sm))
                                .font(.system(size: 9).monospacedDigit())
                                .foregroundStyle(.secondary)
                        } else {
                            Text(Day.formatTime(Day.nowMinute))
                                .font(.system(size: 16, weight: .bold).monospacedDigit())
                            Text(dialMode == .hours24 ? "24H" : (dialMode == .am12 ? "AM" : "PM"))
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                    .allowsHitTesting(false)
                }
                .frame(width: dialSize, height: dialSize)
                .contentShape(Rectangle())
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let p):
                        hoveredID = hitTask(at: p, items: items, lanes: lanes, center: center, innerR: innerR, outerR: outerR)
                    case .ended:
                        hoveredID = nil
                    }
                }
                .onTapGesture(coordinateSpace: .local) { p in
                    if let id = hitTask(at: p, items: items, lanes: lanes, center: center, innerR: innerR, outerR: outerR) {
                        editingTaskID = id
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .popover(isPresented: Binding(
                get: { editingTaskID != nil },
                set: { if !$0 { editingTaskID = nil } }
            )) {
                if let id = editingTaskID {
                    TaskEditPopover(taskID: id, dismiss: { editingTaskID = nil })
                }
            }

            // 表盘下方图例列表（可直接勾选或点击编辑）
            if tasks.isEmpty && systemEvents.isEmpty {
                EmptyHint(text: L("clock.empty"), icon: "clock")
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(systemEvents) { ev in
                        if let s = ev.startMinute, let e = ev.endMinute {
                            HStack(spacing: 8) {
                                Image(systemName: "calendar").foregroundStyle(ev.color)
                                Text("\(Day.formatTime(s))–\(Day.formatTime(e))")
                                    .font(.caption.monospacedDigit()).foregroundStyle(ev.color)
                                Text(ev.title).font(.callout).lineLimit(1)
                                Spacer()
                                Text(ev.calendarTitle).font(.caption2).foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 8).fill(ev.color.opacity(0.08)))
                        }
                    }
                    ForEach(tasks) { t in
                        let c = store.color(for: t)
                        let range: String = {
                            guard let s = t.startMinute, let e = t.endMinute else { return "" }
                            return "\(Day.formatTime(s))–\(Day.formatTime(e)) (\(Day.formatHours(e - s)))"
                        }()
                        HStack(spacing: 8) {
                            Button { withAnimation { store.toggle(t.id) } } label: {
                                Image(systemName: t.done ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(t.done ? Color.green : c)
                            }
                            .buttonStyle(.plain)

                            Circle().fill(c).frame(width: 8, height: 8)
                            Text(range).font(.caption.monospacedDigit()).foregroundStyle(c)
                            Text(t.title)
                                .font(.callout)
                                .strikethrough(t.done)
                                .foregroundStyle(t.done ? .secondary : .primary)
                                .lineLimit(1)
                            Spacer()
                            Button { editingTaskID = t.id } label: {
                                Image(systemName: "slider.horizontal.3").font(.caption).foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 8)
                            .fill(hoveredID == t.id ? c.opacity(0.14) : Color.secondary.opacity(0.05)))
                        .onHover { inside in
                            if inside { hoveredID = t.id } else if hoveredID == t.id { hoveredID = nil }
                        }
                        .contextMenu { TaskMenu(task: t, openEditor: { editingTaskID = t.id }) }
                    }
                }
            }
        }
        .padding(.vertical, 6)
    }
}

/// 环形扇区形状
struct ClockWedge: Shape {
    let innerRadius: CGFloat
    let outerRadius: CGFloat
    let startAngle: Angle
    let endAngle: Angle

    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        var p = Path()
        p.addArc(center: c, radius: outerRadius, startAngle: startAngle, endAngle: endAngle, clockwise: false)
        p.addArc(center: c, radius: innerRadius, startAngle: endAngle, endAngle: startAngle, clockwise: true)
        p.closeSubpath()
        return p
    }
}
