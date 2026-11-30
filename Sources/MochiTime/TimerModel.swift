import SwiftUI
import AppKit

extension Notification.Name {
    static let timerFinished = Notification.Name("MochiTimerFinished")
}

enum RunState: String, Codable { case idle, running, paused, done }

struct TimerItem: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var emoji: String
    var total: Int                 // seconds
    var colorIndex: Int
    var accessory: String = "none"
    var sound: String = "Chuông nhẹ"
    var state: RunState = .idle
    var endDate: Date?             // absolute end while running
    var remainingWhenStopped: Double = 0
    var extra: Int? = nil           // seconds added with "+1 phút", so the bar can start full again

    init(name: String, emoji: String, total: Int, colorIndex: Int, accessory: String = "none", sound: String = "Chuông nhẹ") {
        self.name = name; self.emoji = emoji; self.total = total
        self.colorIndex = colorIndex; self.accessory = accessory; self.sound = sound
        self.remainingWhenStopped = Double(total)
    }

    // Tolerant decoding: a field added later never makes an older timers.json unreadable.
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Hẹn giờ"
        emoji = try c.decodeIfPresent(String.self, forKey: .emoji) ?? "⏱️"
        total = max(1, try c.decodeIfPresent(Int.self, forKey: .total) ?? 60)
        colorIndex = max(0, try c.decodeIfPresent(Int.self, forKey: .colorIndex) ?? 0)
        accessory = try c.decodeIfPresent(String.self, forKey: .accessory) ?? "none"
        sound = try c.decodeIfPresent(String.self, forKey: .sound) ?? "Chuông nhẹ"
        state = (try? c.decodeIfPresent(RunState.self, forKey: .state)) ?? .idle
        endDate = try c.decodeIfPresent(Date.self, forKey: .endDate)
        remainingWhenStopped = try c.decodeIfPresent(Double.self, forKey: .remainingWhenStopped) ?? Double(total)
        extra = try c.decodeIfPresent(Int.self, forKey: .extra)
    }

    func remaining(at now: Date) -> Double {
        switch state {
        case .running: return max(0, (endDate ?? now).timeIntervalSince(now))
        case .done: return 0
        case .idle, .paused: return remainingWhenStopped
        }
    }

    func progress(at now: Date) -> Double {
        guard total > 0 else { return 0 }
        return min(1, max(0, 1 - remaining(at: now) / Double(total)))
    }

    /// 1 when the timer starts, falling to 0 at the end.
    func remainingFraction(at now: Date) -> Double {
        let whole = Double(total + (extra ?? 0))
        guard whole > 0 else { return 0 }
        return min(1, max(0, remaining(at: now) / whole))
    }

    var title: String { "\(emoji) \(name)" }
}

/// Built-in timers: they stay available as name suggestions even when deleted from the list.
struct TimerPreset {
    let name: String, emoji: String, total: Int, colorIndex: Int, accessory: String

    @MainActor static var all: [TimerPreset] { [
        .init(name: tr("Pha trà", "Brew tea"), emoji: "🍵", total: 180, colorIndex: 5, accessory: "bow"),
        .init(name: "Pomodoro", emoji: "🍅", total: 1500, colorIndex: 4, accessory: "glasses"),
        .init(name: tr("Nghỉ giải lao", "Break"), emoji: "☕", total: 300, colorIndex: 2, accessory: "none"),
        .init(name: tr("Mì gói", "Noodles"), emoji: "🍜", total: 240, colorIndex: 3, accessory: "hat"),
        .init(name: "Plank", emoji: "💪", total: 60, colorIndex: 0, accessory: "hat"),
    ] }

    @MainActor static func forDuration(_ seconds: Int) -> TimerPreset? { all.first { $0.total == seconds } }
}

struct DoneEntry: Equatable {
    let id: UUID
    let finishedAt: Date
    let missed: Bool   // detected late (Mac was asleep) -> silent pop-up
}

@MainActor
enum TimerText {
    static func clock(_ seconds: Double) -> String {
        let s = Int(seconds.rounded(.up))
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%02d:%02d", m, sec)
    }

    static func duration(_ total: Int) -> String {
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        var parts: [String] = []
        if h > 0 { parts.append(tr("{0} giờ", "{0} hr", h)) }
        if m > 0 { parts.append(tr("{0} phút", "{0} min", m)) }
        if s > 0 { parts.append(tr("{0} giây", "{0} sec", s)) }
        return parts.isEmpty ? tr("0 giây", "0 sec") : parts.joined(separator: Lang.shared.joiner)
    }

