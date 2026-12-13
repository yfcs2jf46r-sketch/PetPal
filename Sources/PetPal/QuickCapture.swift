import AppKit
import Carbon
import SwiftUI

/// 全局快捷键预设（无需辅助功能权限，基于 Carbon RegisterEventHotKey）
enum QuickCaptureShortcut: String, CaseIterable, Identifiable {
    case optSpace       // ⌥ Space（默认）
    case optN           // ⌥ N
    case cmdShiftN      // ⌘ ⇧ N
    case cmdShiftSpace  // ⌘ ⇧ Space
    case disabled

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .optSpace: return "⌥ Space (Option + Space)"
        case .optN: return "⌥ N (Option + N)"
        case .cmdShiftN: return "⌘ ⇧ N"
        case .cmdShiftSpace: return "⌘ ⇧ Space"
        case .disabled: return L("qc.shortcut.disabled")
        }
    }

    var keyCombo: (keyCode: UInt32, modifiers: UInt32)? {
        switch self {
        case .optSpace: return (UInt32(kVK_Space), UInt32(optionKey))
        case .optN: return (UInt32(kVK_ANSI_N), UInt32(optionKey))
        case .cmdShiftN: return (UInt32(kVK_ANSI_N), UInt32(cmdKey | shiftKey))
        case .cmdShiftSpace: return (UInt32(kVK_Space), UInt32(cmdKey | shiftKey))
        case .disabled: return nil
        }
    }
}

enum QuickCaptureTarget: String, CaseIterable, Identifiable {
    case today, backlog, memo, journal
    var id: String { rawValue }
    var title: String { L("qc.target.\(rawValue)") }
    var icon: String {
        switch self {
        case .today: return "sun.max.fill"
        case .backlog: return "tray.fill"
        case .memo: return "note.text"
        case .journal: return "book.pages.fill"
        }
    }
}

final class QuickCapturePanel: NSPanel {
    var onCancel: (() -> Void)?

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 540, height: 210),
                   styleMask: [.titled, .fullSizeContentView, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        standardWindowButton(.closeButton)?.isHidden = true
        standardWindowButton(.miniaturizeButton)?.isHidden = true
        standardWindowButton(.zoomButton)?.isHidden = true
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isFloatingPanel = true
        // 使用 .floating (layer 3)，既高于普通应用窗口 (layer 0)，又低于系统中文输入法 (layer 20/24) 和搜狗输入法 (layer 101)，确保打字候选词框正常浮在最上方
        level = .floating
        becomesKeyOnlyIfNeeded = false
        hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        isMovableByWindowBackground = true
        isReleasedWhenClosed = false
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func cancelOperation(_ sender: Any?) {
        onCancel?()
    }
}

/// 管理全局快捷键监听与「随手记」悬浮窗
final class QuickCaptureController: ObservableObject {
    static let shared = QuickCaptureController()
    static let settingKey = "quickCaptureShortcut"

    @Published var focusTrigger = 0

    private var panel: QuickCapturePanel?
    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerInstalled = false
    private var previousApp: NSRunningApplication?

    private init() {}

    func start() {
        installHandlerIfNeeded()
        reloadShortcut()
    }

    private func installHandlerIfNeeded() {
        guard !eventHandlerInstalled else { return }
        eventHandlerInstalled = true
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                 eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ -> OSStatus in
            DispatchQueue.main.async {
                QuickCaptureController.shared.toggle()
            }
            return noErr
        }, 1, &spec, nil, nil)
    }

    func reloadShortcut() {
        if let ref = hotKeyRef {
            UnregisterEventHotKey(ref)
            hotKeyRef = nil
        }
        let raw = UserDefaults.standard.string(forKey: Self.settingKey) ?? QuickCaptureShortcut.optSpace.rawValue
        let chosen = QuickCaptureShortcut(rawValue: raw) ?? .optSpace
        guard let combo = chosen.keyCombo else { return }
        let hotKeyID = EventHotKeyID(signature: OSType(0x5054504C), id: 1) // 'PTPL'
        var ref: EventHotKeyRef?
        if RegisterEventHotKey(combo.keyCode, combo.modifiers, hotKeyID,
                               GetApplicationEventTarget(), 0, &ref) == noErr {
            hotKeyRef = ref
        }
    }

    func toggle() {
        if let p = panel, p.isVisible && p.isKeyWindow {
            close(restoreFocus: true)
        } else {
            show()
        }
    }

    func show() {
        let front = NSWorkspace.shared.frontmostApplication
        if front?.bundleIdentifier != Bundle.main.bundleIdentifier {
            previousApp = front
        }

        if panel == nil {
            let p = QuickCapturePanel()
            p.onCancel = { [weak self] in self?.close(restoreFocus: true) }
            p.contentView = NSHostingView(rootView: QuickCaptureView())
            NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: p, queue: .main) { [weak self] _ in
                self?.panel?.orderOut(nil)
            }
            panel = p
        }

        guard let p = panel else { return }
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        if let sf = screen?.visibleFrame {
            let x = sf.midX - p.frame.width / 2
            let y = sf.minY + sf.height * 0.62
            p.setFrameOrigin(NSPoint(x: x, y: y))
        }

        p.orderFrontRegardless()
        NSRunningApplication.current.activate(options: [.activateIgnoringOtherApps])
        NSApp.activate(ignoringOtherApps: true)
        p.makeKeyAndOrderFront(nil)
        focusTrigger += 1
    }

    func close(restoreFocus: Bool) {
        panel?.orderOut(nil)
        if restoreFocus, let prev = previousApp, !prev.isTerminated {
            prev.activate()
        }
        previousApp = nil
    }
}

