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
    @LocalState private var dropTargeted = false
    @LocalState private var eraserOn = false
    @LocalState private var brush: Double = 18
    // AI 生成
    @LocalState private var prompt = ""
    @LocalState private var style: PetArtStyle = .cartoon
    @LocalState private var generating = false
    @LocalState private var history: [CGImage] = []
    @AppStorage(AIImageGenerator.providerKey) var providerRaw = AIProvider.apple.rawValue
    @AppStorage(Settings.petSize) var petSize: Double = 150

    private var provider: AIProvider { AIProvider(rawValue: providerRaw) ?? .apple }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(L("tab.pet")).font(.title2.bold())

                Picker("", selection: $mode) {
                    Label(L("creator.mode.upload"), systemImage: "photo").tag(CreatorMode.upload)
                    Label(L("creator.mode.ai"), systemImage: "sparkles").tag(CreatorMode.ai)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: 360)

                if mode == .upload { uploadInput } else { aiInput }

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
                    .dropDestination(for: URL.self) { urls, _ in
                        if let u = urls.first { mode = .upload; loadImage(u) }
                        return true
                    } isTargeted: { dropTargeted = $0 }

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

                if original != nil {
                    HStack(spacing: 10) {
                        Button { runCutout() } label: { Label(L("creator.recut"), systemImage: "wand.and.stars") }
                            .disabled(processing)
                        Button(L("creator.useOriginal")) { editor.load(original) }
                            .disabled(processing)
                        Spacer()
                    }
                }

                if editor.image != nil {
                    HStack(spacing: 12) {
                        Toggle(isOn: $eraserOn) { Label(L("creator.eraser"), systemImage: "eraser") }
                            .toggleStyle(.button)
                        if eraserOn {
                            Text(L("creator.size"))
                            Slider(value: $brush, in: 4...60).frame(width: 120)
                        }
                        Button { editor.undo() } label: { Label(L("creator.undo"), systemImage: "arrow.uturn.backward") }
                            .disabled(!editor.canUndo)
                        Spacer()
                        Button { applyPet() } label: { Label(L("creator.apply"), systemImage: "pawprint.fill") }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.large)
                    }
                }

                if let errorText {
                    Label(errorText, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                        .textSelection(.enabled)
                }

                Divider()
                currentPetSection
            }
            .padding(24)
        }
    }

    // MARK: 上传图片
    private var uploadInput: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L("creator.desc")).foregroundStyle(.secondary)
            Button { pickImage() } label: { Label(L("creator.choose"), systemImage: "folder") }
        }
    }

    // MARK: AI 生成
    private var aiInput: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("ai.desc")).foregroundStyle(.secondary)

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

            HStack(spacing: 16) {
                Picker(L("ai.style"), selection: $style) {
                    ForEach(PetArtStyle.allCases) { s in Text(s.title).tag(s) }
                }
                .frame(maxWidth: 220)

                Picker(L("ai.provider"), selection: $providerRaw) {
                    ForEach(AIProvider.allCases) { p in
                        Text(p.displayName + (p.hasKey ? "" : " ⚠︎")).tag(p.rawValue)
                    }
                }
                .frame(maxWidth: 260)

                Spacer()

                Button { generate() } label: {
                    Label(history.isEmpty ? L("ai.generate") : L("ai.regenerate"), systemImage: "sparkles")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || generating)
            }

            if !provider.hasKey {
                HStack(spacing: 6) {
                    Image(systemName: "key").foregroundStyle(.orange)
                    Text(L("ai.err.missingKey", provider.displayName)).font(.callout)
                    Button(L("ai.openSettings")) { PanelState.shared.tab = .settings }
                        .buttonStyle(.link)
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

    // MARK: 当前宠物
    private var currentPetSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L("creator.current")).font(.headline)
            HStack(spacing: 20) {
                ZStack {
                    Checkerboard().clipShape(RoundedRectangle(cornerRadius: 10))
                    if let img = pet.image {
                        Image(nsImage: img).resizable().aspectRatio(contentMode: .fit).padding(6)
                    } else {
                        Text("🐱").font(.system(size: 60))
                    }
                }
                .frame(width: 110, height: 110)

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(L("creator.desktopSize"))
                        Slider(value: $petSize, in: 80...240).frame(width: 200)
                        Text("\(Int(petSize))").monospacedDigit().foregroundStyle(.secondary)
                    }
                    Button(L("creator.restore")) { pet.resetToDefault() }
                        .disabled(pet.image == nil)
                }
            }
        }
    }

    @ViewBuilder
    private func box<C: View>(title: String, checker: Bool = false, @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.subheadline.weight(.semibold))
            ZStack {
                if checker { Checkerboard() } else { Color(nsColor: .controlBackgroundColor) }
                content().padding(8)
            }
            .frame(minWidth: 240, maxWidth: .infinity, minHeight: 260, maxHeight: 260)
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }

    // MARK: 操作
    private func pickImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url { loadImage(url) }
    }

    private func loadImage(_ url: URL) {
        errorText = nil
        do {
            original = try ImageTools.load(url: url)
            runCutout()
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func generate() {
        let text = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        generating = true
        errorText = nil
        let p = provider, s = style
        Task {
            do {
                let img = try await AIImageGenerator.generate(description: text, style: s, provider: p)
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
        original = img
        errorText = nil
        eraserOn = false
        if ImageTools.hasTransparentBackground(img) {
            editor.load(ImageTools.trimTransparent(img))   // 已经是透明背景，跳过抠图
        } else {
            runCutout()
        }
    }

    private func runCutout() {
        guard let src = original else { return }
        processing = true
        errorText = nil
        eraserOn = false
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Result { try ImageTools.removeBackground(src) }
            DispatchQueue.main.async {
                processing = false
                switch result {
                case .success(let img): editor.load(img)
                case .failure(let e): errorText = e.localizedDescription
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
