import SwiftUI

struct PetView: View {
    let controller: PetController
    @ObservedObject var model = PetModel.shared
    @ObservedObject var store = PlannerStore.shared
    @ObservedObject var vfx = PetVFXEngine.shared
    @AppStorage(Settings.petSize) var petSize: Double = 150
    @AppStorage(Settings.walkEnabled) var walkEnabled = true
    @AppStorage(L10n.key) var language = AppLanguage.system.rawValue   // 让右键菜单随语言刷新
    @LocalState private var jumpOffset: CGFloat = 0
    @LocalState private var hovering = false

    var body: some View {
        VStack(spacing: 6) {
            Spacer(minLength: 0)
            if model.showMiniToday {
                MiniTodayCard(openFull: {
                    model.showMiniToday = false
                    controller.openPanel(.today)
                }, openDDL: {
                    model.showMiniToday = false
                    controller.openPanel(.ddl)
                }, close: {
                    withAnimation { model.showMiniToday = false }
                })
                .transition(.scale(scale: 0.7, anchor: .bottom).combined(with: .opacity))
            } else if let text = model.bubble {
                BubbleView(text: text, actions: model.bubbleActions)
                    .transition(.scale(scale: 0.6, anchor: .bottom).combined(with: .opacity))
            } else if let pinned = store.pinnedCountdownDDL {
                PetPinnedDDLBadge(ddl: pinned) {
                    controller.openPanel(.ddl)
                }
                .transition(.scale(scale: 0.8, anchor: .bottom).combined(with: .opacity))
            }
            pet
                .padding(.bottom, 14)   // 给宠物脚下的火焰与特效留出燃烧空间
        }
        .frame(width: PetController.windowSize.width, height: PetController.windowSize.height)
    }

    private var pet: some View {
        ZStack {
            TimelineView(.animation) { ctx in
                let t = ctx.date.timeIntervalSinceReferenceDate
                petImage
                    .scaleEffect(x: model.facingLeft ? -1 : 1, y: 1)
                    .scaleEffect(x: scaleX(t), y: scaleY(t), anchor: .bottom)
                    .rotationEffect(.degrees(rotation(t)), anchor: .bottom)
                    .offset(y: hop(t))
                    .opacity(model.mood == .sleeping ? 0.85 : 1)
            }
            .offset(y: jumpOffset)

            ForEach(model.particles) { p in
                ParticleView(symbol: p.symbol, dx: p.dx)
            }

            if model.mood == .sleeping {
                SleepZView().offset(x: petSize * 0.35, y: -petSize * 0.4)
            }

            if hovering || model.showMiniToday {
                Button {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                        model.showMiniToday.toggle()
                    }
                } label: {
                    Image(systemName: model.showMiniToday ? "xmark.circle.fill" : "calendar.badge.clock")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(6)
                        .background(Circle().fill(Color.orange.opacity(0.92)).shadow(radius: 3))
                }
                .buttonStyle(.plain)
                .help(L("mini.toggle"))
                .offset(x: petSize * 0.38, y: -petSize * 0.38)
            }
        }
        .frame(width: petSize, height: petSize)
        .background {
            PetVFXBackdrop(petSize: petSize)
        }
        .overlay {
            PetVFXOverlay(petSize: petSize)
        }
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .gesture(
            DragGesture(minimumDistance: 3)
                .onChanged { _ in controller.dragChanged() }
                .onEnded { _ in controller.dragEnded() }
        )
        .onTapGesture(count: 2) { controller.openPanel(.today) }
        .onTapGesture {
            if vfx.hasIdleMushroom { vfx.recordKeystroke() }
            model.pet()
        }
        .contextMenu {
            Button(L("ctx.pet")) { model.pet() }
            Button(L("ctx.quickCapture")) { QuickCaptureController.shared.show() }
            Button(L("mini.toggle")) { withAnimation { model.showMiniToday.toggle() } }
            Button(L("ctx.today")) { controller.openPanel(.today) }
            Button(L("ctx.ddl")) { controller.openPanel(.ddl) }
            Button(L("ctx.aiAssistant")) { controller.openPanel(.aiAssistant) }
            Button(L("ctx.memo")) { controller.openPanel(.memo) }
            Button(L("ctx.openPanel")) { controller.openPanel(.today) }
            Button(L("ctx.changeLook")) { controller.openPanel(.pet) }
            Menu(L("ctx.vfxMenu")) {
                Picker(L("ctx.vfxMenu"), selection: $vfx.theme) {
                    ForEach(TypingVFXTheme.allCases) { item in
                        Text("\(item.badge) \(item.title)").tag(item)
                    }
                }
                .pickerStyle(.inline)
                Divider()
                Button(L("ctx.openVFXWorkshop")) { controller.openPanel(.vfx) }
            }
            Button(L("ctx.screenTime")) { controller.openPanel(.screenTime) }
            Divider()
            Toggle(L("ctx.walk"), isOn: $walkEnabled)
            Button(L("ctx.quiet")) { controller.hideFor(minutes: 30) }
            Button(L("ctx.hide")) { controller.toggleVisible() }
        }
        .onChange(of: model.jumpCount) { _, _ in jump() }
    }

    @ViewBuilder private var petImage: some View {
        Group {
            if let img = model.image {
                Image(nsImage: img)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .shadow(color: .black.opacity(0.25), radius: 4, y: 3)
            } else {
                Text(model.presetEmoji)
                    .font(.system(size: petSize * 0.75))
                    .shadow(color: .black.opacity(0.2), radius: 3, y: 3)
            }
        }
        .id(model.imageRevision)
    }

    // MARK: 程序化动画
    private func scaleY(_ t: Double) -> CGFloat {
        switch model.mood {
        case .sleeping: return 0.94 + 0.03 * sin(t * 1.2)
        case .happy: return 1 + 0.06 * sin(t * 12)
        default: return 1 + 0.025 * sin(t * 2.4)
        }
    }

    private func scaleX(_ t: Double) -> CGFloat {
        switch model.mood {
        case .sleeping: return 1.04
        case .happy: return 1 - 0.04 * sin(t * 12)
        default: return 1 - 0.012 * sin(t * 2.4)
        }
    }

    private func rotation(_ t: Double) -> Double {
        switch model.mood {
        case .alert: return 7 * sin(t * 18)
        case .walking: return 4 * sin(t * 9)
        default: return 0
        }
    }

    private func hop(_ t: Double) -> CGFloat {
        model.mood == .walking ? -abs(sin(t * 9)) * 8 : 0
    }

    private func jump() {
        withAnimation(.easeOut(duration: 0.15)) { jumpOffset = -28 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.45)) { jumpOffset = 0 }
        }
    }
}

