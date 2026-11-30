import SwiftUI
import AppKit

/// Dev hooks (like MOCHI_ICONSET): draw the real window into a PNG and quit, so screens can be compared with the design
/// without taking over the screen.
///   MOCHI_SNAPSHOT=<file.png>  MOCHI_TAB=world|countdown|timer|alarm  MOCHI_DEMO=add|ring|missed
///   MOCHI_LANG=vi|en  MOCHI_SNAPSHOT_SIZE=WxH (window size in pt; default 920x1000)
/// Dev hooks read the environment only in debug builds; the shipped app ignores every `MOCHI_*` variable.
enum DevEnv {
    #if DEBUG || DEV
    static let vars = ProcessInfo.processInfo.environment
    #else
    static let vars: [String: String] = [:]
    #endif
}

#if DEV
enum DevSnapshot {
    private static let env = DevEnv.vars

    static var tab: AppTab? {
        switch env["MOCHI_TAB"] {
        case "world": .world
        case "countdown": .countdown
        case "timer": .timer
        case "alarm": .alarm
        default: nil
        }
    }

    static var demo: String? { env["MOCHI_DEMO"] }

    @MainActor static func scheduleIfRequested() {
        // MOCHI_LANG=vi|en: show the snapshot in that language without saving it as the user's choice.
        if let code = env["MOCHI_LANG"], let l = AppLanguage(rawValue: code) { Lang.shared.persists = false; Lang.shared.current = l }
        // MOCHI_QUIT_DESIGN=<dir>: the three design-review images of the quit dialog (both selections and a side-by-side board).
        if let dir = env["MOCHI_QUIT_DESIGN"] {
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
                    @MainActor func save<V: View>(_ v: V, _ name: String) {
                        let r = ImageRenderer(content: v)
                        r.scale = 2
                        if let tiff = r.nsImage?.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) {
                            try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: dir + "/" + name))
                        }
                    }
                    let bg = Color(white: 0.3)
                    save(QuitConfirmView(count: 3, selection: .quit).padding(48).background(bg), "quit-dialog-thoat.png")
                    save(QuitConfirmView(count: 3, selection: .stay).padding(48).background(bg), "quit-dialog-khong-thoat.png")
                    @MainActor func labelled(_ title: String, _ sel: QuitChoice) -> some View {
                        VStack(spacing: 18) {
                            Text(title).font(MochiFont.nunito(15, 800)).foregroundStyle(.white)
                            QuitConfirmView(count: 3, selection: sel)
                        }
                    }
                    save(HStack(alignment: .top, spacing: 56) {
                        labelled("Mặc định: \"Thoát\" đang chọn", .quit)
                        labelled("Sau khi bấm →: \"Không thoát\" đang chọn", .stay)
                    }.padding(56).background(bg), "quit-dialog-so-sanh.png")
                    exit(0)
                }
            }
            return
        }
        // MOCHI_QUIT_SNAPSHOT=<file.png>: the quit confirmation on a neutral backdrop (design review).
        if let path = env["MOCHI_QUIT_SNAPSHOT"] {
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    let r = ImageRenderer(content: QuitConfirmView(count: 3).padding(48).background(Color(white: 0.3)))
                    r.scale = 2
                    if let tiff = r.nsImage?.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) {
                        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
                    }
                    exit(0)
                }
            }
            return
        }
        // MOCHI_ABOUT_SNAPSHOT=<file.png>: the About window on its own (design review).
        if let path = env["MOCHI_ABOUT_SNAPSHOT"] {
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    let r = ImageRenderer(content: AboutView(model: AboutModel()).clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous)))
                    r.scale = 2
                    if let tiff = r.nsImage?.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) {
                        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
                    }
                    exit(0)
                }
            }
            return
        }
        guard let path = env["MOCHI_SNAPSHOT"] else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + (Double(env["MOCHI_SNAPSHOT_DELAY"] ?? "") ?? 3)) {
            MainActor.assumeIsolated {
                guard let w = NSApp.windows.first(where: { $0.title == "Mochi Time" }), let view = w.contentView else { exit(2) }
                let dims = (env["MOCHI_SNAPSHOT_SIZE"] ?? "").split(separator: "x").compactMap { Double($0) }
                let size = dims.count == 2 ? NSSize(width: dims[0], height: dims[1]) : NSSize(width: WindowMetrics.width, height: WindowMetrics.height)
                w.setContentSize(size)
                view.layoutSubtreeIfNeeded()
                guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { exit(3) }
                view.cacheDisplay(in: view.bounds, to: rep)
                try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
                exit(0)
            }
        }
    }
}
#else
/// Release: no dev hooks, nothing to draw.
enum DevSnapshot {
    static var tab: AppTab? { nil }
    static var demo: String? { nil }
    @MainActor static func scheduleIfRequested() {}
}
#endif
