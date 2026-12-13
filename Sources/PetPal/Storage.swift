import Foundation
import UserNotifications

enum Storage {
    static let dir: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let u = base.appendingPathComponent("PetPal", isDirectory: true)
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }()

    static var petImageURL: URL { dir.appendingPathComponent("pet.png") }

    static func load<T: Decodable>(_ type: T.Type, from name: String) -> T? {
        guard let data = try? Data(contentsOf: dir.appendingPathComponent(name)) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    static func save<T: Encodable>(_ value: T, to name: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        try? data.write(to: dir.appendingPathComponent(name), options: .atomic)
    }
}

enum Settings {
    static let reminderMinutes = "reminderMinutes"
    static let walkEnabled = "walkEnabled"
    static let notifyEnabled = "notifyEnabled"
    static let chatterEnabled = "chatterEnabled"
    static let autoHideFullscreenVideo = "autoHideFullscreenVideo"
    static let petSize = "petSize"
    static let petEmoji = "petEmoji"
    static let ddlAlertEnabled = "ddlAlertEnabled"

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            reminderMinutes: 45,
            walkEnabled: true,
            notifyEnabled: true,
            chatterEnabled: true,
            autoHideFullscreenVideo: true,
            petSize: 150.0,
            petEmoji: "🐱",
            ddlAlertEnabled: true,
        ])
    }
}

enum Notifier {
    static var available: Bool { Bundle.main.bundleIdentifier != nil }

    static func requestAuthorization() {
        guard available else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    static func send(title: String, body: String) {
        guard available, UserDefaults.standard.bool(forKey: Settings.notifyEnabled) else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let req = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(req)
    }
}

func formatDuration(_ seconds: Int) -> String {
    let h = seconds / 3600, m = (seconds % 3600) / 60
    if h > 0 { return L("dur.hm", h, m) }
    return L("dur.m", m)
}