    static func cardCaption(_ t: TimerItem) -> String {
        duration(t.total)
    }

    private static let hhmmFormat: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "HH:mm"; f.timeZone = .autoupdatingCurrent; return f
    }()

    static func hhmm(_ date: Date) -> String { hhmmFormat.string(from: date) }
}

@MainActor
final class TimerStore: ObservableObject {
    @Published var items: [TimerItem] = []
    @Published var selectedID: UUID?
    /// The ring follows the front of the queue: whenever it changes (answered, reset, deleted, edited, +1 minute), the sound stops.
    @Published var doneQueue: [DoneEntry] = [] {
        didSet { if oldValue.first?.id != doneQueue.first?.id { RingTones.stop() } }
    }
    /// The "Âm thanh bật/tắt" switch: click sounds only. Ring tones always ring. (Older versions stored it as `soundOn`.)
    @Published var soundOn = UserDefaults.standard.object(forKey: "uiSoundOn") as? Bool
        ?? UserDefaults.standard.object(forKey: "soundOn") as? Bool ?? true {
        didSet { UserDefaults.standard.set(soundOn, forKey: "uiSoundOn"); UISound.enabled = soundOn }
    }

    private var ticker: Timer?
    private let fileURL: URL
    private let launchDate = Date()
    private var activity: NSObjectProtocol?        // keeps App Nap away while a timer runs

    init() {
        fileURL = JSONFile.url("timers.json")
        load()
        selectedID = items.first?.id
        _ = AwayMonitor.shared   // records sleep, screen-off and lock periods (shared with the alarms)
        UISound.enabled = soundOn
        syncTicker()
    }

