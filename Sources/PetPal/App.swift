import AppKit
import SwiftUI
import UserNotifications

@main
enum PetPalMain {
    static let delegate = AppDelegate()
    static func main() {
        let app = NSApplication.shared
        app.delegate = delegate
        app.setActivationPolicy(.accessory)   // 不在 Dock 显示，只在菜单栏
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
        QuickCaptureController.shared.start()
        ScreenTimeTracker.shared.start()
        Notifier.requestAuthorization()
        PetModel.shared.greet()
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
            w.contentView = NSHostingView(rootView: MainPanelView())
            w.level = .normal
            w.collectionBehavior = [.managed, .participatesInCycle, .fullScreenPrimary]
            w.center()
            w.setFrameAutosaveName("PetPalMainPanel")   // 记住你手动调整后的大小和位置
            NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: w, queue: .main) { _ in
                // 面板关闭后回到「只在菜单栏」模式
                NSApp.setActivationPolicy(.accessory)
            }
            panelWindow = w
        }
        // 菜单栏 App（accessory）的窗口在全屏空间里会被系统当作浮层一直盖在最上面，
        // 打开面板时临时切成普通 App，让它和其它窗口一样正常前后切换（Dock 中暂时显示图标）
        if NSApp.activationPolicy() != .regular {
            NSApp.setActivationPolicy(.regular)
        }
        NSApp.activate(ignoringOtherApps: true)
        panelWindow?.makeKeyAndOrderFront(nil)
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
        menu.addItem(item(L("menu.goals"), #selector(openGoals), ""))
        menu.addItem(item(L("menu.aiAssistant"), #selector(openAIAssistant), ""))
        menu.addItem(item(L("menu.memo"), #selector(openMemo), ""))
        menu.addItem(item(L("menu.history"), #selector(openHistory), ""))
        menu.addItem(.separator())
        menu.addItem(item(L("menu.petLook"), #selector(openPet), ""))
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
    @objc func openGoals() { openPanel(.goals) }
    @objc func openAIAssistant() { openPanel(.aiAssistant) }
    @objc func openMemo() { openPanel(.memo) }
    @objc func openHistory() { openPanel(.history) }
    @objc func openPet() { openPanel(.pet) }
    @objc func openScreenTime() { openPanel(.screenTime) }
    @objc func openSettings() { openPanel(.settings) }
    @objc func quit() { NSApp.terminate(nil) }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }
}
