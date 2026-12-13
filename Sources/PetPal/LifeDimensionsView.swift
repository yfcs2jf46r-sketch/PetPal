import AppKit
import SwiftUI
import UniformTypeIdentifiers

// MARK: - 人生看重维度看板（支持直接拖拽维度卡片排序 + 拖拽目标归入维度 + 多维均衡雷达图）

struct LifeDimensionsBoardCard: View {
    @ObservedObject var store = PlannerStore.shared
    let onSelectGoal: (UUID, Bool) -> Void
    let onCreateGoalInDimension: (String) -> Void

    @AppStorage("lifeDimBoardCollapsed") private var collapsed = false
    @LocalState private var hideEmpty = false
    @LocalState private var showManager = false
    @LocalState private var draggingDimensionID: String? = nil
    @LocalState private var hoveredGoalDropDimID: String? = nil
    @LocalState private var unassignedDropTargeted = false

    var body: some View {
        let dims = store.data.dimensions
        let visibleDims = hideEmpty
            ? dims.filter { !store.goals(in: $0.id).isEmpty }
            : dims
        let unassignedGoals = store.data.goals.filter { g in
            g.dimensionID == nil || !dims.contains(where: { $0.id == g.dimensionID })
        }
        let activeDimCount = dims.filter { !store.goals(in: $0.id).isEmpty }.count

        VStack(alignment: .leading, spacing: 14) {
            // 顶部标题栏
            HStack(spacing: 10) {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { collapsed.toggle() }
                } label: {
                    Image(systemName: collapsed ? "chevron.right" : "chevron.down")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(Color.secondary.opacity(0.12)))
                }
                .buttonStyle(.plain)

                Label(L("dim.boardTitle"), systemImage: "safari.fill")
                    .font(.subheadline.weight(.semibold))

                Text(L("dim.boardSub", activeDimCount, dims.count))
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if !collapsed {
                    Text("· \(L("dim.dragHint"))")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }

                Spacer()

                if !collapsed {
                    Toggle(L("dim.hideEmpty"), isOn: $hideEmpty)
                        .toggleStyle(.checkbox)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Button {
                    showManager = true
                } label: {
                    Label(L("dim.manageBtn"), systemImage: "slider.horizontal.3")
                }
                .controlSize(.small)
                .buttonStyle(.bordered)
            }

            if !collapsed {
                if dims.isEmpty {
                    HStack {
                        Text(L("dim.emptyAll")).font(.callout).foregroundStyle(.secondary)
                        Button(L("dim.restoreDefaults")) {
                            store.resetDefaultDimensions()
                        }
                        .controlSize(.small)
                    }
                    .padding(.vertical, 8)
                } else {
                    HStack(alignment: .top, spacing: 18) {
                        // 左侧：多维均衡雷达图（至少 3 个维度时展示）
                        if dims.count >= 3 {
                            LifeBalanceRadarChart(dimensions: dims)
                                .frame(width: 236, height: 226)
                        }

                        // 右侧：各维度进度小看板（支持直接拖拽卡片排序、支持拖入长期目标归类）
                        if visibleDims.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(L("dim.noActiveDims"))
                                    .font(.callout)
                                    .foregroundStyle(.secondary)
                                Button(L("dim.showAllDims")) { hideEmpty = false }
                                    .controlSize(.small)
                            }
                            .frame(maxWidth: .infinity, minHeight: 120, alignment: .center)
                        } else {
                            LazyVGrid(
                                columns: [GridItem(.adaptive(minimum: 205, maximum: 320), spacing: 10)],
                                spacing: 10
                            ) {
                                ForEach(visibleDims) { dim in
                                    DimensionBoardItemCard(
                                        dimension: dim,
                                        isDraggingSelf: draggingDimensionID == dim.id,
                                        isGoalDropHighlighted: hoveredGoalDropDimID == dim.id,
                                        onStartDragDimension: { draggingDimensionID = dim.id },
                                        onSelectGoal: onSelectGoal,
                                        onAddGoal: { onCreateGoalInDimension(dim.id) }
                                    )
                                    .onDrop(
                                        of: [.plainText, .text],
                                        delegate: DimensionCardDropDelegate(
                                            targetDimensionID: dim.id,
                                            store: store,
                                            draggingDimensionID: $draggingDimensionID,
                                            hoveredGoalDropDimID: $hoveredGoalDropDimID
                                        )
                                    )
                                }
                            }
                        }
                    }
                }

