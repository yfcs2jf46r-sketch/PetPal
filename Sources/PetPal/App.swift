import AppKit
import SwiftUI
import UserNotifications

@main
enum PetPalMain {
    static let delegate = AppDelegate()
    static func main() {
        let app = NSApplication.shared
        app.delegate = delegate
        // 使用标准 .regular 应用策略（不设置 LSUIElement），确保：
        // 1. 中文输入法（系统拼音 / 搜狗等）候选词框在所有输入框中 100% 正常显示；
        // 2. 主面板遵循标准 macOS 窗口前后层级，点击其它应用时自动退到后方。
        app.setActivationPolicy(.regular)
        app.run()
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, UNUserNotificationCenterDelegate {
    var petController: PetController!
    var statusItem: NSStatusItem!
    var panelWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        Settings.registerDefaults()
        AIImageGenerator.registerDefaults()
        AIChatClient.registerDefaults()
        setupMainMenu()
        if Notifier.available {
            UNUserNotificationCenter.current().delegate = self
        }
        petController = PetController(openPanel: { [weak self] tab in self?.openPanel(tab) })
        setupStatusItem()
        observeExternalAppActivation()
        QuickCaptureController.shared.start()
        PetVFXEngine.shared.start()
        ScreenTimeTracker.shared.start()
        Notifier.requestAuthorization()
        PetModel.shared.greet()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openPanel(PanelState.shared.tab ?? .today)
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        ScreenTimeTracker.shared.save()
        PlannerStore.shared.saveNow()
        petController.savePosition()
    }

    // MARK: 主面板
    func openPanel(_ tab: PanelTab) {
        PanelState.shared.tab = tab
        if panelWindow == nil {
            // 默认尺寸：侧栏 + 今日内容 + 待办池 都能完整展开，且不超过当前屏幕可用区域
            let visible = NSScreen.main?.visibleFrame.size ?? NSSize(width: 1440, height: 900)
            let width = min(1280, visible.width - 40)
            let height = min(820, visible.height - 40)
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: height),
                             styleMask: [.titled, .closable, .miniaturizable, .resizable],
                             backing: .buffered, defer: false)
            w.title = "PetPal"
            w.isReleasedWhenClosed = false
            w.hidesOnDeactivate = false
            w.contentView = NSHostingView(rootView: MainPanelView())
            w.level = .normal
            w.collectionBehavior = [.managed, .participatesInCycle, .fullScreenPrimary]
            w.center()
            w.setFrameAutosaveName("PetPalMainPanel")   // 记住你手动调整后的大小和位置
            panelWindow = w
        }
        NSRunningApplication.current.activate(options: [.activateIgnoringOtherApps])
        NSApp.activate(ignoringOtherApps: true)
        panelWindow?.level = .normal
        panelWindow?.makeKeyAndOrderFront(nil)
    }

    /// 当用户点击切换到其它普通应用（尤其当对方处于 macOS 全屏独立空间时，全屏背景无法浮到同空间普通窗口之上），
    /// 若检测到主面板仍遮挡在当前活跃应用窗口前方，则自动收起主面板，绝不挡住正在使用的软件。
    private func observeExternalAppActivation() {
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let self,
                  let panel = self.panelWindow,
                  panel.isVisible,
                  let other = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  other.processIdentifier != ProcessInfo.processInfo.processIdentifier,
                  other.activationPolicy == .regular else { return }

            let panelNum = panel.windowNumber
            let otherPID = other.processIdentifier
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
                guard let self,
                      let panel = self.panelWindow,
                      panel.isVisible,
                      !NSApp.isActive else { return }
                if Self.isWindow(panelNum, orderedAboveApp: otherPID) {
                    panel.orderOut(nil)
                }
            }
        }
    }

    private static func isWindow(_ windowNumber: Int, orderedAboveApp pid: pid_t) -> Bool {
        guard windowNumber > 0,
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        else { return false }
        var myIndex: Int?
        var otherIndex: Int?
        for (idx, info) in list.enumerated() {
            if myIndex == nil, (info[kCGWindowNumber as String] as? Int) == windowNumber {
                myIndex = idx
            }
            if otherIndex == nil,
               (info[kCGWindowOwnerPID as String] as? pid_t) == pid,
               (info[kCGWindowLayer as String] as? Int) == 0,
               let bounds = info[kCGWindowBounds as String] as? [String: Any],
               let w = bounds["Width"] as? Double,
               let h = bounds["Height"] as? Double,
               w >= 360, h >= 240 {
                otherIndex = idx
            }
            if myIndex != nil && otherIndex != nil { break }
        }
        if let m = myIndex, let o = otherIndex {
            return m < o
        }
        return false
    }

    // MARK: 菜单栏
    /// 菜单栏 App 没有主菜单时 ⌘C / ⌘V / ⌘A 等快捷键无效，这里补上隐藏的「编辑」菜单
    func setupMainMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Quit PetPal", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        main.addItem(appItem)

        let editItem = NSMenuItem()
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        let redo = edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        edit.addItem(.separator())
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit
        main.addItem(editItem)

        let windowItem = NSMenuItem()
        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        windowItem.submenu = windowMenu
        main.addItem(windowItem)

        NSApp.mainMenu = main
    }
    func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "🐾"
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    // 每次打开菜单时按当前语言重建
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.addItem(item(L("menu.togglePet"), #selector(togglePet), "p"))
        menu.addItem(item(L("menu.quickCapture"), #selector(openQuickCapture), ""))
        menu.addItem(.separator())
        menu.addItem(item(L("menu.today"), #selector(openToday), "t"))
        menu.addItem(item(L("menu.week"), #selector(openWeek), ""))
        menu.addItem(item(L("menu.ddl"), #selector(openDDL), "d"))
        menu.addItem(item(L("menu.goals"), #selector(openGoals), ""))
        menu.addItem(item(L("menu.aiAssistant"), #selector(openAIAssistant), ""))
        menu.addItem(item(L("menu.memo"), #selector(openMemo), ""))
        menu.addItem(item(L("menu.history"), #selector(openHistory), ""))
        menu.addItem(.separator())
        menu.addItem(item(L("menu.petLook"), #selector(openPet), ""))
        menu.addItem(item(L("menu.vfx"), #selector(openVFX), ""))
        menu.addItem(item(L("menu.screenTime"), #selector(openScreenTime), ""))
        menu.addItem(item(L("menu.settings"), #selector(openSettings), ","))
        menu.addItem(.separator())
        menu.addItem(item(L("menu.quit"), #selector(quit), "q"))
    }

    private func item(_ title: String, _ sel: Selector, _ key: String) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: sel, keyEquivalent: key)
        i.target = self
        return i
    }

    @objc func togglePet() { petController.toggleVisible() }
    @objc func openQuickCapture() { QuickCaptureController.shared.show() }
    @objc func openToday() { openPanel(.today) }
    @objc func openWeek() { openPanel(.week) }
    @objc func openDDL() { openPanel(.ddl) }
    @objc func openGoals() { openPanel(.goals) }
    @objc func openAIAssistant() { openPanel(.aiAssistant) }
    @objc func openMemo() { openPanel(.memo) }
    @objc func openHistory() { openPanel(.history) }
    @objc func openPet() { openPanel(.pet) }
    @objc func openVFX() { openPanel(.vfx) }
    @objc func openScreenTime() { openPanel(.screenTime) }
    @objc func openSettings() { openPanel(.settings) }
    @objc func quit() { NSApp.terminate(nil) }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }
}
