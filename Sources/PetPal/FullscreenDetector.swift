import AppKit
import CoreGraphics
import IOKit.pwr_mgt

/// 精准检测「视频全屏播放」：普通桌面、全屏浏览网页均保持宠物悬浮显示，仅在视频全屏播放时隐藏
enum FullscreenVideoDetector {
    private static var pidBundleCache: [pid_t: String] = [:]
    private static var lastVideoActiveAt: Date?
    private static var activeVideoWinID: CGWindowID?

    static func resetSpaceSession() {
        lastVideoActiveAt = nil
        activeVideoWinID = nil
    }

    private static let mediaPlayerBundles: Set<String> = [
        "com.apple.QuickTimePlayerX",
        "com.apple.TV",
        "com.colliderli.iina",
        "org.videolan.vlc",
        "io.mpv",
        "tv.danmaku.bili",
        "com.bilibili.bilibiliPC",
        "com.tencent.tenvideo",
        "com.iqiyi.player",
        "com.firecore.infuse",
    ]

    private static let systemBundles: Set<String> = [
        "com.apple.finder",
        "com.apple.dock",
        "com.apple.controlcenter",
        "com.apple.systemuiserver",
        "com.apple.notificationcenterui",
        "com.apple.Wallpaper",
        "com.apple.WindowManager",
    ]

    private static func bundleID(for pid: pid_t) -> String? {
        if let cached = pidBundleCache[pid] { return cached.isEmpty ? nil : cached }
        if pidBundleCache.count > 256 { pidBundleCache.removeAll() }
        let bid = NSRunningApplication(processIdentifier: pid)?.bundleIdentifier ?? ""
        pidBundleCache[pid] = bid
        return bid.isEmpty ? nil : bid
    }

    /// 系统中是否有正在播放视频的防显示器休眠断言（排除微信后台常驻断言）
    static func isPlayingVideoAssertionActive(frontPID: pid_t?) -> Bool {
        var assertionsByPID: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsByProcess(&assertionsByPID) == kIOReturnSuccess,
              let dict = assertionsByPID?.takeRetainedValue() as? [Int: [[String: Any]]] else {
            return false
        }

        let displayTypes: Set<String> = [
            "PreventUserIdleDisplaySleep",
            "NoDisplaySleepAssertion",
            "PreventDisplaySleep",
        ]
        let videoKeywords = ["video", "media", "playback", "webkit", "avkit", "playing", "bili", "iina", "vlc"]

        for (rawPID, list) in dict {
            let pid = pid_t(rawPID)
            let bid = (bundleID(for: pid) ?? "").lowercased()

            for item in list {
                let type = item["AssertionTrueType"] as? String ?? item["AssertType"] as? String ?? ""
                guard displayTypes.contains(type) else { continue }

                let name = (item["AssertName"] as? String ?? "").lowercased()
                let proc = (item["Process Name"] as? String ?? "").lowercased()

                if bid == "com.tencent.xinwechat" && name.contains("wechat working") {
                    continue
                }

                if videoKeywords.contains(where: { name.contains($0) || proc.contains($0) || bid.contains($0) }) {
                    return true
                }
                if let fp = frontPID, pid == fp, type == "PreventUserIdleDisplaySleep" {
                    return true
                }
            }
        }
        return false
    }

    /// 判断宠物所在屏幕当前是否处于「视频全屏」状态
    static func isFullscreenVideoActive(on petScreen: NSScreen?) -> Bool {
        guard let screen = petScreen ?? NSScreen.main else { return false }
        guard let frontApp = NSWorkspace.shared.frontmostApplication else { return false }
        let frontPID = frontApp.processIdentifier
        let frontBundle = frontApp.bundleIdentifier ?? ""
        let myBundle = Bundle.main.bundleIdentifier ?? "com.xuclaire.petpal"

        if frontBundle == myBundle || systemBundles.contains(frontBundle) {
            resetSpaceSession()
            return false
        }

        let screenFrame = screen.frame
        let primaryH = NSScreen.screens.first { $0.frame.origin == .zero }?.frame.height ?? screenFrame.height

        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] else {
            return false
        }