                // 未归入维度的现有目标快捷归类条（可点击选维度，也可直接拖拽胶囊到上方任意维度卡片，或把目标拖回此处取消归类）
                if (!unassignedGoals.isEmpty || unassignedDropTargeted) && !dims.isEmpty {
                    Divider()
                    HStack(spacing: 8) {
                        Image(systemName: "tag")
                            .font(.caption)
                            .foregroundStyle(unassignedDropTargeted ? Color.accentColor : .secondary)
                        Text(L("dim.unassignedHint", unassignedGoals.count))
                            .font(.caption)
                            .foregroundStyle(unassignedDropTargeted ? Color.accentColor : .secondary)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(unassignedGoals) { g in
                                    Menu {
                                        ForEach(dims) { d in
                                            Button("\(d.icon) \(d.displayName)") {
                                                store.modifyGoal(g.id) { $0.dimensionID = d.id }
                                            }
                                        }
                                    } label: {
                                        HStack(spacing: 4) {
                                            Circle().fill(g.color).frame(width: 7, height: 7)
                                            Text(g.title.isEmpty ? L("goal.untitled") : g.title)
                                                .font(.caption)
                                                .lineLimit(1)
                                            Image(systemName: "chevron.up.chevron.down")
                                                .font(.system(size: 9))
                                                .foregroundStyle(.secondary)
                                        }
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(Capsule().fill(Color.secondary.opacity(0.12)))
                                    }
                                    .menuStyle(.borderlessButton)
                                    .menuIndicator(.hidden)
                                    .fixedSize()
                                    .onDrag {
                                        draggingDimensionID = nil
                                        return NSItemProvider(object: "goal:\(g.id.uuidString)" as NSString)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.vertical, 3)
                    .padding(.horizontal, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(unassignedDropTargeted ? Color.accentColor.opacity(0.1) : Color.clear)
                    )
                    .onDrop(
                        of: [.plainText, .text],
                        delegate: UnassignedGoalDropDelegate(
                            store: store,
                            draggingDimensionID: $draggingDimensionID,
                            isTargeted: $unassignedDropTargeted
                        )
                    )
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(nsColor: .controlBackgroundColor).opacity(0.65)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.secondary.opacity(0.18), lineWidth: 1))
        .sheet(isPresented: $showManager) {
            DimensionManagerSheet(dismiss: { showManager = false })
        }
    }
}

// MARK: - 拖拽代理（维度卡片实时换位 + 目标拖入归类）

private struct DimensionCardDropDelegate: DropDelegate {
    let targetDimensionID: String
    let store: PlannerStore
    @Binding var draggingDimensionID: String?
    @Binding var hoveredGoalDropDimID: String?

    func dropEntered(info: DropInfo) {
        if let fromID = draggingDimensionID {
            guard fromID != targetDimensionID else { return }
            withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                store.reorderDimension(fromID: fromID, toID: targetDimensionID)
            }
        } else {
            hoveredGoalDropDimID = targetDimensionID
        }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func dropExited(info: DropInfo) {
        if hoveredGoalDropDimID == targetDimensionID {
            hoveredGoalDropDimID = nil
        }
    }

    func performDrop(info: DropInfo) -> Bool {
        hoveredGoalDropDimID = nil
        if draggingDimensionID != nil {
            draggingDimensionID = nil
            return true
        }
        let providers = info.itemProviders(for: [.plainText, .text])
        guard let first = providers.first else { return false }
        first.loadObject(ofClass: NSString.self) { obj, _ in
            guard let raw = obj as? String else { return }
            DispatchQueue.main.async {
                if raw.hasPrefix("dim:") {
                    let fromID = String(raw.dropFirst(4))
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                        store.reorderDimension(fromID: fromID, toID: targetDimensionID)
                    }
                } else if raw.hasPrefix("goal:"), let gid = UUID(uuidString: String(raw.dropFirst(5))) {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        store.modifyGoal(gid) { $0.dimensionID = targetDimensionID }
                    }
                } else if let gid = UUID(uuidString: raw) {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        store.modifyGoal(gid) { $0.dimensionID = targetDimensionID }
                    }
                }
            }
        }
        return true
    }
}

private struct UnassignedGoalDropDelegate: DropDelegate {
    let store: PlannerStore
    @Binding var draggingDimensionID: String?
    @Binding var isTargeted: Bool

