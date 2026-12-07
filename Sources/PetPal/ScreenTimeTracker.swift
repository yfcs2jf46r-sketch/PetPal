import AppKit
import CoreGraphics

struct DayRecord: Codable {
    var total: Int = 0                  // 秒
    var apps: [String: Int] = [:]       // App 名称 -> 秒
    var breaks: Int = 0                 // 完成的休息次数
}

/// 统计屏幕使用时长，并在连续使用过久时提醒休息
final class ScreenTimeTracker: ObservableObject {
    static let shared = ScreenTimeTracker()

    static let tick = 5                 // 采样间隔（秒）
    static let idleThreshold = 120.0    // 超过 2 分钟无操作视为离开
    static let breakThreshold = 300.0   // 离开 5 分钟算一次有效休息

    @Published private(set) var records: [String: DayRecord]
    @Published private(set) var continuousSeconds = 0
    @Published private(set) var isAway = false

    private var timer: Timer?
    private var lastReminderAt: Int?
    private var ticksSinceSave = 0

    private init() {
        records = Storage.load([String: DayRecord].self, from: "screentime.json") ?? [:]
    }

    var reminderSeconds: Int { max(1, UserDefaults.standard.integer(forKey: Settings.reminderMinutes)) * 60 }
    var today: DayRecord { records[Self.key(Date())] ?? DayRecord() }
    var secondsUntilReminder: Int { max(0, reminderSeconds - continuousSeconds) }

    static func key(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    func start() {
        let t = Timer(timeInterval: TimeInterval(Self.tick), repeats: true) { [weak self] _ in self?.sample() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func sample() {
        let anyEvent = CGEventType(rawValue: ~0)!
        let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyEvent)
        let watchingVideo = FullscreenVideoDetector.isPlayingVideoAssertionActive(frontPID: nil)
        let pet = PetModel.shared

        if idle < Self.idleThreshold || watchingVideo {
            if isAway { isAway = false }
            if pet.mood == .sleeping { pet.wakeUp() }
            let k = Self.key(Date())
            var rec = records[k] ?? DayRecord()
            rec.total += Self.tick
            if let app = NSWorkspace.shared.frontmostApplication?.localizedName {
                rec.apps[app, default: 0] += Self.tick
            }
            records[k] = rec
            continuousSeconds += Self.tick
            checkReminder()
        } else {
            isAway = true
            if idle >= Self.breakThreshold {
                if continuousSeconds >= 10 * 60 {
                    let k = Self.key(Date())
                    records[k, default: DayRecord()].breaks += 1
                    if lastReminderAt != nil {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { pet.praiseBreak() }
                    }
                }
                continuousSeconds = 0
                lastReminderAt = nil
                pet.fallAsleep()
            }
        }

        ticksSinceSave += 1
        if ticksSinceSave >= 12 { save() }
    }

    private func checkReminder() {
        guard continuousSeconds >= reminderSeconds else { return }
        if let last = lastReminderAt, continuousSeconds - last < 5 * 60 { return }   // 5 分钟后再提醒
        lastReminderAt = continuousSeconds
        let minutes = continuousSeconds / 60
        PetModel.shared.remindBreak(minutes: minutes)
        Notifier.send(title: L("notify.title"), body: L("notify.body", minutes))
    }

    /// 用户手动表示已经休息过
    func markBreakTaken() {
        records[Self.key(Date()), default: DayRecord()].breaks += 1
        continuousSeconds = 0
        lastReminderAt = nil
        PetModel.shared.praiseBreak()
        save()
    }

    func save() {
        ticksSinceSave = 0
        Storage.save(records, to: "screentime.json")
    }

    /// 最近 n 天（含今天）的总时长
    func recentDays(_ n: Int = 7) -> [(date: Date, seconds: Int)] {
        let cal = Calendar.current
        return (0..<n).reversed().compactMap { offset in
            guard let d = cal.date(byAdding: .day, value: -offset, to: Date()) else { return nil }
            return (d, records[Self.key(d)]?.total ?? 0)
        }
    }
}