struct QuickCaptureView: View {
    @ObservedObject var controller = QuickCaptureController.shared
    @LocalState private var target: QuickCaptureTarget = .today
    @LocalState private var text = ""
    @LocalState private var urgency: TaskUrgency = .high
    @LocalState private var hour = -1   // -1 表示全天（随心办）
    @FocusState private var inputFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // 顶部目标切换栏
            HStack(spacing: 8) {
                Image(systemName: "bolt.fill")
                    .foregroundStyle(.orange)
                Text(L("qc.title"))
                    .font(.subheadline.bold())

                Spacer()

                Picker("", selection: $target) {
                    ForEach(QuickCaptureTarget.allCases) { t in
                        Label(t.title, systemImage: t.icon).tag(t)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 340)
            }

            // 输入区域
            if target == .today || target == .backlog {
                HStack(spacing: 8) {
                    UrgencyQuickMenu(urgency: $urgency)

                    TextField(target == .today ? L("qc.placeholder.today") : L("qc.placeholder.backlog"), text: $text)
                        .textFieldStyle(.plain)
                        .font(.title3)
                        .focused($inputFocused)
                        .onSubmit { submit() }

                    if target == .today {
                        Picker("", selection: $hour) {
                            Text(L("today.allDay")).tag(-1)
                            ForEach(0..<24, id: \.self) { h in Text(String(format: "%02d:00", h)).tag(h) }
                        }
                        .labelsHidden()
                        .frame(width: 88)
                    }
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color(nsColor: .textBackgroundColor)))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.orange.opacity(0.35), lineWidth: 1))
            } else {
                ZStack(alignment: .topLeading) {
                    TextEditor(text: $text)
                        .font(.body)
                        .scrollContentBackground(.hidden)
                        .padding(6)
                        .focused($inputFocused)
                    if text.isEmpty {
                        Text(target == .memo ? L("qc.placeholder.memo") : L("qc.placeholder.journal"))
                            .foregroundStyle(.tertiary)
                            .padding(.horizontal, 11).padding(.vertical, 8)
                            .allowsHitTesting(false)
                    }
                }
                .frame(height: 86)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color(nsColor: .textBackgroundColor)))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.orange.opacity(0.35), lineWidth: 1))
            }

            // 底部提示与操作
            HStack {
                Text((target == .today || target == .backlog) ? L("qc.hint.single") : L("qc.hint.multi"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button(L("common.cancel")) {
                    controller.close(restoreFocus: true)
                }
                .controlSize(.small)

                Button(L("common.save")) {
                    submit()
                }
                .controlSize(.small)
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.return, modifiers: (target == .memo || target == .journal) ? [.command] : [])
                .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(16)
        .frame(width: 540)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(.regularMaterial)
                .shadow(color: .black.opacity(0.22), radius: 14, y: 6)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.primary.opacity(0.12), lineWidth: 1)
        )
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { inputFocused = true }
        }
        .onChange(of: controller.focusTrigger) { _, _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { inputFocused = true }
        }
    }

    private func submit() {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let store = PlannerStore.shared

        switch target {
        case .today:
            store.addTask(trimmed, day: Day.today,
                          startMinute: hour >= 0 ? hour * 60 : nil,
                          durationMinutes: 60,
                          urgencyColor: urgency.rawValue)
        case .backlog:
            store.addTask(trimmed, day: nil, urgencyColor: urgency.rawValue)
        case .memo:
            let id = store.addMemo()
            let lines = trimmed.components(separatedBy: "\n")
            if lines.count > 1 {
                store.memoBinding(id, \.title).wrappedValue = lines[0]
                store.memoBinding(id, \.body).wrappedValue = lines.dropFirst().joined(separator: "\n")
            } else {
                store.memoBinding(id, \.title).wrappedValue = trimmed
            }
        case .journal:
            store.appendJournalEntry(trimmed, for: Day.today)
        }

        text = ""
        controller.close(restoreFocus: true)

        let pet = PetModel.shared
        pet.jumpCount += 1
        pet.emit("✨", count: 2)
        pet.say(L("qc.savedPet"), seconds: 2.5)
    }
}