    func dropEntered(info: DropInfo) {
        if draggingDimensionID == nil { isTargeted = true }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func dropExited(info: DropInfo) {
        isTargeted = false
    }

    func performDrop(info: DropInfo) -> Bool {
        isTargeted = false
        guard draggingDimensionID == nil else {
            draggingDimensionID = nil
            return false
        }
        guard let first = info.itemProviders(for: [.plainText, .text]).first else { return false }
        first.loadObject(ofClass: NSString.self) { obj, _ in
            guard let raw = obj as? String else { return }
            let uuidStr = raw.hasPrefix("goal:") ? String(raw.dropFirst(5)) : raw
            if let gid = UUID(uuidString: uuidStr) {
                DispatchQueue.main.async {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        store.modifyGoal(gid) { $0.dimensionID = nil }
                    }
                }
            }
        }
        return true
    }
}

// MARK: - 单个维度卡片（按住标题栏可拖拽调整维度顺序，内部目标也可跨卡片拖拽）

private struct DimensionBoardItemCard: View {
    let dimension: LifeDimension
    let isDraggingSelf: Bool
    let isGoalDropHighlighted: Bool
    let onStartDragDimension: () -> Void
    let onSelectGoal: (UUID, Bool) -> Void
    let onAddGoal: () -> Void
    @ObservedObject var store = PlannerStore.shared

    var body: some View {
        let st = store.dimensionStats(dimension.id)
        let pct = Int((st.progress * 100).rounded())

        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                // 标题拖拽区（按住此处可直接拖动维度卡片换位）
                HStack(spacing: 5) {
                    Image(systemName: "line.3.horizontal")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.tertiary)
                    Text(dimension.icon).font(.system(size: 15))
                    Text(dimension.displayName)
                        .font(.callout.weight(.semibold))
                        .lineLimit(1)
                }
                .contentShape(Rectangle())
                .help(L("dim.dragCardTip"))
                .onDrag {
                    onStartDragDimension()
                    return NSItemProvider(object: "dim:\(dimension.id)" as NSString)
                }

                Spacer(minLength: 2)

                if !st.goals.isEmpty {
                    Text("\(pct)%")
                        .font(.caption.bold().monospacedDigit())
                        .foregroundStyle(dimension.color)
                }
                Button(action: onAddGoal) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(dimension.color.opacity(0.85))
                }
                .buttonStyle(.plain)
                .help(L("dim.addGoalInDim", dimension.displayName))
            }

            ProgressView(value: st.progress)
                .tint(dimension.color)

            if st.goals.isEmpty {
                Text(L("dim.noGoalYet"))
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .padding(.vertical, 2)
            } else {
                Text(L("dim.cardStats", st.goals.count, st.checkedDays, st.totalDays))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)

                VStack(alignment: .leading, spacing: 4) {
                    ForEach(st.goals.prefix(4)) { g in
                        let gst = store.checkInStats(for: g)
                        Button {
                            onSelectGoal(g.id, g.completed)
                        } label: {
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(g.completed ? Color.green : g.color)
                                    .frame(width: 6, height: 6)
                                Text(g.title.isEmpty ? L("goal.untitled") : g.title)
                                    .font(.caption)
                                    .foregroundStyle(.primary)
                                    .strikethrough(g.completed)
                                    .lineLimit(1)
                                Spacer(minLength: 2)
                                Text("\(gst.checkedDays)/\(gst.totalDays)")
                                    .font(.system(size: 10).monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(RoundedRectangle(cornerRadius: 5).fill(dimension.color.opacity(0.07)))
                        }
                        .buttonStyle(.plain)
                        .onDrag {
                            NSItemProvider(object: "goal:\(g.id.uuidString)" as NSString)
                        }
                    }
                    if st.goals.count > 4 {
                        Text(L("dim.moreGoals", st.goals.count - 4))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(dimension.color.opacity(isGoalDropHighlighted ? 0.16 : 0.055))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(
                    isGoalDropHighlighted ? Color.accentColor : dimension.color.opacity(isDraggingSelf ? 0.65 : 0.22),
                    lineWidth: isGoalDropHighlighted ? 2 : 1
                )
        )
        .opacity(isDraggingSelf ? 0.55 : 1.0)
    }
}

// MARK: - 人生平衡轮雷达图（Canvas 绘制）

struct LifeBalanceRadarChart: View {
    let dimensions: [LifeDimension]
    @ObservedObject var store = PlannerStore.shared

