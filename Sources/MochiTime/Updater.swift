import Foundation
import CryptoKit
import AppKit

/// What `latest.json` in the public releases repo says about the newest build.
struct UpdateInfo: Decodable, Equatable {
    let version: String
    let build: Int
    let url: URL
    let sha256: String
    let notes_vi: String?
    let notes_en: String?
    let notes_zh: String?
    let notes_ko: String?
    let notes_ja: String?
    let notes_th: String?

    /// The release note in the user's language; a language without one reads the English note, then the Vietnamese.
    func notes(for lang: AppLanguage) -> String? {
        let own: String?
        switch lang {
        case .vi: own = notes_vi
        case .en: own = notes_en
        case .zh: own = notes_zh
        case .ko: own = notes_ko
        case .ja: own = notes_ja
        case .th: own = notes_th
        }
        return own ?? notes_en ?? notes_vi
    }
}

enum UpdateError: Error { case badResponse, badChecksum, unzipFailed, notWritable }

/// Checks `latest.json`, downloads the zip, verifies its sha256 and swaps the running .app once the app quits.
enum Updater {
    static let feedURL = URL(string: "https://raw.githubusercontent.com/carterariane20/mochi-time-releases/main/latest.json")!

    static var currentVersion: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0" }
    static var currentBuild: Int { Int(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "") ?? 0 }

    static func fetchLatest() async throws -> UpdateInfo {
        var req = URLRequest(url: feedURL)
        req.cachePolicy = .reloadIgnoringLocalCacheData
        req.timeoutInterval = 15
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw UpdateError.badResponse }
        return try JSONDecoder().decode(UpdateInfo.self, from: data)
    }

    static func isNewer(_ i: UpdateInfo) -> Bool {
        let a = i.version.split(separator: ".").map { Int($0) ?? 0 }
        let b = currentVersion.split(separator: ".").map { Int($0) ?? 0 }
        for k in 0..<max(a.count, b.count) {
            let x = k < a.count ? a[k] : 0, y = k < b.count ? b[k] : 0
            if x != y { return x > y }
        }
        return i.build > currentBuild
    }

    private static func run(_ exe: String, _ args: [String]) -> Int32 {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: exe)
        p.arguments = args
        guard (try? p.run()) != nil else { return -1 }
        p.waitUntilExit()
        return p.terminationStatus
    }

    /// Downloads and verifies the new app, then starts a helper that replaces this app after it quits.
    /// `relaunch` opens the new copy afterwards; without it the swap happens silently at the next quit.
    static func stage(_ info: UpdateInfo, relaunch: Bool) async throws {
        let target = Bundle.main.bundleURL
        guard FileManager.default.isWritableFile(atPath: target.deletingLastPathComponent().path) else { throw UpdateError.notWritable }
        let (tmpZip, resp) = try await URLSession.shared.download(from: info.url)
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw UpdateError.badResponse }
        let digest = SHA256.hash(data: try Data(contentsOf: tmpZip)).map { String(format: "%02x", $0) }.joined()
        guard digest == info.sha256.lowercased() else { throw UpdateError.badChecksum }

        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("MochiTimeUpdate-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let isDMG = info.url.pathExtension.lowercased() == "dmg"
        let pkg = dir.appendingPathComponent(isDMG ? "update.dmg" : "update.zip")
        try FileManager.default.moveItem(at: tmpZip, to: pkg)
        let newApp = dir.appendingPathComponent("Mochi Time.app")
        if isDMG {
            let mnt = dir.appendingPathComponent("mnt")
            guard run("/usr/bin/hdiutil", ["attach", "-nobrowse", "-readonly", "-noautoopen", "-mountpoint", mnt.path, pkg.path]) == 0 else { throw UpdateError.unzipFailed }
            let copied = run("/usr/bin/ditto", [mnt.appendingPathComponent("Mochi Time.app").path, newApp.path])
            _ = run("/usr/bin/hdiutil", ["detach", "-force", mnt.path])
            guard copied == 0 else { throw UpdateError.unzipFailed }
        } else {
            guard run("/usr/bin/ditto", ["-x", "-k", pkg.path, dir.path]) == 0 else { throw UpdateError.unzipFailed }
        }
        guard FileManager.default.fileExists(atPath: newApp.path) else { throw UpdateError.unzipFailed }

        let script = """
        pid="$1"; new="$2"; dst="$3"; relaunch="$4"; n=0
        while kill -0 "$pid" 2>/dev/null; do
          sleep 1; n=$((n+1))
          if [ "$relaunch" = 1 ] && [ $n -gt 90 ]; then exit 0; fi
        done
        rm -rf "$dst.old"
        if mv "$dst" "$dst.old" && mv "$new" "$dst"; then rm -rf "$dst.old"; else [ -d "$dst.old" ] && [ ! -d "$dst" ] && mv "$dst.old" "$dst"; fi
        xattr -cr "$dst" 2>/dev/null
        [ "$relaunch" = 1 ] && open "$dst"
        rm -rf "$(dirname "$new")"
        exit 0
        """
        let helper = Process()
        helper.executableURL = URL(fileURLWithPath: "/bin/sh")
        helper.arguments = ["-c", script, "sh", String(ProcessInfo.processInfo.processIdentifier), newApp.path, target.path, relaunch ? "1" : "0"]
        try helper.run()
    }
}
