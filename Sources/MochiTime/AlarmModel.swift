import SwiftUI
import AppKit
import UserNotifications

extension Notification.Name {
    static let alarmRinging = Notification.Name("MochiAlarmRinging")
}

struct AlarmItem: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var icon: String
    var hour: Int
    var minute: Int
    var weekdays: Set<Int> = []      // 1 = T2 … 7 = CN; empty = rings once
    var enabled = true
    var colorIndex: Int
    var accessory = "none"
    var sound = "Chuông nhẹ"        // ring tone, one of AlarmSound.all
    var nextFire: Date?              // saved, so a ring missed while the app was closed is noticed on the next launch
    var snoozeUntil: Date?

    init(name: String, icon: String, hour: Int, minute: Int, weekdays: Set<Int>, colorIndex: Int, accessory: String = "none") {
        self.name = name; self.icon = icon; self.hour = hour; self.minute = minute
        self.weekdays = weekdays; self.colorIndex = colorIndex; self.accessory = accessory
    }

    // Tolerant decoding: a file written by an older version (fewer fields) still loads.
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Báo thức"
        icon = try c.decodeIfPresent(String.self, forKey: .icon) ?? "⏰"
        hour = min(23, max(0, try c.decodeIfPresent(Int.self, forKey: .hour) ?? 7))
        minute = min(59, max(0, try c.decodeIfPresent(Int.self, forKey: .minute) ?? 0))
        weekdays = (try c.decodeIfPresent(Set<Int>.self, forKey: .weekdays) ?? []).filter { (1...7).contains($0) }
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        colorIndex = max(0, try c.decodeIfPresent(Int.self, forKey: .colorIndex) ?? 0)
        accessory = try c.decodeIfPresent(String.self, forKey: .accessory) ?? "none"
        sound = try c.decodeIfPresent(String.self, forKey: .sound) ?? "Chuông nhẹ"
        nextFire = try c.decodeIfPresent(Date.self, forKey: .nextFire)
        snoozeUntil = try c.decodeIfPresent(Date.self, forKey: .snoozeUntil)
    }

    var timeText: String { AlarmLogic.timeText(hour: hour, minute: minute) }
    var title: String { "\(icon) \(name)" }
    @MainActor var repeatText: String { AlarmLogic.repeatLabel(weekdays) }
}

/// One alarm that is ringing (or, when `missed`, waiting silently because it went off while the user was away).
struct RingEntry: Identifiable, Equatable {
    let id = UUID()
    let alarmID: UUID
    let fireDate: Date
    let missed: Bool
    let startedAt: Date
}

/// Ring tones an alarm can use (the same sounds as the timer; no silent one: a silent alarm would not wake anyone).
enum AlarmSound {
    static let all: [(icon: String, name: String)] = [("🔔", "Chuông nhẹ"), ("🐔", "Gà gáy"), ("🎹", "Piano")]
}

// MARK: - Away monitor

/// Remembers the stretches when the user was away (Mac asleep, screen off, locked). A ring is judged by whether its
/// time falls inside one, not by what the state is when the app happens to look.
@MainActor
final class AwayMonitor {
    static let shared = AwayMonitor()

    private enum Source: Hashable { case system, display, locked, saver }
    private var open: [Source: Date] = [:]
    private var closed: [ClosedRange<Date>] = []

    private init() {
        let ws = NSWorkspace.shared.notificationCenter
        watch(ws, NSWorkspace.willSleepNotification, begin: .system)
        watch(ws, NSWorkspace.didWakeNotification, end: .system)
        if AlarmPolicy.silentWhenDisplayOff {
            watch(ws, NSWorkspace.screensDidSleepNotification, begin: .display)
            watch(ws, NSWorkspace.screensDidWakeNotification, end: .display)
            let dc = DistributedNotificationCenter.default()
            watch(dc, Notification.Name("com.apple.screenIsLocked"), begin: .locked)
            watch(dc, Notification.Name("com.apple.screenIsUnlocked"), end: .locked)
            watch(dc, Notification.Name("com.apple.screensaver.didstart"), begin: .saver)
            watch(dc, Notification.Name("com.apple.screensaver.didstop"), end: .saver)
        }
    }