    var body: some View {
        let items = Array(dimensions.prefix(12))
        let count = items.count
        let values: [(dim: LifeDimension, ratio: Double, hasGoals: Bool)] = items.map { d in
            let st = store.dimensionStats(d.id)
            let hasG = !st.goals.isEmpty
            let r = hasG ? max(0.08, min(1.0, st.progress)) : 0.0
            return (d, r, hasG)
        }

        VStack(spacing: 4) {
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                let center = CGPoint(x: w / 2, y: h / 2)
                let radius = min(w, h) * 0.33

                ZStack {
                    Canvas { ctx, _ in
                        guard count >= 3 else { return }
                        for step in 1...4 {
                            let r = radius * CGFloat(step) / 4.0
                            var ring = Path()
                            for i in 0..<count {
                                let pt = vertex(center: center, radius: r, index: i, total: count)
                                if i == 0 { ring.move(to: pt) } else { ring.addLine(to: pt) }
                            }
                            ring.closeSubpath()
                            ctx.stroke(ring, with: .color(.secondary.opacity(step == 4 ? 0.28 : 0.14)), lineWidth: 1)
                        }

                        for i in 0..<count {
                            var spoke = Path()
                            spoke.move(to: center)
                            spoke.addLine(to: vertex(center: center, radius: radius, index: i, total: count))
                            ctx.stroke(spoke, with: .color(.secondary.opacity(0.16)), lineWidth: 1)
                        }

                        var poly = Path()
                        for i in 0..<count {
                            let valR = radius * CGFloat(values[i].ratio)
                            let pt = vertex(center: center, radius: valR, index: i, total: count)
                            if i == 0 { poly.move(to: pt) } else { poly.addLine(to: pt) }
                        }
                        poly.closeSubpath()
                        ctx.fill(poly, with: .color(Color.accentColor.opacity(0.22)))
                        ctx.stroke(poly, with: .color(Color.accentColor.opacity(0.85)), lineWidth: 1.8)

                        for i in 0..<count {
                            let valR = radius * CGFloat(values[i].ratio)
                            let pt = vertex(center: center, radius: valR, index: i, total: count)
                            let dotRect = CGRect(x: pt.x - 3.2, y: pt.y - 3.2, width: 6.4, height: 6.4)
                            ctx.fill(Path(ellipseIn: dotRect),
                                     with: .color(values[i].hasGoals ? values[i].dim.color : Color.secondary.opacity(0.35)))
                        }
                    }

                    ForEach(0..<count, id: \.self) { i in
                        let item = values[i]
                        let labelPt = vertex(center: center, radius: radius + 25, index: i, total: count)
                        VStack(spacing: 0) {
                            Text(item.dim.icon).font(.system(size: 13))
                            Text(shortLabel(item.dim.displayName))
                                .font(.system(size: 10, weight: item.hasGoals ? .semibold : .regular))
                                .foregroundStyle(item.hasGoals ? .primary : .secondary)
                                .lineLimit(1)
                        }
                        .position(labelPt)
                    }
                }
            }
            Text(L("dim.radarCaption"))
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .padding(6)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.04)))
    }

    private func vertex(center: CGPoint, radius: CGFloat, index: Int, total: Int) -> CGPoint {
        let angle = -Double.pi / 2.0 + (2.0 * Double.pi * Double(index) / Double(total))
        return CGPoint(
            x: center.x + radius * CGFloat(cos(angle)),
            y: center.y + radius * CGFloat(sin(angle))
        )
    }

    private func shortLabel(_ s: String) -> String {
        if s.count <= 5 { return s }
        return String(s.prefix(4)) + "…"
    }
}

// MARK: - 目标卡片与列表上的维度选择胶囊

struct GoalDimensionPickerPill: View {
    let goalID: UUID
    let currentDimensionID: String?
    @ObservedObject var store = PlannerStore.shared
    @LocalState private var showManager = false

