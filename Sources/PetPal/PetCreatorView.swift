import SwiftUI
import AppKit
import UniformTypeIdentifiers

enum CreatorMode: String, CaseIterable, Identifiable {
    case upload, ai
    var id: String { rawValue }
}

struct PetCreatorView: View {
    @ObservedObject var pet = PetModel.shared
    @StateObject private var editor = CutoutEditor()
    @LocalState private var mode: CreatorMode = .upload
    @LocalState private var original: CGImage? = nil
    @LocalState private var processing = false
    @LocalState private var errorText: String? = nil
    @LocalState private var infoText: String? = nil
    @LocalState private var appliedSuccess = false
    @LocalState private var dropTargeted = false

    // 原图区域框选 & 点选主体
    @LocalState private var selectedRegion: CGRect? = nil     // 归一化 0...1（左上为原点）
    @LocalState private var clickedPoint: CGPoint? = nil      // 归一化 0...1

    // 右侧精细化抠图工作台状态
    @LocalState private var activeTool: CutoutTool = .erase
    @LocalState private var brushSize: Double = 16
    @LocalState private var softBrush: Bool = true
    @LocalState private var wandTolerance: Double = 24
    @LocalState private var wandContiguous: Bool = true
    @LocalState private var showGhostOriginal: Bool = false
    @LocalState private var zoomScale: CGFloat = 1.0
    @LocalState private var panOffset: CGSize = .zero

    // AI 生成
    @LocalState private var prompt = ""
    @LocalState private var style: PetArtStyle = .cartoon
    @LocalState private var styleCategory: PetArtStyleCategory = .all
    @LocalState private var customStylePrompt = ""
    @LocalState private var generating = false
    @LocalState private var history: [CGImage] = []
    @AppStorage(AIImageGenerator.providerKey) var providerRaw = AIProvider.zhipu.rawValue
    @AppStorage(Settings.petSize) var petSize: Double = 150

    private var provider: AIProvider { AIProvider(rawValue: providerRaw) ?? .zhipu }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(L("tab.pet")).font(.title2.bold())

                // 顶部：当前桌面宠物预览 + 大小调节 + 12 款内置萌宠一键切换
                currentPetSection

                Divider()

                // 自定义专属宠物（上传照片 / 粘贴图片 / AI 文生图）
                HStack {
                    Text(L("creator.customSection")).font(.headline)
                    Spacer()
                    Picker("", selection: $mode) {
                        Label(L("creator.mode.upload"), systemImage: "photo").tag(CreatorMode.upload)
                        Label(L("creator.mode.ai"), systemImage: "sparkles").tag(CreatorMode.ai)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 260)
                }

                if mode == .upload { uploadInput } else { aiInput }

                if editor.image != nil || original != nil {
                    cutoutStudioToolbar
                }

