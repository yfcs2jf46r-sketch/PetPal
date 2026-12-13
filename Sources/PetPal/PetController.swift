import AppKit
import Combine
import SwiftUI

/// 透明、无边框、置顶的宠物窗口
final class PetWindow: NSPanel {
    init(size: NSSize) {
        super.init(contentRect: NSRect(origin: .zero, size: size),
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        isMovableByWindowBackground = false
        hidesOnDeactivate = false
    }
    // 桌面宠物悬浮窗本身不含文本输入，设为不抢占 Key/Main 焦点，避免干扰输入法候选框与其它应用焦点
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// 管理宠物窗口：拖动、散步、随机行为、全屏视频自动隐藏与到点置顶提醒
final class PetController {
    static let windowSize = NSSize(width: 320, height: 380)

    let window: PetWindow
    let model = PetModel.shared
    let openPanel: (PanelTab) -> Void

    private var dragStartOrigin: NSPoint?
    private var dragStartMouse: NSPoint?
    private var walkTimer: Timer?
    private var behaviorTimer: Timer?
    private var monitorTimer: Timer?
    private var walkTarget: CGFloat = 0
    private var userHidden = false
    private var hiddenByFullscreen = false
    private var cancellables: Set<AnyCancellable> = []

    init(openPanel: @escaping (PanelTab) -> Void) {
        self.openPanel = openPanel
        window = PetWindow(size: Self.windowSize)
        let hosting = NSHostingView(rootView: PetView(controller: self))
        hosting.sizingOptions = []
        hosting.frame = NSRect(origin: .zero, size: Self.windowSize)
        window.contentView = hosting
        restorePosition()
        window.orderFrontRegardless()

        let bt = Timer(timeInterval: 8, repeats: true) { [weak self] _ in
            self?.randomBehavior()
        }
        RunLoop.main.add(bt, forMode: .common)
        behaviorTimer = bt

        // 每秒检测全屏视频状态与今日定时任务，保证进入/退出全屏与到点提醒都在 1 秒内响应
        let mt = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.tickMonitor()
        }
        RunLoop.main.add(mt, forMode: .common)
        monitorTimer = mt

        let wsnc = NSWorkspace.shared.notificationCenter
        wsnc.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            FullscreenVideoDetector.resetSpaceSession()
            self?.updateFullscreenVisibility()
        }
        wsnc.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] _ in
            self?.updateFullscreenVisibility()
        }

        model.$isReminderActive
            .receive(on: RunLoop.main)
            .sink { [weak self] active in
                self?.handleReminderState(active)
            }
            .store(in: &cancellables)
    }

    // MARK: 显示与全屏视频自动隐藏
    func toggleVisible() {
        if !userHidden && window.isVisible && !hiddenByFullscreen {
            userHidden = true
            window.orderOut(nil)
        } else {
            userHidden = false
            hiddenByFullscreen = false
            showWindowNormally()
        }
    }

    func hideFor(minutes: Int) {
        userHidden = true
        window.orderOut(nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + Double(minutes * 60)) { [weak self] in
            guard let self else { return }
            self.userHidden = false
            self.updateFullscreenVisibility()
            if !self.hiddenByFullscreen {
                self.showWindowNormally()
                self.model.say(L("pet.backFromHide"), seconds: 4)
            }
        }
    }

    private func tickMonitor() {
        PlannerStore.shared.checkUpcomingSchedule()
        PlannerStore.shared.checkUpcomingDDLs()
        SystemCalendarManager.shared.checkUpcomingMeetings()
        updateFullscreenVisibility()
    }

    private func handleReminderState(_ active: Bool) {
        guard !userHidden else { return }
        if active {
            showWindowOnTopForReminder()
        } else {
            updateFullscreenVisibility()
        }
    }

    private func showWindowOnTopForReminder() {
        let wasHiddenOrLow = hiddenByFullscreen || !window.isVisible || window.alphaValue < 1.0 || window.level != .screenSaver
        hiddenByFullscreen = false
        clampInsideScreenForBubble()
        window.isFloatingPanel = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        window.level = .screenSaver
        window.ignoresMouseEvents = false
        window.alphaValue = 1.0
        if wasHiddenOrLow {
            // 强制让 WindowServer 将悬浮面板挂载到当前正在播放的全屏 Space 最顶层
            window.orderOut(nil)
        }
        window.orderFrontRegardless()
    }

    private func showWindowNormally() {
        window.isFloatingPanel = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        window.level = .floating
        window.ignoresMouseEvents = false
        window.alphaValue = 1.0
        if !window.isVisible {
            window.orderFrontRegardless()
        }
    }

    /// 弹出提醒气泡时，若宠物贴边太近导致气泡被屏幕边缘裁切，自动微调到屏幕内
    private func clampInsideScreenForBubble() {
        guard let screen = window.screen ?? NSScreen.main else { return }
        let sf = screen.frame
        var origin = window.frame.origin
        let minX = sf.minX + 8
        let maxX = sf.maxX - Self.windowSize.width - 8
        let minY = sf.minY + 8
        let maxY = sf.maxY - Self.windowSize.height - 8
        let clampedX = min(max(origin.x, minX), maxX)
        let clampedY = min(max(origin.y, minY), maxY)
        if abs(clampedX - origin.x) > 1 || abs(clampedY - origin.y) > 1 {
            origin.x = clampedX
            origin.y = clampedY
            window.setFrameOrigin(origin)
        }
    }

    private func updateFullscreenVisibility() {
        guard !userHidden else { return }

        // 有事项到点或久坐提醒激活时：强制浮于屏幕最上层（覆盖全屏视频）
        if model.isReminderActive {
            if window.level != .screenSaver || window.alphaValue < 1.0 || !window.isVisible {
                showWindowOnTopForReminder()
            }
            return
        }

        let hideEnabled = UserDefaults.standard.bool(forKey: Settings.autoHideFullscreenVideo)
        let watchingFullscreenVideo = hideEnabled && FullscreenVideoDetector.isFullscreenVideoActive(on: window.screen)

        if watchingFullscreenVideo {
            if !hiddenByFullscreen || window.alphaValue > 0.01 {
                hiddenByFullscreen = true
                stopWalking()
                model.showMiniToday = false
                model.hideBubble()
                // 使用 alpha=0 + 鼠标穿透而非 orderOut，保持挂载在全屏 Space 上，以便提醒到来时 100% 瞬间浮现最顶层
                window.level = .floating
                window.ignoresMouseEvents = true
                window.alphaValue = 0.0
            }
        } else {
            if hiddenByFullscreen || window.alphaValue < 1.0 || !window.isVisible || window.level != .floating || window.ignoresMouseEvents {
                hiddenByFullscreen = false
                showWindowNormally()
            }
        }
    }

    // MARK: 位置
    private func restorePosition() {
        let d = UserDefaults.standard
        if d.object(forKey: "petX") != nil {
            let p = NSPoint(x: d.double(forKey: "petX"), y: d.double(forKey: "petY"))
            if NSScreen.screens.contains(where: { $0.frame.insetBy(dx: -50, dy: -50).contains(p) }) {
                window.setFrameOrigin(p)
                return
            }
        }
        let vf = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        window.setFrameOrigin(NSPoint(x: vf.maxX - Self.windowSize.width - 40, y: vf.minY))
    }

    func savePosition() {
        UserDefaults.standard.set(window.frame.origin.x, forKey: "petX")
        UserDefaults.standard.set(window.frame.origin.y, forKey: "petY")
    }

    // MARK: 拖动
    func dragChanged() {
        guard !hiddenByFullscreen else { return }
        stopWalking()
        let mouse = NSEvent.mouseLocation
        if dragStartOrigin == nil {
            dragStartOrigin = window.frame.origin
            dragStartMouse = mouse
            model.hideBubble()
        }
        guard let o = dragStartOrigin, let m = dragStartMouse else { return }
        window.setFrameOrigin(NSPoint(x: o.x + mouse.x - m.x, y: o.y + mouse.y - m.y))
    }

    func dragEnded() {
        guard dragStartOrigin != nil else { return }
        dragStartOrigin = nil
        dragStartMouse = nil
        savePosition()
        model.jumpCount += 1
    }

    // MARK: 散步与随机行为
    private func randomBehavior() {
        if !userHidden && model.bubble == nil {
            model.eveningCheckIfNeeded()
        }
        guard window.isVisible, !hiddenByFullscreen, model.mood == .idle,
              dragStartOrigin == nil, model.bubble == nil, !model.showMiniToday else { return }
        let r = Double.random(in: 0..<1)
        if r < 0.35 && UserDefaults.standard.bool(forKey: Settings.walkEnabled) {
            startWalking()
        } else if r < 0.42 && UserDefaults.standard.bool(forKey: Settings.chatterEnabled) {
            model.randomChatter()
        }
    }

    func startWalking() {
        guard let screen = window.screen ?? NSScreen.main else { return }
        let vf = screen.visibleFrame
        let x = window.frame.origin.x
        let distance = CGFloat.random(in: 80...260)
        var dir: CGFloat = Bool.random() ? 1 : -1
        let minX = vf.minX - 40, maxX = vf.maxX - Self.windowSize.width + 40
        if x + dir * distance > maxX || x + dir * distance < minX { dir = -dir }
        walkTarget = min(max(x + dir * distance, minX), maxX)
        model.facingLeft = dir < 0
        model.setMood(.walking)
        walkTimer?.invalidate()
        walkTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
            self?.walkStep()
        }
    }

    private func walkStep() {
        let x = window.frame.origin.x
        let step: CGFloat = 1.2
        if abs(walkTarget - x) <= step || model.mood != .walking {
            stopWalking()
            savePosition()
            return
        }
        window.setFrameOrigin(NSPoint(x: x + (walkTarget > x ? step : -step), y: window.frame.origin.y))
    }

    func stopWalking() {
        walkTimer?.invalidate()
        walkTimer = nil
        if model.mood == .walking { model.setMood(.idle) }
    }
}