    var body: some View {
        let current = store.dimension(for: currentDimensionID)
        Menu {
            Button(L("dim.none")) {
                store.modifyGoal(goalID) { $0.dimensionID = nil }
            }
            Divider()
            ForEach(store.data.dimensions) { d in
                Button("\(d.icon) \(d.displayName)") {
                    store.modifyGoal(goalID) { $0.dimensionID = d.id }
                }
            }
            Divider()
            Button(L("dim.manageMenu")) {
                showManager = true
            }
        } label: {
            if let current {
                HStack(spacing: 4) {
                    Text(current.icon).font(.system(size: 11))
                    Text(current.displayName)
                        .font(.caption.weight(.medium))
                        .lineLimit(1)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(current.color.opacity(0.15)))
                .foregroundStyle(current.color)
            } else {
                HStack(spacing: 3) {
                    Image(systemName: "tag")
                        .font(.system(size: 10))
                    Text(L("dim.assignLabel"))
                        .font(.caption)
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Capsule().fill(Color.secondary.opacity(0.1)))
                .foregroundStyle(.secondary)
            }
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .sheet(isPresented: $showManager) {
            DimensionManagerSheet(dismiss: { showManager = false })
        }
    }
}

// MARK: - 自定义维度自由增删改与拖拽排序面板

struct DimensionManagerSheet: View {
    let dismiss: () -> Void
    @ObservedObject var store = PlannerStore.shared

    @LocalState private var newIcon = "🎯"
    @LocalState private var newName = ""
    @LocalState private var newColorIndex = 0
    @LocalState private var showNewIconPicker = false
    @LocalState private var draggingID: String? = nil
    @LocalState private var dummyGoalHover: String? = nil

    var body: some View {
        let existingIDs = Set(store.data.dimensions.map(\.id))
        let missingPresets = LifeDimension.defaults.filter { !existingIDs.contains($0.id) }

        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label(L("dim.managerTitle"), systemImage: "slider.horizontal.3")
                    .font(.title3.bold())
                Spacer()
                Button(L("common.save")) { dismiss() }
                    .buttonStyle(.borderedProminent)
            }

            Text(L("dim.managerDesc"))
                .font(.caption)
                .foregroundStyle(.secondary)

            // 1. 新增自定义维度
            HStack(spacing: 8) {
                Button {
                    showNewIconPicker.toggle()
                } label: {
                    Text(newIcon)
                        .font(.system(size: 18))
                        .frame(width: 34, height: 30)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Color.secondary.opacity(0.12)))
                }
                .buttonStyle(.plain)
                .popover(isPresented: $showNewIconPicker) {
                    DimensionEmojiPicker(selected: $newIcon, dismiss: { showNewIconPicker = false })
                }

                TextField(L("dim.newPlaceholder"), text: $newName)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { createNew() }

                HStack(spacing: 4) {
                    ForEach(LifeDimension.palette.indices, id: \.self) { idx in
                        Button {
                            newColorIndex = idx
                        } label: {
                            Circle()
                                .fill(LifeDimension.palette[idx])
                                .frame(width: 14, height: 14)
                                .overlay(
                                    Circle().stroke(Color.primary, lineWidth: newColorIndex == idx ? 2 : 0)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

                Button {
                    createNew()
                } label: {
                    Label(L("dim.addBtn"), systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
                .disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.06)))

            // 2. 当前维度列表（支持按住左侧 ≡ 直接拖拽上下排序、改名、换图标、换颜色、删除）
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(Array(store.data.dimensions.enumerated()), id: \.element.id) { idx, dim in
                        DimensionEditRow(
                            dimension: dim,
                            isDragging: draggingID == dim.id,
                            isFirst: idx == 0,
                            isLast: idx == store.data.dimensions.count - 1,
                            onStartDrag: { draggingID = dim.id },
                            onMoveUp: { store.moveDimension(from: idx, offset: -1) },
                            onMoveDown: { store.moveDimension(from: idx, offset: 1) },
                            onDelete: { store.deleteDimension(dim.id) }
                        )
                        .onDrop(
                            of: [.plainText, .text],
                            delegate: DimensionCardDropDelegate(
                                targetDimensionID: dim.id,
                                store: store,
                                draggingDimensionID: $draggingID,
                                hoveredGoalDropDimID: $dummyGoalHover
                            )
                        )
                    }
                }
                .padding(.vertical, 2)
            }
            .frame(minHeight: 220, maxHeight: 320)

            // 3. 待选精选维度（如果删掉了某些默认维度，可在此一键点选加回）
            if !missingPresets.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L("dim.presetsPool"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(missingPresets) { preset in
                                Button {
                                    withAnimation { store.restoreBuiltInDimension(preset) }
                                } label: {
                                    HStack(spacing: 4) {
                                        Image(systemName: "plus.circle.fill")
                                            .font(.caption)
                                            .foregroundStyle(preset.color)
                                        Text("\(preset.icon) \(preset.displayName)")
                                            .font(.caption)
                                    }
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(Capsule().fill(preset.color.opacity(0.12)))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }

            HStack {
                Button(L("dim.restoreDefaults")) {
                    withAnimation { store.resetDefaultDimensions() }
                }
                .controlSize(.small)
                Spacer()
            }
        }
        .padding(20)
        .frame(width: 580)
    }

    private func createNew() {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        store.addDimension(name: trimmed, icon: newIcon, colorIndex: newColorIndex)
        newName = ""
        newColorIndex = (newColorIndex + 1) % LifeDimension.palette.count
    }
}

private struct DimensionEditRow: View {
    let dimension: LifeDimension
    let isDragging: Bool
    let isFirst: Bool
    let isLast: Bool
    let onStartDrag: () -> Void
    let onMoveUp: () -> Void
    let onMoveDown: () -> Void
    let onDelete: () -> Void
    @ObservedObject var store = PlannerStore.shared
    @LocalState private var showEmojiPicker = false