                if let infoText {
                    Label(infoText, systemImage: "info.circle")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                if let errorText {
                    Label(errorText, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                        .textSelection(.enabled)
                }

                // 左右双画布：左侧「原图框选/点选主体」，右侧「精细化抠图工作台」
                HStack(alignment: .top, spacing: 18) {
                    // 左侧：原图 + 拖拽框选区域 + 点击指定主体
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(mode == .upload ? L("creator.original") : L("ai.source"))
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            if original != nil {
                                Text(L("cutout.origHint"))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        ZStack {
                            Color(nsColor: .controlBackgroundColor)
                            if generating {
                                ProgressView(L("ai.generating"))
                            } else if let original {
                                OriginalRegionCanvas(
                                    image: original,
                                    selectedRegion: $selectedRegion,
                                    clickedPoint: $clickedPoint,
                                    onClickSubject: { pt in
                                        runCutout(region: nil, targetPoint: pt, fallbackToOriginal: false)
                                    }
                                )
                                .padding(8)
                            } else if mode == .upload {
                                VStack(spacing: 8) {
                                    Image(systemName: "photo.badge.plus").font(.system(size: 36))
                                    Text(L("creator.dropHint")).font(.callout)
                                }.foregroundStyle(.secondary)
                            } else {
                                VStack(spacing: 8) {
                                    Image(systemName: "sparkles").font(.system(size: 36))
                                    Text(L("ai.sourcePlaceholder")).font(.callout)
                                }.foregroundStyle(.secondary)
                            }
                        }
                        .frame(minWidth: 260, maxWidth: .infinity, minHeight: 330, maxHeight: 330)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12)
                            .stroke(dropTargeted ? Color.accentColor : Color.secondary.opacity(0.18),
                                    lineWidth: dropTargeted ? 3 : 1))
                        .onDrop(of: [.fileURL, .image], isTargeted: $dropTargeted) { providers in
                            handleDrop(providers)
                        }

                        // 原图框选区域操作条
                        if original != nil {
                            HStack(spacing: 8) {
                                if let reg = selectedRegion {
                                    Button {
                                        runCutout(region: reg, targetPoint: nil, fallbackToOriginal: true)
                                    } label: {
                                        Label(L("cutout.smartRegionBtn"), systemImage: "sparkles.rectangle.stack")
                                    }
                                    .controlSize(.small)
                                    .buttonStyle(.borderedProminent)
                                    .disabled(processing)

                                    Button {
                                        cropToSelectedRegionOnly(reg)
                                    } label: {
                                        Label(L("cutout.cropRegionBtn"), systemImage: "crop")
                                    }
                                    .controlSize(.small)
                                    .buttonStyle(.bordered)
                                    .disabled(processing)

                                    Button(L("cutout.clearRegion")) {
                                        selectedRegion = nil
                                    }
                                    .controlSize(.small)
                                    .buttonStyle(.borderless)
                                } else {
                                    Label(L("cutout.dragBoxTip"), systemImage: "rectangle.dashed")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                            }
                        }
                    }

                    // 右侧：精细化抠图画布（橡皮擦 / 恢复画笔 / 魔棒去色 / 自由套索 / 缩放平移）
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(L("creator.result"))
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            if editor.image != nil {
                                HStack(spacing: 4) {
                                    Button {
                                        zoomScale = max(1.0, zoomScale - 0.5)
                                        if zoomScale == 1.0 { panOffset = .zero }
                                    } label: {
                                        Image(systemName: "minus.magnifyingglass")
                                    }
                                    .buttonStyle(.borderless)
                                    .disabled(zoomScale <= 1.01)

                                    Button("\(Int((zoomScale * 100).rounded()))%") {
                                        withAnimation(.easeOut(duration: 0.15)) {
                                            zoomScale = 1.0
                                            panOffset = .zero
                                        }
                                    }
                                    .buttonStyle(.borderless)
                                    .font(.caption.monospacedDigit())
                                    .help(L("cutout.resetZoom"))

                                    Button {
                                        zoomScale = min(4.5, zoomScale + 0.5)
                                    } label: {
                                        Image(systemName: "plus.magnifyingglass")
                                    }
                                    .buttonStyle(.borderless)
                                    .disabled(zoomScale >= 4.4)
                                }
                            }
                        }

                        ZStack {
                            Checkerboard()
                            if processing {
                                ProgressView(L("creator.processing"))
                            } else if let img = editor.image {
                                RefinedCutoutCanvas(
                                    image: img,
                                    sourceImage: showGhostOriginal ? editor.sourceImage : nil,
                                    editor: editor,
                                    tool: activeTool,
                                    brush: brushSize,
                                    softBrush: softBrush,
                                    wandTolerance: wandTolerance,
                                    wandContiguous: wandContiguous,
                                    zoomScale: $zoomScale,
                                    panOffset: $panOffset
                                )
                                .padding(8)
                            } else {
                                Text(L("creator.resultPlaceholder")).foregroundStyle(.secondary)
                            }
                        }
                        .frame(minWidth: 260, maxWidth: .infinity, minHeight: 330, maxHeight: 330)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.secondary.opacity(0.18), lineWidth: 1))

                        if editor.image != nil {
                            Text(toolUsageHint)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .padding(24)
        }
        .onAppear {
            ensureSensibleProvider()
        }
    }

    private var toolUsageHint: String {
        switch activeTool {
        case .erase: return L("cutout.hint.erase")
        case .restore: return L("cutout.hint.restore")
        case .magicWand: return L("cutout.hint.magicWand")
        case .lassoKeep: return L("cutout.hint.lassoKeep")
        case .lassoErase: return L("cutout.hint.lassoErase")
        case .pan: return L("cutout.hint.pan")
        }
    }

    // MARK: 精细化抠图工作台工具栏（双层紧凑布局：第1层全局操作与确认，第2层6大精细抠图工具与参数）
    private var cutoutStudioToolbar: some View {
        VStack(alignment: .leading, spacing: 10) {
            // 第一行：重新智能抠图 / 使用原图 / 去白边 / 原图对照 / 撤销重做 / 设为我的宠物
            HStack(spacing: 8) {
                if original != nil {
                    Button {
                        selectedRegion = nil
                        clickedPoint = nil
                        runCutout(region: nil, targetPoint: nil, fallbackToOriginal: false)
                    } label: {
                        Label(L("creator.recut"), systemImage: "wand.and.stars")
                    }
                    .controlSize(.small)
                    .disabled(processing)

                    Button(L("creator.useOriginal")) {
                        infoText = nil
                        errorText = nil
                        appliedSuccess = false
                        selectedRegion = nil
                        clickedPoint = nil
                        if let src = original {
                            resetViewport()
                            editor.load(src, source: src)
                        }
                    }
                    .controlSize(.small)
                    .disabled(processing)
                }

                if editor.image != nil {
                    Divider().frame(height: 16)

                    Button {
                        appliedSuccess = false
                        editor.defringeEdges()
                    } label: {
                        Label(L("cutout.defringe"), systemImage: "sparkles")
                    }
                    .controlSize(.small)
                    .help(L("cutout.defringeTip"))

                    Toggle(isOn: $showGhostOriginal) {
                        Label(L("cutout.ghostOriginal"), systemImage: "square.on.square.dashed")
                    }
                    .toggleStyle(.button)
                    .controlSize(.small)
                    .help(L("cutout.ghostOriginalTip"))

                    Divider().frame(height: 16)

                    Button {
                        appliedSuccess = false
                        editor.undo()
                    } label: {
                        Image(systemName: "arrow.uturn.backward")
                    }
                    .controlSize(.small)
                    .disabled(!editor.canUndo)
                    .help(L("creator.undo"))

                    Button {
                        appliedSuccess = false
                        editor.redo()
                    } label: {
                        Image(systemName: "arrow.uturn.forward")
                    }
                    .controlSize(.small)
                    .disabled(!editor.canRedo)
                    .help(L("cutout.redo"))
                }

                Spacer()

                if appliedSuccess {
                    Label(L("creator.appliedSuccess"), systemImage: "checkmark.circle.fill")
                        .font(.callout.weight(.medium))
                        .foregroundStyle(.green)
                }

                if editor.image != nil {
                    Button { applyPet() } label: {
                        Label(L("creator.apply"), systemImage: "pawprint.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.regular)
                }
            }

            // 第二行：6 款精细抠图工具切换 + 当前工具专属参数
            if editor.image != nil {
                HStack(spacing: 6) {
                    ForEach(CutoutTool.allCases) { t in
                        let selected = activeTool == t
                        Button {
                            activeTool = t
                            // 切换到恢复画笔时自动打开半透明原图参考，方便看清抠漏的位置
                            if t == .restore && !showGhostOriginal {
                                showGhostOriginal = true
                            }
                        } label: {
                            Label(t.title, systemImage: t.icon)
                                .font(.caption.weight(selected ? .semibold : .regular))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(
                                    RoundedRectangle(cornerRadius: 7)
                                        .fill(selected ? Color.accentColor : Color(nsColor: .controlBackgroundColor))
                                )
                                .foregroundStyle(selected ? Color.white : .primary)
                        }
                        .buttonStyle(.plain)
                    }

                    Spacer(minLength: 8)

                    // 动态工具参数区
                    if activeTool == .erase || activeTool == .restore {
                        Text(L("creator.size")).font(.caption).foregroundStyle(.secondary)
                        Slider(value: $brushSize, in: 2...60).frame(width: 95)
                        Text("\(Int(brushSize))").font(.caption2.monospacedDigit()).foregroundStyle(.secondary).frame(width: 22)
                        Toggle(L("cutout.softEdge"), isOn: $softBrush)
                            .toggleStyle(.checkbox)
                            .font(.caption)
                    } else if activeTool == .magicWand {
                        Text(L("cutout.tolerance")).font(.caption).foregroundStyle(.secondary)
                        Slider(value: $wandTolerance, in: 5...80).frame(width: 95)
                        Text("\(Int(wandTolerance))").font(.caption2.monospacedDigit()).foregroundStyle(.secondary).frame(width: 22)
                        Toggle(L("cutout.contiguous"), isOn: $wandContiguous)
                            .toggleStyle(.checkbox)
                            .font(.caption)
                            .help(L("cutout.contiguousTip"))
                    }
                }
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.accentColor.opacity(0.06)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.accentColor.opacity(0.16), lineWidth: 1))
    }

    // MARK: 上传图片
    private var uploadInput: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L("creator.desc")).font(.callout).foregroundStyle(.secondary)
            HStack(spacing: 10) {
                Button { pickImage() } label: {
                    Label(L("creator.choose"), systemImage: "folder")
                }
                .buttonStyle(.borderedProminent)

                Button { pasteFromClipboard() } label: {
                    Label(L("creator.pasteImage"), systemImage: "doc.on.clipboard")
                }
                .buttonStyle(.bordered)
            }
        }
    }

    // MARK: AI 生成
    private var aiInput: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("ai.desc")).font(.callout).foregroundStyle(.secondary)

            ZStack(alignment: .topLeading) {
                TextEditor(text: $prompt)
                    .font(.body)
                    .scrollContentBackground(.hidden)
                    .padding(6)
                if prompt.isEmpty {
                    Text(L("ai.placeholder"))
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 11).padding(.vertical, 6)
                        .allowsHitTesting(false)
                }
            }
            .frame(height: 70)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .textBackgroundColor)))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.secondary.opacity(0.3)))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    Text(L("ai.tryThese")).font(.caption).foregroundStyle(.secondary)
                    ForEach(Lines("ai.examples"), id: \.self) { ex in
                        Button(ex) { prompt = ex }
                            .buttonStyle(.bordered).controlSize(.small)
                    }
                }
            }

            // 画风分类面板（24 种画风一键点选 + 支持自定义画风）
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text(L("ai.style")).font(.subheadline.weight(.semibold))
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(PetArtStyleCategory.allCases) { cat in
                                let active = styleCategory == cat
                                Button {
                                    styleCategory = cat
                                } label: {
                                    Text(cat.title)
                                        .font(.caption.weight(active ? .semibold : .regular))
                                        .padding(.horizontal, 9).padding(.vertical, 3)
                                        .background(Capsule().fill(active ? Color.accentColor : Color.secondary.opacity(0.12)))
                                        .foregroundStyle(active ? Color.white : .primary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                let visibleStyles = PetArtStyle.allCases.filter { styleCategory == .all || $0.category == styleCategory }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 128, maximum: 170), spacing: 8)], spacing: 8) {
                    ForEach(visibleStyles) { s in
                        let selected = (style == s)
                        Button {
                            style = s
                        } label: {
                            HStack(spacing: 6) {
                                Text(s.icon).font(.system(size: 15))
                                Text(s.title)
                                    .font(.callout.weight(selected ? .semibold : .regular))
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(selected ? Color.accentColor.opacity(0.16) : Color(nsColor: .controlBackgroundColor))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(selected ? Color.accentColor : Color.secondary.opacity(0.2),
                                            lineWidth: selected ? 1.8 : 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                if style == .custom {
                    TextField(L("ai.customStylePlaceholder"), text: $customStylePrompt)
                        .textFieldStyle(.roundedBorder)
                }
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.05)))

            HStack(spacing: 16) {
                Picker(L("ai.provider"), selection: $providerRaw) {
                    ForEach(AIProvider.allCases) { p in
                        Text(p.displayName + (p.hasKey ? "" : " ⚠︎")).tag(p.rawValue)
                    }
                }
                .frame(maxWidth: 280)

                Spacer()

                Button { generate() } label: {
                    Label(history.isEmpty ? L("ai.generate") : L("ai.regenerate"), systemImage: "sparkles")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || generating)
            }

            if !provider.hasKey {
                HStack(spacing: 10) {
                    Image(systemName: "key.fill").foregroundStyle(.orange)
                    Text(L("ai.err.missingKey", provider.displayName)).font(.callout)
                    if let url = provider.keyURL {
                        Link(destination: url) {
                            Label(L("set.ai.getKey"), systemImage: "arrow.up.right.square")
                        }
                        .font(.callout)
                    }
                    Button(L("ai.openSettings")) { PanelState.shared.tab = .settings }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }
            } else if provider == .apple {
                Text(L("ai.appleNote")).font(.caption).foregroundStyle(.secondary)
            }

            if !history.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L("ai.history")).font(.caption).foregroundStyle(.secondary)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(Array(history.enumerated()), id: \.offset) { _, img in
                                Button { useGenerated(img, isNew: false) } label: {
                                    ZStack {
                                        Checkerboard()
                                        Image(decorative: img, scale: 1).resizable().aspectRatio(contentMode: .fit).padding(3)
                                    }
                                    .frame(width: 64, height: 64)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                    .overlay(RoundedRectangle(cornerRadius: 8)
                                        .stroke(img === original ? Color.accentColor : .clear, lineWidth: 2))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: 当前宠物 & 内置形象一键切换
    private var currentPetSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("creator.current")).font(.headline)
            HStack(alignment: .center, spacing: 20) {
                ZStack {
                    Checkerboard().clipShape(RoundedRectangle(cornerRadius: 12))
                    if let img = pet.image {
                        Image(nsImage: img).resizable().aspectRatio(contentMode: .fit).padding(6)
                    } else {
                        Text(pet.presetEmoji).font(.system(size: 56))
                    }
                }
                .frame(width: 104, height: 104)
                .id(pet.imageRevision)

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(L("creator.desktopSize"))
                        Slider(value: $petSize, in: 80...240).frame(width: 200)
                        Text("\(Int(petSize)) px").monospacedDigit().foregroundStyle(.secondary)
                        if pet.image != nil {
                            Button(L("creator.restore")) { pet.resetToDefault() }
                                .controlSize(.small)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text(L("creator.presetsLabel")).font(.caption).foregroundStyle(.secondary)
                        HStack(spacing: 6) {
                            ForEach(PetModel.presetEmojis, id: \.self) { emoji in
                                let isSelected = (pet.image == nil && pet.presetEmoji == emoji)
                                Button {
                                    appliedSuccess = false
                                    pet.selectPresetEmoji(emoji)
                                } label: {
                                    Text(emoji)
                                        .font(.system(size: 24))
                                        .frame(width: 38, height: 38)
                                        .background(
                                            RoundedRectangle(cornerRadius: 8)
                                                .fill(isSelected ? Color.accentColor.opacity(0.18) : Color(nsColor: .controlBackgroundColor))
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 8)
                                                .stroke(isSelected ? Color.accentColor : Color.secondary.opacity(0.2),
                                                        lineWidth: isSelected ? 2 : 1)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.secondary.opacity(0.06)))
    }

    // MARK: 操作逻辑
    private func resetViewport() {
        zoomScale = 1.0
        panOffset = .zero
    }

    private func ensureSensibleProvider() {
        if let configured = AIProvider.allCases.first(where: { $0.needsKey && $0.hasKey }),
           !provider.hasKey || (provider == .apple && !AIImageGenerator.appleAvailable) {
            providerRaw = configured.rawValue
            return
        }
        if provider == .apple && !AIImageGenerator.appleAvailable {
            let inChina = Locale.current.region?.identifier == "CN"
            providerRaw = (inChina ? AIProvider.zhipu : AIProvider.openai).rawValue
        }
    }

    private func pickImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image, .png, .jpeg, .webP, .gif, .heic, .tiff]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        if let win = NSApp.keyWindow ?? NSApp.mainWindow {
            panel.beginSheetModal(for: win) { resp in
                if resp == .OK, let url = panel.url {
                    DispatchQueue.main.async { self.loadImage(url) }
                }
            }
        } else {
            NSApp.activate(ignoringOtherApps: true)
            if panel.runModal() == .OK, let url = panel.url { loadImage(url) }
        }
    }

    private func pasteFromClipboard() {
        errorText = nil
        infoText = nil
        appliedSuccess = false
        let pb = NSPasteboard.general
        if let urls = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
           let first = urls.first {
            loadImage(first)
            return
        }
        for type in [NSPasteboard.PasteboardType.png, .tiff] {
            if let data = pb.data(forType: type), let cg = try? ImageTools.load(data: data) {
                acceptLoadedImage(cg)
                return
            }
        }
        if let nsImg = NSImage(pasteboard: pb),
           let tiff = nsImg.tiffRepresentation,
           let cg = try? ImageTools.load(data: tiff) {
            acceptLoadedImage(cg)
            return
        }
        errorText = L("creator.errPasteEmpty")
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        guard let item = providers.first else { return false }
        mode = .upload
        if item.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            item.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { obj, _ in
                var resolved: URL?
                if let data = obj as? Data {
                    resolved = URL(dataRepresentation: data, relativeTo: nil)
                } else if let u = obj as? URL {
                    resolved = u
                } else if let ns = obj as? NSURL {
                    resolved = ns as URL
                }
                if let url = resolved {
                    DispatchQueue.main.async { self.loadImage(url) }
                }
            }
            return true
        }
        if item.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
            item.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
                if let data, let cg = try? ImageTools.load(data: data) {
                    DispatchQueue.main.async { self.acceptLoadedImage(cg) }
                }
            }
            return true
        }
        return false
    }

    private func loadImage(_ url: URL) {
        errorText = nil
        infoText = nil
        appliedSuccess = false
        do {
            let img = try ImageTools.load(url: url)
            acceptLoadedImage(img)
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func acceptLoadedImage(_ img: CGImage) {
        original = img
        selectedRegion = nil
        clickedPoint = nil
        resetViewport()
        errorText = nil
        infoText = nil
        appliedSuccess = false
        if ImageTools.hasTransparentBackground(img) {
            editor.load(img, source: img)
        } else {
            runCutout(region: nil, targetPoint: nil, fallbackToOriginal: true)
        }
    }

    private func generate() {
        let text = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        generating = true
        errorText = nil
        infoText = nil
        appliedSuccess = false
        let p = provider, s = style, cs = customStylePrompt
        Task {
            do {
                let img = try await AIImageGenerator.generate(description: text, style: s, customStyle: cs, provider: p)
                generating = false
                useGenerated(img, isNew: true)
            } catch {
                generating = false
                errorText = error.localizedDescription
            }
        }
    }

    private func useGenerated(_ img: CGImage, isNew: Bool) {
        if isNew { history.insert(img, at: 0); if history.count > 12 { history.removeLast() } }
        acceptLoadedImage(img)
    }

    private func cropToSelectedRegionOnly(_ normRect: CGRect) {
        guard let src = original else { return }
        let cropped = ImageTools.crop(src, normalizedRect: normRect)
        resetViewport()
        appliedSuccess = false
        errorText = nil
        infoText = nil
        editor.load(cropped, source: cropped)
    }

    private func runCutout(region: CGRect?, targetPoint: CGPoint?, fallbackToOriginal: Bool) {
        guard let rawSrc = original else { return }
        let workingSrc = region.map { ImageTools.crop(rawSrc, normalizedRect: $0) } ?? rawSrc
        processing = true
        errorText = nil
        infoText = nil
        appliedSuccess = false
        resetViewport()
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Result { try ImageTools.removeBackground(workingSrc, targetPointNormalized: targetPoint) }
            DispatchQueue.main.async {
                processing = false
                switch result {
                case .success(let img):
                    editor.load(img, source: workingSrc)
                case .failure(let e):
                    if fallbackToOriginal {
                        editor.load(workingSrc, source: workingSrc)
                        infoText = L("creator.cutoutFallback")
                    } else {
                        errorText = e.localizedDescription
                    }
                }
            }
        }
    }

    private func applyPet() {
        guard let img = editor.image else { return }
        do {
            try ImageTools.savePNG(ImageTools.trimTransparent(img), to: Storage.petImageURL)
            pet.reloadImage()
            pet.jumpCount += 1
            pet.emit("✨", count: 5)
            pet.say(L("pet.newLook"), seconds: 5)
            appliedSuccess = true
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }
}

// MARK: - 左侧原图区域框选 & 点击主体选择画布

private struct OriginalRegionCanvas: View {
    let image: CGImage
    @Binding var selectedRegion: CGRect?
    @Binding var clickedPoint: CGPoint?
    let onClickSubject: (CGPoint) -> Void

    @LocalState private var dragStart: CGPoint? = nil
    @LocalState private var dragCurrent: CGPoint? = nil

    var body: some View {
        GeometryReader { geo in
            let fit = fitImageRect(image: image, in: geo.size)
            let liveNormRect: CGRect? = {
                if let s = dragStart, let c = dragCurrent, hypot(c.x - s.x, c.y - s.y) >= 6 {
                    return normalizedRect(from: s, to: c, in: fit)
                }
                return selectedRegion
            }()

            ZStack(alignment: .topLeading) {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .frame(width: fit.width, height: fit.height)
                    .offset(x: fit.minX, y: fit.minY)

                // 框选区域暗角遮罩 + 高亮虚线框与四角控制点
                if let nr = liveNormRect {
                    let box = CGRect(
                        x: fit.minX + nr.minX * fit.width,
                        y: fit.minY + nr.minY * fit.height,
                        width: nr.width * fit.width,
                        height: nr.height * fit.height
                    )

                    Canvas { ctx, _ in
                        var outer = Path(fit)
                        outer.addRect(box)
                        ctx.fill(outer, with: .color(.black.opacity(0.35)), style: FillStyle(eoFill: true))
                    }
                    .allowsHitTesting(false)

                    Rectangle()
                        .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [5, 3]))
                        .foregroundStyle(Color.accentColor)
                        .frame(width: box.width, height: box.height)
                        .offset(x: box.minX, y: box.minY)
                        .allowsHitTesting(false)

                    ForEach(0..<4, id: \.self) { corner in
                        let cx = (corner % 2 == 0) ? box.minX : box.maxX
                        let cy = (corner < 2) ? box.minY : box.maxY
                        Circle()
                            .fill(Color.white)
                            .frame(width: 8, height: 8)
                            .overlay(Circle().stroke(Color.accentColor, lineWidth: 2))
                            .position(x: cx, y: cy)
                            .allowsHitTesting(false)
                    }
                }

                // 点选主体的标记锚点
                if let pt = clickedPoint, liveNormRect == nil {
                    let px = fit.minX + pt.x * fit.width
                    let py = fit.minY + pt.y * fit.height
                    ZStack {
                        Circle().fill(Color.accentColor.opacity(0.25)).frame(width: 22, height: 22)
                        Circle().fill(Color.accentColor).frame(width: 8, height: 8)
                            .overlay(Circle().stroke(Color.white, lineWidth: 1.5))
                    }
                    .position(x: px, y: py)
                    .allowsHitTesting(false)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { v in
                        guard fit.contains(v.startLocation) || dragStart != nil else { return }
                        if dragStart == nil { dragStart = v.startLocation }
                        dragCurrent = v.location
                    }
                    .onEnded { v in
                        defer {
                            dragStart = nil
                            dragCurrent = nil
                        }
                        guard let start = dragStart else { return }
                        let dist = hypot(v.location.x - start.x, v.location.y - start.y)
                        if dist >= 8 {
                            clickedPoint = nil
                            selectedRegion = normalizedRect(from: start, to: v.location, in: fit)
                        } else if fit.contains(v.location) {
                            // 单击：指定该坐标处的主体进行精确抠图
                            selectedRegion = nil
                            let nx = min(1, max(0, (v.location.x - fit.minX) / max(1, fit.width)))
                            let ny = min(1, max(0, (v.location.y - fit.minY) / max(1, fit.height)))
                            let normPt = CGPoint(x: nx, y: ny)
                            clickedPoint = normPt
                            onClickSubject(normPt)
                        }
                    }
            )
        }
    }

    private func normalizedRect(from p0: CGPoint, to p1: CGPoint, in fit: CGRect) -> CGRect {
        let x0 = min(1, max(0, (min(p0.x, p1.x) - fit.minX) / max(1, fit.width)))
        let y0 = min(1, max(0, (min(p0.y, p1.y) - fit.minY) / max(1, fit.height)))
        let x1 = min(1, max(0, (max(p0.x, p1.x) - fit.minX) / max(1, fit.width)))
        let y1 = min(1, max(0, (max(p0.y, p1.y) - fit.minY) / max(1, fit.height)))
        return CGRect(x: x0, y: y0, width: max(0.03, x1 - x0), height: max(0.03, y1 - y0))
    }
}