struct BubbleView: View {
    let text: String
    let actions: [BubbleAction]

    var body: some View {
        VStack(spacing: 8) {
            Text(text)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.black.opacity(0.85))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if !actions.isEmpty {
                HStack(spacing: 6) {
                    ForEach(actions) { a in
                        Button(action: a.action) {
                            Text(a.title)
                                .font(.system(size: 11, weight: .semibold))
                                .padding(.horizontal, 10).padding(.vertical, 4)
                                .background(Capsule().fill(Color.orange.opacity(0.85)))
                                .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .frame(maxWidth: 250)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.white)
                .shadow(color: .black.opacity(0.18), radius: 6, y: 2)
        )
        .overlay(alignment: .bottom) {
            Triangle().fill(Color.white).frame(width: 14, height: 8).offset(y: 7)
        }
        .padding(.bottom, 4)
    }
}

struct Triangle: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.midX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

struct ParticleView: View {
    let symbol: String
    let dx: CGFloat
    @LocalState private var go = false

    var body: some View {
        Text(symbol)
            .font(.system(size: 20))
            .offset(x: go ? dx : dx * 0.3, y: go ? -110 : -30)
            .opacity(go ? 0 : 1)
            .scaleEffect(go ? 1.3 : 0.6)
            .onAppear { withAnimation(.easeOut(duration: 1.3)) { go = true } }
    }
}

struct SleepZView: View {
    var body: some View {
        TimelineView(.animation) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            Text("💤")
                .font(.system(size: 24))
                .offset(y: -6 * sin(t * 1.5))
                .opacity(0.6 + 0.4 * sin(t * 1.5))
        }
    }
}

/// 钉在桌面宠物头顶的实时 DDL 倒计时胶囊
struct PetPinnedDDLBadge: View {
    let ddl: ProjectDDL
    let openDDL: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1.0)) { ctx in
            let cd = ProjectDDL.formatCountdown(to: ddl.dueDate, now: ctx.date, compact: true)
            let accent: Color = cd.isOverdue ? .red : ddl.color
            Button(action: openDDL) {
                HStack(spacing: 5) {
                    Image(systemName: cd.isOverdue ? "exclamationmark.triangle.fill" : "hourglass")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(accent)
                    Text(ddl.title.isEmpty ? L("ddl.untitled") : ddl.title)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.black.opacity(0.85))
                        .lineLimit(1)
                    Text(cd.text)
                        .font(.system(size: 11, weight: .bold).monospacedDigit())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(accent.opacity(0.16)))
                        .foregroundStyle(accent)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .frame(maxWidth: 250)
                .background(
                    Capsule()
                        .fill(Color.white.opacity(0.95))
                        .shadow(color: .black.opacity(0.18), radius: 5, y: 2)
                )
            }
            .buttonStyle(.plain)
        }
        .padding(.bottom, 2)
    }
}