    var body: some View {
        let goalCount = store.goals(in: dimension.id).count
        let nameBinding = Binding<String>(
            get: { dimension.displayName },
            set: { val in
                store.modifyDimension(dimension.id) { $0.customName = val }
            }
        )

        HStack(spacing: 8) {
            // 左侧拖拽把手（按住直接上下拖动排序，不干扰右侧输入框文字选择）
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 22, height: 28)
                .contentShape(Rectangle())
                .help(L("dim.dragRowTip"))
                .onHover { inside in
                    if inside { NSCursor.openHand.push() } else { NSCursor.pop() }
                }
                .onDrag {
                    onStartDrag()
                    return NSItemProvider(object: "dim:\(dimension.id)" as NSString)
                }

            Button {
                showEmojiPicker.toggle()
            } label: {
                Text(dimension.icon)
                    .font(.system(size: 17))
                    .frame(width: 30, height: 28)
                    .background(RoundedRectangle(cornerRadius: 6).fill(dimension.color.opacity(0.15)))
            }
            .buttonStyle(.plain)
            .popover(isPresented: $showEmojiPicker) {
                DimensionEmojiPicker(
                    selected: Binding(
                        get: { dimension.icon },
                        set: { ic in store.modifyDimension(dimension.id) { $0.icon = ic } }
                    ),
                    dismiss: { showEmojiPicker = false }
                )
            }

            TextField("", text: nameBinding)
                .textFieldStyle(.roundedBorder)

            Menu {
                ForEach(LifeDimension.palette.indices, id: \.self) { idx in
                    Button {
                        store.modifyDimension(dimension.id) { $0.colorIndex = idx }
                    } label: {
                        Text("●").foregroundStyle(LifeDimension.palette[idx])
                    }
                }
            } label: {
                Circle().fill(dimension.color).frame(width: 15, height: 15)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()

            Text(L("dim.goalCountBadge", goalCount))
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 56, alignment: .trailing)

            Button(action: onMoveUp) {
                Image(systemName: "arrow.up").font(.caption)
            }
            .buttonStyle(.borderless)
            .disabled(isFirst)

            Button(action: onMoveDown) {
                Image(systemName: "arrow.down").font(.caption)
            }
            .buttonStyle(.borderless)
            .disabled(isLast)

            Button(role: .destructive, action: onDelete) {
                Image(systemName: "trash").font(.caption).foregroundStyle(.red.opacity(0.8))
            }
            .buttonStyle(.borderless)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(isDragging ? Color.accentColor : Color.clear, lineWidth: 1.5)
        )
        .opacity(isDragging ? 0.55 : 1.0)
    }
}

private struct DimensionEmojiPicker: View {
    @Binding var selected: String
    let dismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(L("dim.pickIcon")).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Spacer()
                TextField("Emoji", text: $selected)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 56)
                    .multilineTextAlignment(.center)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(32), spacing: 6), count: 8), spacing: 6) {
                ForEach(LifeDimension.iconOptions, id: \.self) { ic in
                    Button {
                        selected = ic
                        dismiss()
                    } label: {
                        Text(ic)
                            .font(.system(size: 18))
                            .frame(width: 32, height: 32)
                            .background(RoundedRectangle(cornerRadius: 6)
                                .fill(selected == ic ? Color.accentColor.opacity(0.2) : Color.secondary.opacity(0.08)))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(12)
        .frame(width: 316)
    }
}
