import SwiftUI
import AppKit
import UniformTypeIdentifiers

enum CreatorMode: String, CaseIterable, Identifiable {
    case upload, ai
    var id: String { rawValue }
}

struct PetCreatorView: View {
    @ObservedObject var pet = PetModel.shared
    @StateObject private var editor = EraserEditor()
    @LocalState private var mode: CreatorMode = .upload
    @LocalState private var original: CGImage? = nil
    @LocalState private var processing = false
    @LocalState private var errorText: String? = nil
    @LocalState private var infoText: String? = nil
    @LocalState private var appliedSuccess = false
    @LocalState private var dropTargeted = false
    @LocalState private var eraserOn = false
    @LocalState private var brush: Double = 18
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
                    actionToolbar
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

                HStack(alignment: .top, spacing: 20) {
                    box(title: mode == .upload ? L("creator.original") : L("ai.source")) {
                        if generating {
                            ProgressView(L("ai.generating"))
                        } else if let original {
                            Image(decorative: original, scale: 1).resizable().aspectRatio(contentMode: .fit)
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
                    .overlay(RoundedRectangle(cornerRadius: 12)
                        .stroke(dropTargeted ? Color.accentColor : .clear, lineWidth: 3))
                    .onDrop(of: [.fileURL, .image], isTargeted: $dropTargeted) { providers in
                        handleDrop(providers)
                    }

                    box(title: L("creator.result"), checker: true) {
                        if processing {
                            ProgressView(L("creator.processing"))
                        } else if let img = editor.image {
                            EraserCanvas(image: img, editor: editor, enabled: eraserOn, brush: brush)
                        } else {
                            Text(L("creator.resultPlaceholder")).foregroundStyle(.secondary)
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

    // MARK: 操作工具栏（置于预览上方，无需滚动即可一键设为桌面宠物）
    private var actionToolbar: some View {
        HStack(spacing: 10) {
            if original != nil {
                Button { runCutout(fallbackToOriginal: false) } label: {
                    Label(L("creator.recut"), systemImage: "wand.and.stars")
                }
                .disabled(processing)

                Button(L("creator.useOriginal")) {
                    infoText = nil
                    errorText = nil
                    appliedSuccess = false
                    if let src = original {
                        editor.load(ImageTools.trimTransparent(src))
                    }
                }
                .disabled(processing)
            }

            if editor.image != nil {
                Divider().frame(height: 18)
                Toggle(isOn: $eraserOn) { Label(L("creator.eraser"), systemImage: "eraser") }
                    .toggleStyle(.button)
                if eraserOn {
                    Text(L("creator.size")).font(.caption)
                    Slider(value: $brush, in: 4...60).frame(width: 100)
                }
                Button { editor.undo() } label: { Label(L("creator.undo"), systemImage: "arrow.uturn.backward") }
                    .disabled(!editor.canUndo)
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
                .controlSize(.large)
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.accentColor.opacity(0.07)))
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

    @ViewBuilder
    private func box<C: View>(title: String, checker: Bool = false, @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.subheadline.weight(.semibold))
            ZStack {
                if checker { Checkerboard() } else { Color(nsColor: .controlBackgroundColor) }
                content().padding(8)
            }
            .frame(minWidth: 240, maxWidth: .infinity, minHeight: 250, maxHeight: 250)
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }

    // MARK: 操作逻辑
    private func ensureSensibleProvider() {
        // 如果当前选的是 Apple 图乐园但此 Mac 不支持，或者当前渠道没填 Key 而别的渠道填了 Key，自动切到可用渠道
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
        errorText = nil
        infoText = nil
        appliedSuccess = false
        eraserOn = false
        if ImageTools.hasTransparentBackground(img) {
            // 原图已是透明背景（如 PNG 贴纸/立绘），直接使用无需重复抠图
            editor.load(ImageTools.trimTransparent(img))
        } else {
            runCutout(fallbackToOriginal: true)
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

    private func runCutout(fallbackToOriginal: Bool) {
        guard let src = original else { return }
        processing = true
        errorText = nil
        infoText = nil
        appliedSuccess = false
        eraserOn = false
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Result { try ImageTools.removeBackground(src) }
            DispatchQueue.main.async {
                processing = false
                switch result {
                case .success(let img):
                    editor.load(ImageTools.trimTransparent(img))
                case .failure(let e):
                    if fallbackToOriginal {
                        // 自动回退载入原图，保证「设为我的宠物」按钮和橡皮擦始终可用
                        editor.load(ImageTools.trimTransparent(src))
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

/// 可以用橡皮擦涂抹的图片画布
struct EraserCanvas: View {
    let image: CGImage
    @ObservedObject var editor: EraserEditor
    let enabled: Bool
    let brush: Double
    @LocalState private var stroking = false
    @LocalState private var hover: CGPoint? = nil

    var body: some View {
        GeometryReader { geo in
            let fit = fitRect(in: geo.size)
            ZStack(alignment: .topLeading) {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .frame(width: fit.width, height: fit.height)
                    .offset(x: fit.minX, y: fit.minY)
                if enabled, let h = hover {
                    Circle().stroke(Color.red, lineWidth: 1.5)
                        .frame(width: brush * 2, height: brush * 2)
                        .position(h)
                        .allowsHitTesting(false)
                }
            }
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                if case .active(let p) = phase { hover = p } else { hover = nil }
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { v in
                        guard enabled else { return }
                        hover = v.location
                        if !stroking { stroking = true; editor.beginStroke() }
                        let scale = CGFloat(image.width) / fit.width
                        let p = CGPoint(x: (v.location.x - fit.minX) * scale, y: (v.location.y - fit.minY) * scale)
                        editor.erase(at: p, radius: brush * scale)
                    }
                    .onEnded { _ in stroking = false }
            )
        }
    }

    private func fitRect(in size: CGSize) -> CGRect {
        let iw = CGFloat(image.width), ih = CGFloat(image.height)
        let s = min(size.width / iw, size.height / ih)
        let w = iw * s, h = ih * s
        return CGRect(x: (size.width - w) / 2, y: (size.height - h) / 2, width: w, height: h)
    }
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
