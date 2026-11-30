import Foundation
import SwiftUI

enum EventRepeat: String, Codable, CaseIterable {
    case none, yearly, monthly, weekly
    /// Lunar New Year: moves with the lunar calendar, so it is not a fixed day each year.
    case tet
    /// The repeat choices shown as chips; `.tet` only comes from the Tết suggestion.
    static let choices: [EventRepeat] = [.none, .yearly, .monthly, .weekly]
    @MainActor var title: String {
        switch self {
        case .tet: return tr("Tết âm lịch", "Lunar New Year")
        case .none: return tr("Không", "Never")
        case .yearly: return tr("Hằng năm", "Yearly")
        case .monthly: return tr("Hằng tháng", "Monthly")
        case .weekly: return tr("Hằng tuần", "Weekly")
        }
    }
}

/// An event the user counts down to. The date is stored as plain numbers so it never shifts with the time zone.
struct CountEvent: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var icon: String
    var day: Int
    var month: Int
    var year: Int
    var hasTime = false
    var hour = 9
    var minute = 0
    var repeatRule: EventRepeat = .none
    var colorIndex: Int
    var accessory: String = MochiAccessory.none.rawValue
    var note = ""

    var card: CardColor { CardColor.all[colorIndex % CardColor.all.count] }
    var mochiAccessory: MochiAccessory { MochiAccessory(rawValue: accessory) ?? .none }
}

/// Reads every field with a default, so a field added later never makes an old file unreadable.
extension CountEvent {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        icon = try c.decodeIfPresent(String.self, forKey: .icon) ?? "📅"
        day = min(31, max(1, try c.decodeIfPresent(Int.self, forKey: .day) ?? 1))
        month = min(12, max(1, try c.decodeIfPresent(Int.self, forKey: .month) ?? 1))
        year = min(2200, max(1900, try c.decodeIfPresent(Int.self, forKey: .year) ?? 2026))
        hasTime = try c.decodeIfPresent(Bool.self, forKey: .hasTime) ?? false
        hour = min(23, max(0, try c.decodeIfPresent(Int.self, forKey: .hour) ?? 9))
        minute = min(59, max(0, try c.decodeIfPresent(Int.self, forKey: .minute) ?? 0))
        repeatRule = (try? c.decodeIfPresent(EventRepeat.self, forKey: .repeatRule)) ?? .none
        colorIndex = max(0, try c.decodeIfPresent(Int.self, forKey: .colorIndex) ?? 0)
        accessory = try c.decodeIfPresent(String.self, forKey: .accessory) ?? MochiAccessory.none.rawValue
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
    }
}

/// Where an event lands relative to "now".
struct Occurrence {
    let date: Date        // the moment the count ends (start of day when no time is set)
    let isPast: Bool      // already happened and does not repeat
    let isToday: Bool
}

enum CountCal {
    /// Built once: the zone is `autoupdatingCurrent`, so it still follows system changes.
    static let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone.autoupdatingCurrent
                return c
    }()

    static func daysIn(month: Int, year: Int) -> Int {
        let c = cal
        guard let d = c.date(from: DateComponents(year: year, month: month, day: 1)),
              let r = c.range(of: .day, in: .month, for: d) else { return 31 }
        return r.count
    }
}