        var hasDesktopIconOrDockLayer = false
        var frontFullscreenWinID: CGWindowID?
        var frontHasBorderlessFullFrame = false
        var hasBrowserAddressToolbar = false

        for w in list {
            let alpha = w[kCGWindowAlpha as String] as? Double ?? 1.0
            guard alpha > 0.01 else { continue }
            let pid = pid_t(w[kCGWindowOwnerPID as String] as? Int32 ?? 0)
            let layer = w[kCGWindowLayer as String] as? Int ?? 0
            guard let b = w[kCGWindowBounds as String] as? [String: Any],
                  let cgRect = CGRect(dictionaryRepresentation: b as CFDictionary) else { continue }
            let cocoaRect = CGRect(x: cgRect.origin.x, y: primaryH - cgRect.maxY,
                                   width: cgRect.width, height: cgRect.height)
            guard cocoaRect.intersects(screenFrame) else { continue }

            let bid = bundleID(for: pid) ?? ""

            // 普通桌面 Space 存在访达桌面层（layer < 0）或程序坞桌面层（com.apple.dock, layer == 20）
            if (bid == "com.apple.finder" && layer < 0) || (bid == "com.apple.dock" && layer == 20) {
                hasDesktopIconOrDockLayer = true
                continue
            }

            guard layer == 0, pid == frontPID, !systemBundles.contains(bid), bid != myBundle else { continue }

            let winID = CGWindowID(w[kCGWindowNumber as String] as? UInt32 ?? 0)
            if cocoaRect.width >= screenFrame.width - 4 && cocoaRect.height >= screenFrame.height - 4 {
                frontHasBorderlessFullFrame = true
                frontFullscreenWinID = winID
            } else if cocoaRect.width >= screenFrame.width - 4 && cocoaRect.height >= screenFrame.height - 50 {
                frontFullscreenWinID = winID
            } else if cocoaRect.width >= screenFrame.width - 4
                        && cgRect.height >= 45 && cgRect.height <= 160
                        && cgRect.minY >= 0 && cgRect.minY <= 60 {
                // 浏览器处于普通网页全屏时顶部的标签栏+地址栏窗口（如 Safari 90pt 工具栏）；纯视频全屏时不存在该窗口
                hasBrowserAddressToolbar = true
            }
        }

        let isFullscreenSpace = !hasDesktopIconOrDockLayer && (frontFullscreenWinID != nil)
        let inAnyFullscreen = isFullscreenSpace || frontHasBorderlessFullFrame

        // 不在全屏，或者当前带有浏览器网页标签/地址栏（说明只是全屏看网页、没有点视频全屏）→ 保持宠物悬浮显示！
        guard inAnyFullscreen && !hasBrowserAddressToolbar else {
            resetSpaceSession()
            return false
        }

        // 1. 独立视频播放器软件（QuickTime / IINA / VLC / B站客户端等）全屏时直接隐藏
        if mediaPlayerBundles.contains(frontBundle) {
            if let wid = frontFullscreenWinID { activeVideoWinID = wid }
            return true
        }

        // 2. 浏览器等应用：只有「纯全屏（无地址栏）」且「正在播放视频」时才隐藏；普通打开网页绝不隐藏
        let playingVideo = isPlayingVideoAssertionActive(frontPID: frontPID)
        if playingVideo {
            lastVideoActiveAt = Date()
            activeVideoWinID = frontFullscreenWinID
            return true
        }

        // 短暂缓冲防抖（3 秒内不闪烁；一旦切回普通网页或关掉视频即恢复悬浮显示）
        if let wid = frontFullscreenWinID, activeVideoWinID == wid,
           let lastAt = lastVideoActiveAt, Date().timeIntervalSince(lastAt) < 3.0 {
            return true
        }

        return false
    }
}
