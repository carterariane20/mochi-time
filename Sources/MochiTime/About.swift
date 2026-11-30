import SwiftUI
import AppKit

/// Settings shown in the About window. Stored in UserDefaults.
@MainActor
final class AboutModel: ObservableObject {
    @Published var autoUpdate = UserDefaults.standard.object(forKey: "autoUpdate") as? Bool ?? true {
        didSet { UserDefaults.standard.set(autoUpdate, forKey: "autoUpdate") }
    }
    var language: AppLanguage {
        get { Lang.shared.current }
        set { objectWillChange.send(); Lang.shared.current = newValue }
    }
    @Published var checking = false
    @Published var lastCheck: Date? = UserDefaults.standard.object(forKey: "lastUpdateCheck") as? Date

    @Published var available: UpdateInfo?
    @Published var installing = false
    @Published var failed = false
    @Published var pendingVersion: String?

    func checkNow() {
        guard !checking, !installing else { return }
        if let a = available { install(a); return }
        checking = true
        failed = false
        Task { @MainActor in
            do {
                let info = try await Updater.fetchLatest()
                available = Updater.isNewer(info) ? info : nil
            } catch { failed = true }
            let now = Date()
            lastCheck = now
            UserDefaults.standard.set(now, forKey: "lastUpdateCheck")
            checking = false
        }
    }

    /// Manual update: download, verify, then quit and reopen the new copy.
    private func install(_ info: UpdateInfo) {
        installing = true
        failed = false
        Task { @MainActor in
            do {
                try await Updater.stage(info, relaunch: true)
                NSApp.terminate(nil)
            } catch { failed = true }
            installing = false
        }
    }

    /// On launch: at most one check every 48 hours; with automatic updates on, the new version is staged and swapped in at the next quit.
    func autoCheckIfDue() {
        guard autoUpdate, !checking, !installing else { return }
        if let last = lastCheck, Date().timeIntervalSince(last) < 48 * 3600 { return }
        checking = true
        Task { @MainActor in
            do {
                let info = try await Updater.fetchLatest()
                if Updater.isNewer(info) {
                    available = info
                    try await Updater.stage(info, relaunch: false)
                    available = nil
                    pendingVersion = info.version
                }
            } catch {}
            let now = Date()
            lastCheck = now
            UserDefaults.standard.set(now, forKey: "lastUpdateCheck")
            checking = false
        }
    }
}

/// "Về Mochi Time": cyan card with the hero scene, version, the update and language settings and the legal links.
struct AboutView: View {
    @ObservedObject var model: AboutModel
    var version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
    var build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"

    static let bg = Color(hex: "#A5E6EB")!
    static let ink = Color(hex: "#0B4A52")!
    static let deep = Color(hex: "#073B45")!
    static let accent = Color(hex: "#0E8FA0")!
    static let hero = Color(hex: "#2CC7D6")!
    static let size = CGSize(width: 328, height: 616)