extension CountEvent {
    /// The next moment the event happens (or the last one, for a one-off that has passed).
    func occurrence(now: Date = Date()) -> Occurrence {
        let cal = CountCal.cal
        let today = cal.startOfDay(for: now)

        func make(_ y: Int, _ m: Int, _ d: Int) -> Date {
            let dd = min(d, CountCal.daysIn(month: m, year: y))
            return cal.date(from: DateComponents(year: y, month: m, day: dd, hour: hasTime ? hour : 0, minute: hasTime ? minute : 0))
                ?? now
        }
        func alive(_ t: Date) -> Bool { hasTime ? t >= now : cal.startOfDay(for: t) >= today }

        // A repeating event never happens before its own start date.
        let start = cal.startOfDay(for: cal.date(from: DateComponents(year: year, month: month, day: day)) ?? now)
        func valid(_ t: Date) -> Bool { alive(t) && cal.startOfDay(for: t) >= start }
        func tetDate(_ from: Date) -> Date {
            let c = cal.dateComponents([.year, .month, .day], from: Holidays.tetNguyenDan(after: from))
            return make(c.year!, c.month!, c.day!)
        }

        let target: Date
        switch repeatRule {
        case .none:
            target = make(year, month, day)
        case .yearly:
            let lo = max(cal.component(.year, from: now), year)
            target = (lo...lo + 8).map { make($0, month, day) }.first(where: valid) ?? make(lo + 8, month, day)
        case .monthly:
            let c = cal.dateComponents([.year, .month], from: now)
            var y = c.year!, m = c.month!
            if (year, month) > (y, m) { y = year; m = month }
            var found: Date?
            for _ in 0..<26 {
                let t = make(y, m, day)
                if valid(t) { found = t; break }
                m += 1; if m > 12 { m = 1; y += 1 }
            }
            target = found ?? make(y, m, day)
        case .weekly:
            let wd = cal.component(.weekday, from: start)
            let from = max(today, start)
            var found: Date?
            for k in 0..<8 {
                guard let d = cal.date(byAdding: .day, value: k, to: from), cal.component(.weekday, from: d) == wd else { continue }
                let c = cal.dateComponents([.year, .month, .day], from: d)
                let t = make(c.year!, c.month!, c.day!)
                if alive(t) { found = t; break }
            }
            target = found ?? make(year, month, day)
        case .tet:
            var t = tetDate(now)
            if !alive(t), let next = cal.date(byAdding: .day, value: 1, to: today) { t = tetDate(next) }
            target = t
        }
        return Occurrence(date: target, isPast: repeatRule == .none && !alive(target), isToday: cal.isDate(target, inSameDayAs: now))
    }

    /// Whole days since a one-off event happened.
    func daysSince(_ o: Occurrence, now: Date = Date()) -> Int {
        let cal = CountCal.cal
        return max(0, cal.dateComponents([.day], from: cal.startOfDay(for: o.date), to: cal.startOfDay(for: now)).day ?? 0)
    }
}

/// Days / hours / minutes / seconds left until `date`.
struct Remaining {
    let days: Int, hours: Int, minutes: Int, seconds: Int
    init(until date: Date, now: Date) {
        let s = max(0, Int(date.timeIntervalSince(now)))
        days = s / 86400; hours = s % 86400 / 3600; minutes = s % 3600 / 60; seconds = s % 60
    }
}

// MARK: - Store

@MainActor
final class CountdownStore: ObservableObject {
    @Published var events: [CountEvent] { didSet { save() } }
    @Published var selectedID: UUID?

    private static var fileURL: URL { JSONFile.url("countdown.json") }

    init() {
        if let data = try? Data(contentsOf: Self.fileURL) {
            if let saved = try? JSONDecoder().decode([CountEvent].self, from: data) {
                events = saved
            } else {
                // Never overwrite a file we cannot read: keep a copy next to it first.
                let backup = Self.fileURL.deletingLastPathComponent().appendingPathComponent("countdown.unreadable.json")
                if !FileManager.default.fileExists(atPath: backup.path) { try? data.write(to: backup) }   // keep the first copy
                events = Self.seed()
            }
        } else {
            events = Self.seed()
        }
        selectedID = sorted().first?.id
    }

    private func save() {
        JSONFile.save(events, to: Self.fileURL)
    }