// MARK: - 右侧精细化抠图工作台画布（橡皮擦 / 恢复画笔 / 魔棒 / 自由套索 / 缩放平移）

struct RefinedCutoutCanvas: View {
    let image: CGImage
    let sourceImage: CGImage?
    @ObservedObject var editor: CutoutEditor
    let tool: CutoutTool
    let brush: Double
    let softBrush: Bool
    let wandTolerance: Double
    let wandContiguous: Bool
    @Binding var zoomScale: CGFloat
    @Binding var panOffset: CGSize

    @LocalState private var hover: CGPoint? = nil
    @LocalState private var lastBrushPixelPt: CGPoint? = nil
    @LocalState private var stroking = false
    @LocalState private var lassoScreenPoints: [CGPoint] = []
    @LocalState private var lassoPixelPoints: [CGPoint] = []
    @LocalState private var panStartOffset: CGSize? = nil
    @LocalState private var pinchStartScale: CGFloat? = nil

    var body: some View {
        GeometryReader { geo in
            let baseFit = fitImageRect(image: image, in: geo.size)
            let transformedFit = CGRect(
                x: geo.size.width / 2 + (baseFit.minX - geo.size.width / 2) * zoomScale + panOffset.width,
                y: geo.size.height / 2 + (baseFit.minY - geo.size.height / 2) * zoomScale + panOffset.height,
                width: baseFit.width * zoomScale,
                height: baseFit.height * zoomScale
            )

            ZStack(alignment: .topLeading) {
                // 半透明原图对照底图（方便恢复画笔看清抠漏部位）
                if let src = sourceImage {
                    Image(decorative: src, scale: 1)
                        .resizable()
                        .frame(width: transformedFit.width, height: transformedFit.height)
                        .opacity(0.26)
                        .offset(x: transformedFit.minX, y: transformedFit.minY)
                        .allowsHitTesting(false)
                }

                // 当前抠图结果
                Image(decorative: image, scale: 1)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: transformedFit.width, height: transformedFit.height)
                    .offset(x: transformedFit.minX, y: transformedFit.minY)
                    .allowsHitTesting(false)

                // 套索实时轨迹预览
                if (tool == .lassoKeep || tool == .lassoErase), lassoScreenPoints.count >= 2 {
                    let lassoColor: Color = tool == .lassoKeep ? .green : .red
                    Canvas { ctx, _ in
                        var path = Path()
                        path.move(to: lassoScreenPoints[0])
                        for p in lassoScreenPoints.dropFirst() { path.addLine(to: p) }
                        path.closeSubpath()
                        ctx.fill(path, with: .color(lassoColor.opacity(0.14)))
                        ctx.stroke(path, with: .color(.white), lineWidth: 2.5)
                        ctx.stroke(path, with: .color(lassoColor), style: StrokeStyle(lineWidth: 1.8, dash: [5, 3]))
                    }
                    .allowsHitTesting(false)
                }

                // 画笔 / 魔棒光标预览圈
                if let h = hover, (tool == .erase || tool == .restore) {
                    let cursorColor: Color = tool == .restore ? .green : .red
                    Circle()
                        .stroke(cursorColor, lineWidth: 1.5)
                        .background(Circle().fill(cursorColor.opacity(0.08)))
                        .frame(width: brush * 2 * zoomScale, height: brush * 2 * zoomScale)
                        .position(h)
                        .allowsHitTesting(false)
                } else if let h = hover, tool == .magicWand {
                    Image(systemName: "plus.viewfinder")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                        .position(h)
                        .allowsHitTesting(false)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                if case .active(let p) = phase { hover = p } else { hover = nil }
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { v in
                        hover = v.location
                        handleDragChanged(v, in: transformedFit)
                    }
                    .onEnded { v in
                        handleDragEnded(v, in: transformedFit)
                    }
            )
            .simultaneousGesture(
                MagnificationGesture()
                    .onChanged { val in
                        let base = pinchStartScale ?? zoomScale
                        if pinchStartScale == nil { pinchStartScale = zoomScale }
                        zoomScale = min(4.5, max(1.0, base * val))
                        if zoomScale <= 1.01 { panOffset = .zero }
                    }
                    .onEnded { _ in
                        pinchStartScale = nil
                    }
            )
        }
    }

