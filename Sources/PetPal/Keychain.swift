import Foundation

/// 把 API Key 保存在本机专属文件中（仅当前用户可读写），避免非开发者证书签名导致每次打开设置都弹出系统钥匙串密码框
enum Keychain {
    private static let lock = NSLock()
    private static let fileURL = Storage.dir.appendingPathComponent("keys.json")
    private static var cache: [String: String]?

    private static func loadMap() -> [String: String] {
        if let cache { return cache }
        let map: [String: String]
        if let data = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder().decode([String: String].self, from: data) {
            map = decoded
        } else {
            map = [:]
        }
        cache = map
        return map
    }

    private static func saveMap(_ map: [String: String]) {
        cache = map
        guard let data = try? JSONEncoder().encode(map) else { return }
        try? data.write(to: fileURL, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: fileURL.path)
    }

    static func get(_ account: String) -> String {
        lock.lock()
        defer { lock.unlock() }
        return loadMap()[account] ?? ""
    }

    static func set(_ value: String, for account: String) {
        lock.lock()
        defer { lock.unlock() }
        var map = loadMap()
        if value.isEmpty {
            map.removeValue(forKey: account)
        } else {
            map[account] = value
        }
        saveMap(map)
    }
}
