import SwiftUI
import AppKit

/// Time shown in the menu bar, refreshed when the minute changes.
final class MenuBarClock: ObservableObject {
    @Published var time = ""
    @Published var stamp = Date()
    private var timer: Timer?

    init() {
        refresh()
        schedule()
        // A new clock time, zone or a wake from sleep moves the minute boundary, so start over.
        let reset: (Notification) -> Void = { [weak self] _ in self?.refresh(); self?.schedule() }
        NotificationCenter.default.addObserver(forName: .NSSystemClockDidChange, object: nil, queue: .main, using: reset)
        NotificationCenter.default.addObserver(forName: .NSSystemTimeZoneDidChange, object: nil, queue: .main, using: reset)
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main, using: reset)
    }

    /// One wake-up per minute, at the start of the next one, instead of one per second.
    private func schedule() {
        timer?.invalidate()
        let cal = Calendar.current
        let next = cal.nextDate(after: Date(), matching: DateComponents(second: 0), matchingPolicy: .nextTime) ?? Date().addingTimeInterval(60)
        let t = Timer(fire: next, interval: 0, repeats: false) { [weak self] _ in self?.refresh(); self?.schedule() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func refresh() {
        let now = Date()
        let t = Self.timeFormat.string(from: now)
        if t != time { time = t; stamp = now }
    }

    private static let timeFormat: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "HH:mm"; f.timeZone = .autoupdatingCurrent; return f
    }()
    /// "Thứ Hai, 3 tháng 11, 2025" / "Monday, November 3, 2025", in the current language.
    @MainActor func dateText() -> String { TimeText.longDate(stamp, .autoupdatingCurrent) }
}

enum MenuBarIcon {
    /// Mochi's face, rendered once at menu-bar size.
    @MainActor static let image: NSImage = {
        let r = ImageRenderer(content: MochiLogo(pose: "flight", size: 18))
        r.scale = 2
        let img = r.nsImage ?? NSImage()
        img.isTemplate = false
        return img
    }()
}

/// Popover of the menu-bar item: time, date, open and quit.
struct MenuBarPanel: View {
    @ObservedObject var clock: MenuBarClock
    @EnvironmentObject var timers: TimerStore
    @EnvironmentObject var countdown: CountdownStore
    @Environment(\.openWindow) private var openWindow
    private let theme = TabTheme.world

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                MochiLogo(pose: "flight", size: 36)
                VStack(alignment: .leading, spacing: 0) {
                    Text(clock.time).font(MochiFont.baloo(34, 800)).foregroundStyle(theme.head)
                    Text(clock.dateText()).font(MochiFont.nunito(12, 700)).foregroundStyle(theme.text)
                }
            }
            let events = upcomingEvents
            if !timers.running.isEmpty || !events.isEmpty {
                TimelineView(.periodic(from: .now, by: 1)) { ctx in
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(timers.running) { t in
                            line("\(t.emoji) \(t.name)", TimerText.clock(t.remaining(at: ctx.date)))
                        }
                        ForEach(events) { e in
                            line("\(e.icon) \(e.name)", Self.eventLeft(e.occurrence(now: ctx.date).date, ctx.date))
                        }
                    }
                }
            }
            HStack(spacing: 8) {
                pill(tr("Mở Mochi Time", "Open Mochi Time"), fill: theme.accent, text: .white) {
                    NSApp.setActivationPolicy(.regular)
                    openWindow(id: "main")
                    NSApp.activate(ignoringOtherApps: true)
                }
                pill(tr("Thoát", "Quit"), fill: theme.accent.opacity(0.18), text: theme.head) { NSApp.terminate(nil) }
            }
        }
        .padding(16)
        .frame(width: 280, alignment: .leading)
        .background(theme.bg)
    }

    /// The soonest countdown event that has not happened yet.
    private var upcomingEvents: [CountEvent] {
        let now = Date()
        return Array(countdown.sorted(now: now).filter { !$0.occurrence(now: now).isPast }.prefix(1))
    }

    private func line(_ name: String, _ value: String) -> some View {
        HStack(spacing: 8) {
            Text(name).lineLimit(1)
            Spacer(minLength: 8)
            Text(value).monospacedDigit()
        }
        .font(MochiFont.nunito(12, 700)).foregroundStyle(theme.text)
    }

    private static func eventLeft(_ date: Date, _ now: Date) -> String {
        let r = Remaining(until: date, now: now)
        if r.days > 0 { return tr("{0} ngày {1} giờ", "{0}d {1}h", r.days, r.hours) }
        return String(format: "%d:%02d:%02d", r.hours, r.minutes, r.seconds)
    }

    private func pill(_ title: String, fill: Color, text: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(MochiFont.nunito(13, 800)).foregroundStyle(text)
                .padding(.horizontal, 14).padding(.vertical, 7)
                .background(Capsule().fill(fill))
        }
        .buttonStyle(.plain)
    }
}