    var body: some View {
        VStack(spacing: 0) {
            heroCard.padding(.top, 34)
            Text("Mochi Time").font(MochiFont.baloo(30, 800)).foregroundStyle(Self.deep).padding(.top, 3)
            Text(tr("Phiên bản {0} (bản dựng {1})", "Version {0} (build {1})", version, build))
                .font(MochiFont.nunito(11.5, 800)).foregroundStyle(Self.deep).padding(.top, -1)
            Text(tr("Giờ thế giới, đếm ngược, hẹn giờ và báo thức, gói gọn trong một chú bánh dẻo hiền.",
                    "World clock, countdown, timer and alarm, all wrapped up in one gentle little mochi."))
                .font(MochiFont.nunito(11.5, 700)).foregroundStyle(Self.ink)
                .multilineTextAlignment(.center).lineSpacing(0).fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 14).padding(.top, 7)
            settingsCard.padding(.top, 15)
            Spacer(minLength: 0)
            links
            Text(tr("© 2026 Mochi Time. Mochi và Pip là nhân vật gốc.", "© 2026 Mochi Time. Mochi and Pip are original characters."))
                .font(MochiFont.nunito(9.5, 700)).foregroundStyle(Self.ink.opacity(0.75)).padding(.top, 6).padding(.bottom, 14)
        }
        .padding(.horizontal, 17)
        .frame(width: Self.size.width, height: Self.size.height)
        .background(Self.bg)
    }

    private var heroCard: some View {
        Group {
            if let doc = SVGDocument.load(Self.heroSVG) { SVGView(doc: doc) } else { Color.clear }
        }
        .frame(width: 294, height: 160)
        .background(Self.hero)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityLabel(tr("Mochi và Pip bên chiếc đồng hồ", "Mochi and Pip beside a clock"))
    }

    private var settingsCard: some View {
        VStack(spacing: 0) {
            row(tr("Tự động cập nhật", "Automatic updates"),
                tr("Tự tải và cài bản mới khi bạn không dùng app.", "Download and install new versions while you're away.")) {
                Switch(isOn: $model.autoUpdate)
            }
            divider
            row(tr("Ngôn ngữ", "Language"), tr("Ngôn ngữ hiển thị trong app.", "The language shown in the app.")) {
                EmptyView()
            }
            .padding(.bottom, -2)
            languageGrid
            divider
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text(updateTitle).font(MochiFont.nunito(12, 800)).foregroundStyle(Self.deep).lineLimit(1).minimumScaleFactor(0.8)
                    Text(updateSubtitle).font(MochiFont.nunito(10, 700)).foregroundStyle(Self.ink).lineLimit(1).minimumScaleFactor(0.8)
                }
                Spacer(minLength: 8)
                Button(action: model.checkNow) {
                    Text(buttonTitle)
                        .font(MochiFont.nunito(12, 800)).foregroundStyle(.white)
                        .padding(.horizontal, 14).frame(height: 27)
                        .background(Capsule().fill(Self.accent))
                }
                .buttonStyle(.plain).disabled(model.checking || model.installing)
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
        }
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Self.ink.opacity(0.1)))
    }

    private var buttonTitle: String {
        if model.installing { return tr("Đang cập nhật…", "Updating…") }
        if model.checking { return tr("Đang kiểm tra…", "Checking…") }
        if model.available != nil { return tr("Cập nhật", "Update") }
        return tr("Kiểm tra ngay", "Check now")
    }
    private var updateTitle: String {
        if let a = model.available { return tr("Có bản mới {0}", "Version {0} is available", a.version) }
        if model.failed { return tr("Không kiểm tra được", "Couldn't check for updates") }
        if let p = model.pendingVersion { return tr("Bản {0} sẽ cài khi thoát app", "Version {0} installs when you quit", p) }
        return tr("Bạn đang dùng bản mới nhất", "You're up to date")
    }
    private var updateSubtitle: String {
        if let a = model.available, let n = a.notes(for: model.language) { return n }
        guard let d = model.lastCheck else { return tr("Chưa kiểm tra lần nào", "Never checked") }
        let f = DateFormatter()
        f.locale = Lang.shared.locale; f.calendar = Calendar(identifier: .gregorian)
        let today = Calendar.current.isDateInToday(d)
        f.dateFormat = today ? "HH:mm" : "HH:mm dd/MM"
        let t = f.string(from: d)
        return today ? tr("Kiểm tra lần cuối lúc {0} hôm nay", "Last checked at {0} today", t) : tr("Kiểm tra lần cuối lúc {0}", "Last checked at {0}", t)
    }

    private var divider: some View { Rectangle().fill(Self.ink.opacity(0.12)).frame(height: 1).padding(.horizontal, 12) }

    private func row<T: View>(_ title: String, _ sub: String, @ViewBuilder trailing: () -> T) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(MochiFont.nunito(12.5, 800)).foregroundStyle(Self.deep)
                Text(sub).font(MochiFont.nunito(10, 700)).foregroundStyle(Self.ink).lineLimit(2).minimumScaleFactor(0.85)
            }
            Spacer(minLength: 4)
            trailing()
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
    }

    /// Six languages in a 3×2 grid, each in its own name. The chosen one is raised on a light fill; all text stays dark teal.
    private var languageGrid: some View {
        let cols = [GridItem(.flexible(), spacing: 5), GridItem(.flexible(), spacing: 5), GridItem(.flexible(), spacing: 5)]
        return LazyVGrid(columns: cols, spacing: 5) {
            ForEach(AppLanguage.allCases, id: \.self) { l in
                let on = model.language == l
                Button { model.language = l } label: {
                    Text(l.nativeName)
                        .font(MochiFont.nunito(10.5, 800)).foregroundStyle(Self.deep)
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity).frame(height: 26)
                        .background(Capsule().fill(on ? Color(hex: "#E9FBFC")! : Self.ink.opacity(0.12)))
                        .overlay(Capsule().strokeBorder(on ? Self.accent : .clear, lineWidth: 1.5))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.horizontal, 12).padding(.bottom, 11)
    }

    private var links: some View {
        HStack(spacing: 15) {
            ForEach([(tr("Ghi chú phát hành", "Release notes"), "RELEASE_NOTES.md"),
                     (tr("Điều khoản", "Terms"), "TERMS.md"),
                     (tr("Quyền riêng tư", "Privacy"), "PRIVACY.md")], id: \.1) { title, file in
                Button {
                    if let url = URL(string: "https://github.com/carterariane20/mochi-time-releases/blob/main/\(file)") { NSWorkspace.shared.open(url) }
                } label: {
                    Text(title).font(MochiFont.nunito(10.5, 800)).foregroundStyle(Self.deep).lineLimit(1).fixedSize()
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// The hero scene, drawn at 294×160: Mochi in a party hat, Pip the cat and a clock, with three stars.
    static let heroSVG = ##"""
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 294 160">
    <g stroke="#1b1b1b" stroke-linejoin="round" stroke-linecap="round" stroke-width="3">
    <path d="M41 66 L44 72 L51 73 L46 78 L47 85 L41 81 L35 85 L36 78 L31 73 L38 72 Z" fill="#fff" stroke-width="2.2"/>
    <path d="M251 62 L253 67 L259 68 L255 72 L256 78 L251 75 L246 78 L247 72 L243 68 L249 67 Z" fill="#ffd43b" stroke-width="2"/>
    <path d="M222 105 L223 108 L227 108 L224 111 L225 115 L222 113 L219 115 L220 111 L217 108 L221 108 Z" fill="#1b1b1b" stroke-width="1"/>
    <g transform="translate(112 152) scale(0.78)">
      <ellipse cx="-24" cy="2" rx="15" ry="7" fill="#fff" stroke-width="3.6"/>
      <ellipse cx="24" cy="2" rx="15" ry="7" fill="#fff" stroke-width="3.6"/>
      <path d="M-52 0 C-64 -62 -42 -118 0 -118 C42 -118 64 -62 52 0 C28 7 -28 7 -52 0 Z" fill="#fff" stroke-width="4"/>
      <ellipse cx="-56" cy="-70" rx="9" ry="16" transform="rotate(-18 -56 -70)" fill="#fff" stroke-width="3.6"/>
      <path d="M-15 -114 L2 -156 L19 -114 Z" fill="#ffd43b" stroke-width="3.8"/>
      <circle cx="2" cy="-158" r="6" fill="#ff5a4d" stroke-width="3.2"/>
      <ellipse cx="-31" cy="-55" rx="9" ry="5.5" fill="#ff9db0" stroke="none" opacity=".85"/>
      <ellipse cx="31" cy="-55" rx="9" ry="5.5" fill="#ff9db0" stroke="none" opacity=".85"/>
      <path d="M-26 -68 Q-19 -77 -12 -68 M12 -68 Q19 -77 26 -68" fill="none" stroke-width="3.6"/>
      <path d="M-7 -60 Q0 -52 7 -60" fill="none" stroke-width="3.6"/>
      <ellipse cx="54" cy="-26" rx="10" ry="15" transform="rotate(20 54 -26)" fill="#fff" stroke-width="3.6"/>
    </g>
    <path d="M168 148 C146 150 142 128 154 118" fill="none" stroke="#1b1b1b" stroke-width="11"/>
    <path d="M168 148 C146 150 142 128 154 118" fill="none" stroke="#ffa95a" stroke-width="5"/>
    <ellipse cx="190" cy="142" rx="26" ry="14" fill="#ffa95a"/>
    <path d="M168 116 L164 94 L182 106 Z" fill="#ffa95a"/>
    <path d="M212 116 L218 92 L198 106 Z" fill="#ffa95a"/>
    <ellipse cx="190" cy="124" rx="26" ry="21" fill="#ffa95a"/>
    <ellipse cx="190" cy="131" rx="11" ry="8.5" fill="#ffd9a6" stroke="none"/>
    <path d="M178 116 q3 -3 6 0 M196 116 q3 -3 6 0" fill="none" stroke-width="2.2"/>
    <circle cx="227" cy="113" r="23" fill="#fff"/>
    <path d="M227 113 V99 M227 113 L240 120" fill="none" stroke-width="3.2"/>
    </g></svg>
    """##
}

/// The on/off switch of the settings card (design: 42×26 pill, white knob).
private struct Switch: View {
    @Binding var isOn: Bool
    var body: some View {
        Button { withAnimation(.easeOut(duration: 0.15)) { isOn.toggle() } } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule().fill(isOn ? AboutView.accent : AboutView.ink.opacity(0.3)).frame(width: 46, height: 28)
                Circle().fill(.white).frame(width: 22, height: 22).padding(3)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(isOn ? "On" : "Off")
    }
}

/// Opens the About window (one at a time) from the app menu.
@MainActor
enum AboutWindow {
    private static var window: NSWindow?
    static let model = AboutModel()

    static func show() {
        if let w = window { w.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true); return }
        let host = NSHostingView(rootView: AboutView(model: model))
        // A utility panel (not a plain window), attached to the main window: Stage Manager keeps both in the same stage
        // instead of pushing the main window aside.
        let w = NSPanel(contentRect: NSRect(origin: .zero, size: AboutView.size),
                        styleMask: [.titled, .closable, .fullSizeContentView, .utilityWindow], backing: .buffered, defer: false)
        w.hidesOnDeactivate = false
        w.isFloatingPanel = false
        w.collectionBehavior = [.auxiliary, .moveToActiveSpace]
        w.titleVisibility = .hidden
        w.titlebarAppearsTransparent = true
        w.isMovableByWindowBackground = true
        w.isReleasedWhenClosed = false
        w.backgroundColor = NSColor(AboutView.bg)
        w.standardWindowButton(.miniaturizeButton)?.isHidden = false
        w.standardWindowButton(.miniaturizeButton)?.isEnabled = false
        w.standardWindowButton(.zoomButton)?.isHidden = false
        w.standardWindowButton(.zoomButton)?.isEnabled = false
        w.contentView = host
        let main = NSApp.windows.first { $0.title == "Mochi Time" && $0.isVisible }
        if let main {
            main.addChildWindow(w, ordered: .above)
            w.setFrameOrigin(NSPoint(x: main.frame.midX - w.frame.width / 2, y: main.frame.midY - w.frame.height / 2))
        } else { w.center() }
        window = w
        NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: w, queue: .main) { _ in
            MainActor.assumeIsolated { window = nil }
        }
        NSApp.activate(ignoringOtherApps: true)
        w.makeKeyAndOrderFront(nil)
    }
}