    /// Generic events only; personal ones come with later updates.
    @MainActor private static func seed() -> [CountEvent] {
        let now = Date(), cal = CountCal.cal
        let y = cal.component(.year, from: now)
        let tet = Holidays.tetNguyenDan(after: now)
        let tc = cal.dateComponents([.day, .month, .year], from: tet)
        return [
            CountEvent(name: tr("Giáng sinh", "Christmas"), icon: "🎄", day: 25, month: 12, year: y, repeatRule: .yearly, colorIndex: 5),
            CountEvent(name: tr("Tết Dương lịch", "New Year"), icon: "🎆", day: 1, month: 1, year: y + 1, repeatRule: .yearly, colorIndex: 1,
                       accessory: MochiAccessory.glasses.rawValue),
            CountEvent(name: tr("Tết Nguyên Đán", "Tết"), icon: "🧧", day: tc.day!, month: tc.month!, year: tc.year!, repeatRule: .tet, colorIndex: 4,
                       accessory: MochiAccessory.bow.rawValue, note: tr("Mua bánh chưng, dọn nhà.", "Buy bánh chưng, tidy the house.")),
            CountEvent(name: "Valentine", icon: "💝", day: 14, month: 2, year: y + 1, repeatRule: .yearly, colorIndex: 6,
                       accessory: MochiAccessory.band.rawValue),
        ]
    }

    /// Upcoming first (soonest on the left), events that already passed last.
    func sorted(now: Date = Date()) -> [CountEvent] {
        let pairs = events.map { ($0, $0.occurrence(now: now)) }
        let up = pairs.filter { !$0.1.isPast }.sorted { $0.1.date < $1.1.date }
        let past = pairs.filter { $0.1.isPast }.sorted { $0.1.date > $1.1.date }
        return (up + past).map(\.0)
    }

    var selected: CountEvent? { events.first { $0.id == selectedID } ?? sorted().first }

    func add(_ e: CountEvent) { events.append(e); selectedID = e.id }

    func update(_ e: CountEvent) {
        if let i = events.firstIndex(where: { $0.id == e.id }) { events[i] = e }
    }

    func remove(_ id: UUID) {
        events.removeAll { $0.id == id }
        if selectedID == id { selectedID = sorted().first?.id }
    }
}

// MARK: - Suggestions

enum Holidays {
    /// Mùng 1 Tết Nguyên Đán 2026–2047, by the Vietnamese lunar calendar (new moon day at UTC+7).
    /// Computed with the astronomical method of Hồ Ngọc Đức and checked against macOS's lunar calendar:
    /// the two agree on every year except 2030 (Vietnam 2/2, China and macOS 3/2), so macOS alone is not enough.
    static let tetTable: [Int: (month: Int, day: Int)] = [
        2026: (2, 17), 2027: (2, 6), 2028: (1, 26), 2029: (2, 13), 2030: (2, 2), 2031: (1, 23),
        2032: (2, 11), 2033: (1, 31), 2034: (2, 19), 2035: (2, 8), 2036: (1, 28), 2037: (2, 15),
        2038: (2, 4), 2039: (1, 24), 2040: (2, 12), 2041: (2, 1), 2042: (1, 22), 2043: (2, 10),
        2044: (1, 30), 2045: (2, 17), 2046: (2, 6), 2047: (1, 26),
    ]

    /// The first Tết on or after `date`.
    static func tetNguyenDan(after date: Date) -> Date {
        let cal = CountCal.cal
        let today = cal.startOfDay(for: date)
        let y0 = cal.component(.year, from: date)
        for y in y0...y0 + 2 {
            if let t = tet(in: y), t >= today { return t }
        }
        return date
    }

    /// Mùng 1 Tết of one Gregorian year: from the table, else from macOS's lunar calendar
    /// (which can be a day off from the Vietnamese one in rare years).
    static func tet(in year: Int) -> Date? {
        let cal = CountCal.cal
        if let e = tetTable[year] { return cal.date(from: DateComponents(year: year, month: e.month, day: e.day)) }
        var greg = Calendar(identifier: .gregorian)
        greg.timeZone = TimeZone(identifier: "Asia/Ho_Chi_Minh") ?? .current
        var lunar = Calendar(identifier: .chinese)
        lunar.timeZone = greg.timeZone
        guard var d = greg.date(from: DateComponents(year: year, month: 1, day: 15)) else { return nil }
        for _ in 0..<50 {
            let c = lunar.dateComponents([.month, .day, .isLeapMonth], from: d)
            if c.month == 1 && c.day == 1 && c.isLeapMonth != true {
                return cal.date(from: greg.dateComponents([.year, .month, .day], from: d))
            }
            d = greg.date(byAdding: .day, value: 1, to: d)!
        }
        return nil
    }

