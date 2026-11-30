import Foundation

/// Where the app keeps its JSON files (~/Library/Application Support/MochiTime) and the two rules every store shares:
/// writes are atomic, and a file that cannot be read is set aside instead of being overwritten.
enum JSONFile {
    static func url(_ name: String) -> URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("MochiTime", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent(name)
    }

    static func save<T: Encodable>(_ value: T, to url: URL) {
        if let data = try? JSONEncoder().encode(value) { try? data.write(to: url, options: .atomic) }
    }

    /// Reads `url`. `nil` means there is no file; `.some(nil)` means the file is there but unreadable
    /// (it is then moved to `<name>.bak`, replacing an older backup).
    static func load<T: Decodable>(_ type: T.Type, from url: URL) -> T?? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        if let value = try? JSONDecoder().decode(T.self, from: data) { return .some(value) }
        let backup = url.appendingPathExtension("bak")
        try? FileManager.default.removeItem(at: backup)
        try? FileManager.default.moveItem(at: url, to: backup)
        return .some(nil)
    }
}