/// 宠物头顶的迷你今日浮窗：显示当前日程、下一件事、最近 DDL 倒计时与今日待办，支持直接勾选
struct MiniTodayCard: View {
    let openFull: () -> Void
    var openDDL: () -> Void = {}
    let close: () -> Void
    @ObservedObject var store = PlannerStore.shared

    var body: some View {
        let pending = store.todayPending
        let done = store.todayDone
        let total = pending.count + done.count
        let cn = store.currentAndNext
        let nearDDL = store.pinnedCountdownDDL ?? store.nearestActiveDDL

        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label(L("tab.today"), systemImage: "sun.max.fill")
                    .font(.caption.bold()).foregroundStyle(.orange)
                Spacer()
                Text("\(done.count)/\(total)").font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                Button(action: close) { Image(systemName: "xmark").font(.caption2) }.buttonStyle(.plain)
            }

            if let cur = cn.current {
                miniRow(cur, tag: L("mini.now"))
            }
            if let nxt = cn.next {
                miniRow(nxt, tag: nxt.startMinute.map(Day.formatTime) ?? "")
            }

            let extras = pending.filter { $0.id != cn.current?.id && $0.id != cn.next?.id }.prefix(2)
            ForEach(Array(extras)) { t in
                miniRow(t, tag: t.startMinute.map(Day.formatTime) ?? "")
            }

            if pending.isEmpty {
                Text(total == 0 ? L("mini.empty") : L("mini.allDone"))
                    .font(.caption).foregroundStyle(.secondary).padding(.vertical, 4)
            }

            if let d = nearDDL {
                Divider()
                Button(action: openDDL) {
                    TimelineView(.periodic(from: .now, by: 1.0)) { ctx in
                        let cd = ProjectDDL.formatCountdown(to: d.dueDate, now: ctx.date, compact: true)
                        let c: Color = cd.isOverdue ? .red : d.color
                        HStack(spacing: 5) {
                            Image(systemName: "hourglass")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(c)
                            Text(d.title.isEmpty ? L("ddl.untitled") : d.title)
                                .font(.caption.weight(.medium))
                                .lineLimit(1)
                            Spacer(minLength: 4)
                            Text(cd.text)
                                .font(.system(size: 10, weight: .bold).monospacedDigit())
                                .padding(.horizontal, 5).padding(.vertical, 1)
                                .background(Capsule().fill(c.opacity(0.16)))
                                .foregroundStyle(c)
                        }
                    }
                }
                .buttonStyle(.plain)
            }

            Divider()
            Button(action: openFull) {
                HStack {
                    Text(L("mini.openFull")).font(.caption.weight(.medium))
                    Spacer()
                    Image(systemName: "arrow.up.right").font(.caption2)
                }
                .foregroundStyle(.orange)
            }
            .buttonStyle(.plain)
        }
        .padding(11)
        .frame(width: 245)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.white)
                .shadow(color: .black.opacity(0.2), radius: 8, y: 3)
        )
        .foregroundStyle(.black.opacity(0.85))
    }

    private func miniRow(_ task: TaskItem, tag: String) -> some View {
        let c = store.color(for: task)
        return HStack(spacing: 6) {
            Button { withAnimation { store.toggle(task.id) } } label: {
                Image(systemName: "circle").font(.caption).foregroundStyle(c)
            }
            .buttonStyle(.plain)
            if !tag.isEmpty {
                Text(tag).font(.system(size: 10, weight: .semibold).monospacedDigit())
                    .padding(.horizontal, 4).padding(.vertical, 1)
                    .background(Capsule().fill(c.opacity(0.16)))
                    .foregroundStyle(c)
            }
            Text(task.title).font(.caption).lineLimit(1)
            Spacer(minLength: 0)
        }
    }
}
