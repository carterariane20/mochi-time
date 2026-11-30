import Foundation

/// Pure alarm rules (no UI, no state): next ring time, labels, clock hands, ordering, loud-or-missed.
/// Weekdays are stored as 1 = T2 … 7 = CN (Monday first, as in the design), not as `Calendar` weekdays.
enum AlarmLogic {
    @MainActor static var dayNames: [String] {
        switch Lang.shared.current {
        case .vi: ["T2", "T3", "T4", "T5", "T6", "T7", "CN"]
        case .en: ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
        case .zh: ["一", "二", "三", "四", "五", "六", "日"]
        case .ko: ["월", "화", "수", "목", "금", "토", "일"]
        case .ja: ["月", "火", "水", "木", "金", "土", "日"]
        case .th: ["จ", "อ", "พ", "พฤ", "ศ", "ส", "อา"]
        }
    }

    /// "Thứ Hai", "Monday", "星期一"… for day 1 = Monday … 7 = Sunday, from the system's names in the current language.
    @MainActor static func weekdayName(_ day: Int) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = Lang.shared.locale
        return cal.weekdaySymbols[day % 7]
    }

    static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone.autoupdatingCurrent
        return c
    }()

    /// `Calendar` numbers Sunday as 1; ours numbers Monday as 1 and Sunday as 7.
    static func calendarWeekday(_ day: Int) -> Int { day % 7 + 1 }

    /// The first ring strictly after `after`. No weekdays = a one-time alarm (next time the clock shows hour:minute).
    /// A time that does not exist (daylight-saving gap) rings at the next valid time.
    static func nextFire(hour: Int, minute: Int, weekdays: Set<Int>, after: Date, calendar cal: Calendar = AlarmLogic.calendar) -> Date? {
        let days: [Int?] = weekdays.isEmpty ? [nil] : weekdays.sorted().map { Optional($0) }
        var best: Date?
        for day in days {
            var comps = DateComponents(hour: hour, minute: minute, second: 0)
            if let day { comps.weekday = calendarWeekday(day) }
            guard let d = cal.nextDate(after: after, matching: comps, matchingPolicy: .nextTime,
                                       repeatedTimePolicy: .first, direction: .forward) else { continue }
            if best == nil || d < best! { best = d }
        }
        return best
    }

    // MARK: Labels

    /// "Hằng ngày", "Một lần", "T2–T6" (3 or more days in a row), otherwise a list: "T7, CN", "T2, T4, T6".
    @MainActor static func repeatLabel(_ weekdays: Set<Int>) -> String {
        let days = weekdays.filter { (1...7).contains($0) }.sorted()
        if days.isEmpty { return tr("Một lần", "Once") }
        if days.count == 7 { return tr("Hằng ngày", "Every day") }
        var parts: [String] = []
        var i = 0
        while i < days.count {
            var j = i
            while j + 1 < days.count, days[j + 1] == days[j] + 1 { j += 1 }
            if j - i + 1 >= 3 { parts.append("\(dayNames[days[i] - 1])–\(dayNames[days[j] - 1])") }
            else { for k in i...j { parts.append(dayNames[days[k] - 1]) } }
            i = j + 1
        }
        return parts.joined(separator: ", ")
    }

    /// "8 giờ 54 phút", "1 ngày 2 giờ", "chưa đầy 1 phút". Rounds up to whole minutes, so 8:53:52 reads 8 giờ 54 phút.
    @MainActor static func untilLabel(from now: Date, to fire: Date) -> String {
        let secs = fire.timeIntervalSince(now)
        if secs < 60 { return tr("chưa đầy 1 phút", "less than a minute") }
        let total = Int((secs / 60).rounded(.up))
        let d = total / 1440, h = (total % 1440) / 60, m = total % 60
        var parts: [String] = []
        if d > 0 { parts.append(tr("{0} ngày", d == 1 ? "1 day" : "{0} days", d)) }
        if h > 0 { parts.append(tr("{0} giờ", "{0} hr", h)) }
        if m > 0, d == 0 || h == 0 { parts.append(tr("{0} phút", "{0} min", m)) }
        return parts.joined(separator: Lang.shared.joiner)
    }

    static func timeText(hour: Int, minute: Int) -> String { String(format: "%02d:%02d", hour, minute) }

    static func hhmm(_ date: Date, calendar cal: Calendar = AlarmLogic.calendar) -> String {
        let c = cal.dateComponents([.hour, .minute], from: date)
        return timeText(hour: c.hour ?? 0, minute: c.minute ?? 0)
    }

    // MARK: Clock hands (design: SceneAlarm, 06:30 → 195° and 180°)

    static func hourAngle(hour: Int, minute: Int) -> Double { Double(hour % 12) * 30 + Double(minute) * 0.5 }
    static func minuteAngle(minute: Int) -> Double { Double(minute) * 6 }

    // MARK: Order

    /// Alarms that are on first, by time of day; then the ones that are off, also by time of day.
    static func sorted(_ items: [AlarmItem]) -> [AlarmItem] {
        items.sorted { a, b in
            if a.enabled != b.enabled { return a.enabled }
            if a.hour != b.hour { return a.hour < b.hour }
            if a.minute != b.minute { return a.minute < b.minute }
            return a.name < b.name
        }
    }

    // MARK: Loud or missed

    /// A ring is silent ("Đã lỡ") when it is more than `lateTolerance` late (the app was closed or the Mac was busy)
    /// or when its time falls inside a stretch the user was away (Mac asleep, screen off, locked).
    static func isMissed(fire: Date, now: Date, wasAway: (Date) -> Bool, lateTolerance: TimeInterval = 60) -> Bool {
        now.timeIntervalSince(fire) > lateTolerance || wasAway(fire)
    }

    /// The most recent occurrence at or before `now`, starting from the stored `first` one that went unnoticed.
    /// Several misses of the same repeating alarm collapse into this single, latest one.
    static func latestDue(first: Date, hour: Int, minute: Int, weekdays: Set<Int>, now: Date, calendar cal: Calendar = AlarmLogic.calendar) -> Date {
        var latest = first
        var guardLoop = 0
        while guardLoop < 800, let n = nextFire(hour: hour, minute: minute, weekdays: weekdays, after: latest, calendar: cal), n <= now {
            latest = n
            guardLoop += 1
        }
        return latest
    }
}

/// How the rules above are applied. One line to flip when the screen-off rule should change.
enum AlarmPolicy {
    /// Screen off, screen saver or locked screen count as "away" (silent pop-up), like a sleeping Mac.
    static let silentWhenDisplayOff = true
    /// Seconds a ringing alarm goes on before it stops by itself.
    static let ringLimit: TimeInterval = 5 * 60
    static let snoozeMinutes = 5
}