    private func watch(_ center: NotificationCenter, _ name: Notification.Name, begin: Source? = nil, end: Source? = nil) {
        center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                if let begin, self.open[begin] == nil { self.open[begin] = Date() }
                if let end, let start = self.open.removeValue(forKey: end) {
                    self.closed.append(start...Date())
                    if self.closed.count > 100 { self.closed.removeFirst(self.closed.count - 100) }
                }
            }
        }
    }

    func wasAway(at date: Date) -> Bool {
        if open.values.contains(where: { date >= $0 }) { return true }
        return closed.contains { $0.contains(date) }
    }
}

// MARK: - Store

@MainActor
final class AlarmStore: ObservableObject {
    static weak var current: AlarmStore?

    @Published var items: [AlarmItem] = []
    @Published var selectedID: UUID?
    @Published var ringQueue: [RingEntry] = [] {
        didSet { if oldValue.first?.id != ringQueue.first?.id { RingTones.stop() } }   // the ring follows the front of the queue
    }

    private let fileURL: URL
    private let live: Bool                       // false in self-tests: no timers, sounds, notifications or observers
    private let now: () -> Date
    private let wasAway: (Date) -> Bool
    private var wake: DispatchSourceTimer?
    private var ringTimer: Timer?
    private var activity: NSObjectProtocol?

