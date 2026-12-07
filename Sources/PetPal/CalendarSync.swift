import AppKit
import EventKit
import SwiftUI

struct SystemCalendarEvent: Identifiable, Equatable {
    let id: String
    let title: String
    let calendarTitle: String
    let color: Color
    let isAllDay: Bool
    let startMinute: Int?
    let durationMinutes: Int
    let location: String?

    var endMinute: Int? { startMinute.map { min(24 * 60, $0 + max(5, durationMinutes)) } }

    static func == (lhs: SystemCalendarEvent, rhs: SystemCalendarEvent) -> Bool {
        lhs.id == rhs.id && lhs.startMinute == rhs.startMinute && lhs.durationMinutes == rhs.durationMinutes && lhs.title == rhs.title
    }
}

/// 读取 macOS 系统日历（EventKit），同步展示在今日时间轴、钟表视图与月历中，并提供会前提醒
final class SystemCalendarManager: ObservableObject {
    static let shared = SystemCalendarManager()
    static let enabledKey = "syncSystemCalendar"

    @Published var isEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isEnabled, forKey: Self.enabledKey)
            cache.removeAll()
            if isEnabled { requestAccessIfNeeded() }
            revision += 1
        }
    }
    @Published private(set) var authStatus: EKAuthorizationStatus
    @Published private(set) var revision = 0

    private let store = EKEventStore()
    private var cache: [String: [SystemCalendarEvent]] = [:]
    private var notifiedMeetings: Set<String> = []

    private init() {
        isEnabled = UserDefaults.standard.bool(forKey: Self.enabledKey)
        authStatus = EKEventStore.authorizationStatus(for: .event)

        NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: store, queue: .main) { [weak self] _ in
            self?.reload()
        }
        if isEnabled {
            requestAccessIfNeeded()
        }
    }

    var hasAccess: Bool {
        if #available(macOS 14.0, *) {
            return authStatus == .fullAccess || authStatus == .authorized
        }
        return authStatus == .authorized
    }

    var isDenied: Bool {
        authStatus == .denied || authStatus == .restricted
    }

    func reload() {
        authStatus = EKEventStore.authorizationStatus(for: .event)
        cache.removeAll()
        revision += 1
    }

    func requestAccessIfNeeded() {
        authStatus = EKEventStore.authorizationStatus(for: .event)
        if hasAccess {
            cache.removeAll()
            revision += 1
            return
        }
        guard authStatus == .notDetermined else { return }

        store.requestFullAccessToEvents { [weak self] granted, _ in
            DispatchQueue.main.async {
                guard let self else { return }
                self.authStatus = EKEventStore.authorizationStatus(for: .event)
                if !granted {
                    self.isEnabled = false
                }
                self.cache.removeAll()
                self.revision += 1
            }
        }
    }

    func openSystemPrivacySettings() {
        if let u = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") {
            NSWorkspace.shared.open(u)
        }
    }

    func events(on dayKey: String) -> [SystemCalendarEvent] {
        guard isEnabled, hasAccess else { return [] }
        if let cached = cache[dayKey] { return cached }
        guard let dayStart = Day.date(dayKey) else { return [] }
        let cal = Calendar.current
        let start = cal.startOfDay(for: dayStart)
        guard let end = cal.date(byAdding: .day, value: 1, to: start) else { return [] }

        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        let ekEvents = store.events(matching: predicate)

        let mapped: [SystemCalendarEvent] = ekEvents.compactMap { ev in
            let title = (ev.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let displayTitle = title.isEmpty ? L("syscal.untitled") : title
            let calColor: Color = {
                if let cg = ev.calendar?.cgColor, let ns = NSColor(cgColor: cg) {
                    return Color(nsColor: ns)
                }
                return .teal
            }()
            let uid = "\(ev.eventIdentifier ?? UUID().uuidString)-\(Int(ev.startDate.timeIntervalSince1970))"

            if ev.isAllDay {
                return SystemCalendarEvent(
                    id: uid,
                    title: displayTitle,
                    calendarTitle: ev.calendar?.title ?? "",
                    color: calColor,
                    isAllDay: true,
                    startMinute: nil,
                    durationMinutes: 60,
                    location: ev.location
                )
            } else {
                let clippedStart = max(start, ev.startDate ?? start)
                let clippedEnd = min(end, ev.endDate ?? clippedStart)
                let comps = cal.dateComponents([.hour, .minute], from: clippedStart)
                let sm = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
                let dur = max(10, Int(clippedEnd.timeIntervalSince(clippedStart) / 60.0))
                return SystemCalendarEvent(
                    id: uid,
                    title: displayTitle,
                    calendarTitle: ev.calendar?.title ?? "",
                    color: calColor,
                    isAllDay: false,
                    startMinute: sm,
                    durationMinutes: dur,
                    location: ev.location
                )
            }
        }
        .sorted { ($0.startMinute ?? -1) < ($1.startMinute ?? -1) }

        if cache.count > 90 { cache.removeAll() }
        cache[dayKey] = mapped
        return mapped
    }

    func allDayEvents(on dayKey: String) -> [SystemCalendarEvent] {
        events(on: dayKey).filter(\.isAllDay)
    }

    func timedEvents(on dayKey: String) -> [SystemCalendarEvent] {
        events(on: dayKey).filter { !$0.isAllDay && $0.startMinute != nil }
    }

    /// 系统日历会议的会前 5 分钟 & 到点提醒（同样支持全屏视频置顶唤醒）
    func checkUpcomingMeetings() {
        guard isEnabled, hasAccess else { return }
        let today = Day.today
        let timed = timedEvents(on: today)
        guard !timed.isEmpty else { return }

        let comps = Calendar.current.dateComponents([.hour, .minute, .second], from: Date())
        let nowSec = (comps.hour ?? 0) * 3600 + (comps.minute ?? 0) * 60 + (comps.second ?? 0)

        for ev in timed {
            guard let s = ev.startMinute else { continue }
            let remainSec = s * 60 - nowSec
            if remainSec <= 0 && remainSec >= -90 {
                let tag = "\(today):\(ev.id):now"
                if !notifiedMeetings.contains(tag) {
                    notifiedMeetings.insert(tag)
                    remindMeeting(ev, inMinutes: 0)
                    break
                }
            } else if remainSec <= 300 && remainSec >= 285 {
                let tag = "\(today):\(ev.id):5m"
                if !notifiedMeetings.contains(tag) {
                    notifiedMeetings.insert(tag)
                    remindMeeting(ev, inMinutes: 5)
                    break
                }
            }
        }
    }

    private func remindMeeting(_ ev: SystemCalendarEvent, inMinutes: Int) {
        let timeStr = ev.startMinute.map(Day.formatTime) ?? ""
        let text = inMinutes > 0
            ? L("pet.scheduleSoon", inMinutes, timeStr, "🗓 \(ev.title)")
            : L("pet.scheduleNow", timeStr, "🗓 \(ev.title)")
        let pet = PetModel.shared
        pet.setMood(.alert, for: 8)
        pet.jumpCount += 1
        pet.showMiniToday = false
        pet.say(text, seconds: 20, actions: [
            BubbleAction(title: L("syscal.gotIt")) { [weak pet] in
                pet?.hideBubble()
            },
        ], isReminder: true)
        Notifier.send(title: L("notify.scheduleTitle"),
                      body: "🗓 \(timeStr) · \(ev.title)")
    }
}