    /// The 0.2 s ticker only runs while a timer is running or a "time's up" screen is ringing,
    /// so an idle app does not wake five times a second.
    private func syncTicker() {
        let needed = items.contains { $0.state == .running } || !doneQueue.isEmpty
        if needed, ticker == nil {
            ticker = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.tick() }
            }
        } else if !needed, let t = ticker {
            t.invalidate(); ticker = nil
        }
    }

    /// True when the end time passed while the app was not running, or the Mac was asleep, the screen off or locked
    /// (so the pop-up stays silent, same rule as the alarms).
    private func endedWhileAway(_ end: Date) -> Bool {
        end < launchDate || AwayMonitor.shared.wasAway(at: end)
    }

    /// A running timer must fire on time even with the window hidden, so App Nap is held off while any runs.
    /// (Idle system sleep stays allowed: this does not keep the Mac awake.)
    private func updateActivity() {
        let anyRunning = items.contains { $0.state == .running }
        if anyRunning, activity == nil {
            activity = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "Mochi Time timer running")
        } else if !anyRunning, let a = activity {
            ProcessInfo.processInfo.endActivity(a)
            activity = nil
        }
    }

    var selected: TimerItem? { items.first { $0.id == selectedID } ?? items.first }
    var running: [TimerItem] { items.filter { $0.state == .running } }

    // MARK: Actions

    func start(_ id: UUID) {
        doneQueue.removeAll { $0.id == id }
        update(id) { t in
            if t.state == .done || t.remainingWhenStopped <= 0 { t.remainingWhenStopped = Double(t.total); t.extra = nil }
            t.endDate = Date().addingTimeInterval(t.remainingWhenStopped)
            t.state = .running
        }
    }

    func pause(_ id: UUID) {
        doneQueue.removeAll { $0.id == id }
        update(id) { t in
            t.remainingWhenStopped = t.remaining(at: Date())
            t.endDate = nil
            t.state = .paused
        }
        // Jump to a timer that is still running (the one ending soonest).
        if selectedID == id, let next = running.min(by: { $0.remaining(at: Date()) < $1.remaining(at: Date()) }) {
            selectedID = next.id
        }
    }

    /// Space bar: pause a running timer, otherwise start or resume it.
    func toggle(_ id: UUID) {
        guard let t = items.first(where: { $0.id == id }) else { return }
        if t.state == .running { pause(id) } else { start(id) }
    }

    /// "Báo lại": a finished timer is activated again and runs its full time from the start.
    func snoozeAgain(_ id: UUID) {
        guard items.first(where: { $0.id == id })?.state == .done else { return }
        RingTones.stop()
        doneQueue.removeAll { $0.id == id }
        start(id)
        selectedID = id
    }

    func reset(_ id: UUID) {
        if doneQueue.contains(where: { $0.id == id }) { RingTones.stop() }
        doneQueue.removeAll { $0.id == id }
        update(id) { t in
            t.state = .idle; t.endDate = nil; t.remainingWhenStopped = Double(t.total); t.extra = nil
        }
    }

    func addMinute(_ id: UUID) {
        doneQueue.removeAll { $0.id == id }
        update(id) { t in
            switch t.state {
            case .running:
                t.endDate = (t.endDate ?? Date()).addingTimeInterval(60)
                t.extra = (t.extra ?? 0) + 60
            case .paused, .idle:
                // Not running: only add the minute, the user starts it themselves.
                t.remainingWhenStopped += 60
                t.extra = (t.extra ?? 0) + 60
            case .done:
                t.remainingWhenStopped = 60
                t.extra = nil
                t.endDate = Date().addingTimeInterval(60)
                t.state = .running
            }
        }
    }

    func dismissDone(_ id: UUID) {
        RingTones.stop()
        doneQueue.removeAll { $0.id == id }
        syncTicker()
    }

    func add(_ item: TimerItem) {
        items.append(item)
        selectedID = item.id
        save()
    }

    /// Drag to reorder: moves timer `id` to where `target` is. Run state is untouched. Saved by `commitOrder()`.
    func move(_ id: UUID, to target: UUID) { items.moveElement(id, to: target) }

    func commitOrder() { save() }

    /// Applies the edited fields to the live timer. The sheet holds an old copy, so its run state must not be written back.
    func replace(_ edited: TimerItem) {
        guard let i = items.firstIndex(where: { $0.id == edited.id }) else { return }
        let totalChanged = items[i].total != edited.total
        items[i].name = edited.name
        items[i].emoji = edited.emoji
        items[i].colorIndex = edited.colorIndex
        items[i].sound = edited.sound
        items[i].accessory = edited.accessory
        if totalChanged {
            items[i].total = edited.total
            items[i].state = .idle; items[i].endDate = nil
            items[i].remainingWhenStopped = Double(edited.total); items[i].extra = nil
            doneQueue.removeAll { $0.id == edited.id }
        }
        save()
    }

    func delete(_ id: UUID) {
        items.removeAll { $0.id == id }
        doneQueue.removeAll { $0.id == id }
        if selectedID == id || !items.contains(where: { $0.id == selectedID }) {
            selectedID = running.first?.id ?? items.first?.id
        }
        save()
    }

    // MARK: Engine

    private func tick() {
        let now = Date()
        updateActivity()
        var changed = false
        for i in items.indices where items[i].state == .running {
            guard let end = items[i].endDate, end <= now else { continue }
            items[i].state = .done
            items[i].endDate = nil
            items[i].remainingWhenStopped = 0
            // Ended while the Mac slept (or the app was closed) -> silent pop-up.
            doneQueue.append(DoneEntry(id: items[i].id, finishedAt: end, missed: endedWhileAway(end)))
            changed = true
        }
        if changed {
            save()
            NotificationCenter.default.post(name: .timerFinished, object: nil)
        }
        if let first = doneQueue.first, !first.missed, let t = items.first(where: { $0.id == first.id }) {
            RingTones.loop(t.sound, now: now)
        }
    }

    static func ring(_ sound: String) {
        let name: String? = switch sound {
        case "Chuông nhẹ": "Glass"
        case "Gà gáy": "Hero"
        case "Piano": "Ping"
        default: nil
        }
        if let name { NSSound(named: NSSound.Name(name))?.play() }
    }

    private func update(_ id: UUID, _ change: (inout TimerItem) -> Void) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        change(&items[i])
        save()
    }

    // MARK: Persistence

    private func save() {
        JSONFile.save(items, to: fileURL)
        updateActivity()
        syncTicker()
    }

    private func load() {
        // Unreadable file: JSONFile keeps it as a backup instead of overwriting the user's timers with the defaults.
        if let saved = JSONFile.load([TimerItem].self, from: fileURL).flatMap({ $0 }) {
            items = saved
        } else {
            items = TimerPreset.all.map { TimerItem(name: $0.name, emoji: $0.emoji, total: $0.total, colorIndex: $0.colorIndex, accessory: $0.accessory) }
            save()
        }
    }
}