    private func toPixelPoint(_ screenPt: CGPoint, in fit: CGRect) -> CGPoint {
        let scaleX = CGFloat(image.width) / max(1, fit.width)
        let scaleY = CGFloat(image.height) / max(1, fit.height)
        return CGPoint(
            x: (screenPt.x - fit.minX) * scaleX,
            y: (screenPt.y - fit.minY) * scaleY
        )
    }

    private func handleDragChanged(_ v: DragGesture.Value, in fit: CGRect) {
        let pxScale = CGFloat(image.width) / max(1, fit.width)
        switch tool {
        case .erase, .restore:
            let curPx = toPixelPoint(v.location, in: fit)
            if !stroking {
                stroking = true
                editor.pushUndoSnapshot()
                lastBrushPixelPt = curPx
            }
            let prevPx = lastBrushPixelPt ?? curPx
            editor.paintStrokeSegment(
                from: prevPx,
                to: curPx,
                radius: CGFloat(brush) * pxScale,
                restore: tool == .restore,
                softEdge: softBrush
            )
            lastBrushPixelPt = curPx

        case .lassoKeep, .lassoErase:
            if let last = lassoScreenPoints.last {
                if hypot(v.location.x - last.x, v.location.y - last.y) >= 2.5 {
                    lassoScreenPoints.append(v.location)
                    lassoPixelPoints.append(toPixelPoint(v.location, in: fit))
                }
            } else {
                lassoScreenPoints = [v.location]
                lassoPixelPoints = [toPixelPoint(v.location, in: fit)]
            }

        case .pan:
            if panStartOffset == nil { panStartOffset = panOffset }
            if let base = panStartOffset {
                panOffset = CGSize(
                    width: base.width + v.translation.width,
                    height: base.height + v.translation.height
                )
            }

        case .magicWand:
            break
        }
    }