    /// `fileURL`, `now` and `wasAway` are injectable so the rules can be tested with a fake clock on a temporary file.
    init(fileURL: URL? = nil, now: @escaping () -> Date = { Date() },
         wasAway: ((Date) -> Bool)? = nil, live: Bool = true) {
        self.now = now
        self.wasAway = wasAway ?? { AwayMonitor.shared.wasAway(at: $0) }
        self.live = live
        if let fileURL {
            self.fileURL = fileURL
        } else {
            self.fileURL = JSONFile.url("alarms.json")
        }
        load()
        // An alarm that is on but has no saved next ring (edited by hand, older file) must still get one.
        var filled = false
        for i in items.indices where items[i].enabled && items[i].nextFire == nil {
            items[i].nextFire = nextFire(for: items[i], after: now()); filled = true
        }
        if filled { save() }
        selectedID = AlarmLogic.sorted(items).first?.id
        guard live else { return }
        Self.current = self
        clearNotifications()   // older versions left system notifications behind: remove any still pending
        _ = AwayMonitor.shared   // start recording sleep, screen-off and lock periods

        let ws = NSWorkspace.shared.notificationCenter
        ws.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        }
        // A new clock time or time zone moves every alarm to the new wall-clock time; that is not a missed ring.
        // (Not the day change at midnight: it would swallow an alarm set for 00:00.)
        for name in [Notification.Name.NSSystemClockDidChange, .NSSystemTimeZoneDidChange] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.recomputeAll() }
            }
        }
        check()
        if let demo = DevSnapshot.demo, demo == "ring" || demo == "missed", let a = items.first {
            ringQueue = [RingEntry(alarmID: a.id, fireDate: Date().addingTimeInterval(-3600), missed: demo == "missed", startedAt: Date())]
        }
    }

    // MARK: Queries

    var sorted: [AlarmItem] { AlarmLogic.sorted(items) }
    var selected: AlarmItem? { items.first { $0.id == selectedID } ?? sorted.first }

    /// Alarms that will still ring: on, or snoozed (a one-time alarm is off after it rang but its snooze is still due).
    private func isActive(_ a: AlarmItem) -> Bool { a.enabled || a.snoozeUntil != nil }
    var activeCount: Int { items.filter(isActive).count }
    var enabledCount: Int { activeCount }

    /// The alarm that rings next (snooze included), for the menu bar.
    var next: (item: AlarmItem, date: Date)? {
        items.filter(isActive).compactMap { a -> (AlarmItem, Date)? in
            let dates = [a.enabled ? a.nextFire : nil, a.snoozeUntil].compactMap { $0 }
            guard let d = dates.min() else { return nil }
            return (a, d)
        }.min { $0.1 < $1.1 }
    }

    // MARK: Actions

    func add(_ item: AlarmItem) {
        var a = item
        a.nextFire = a.enabled ? nextFire(for: a, after: now()) : nil
        items.append(a)
        selectedID = a.id
        save()
    }

    /// Applies the edited fields. A new time or day set restarts the schedule and drops a pending snooze.
    func replace(_ edited: AlarmItem) {
        guard let i = items.firstIndex(where: { $0.id == edited.id }) else { return }
        items[i].name = edited.name
        items[i].icon = edited.icon
        items[i].colorIndex = edited.colorIndex
        items[i].sound = edited.sound
        let scheduleChanged = items[i].hour != edited.hour || items[i].minute != edited.minute || items[i].weekdays != edited.weekdays
        items[i].hour = edited.hour
        items[i].minute = edited.minute
        items[i].weekdays = edited.weekdays
        if scheduleChanged {
            items[i].snoozeUntil = nil
            // A one-time alarm switches itself off after it rings; a new time means "ring again at that time".
            if !items[i].enabled, items[i].weekdays.isEmpty { items[i].enabled = true }
            items[i].nextFire = items[i].enabled ? nextFire(for: items[i], after: now()) : nil
            ringQueue.removeAll { $0.alarmID == edited.id }
        }
        save()
    }

    func setEnabled(_ id: UUID, _ on: Bool) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        items[i].enabled = on
        items[i].snoozeUntil = nil
        items[i].nextFire = on ? nextFire(for: items[i], after: now()) : nil
        if !on { ringQueue.removeAll { $0.alarmID == id } }
        save()
    }

    func toggleWeekday(_ id: UUID, _ day: Int) {
        guard let i = items.firstIndex(where: { $0.id == id }), (1...7).contains(day) else { return }
        if items[i].weekdays.contains(day) { items[i].weekdays.remove(day) } else { items[i].weekdays.insert(day) }
        if items[i].enabled { items[i].nextFire = nextFire(for: items[i], after: now()) }
        save()
    }

    func delete(_ id: UUID) {
        items.removeAll { $0.id == id }
        ringQueue.removeAll { $0.alarmID == id }
        if !items.contains(where: { $0.id == selectedID }) { selectedID = sorted.first?.id }
        save()
    }

    func snooze(_ entry: RingEntry) {
        RingTones.stop()
        ringQueue.removeAll { $0.id == entry.id }
        guard let i = items.firstIndex(where: { $0.id == entry.alarmID }) else { return }
        items[i].snoozeUntil = now().addingTimeInterval(Double(AlarmPolicy.snoozeMinutes) * 60)
        save()
    }

    func dismiss(_ entry: RingEntry) {
        RingTones.stop()
        ringQueue.removeAll { $0.id == entry.id }
    }

    /// "Thử chuông": plays the ring tone once, whatever the sound switch says; pressed again while it plays, it stops.
    func testRing(_ sound: String) {
        if RingTones.isPlaying { RingTones.stop() } else { RingTones.preview(sound) }
    }

    // MARK: Engine

    private func nextFire(for a: AlarmItem, after: Date) -> Date? {
        AlarmLogic.nextFire(hour: a.hour, minute: a.minute, weekdays: a.weekdays, after: after)
    }

    private func recomputeAll() {
        let t = now()
        for i in items.indices where items[i].enabled { items[i].nextFire = nextFire(for: items[i], after: t) }
        save()
        check()
    }

    /// Looks for rings that are due, queues them, and sets the next wake-up.
    func check() {
        let t = now()
        var changed = false
        for i in items.indices {
            // Regular ring (several misses of a repeating alarm collapse into the latest one).
            if items[i].enabled, let first = items[i].nextFire, first <= t {
                let a = items[i]
                let fire = AlarmLogic.latestDue(first: first, hour: a.hour, minute: a.minute, weekdays: a.weekdays, now: t)
                enqueue(a.id, fire: fire, now: t)
                if a.weekdays.isEmpty {
                    items[i].enabled = false
                    items[i].nextFire = nil
                } else {
                    items[i].nextFire = nextFire(for: a, after: t)
                }
                changed = true
            }
            // End of a snooze (also for a one-time alarm that is already off).
            if let until = items[i].snoozeUntil, until <= t {
                items[i].snoozeUntil = nil
                enqueue(items[i].id, fire: until, now: t)
                changed = true
            }
        }
        if changed { save() }
        updateActivity()
        arm()
        updateRinging()
    }

    private func enqueue(_ id: UUID, fire: Date, now t: Date) {
        if ringQueue.contains(where: { $0.alarmID == id }) { return }   // already on screen
        let missed = AlarmLogic.isMissed(fire: fire, now: t, wasAway: wasAway)
        let entry = RingEntry(alarmID: id, fireDate: fire, missed: missed, startedAt: t)
        // A ringing alarm goes ahead of silent "missed" ones, so its sound is never held back behind them.
        if !missed, let firstSilent = ringQueue.firstIndex(where: \.missed) {
            ringQueue.insert(entry, at: firstSilent)
        } else {
            ringQueue.append(entry)
        }
        if live { NotificationCenter.default.post(name: .alarmRinging, object: nil) }
    }

    /// One wake-up at the earliest due time, on the wall clock (the Mac's sleep counts), at most 30 s away.
    private func arm() {
        guard live else { return }
        wake?.cancel(); wake = nil
        let due = items.flatMap { a in [a.enabled ? a.nextFire : nil, a.snoozeUntil].compactMap { $0 } }
        guard let first = due.min() else { return }   // nothing to wait for: no timer at all
        let target = min(first, now().addingTimeInterval(30))
        let t = DispatchSource.makeTimerSource(queue: .main)
        t.schedule(wallDeadline: .now() + max(0.05, target.timeIntervalSince(now())))
        t.setEventHandler { [weak self] in MainActor.assumeIsolated { self?.check() } }
        t.resume()
        wake = t
    }

    /// While an alarm rings: repeat the sound every 2.5 s (not for silent ones), stop after the limit.
    private func updateRinging() {
        guard live else { return }
        if ringQueue.isEmpty {
            ringTimer?.invalidate(); ringTimer = nil
            RingTones.stop()   // the ring ended some other way (edited, switched off, deleted, timed out)
        } else if ringTimer == nil {
            ringTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.ringTick() }
            }
            ringTick()
        }
    }

    private func ringTick() {
        let t = now()
        expireRings(at: t)
        if let first = ringQueue.first, !first.missed {
            let tone = items.first { $0.id == first.alarmID }?.sound ?? "Chuông nhẹ"
            RingTones.loop(tone, now: t)   // alarms ignore the sound switch on purpose
        }
        if ringQueue.isEmpty { updateRinging() }
    }

    /// A ringing alarm that nobody answered stops by itself after the limit.
    func expireRings(at t: Date) {
        for e in ringQueue where !e.missed && t.timeIntervalSince(e.startedAt) > AlarmPolicy.ringLimit { dismiss(e) }
    }

    /// Keeps App Nap away while an alarm is on, so it does not ring late with the window hidden.
    private func updateActivity() {
        guard live else { return }
        if activeCount > 0, activity == nil {
            activity = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "Mochi Time alarm")
        } else if activeCount == 0, let a = activity {
            ProcessInfo.processInfo.endActivity(a)
            activity = nil
        }
    }

    // MARK: Notifications

    /// Alarms ring only while the app is open: no system notification is ever scheduled, so a quit app stays silent.
    /// This removes anything an older version scheduled (also called on quit).
    func clearNotifications() {
        guard live, Bundle.main.bundleURL.pathExtension == "app" else { return }
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
    }

    // MARK: Persistence

    private func save() {
        JSONFile.save(items, to: fileURL)
        updateActivity()
        arm()
    }

    private func load() {
        // First run: no alarms (they would really ring). An unreadable file is kept as a backup, not silently dropped.
        items = JSONFile.load([AlarmItem].self, from: fileURL).flatMap { $0 } ?? []
    }
}