    private static func blackFriday(_ y: Int) -> Date {
        let cal = CountCal.cal
        let first = cal.date(from: DateComponents(year: y, month: 11, day: 1))!
        let wd = cal.component(.weekday, from: first)              // 1 = Sunday
        let firstThu = 1 + (5 - wd + 7) % 7
        return cal.date(from: DateComponents(year: y, month: 11, day: firstThu + 21 + 1))!
    }

    struct Suggestion: Identifiable {
        let name: String, icon: String, date: Date, rule: EventRepeat
        var id: String { name }
    }

    /// The next few well-known dates, nearest first.
    @MainActor static func upcoming(now: Date = Date()) -> [Suggestion] {
        let cal = CountCal.cal
        let today = cal.startOfDay(for: now)
        let y = cal.component(.year, from: now)
        func fixed(_ n: String, _ i: String, _ m: Int, _ d: Int) -> [Suggestion] {
            [y, y + 1].compactMap { cal.date(from: DateComponents(year: $0, month: m, day: d)) }
                .filter { $0 >= today }.prefix(1).map { Suggestion(name: n, icon: i, date: $0, rule: .yearly) }
        }
        var all: [Suggestion] = []
        all += [y, y + 1].map { Suggestion(name: "Black Friday", icon: "🛍️", date: blackFriday($0), rule: .none) }.filter { $0.date >= today }.prefix(1)
        all += fixed(tr("Giáng sinh", "Christmas"), "🎄", 12, 25)
        all += fixed(tr("Năm mới", "New Year's"), "🎆", 1, 1)
        all += fixed("Valentine", "💝", 2, 14)
        all.append(Suggestion(name: tr("Tết Nguyên Đán", "Tết"), icon: "🧧", date: tetNguyenDan(after: now), rule: .tet))
        return all.sorted { $0.date < $1.date }
    }
}

@MainActor
enum CountText {
    /// "15 Th11 | CN", with the year ('27) when it is not this year.
    static func cardCaption(_ e: CountEvent, _ o: Occurrence, now: Date = Date()) -> String {
        let cal = CountCal.cal
        let c = cal.dateComponents([.day, .month, .year], from: o.date)
        let yearPart = c.year == cal.component(.year, from: now) ? "" : String(format: " '%02d", (c.year ?? 0) % 100)
        return "\(TimeText.dayMonth(c.day!, c.month!))\(yearPart) | \(TimeText.weekdayShort(o.date, .current))"
    }

    static func shortDate(_ d: Date) -> String {
        let c = CountCal.cal.dateComponents([.day, .month], from: d)
        return "\(c.day!)/\(c.month!)"
    }

    static func repeatLine(_ e: CountEvent) -> String? {
        let cal = CountCal.cal
        let time = e.hasTime ? String(format: " · %02d:%02d", e.hour, e.minute) : ""
        switch e.repeatRule {
        case .none: return e.hasTime ? String(format: tr("Lúc %02d:%02d", "At %02d:%02d"), e.hour, e.minute) : nil
        case .yearly: return tr("Lặp mỗi năm", "Repeats yearly") + time
        case .tet: return tr("Lặp mỗi năm theo âm lịch", "Repeats yearly by the lunar calendar") + time
        case .monthly: return tr("Lặp mỗi tháng vào ngày {0}", "Repeats monthly on day {0}", e.day) + time
        case .weekly:
            let base = cal.date(from: DateComponents(year: e.year, month: e.month, day: e.day)) ?? Date()
            return tr("Lặp mỗi tuần", "Repeats weekly") + " · \(TimeText.weekdayLong(base, .current))" + time
        }
    }
}