    private func handleDragEnded(_ v: DragGesture.Value, in fit: CGRect) {
        switch tool {
        case .erase, .restore:
            stroking = false
            lastBrushPixelPt = nil

        case .magicWand:
            if fit.contains(v.location) {
                let pt = toPixelPoint(v.location, in: fit)
                editor.magicWandErase(at: pt, tolerance: wandTolerance, contiguous: wandContiguous)
            }

        case .lassoKeep:
            if lassoPixelPoints.count >= 3 {
                editor.applyLasso(points: lassoPixelPoints, keepInside: true)
            }
            lassoScreenPoints.removeAll()
            lassoPixelPoints.removeAll()

        case .lassoErase:
            if lassoPixelPoints.count >= 3 {
                editor.applyLasso(points: lassoPixelPoints, keepInside: false)
            }
            lassoScreenPoints.removeAll()
            lassoPixelPoints.removeAll()

        case .pan:
            panStartOffset = nil
        }
    }
}

private func fitImageRect(image: CGImage, in size: CGSize) -> CGRect {
    let iw = max(1, CGFloat(image.width))
    let ih = max(1, CGFloat(image.height))
    let s = min(size.width / iw, size.height / ih)
    let w = iw * s, h = ih * s
    return CGRect(x: (size.width - w) / 2, y: (size.height - h) / 2, width: w, height: h)
}

struct Checkerboard: View {
    var body: some View {
        Canvas { ctx, size in
            let s: CGFloat = 12
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white))
            for row in 0..<Int(size.height / s) + 1 {
                for col in 0..<Int(size.width / s) + 1 where (row + col) % 2 == 0 {
                    ctx.fill(Path(CGRect(x: CGFloat(col) * s, y: CGFloat(row) * s, width: s, height: s)),
                             with: .color(Color(white: 0.9)))
                }
            }
        }
    }
}
