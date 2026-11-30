import Foundation
import SwiftUI

/// A city the user can add (catalog entry).
struct CityInfo: Identifiable, Hashable {
    let name: String
    let country: String
    let tzID: String
    let flag: String
    var id: String { tzID + name }

    var searchKey: String { Self.fold(PlaceText.allNames(city: name, country: country).joined(separator: " ")) }
    static func fold(_ s: String) -> String {
        s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "vi"))
            .replacingOccurrences(of: "đ", with: "d")
    }

    static let catalog: [CityInfo] = [
        .init(name: "Honolulu", country: "Hawaii", tzID: "Pacific/Honolulu", flag: "🇺🇸"),
        .init(name: "Los Angeles", country: "Mỹ", tzID: "America/Los_Angeles", flag: "🇺🇸"),
        .init(name: "Mexico City", country: "Mexico", tzID: "America/Mexico_City", flag: "🇲🇽"),
        .init(name: "New York", country: "Mỹ", tzID: "America/New_York", flag: "🇺🇸"),
        .init(name: "Toronto", country: "Canada", tzID: "America/Toronto", flag: "🇨🇦"),
        .init(name: "Rio de Janeiro", country: "Brazil", tzID: "America/Sao_Paulo", flag: "🇧🇷"),
        .init(name: "London", country: "Anh", tzID: "Europe/London", flag: "🇬🇧"),
        .init(name: "Paris", country: "Pháp", tzID: "Europe/Paris", flag: "🇫🇷"),
        .init(name: "Rome", country: "Ý", tzID: "Europe/Rome", flag: "🇮🇹"),
        .init(name: "Cairo", country: "Ai Cập", tzID: "Africa/Cairo", flag: "🇪🇬"),
        .init(name: "Istanbul", country: "Thổ Nhĩ Kỳ", tzID: "Europe/Istanbul", flag: "🇹🇷"),
        .init(name: "Dubai", country: "UAE", tzID: "Asia/Dubai", flag: "🇦🇪"),
        .init(name: "New Delhi", country: "Ấn Độ", tzID: "Asia/Kolkata", flag: "🇮🇳"),
        .init(name: "Kathmandu", country: "Nepal", tzID: "Asia/Kathmandu", flag: "🇳🇵"),
        .init(name: "Hà Nội", country: "Việt Nam", tzID: "Asia/Ho_Chi_Minh", flag: "🇻🇳"),
        .init(name: "Singapore", country: "Singapore", tzID: "Asia/Singapore", flag: "🇸🇬"),
        .init(name: "Hong Kong", country: "Hồng Kông", tzID: "Asia/Hong_Kong", flag: "🇭🇰"),
        .init(name: "Tokyo", country: "Nhật Bản", tzID: "Asia/Tokyo", flag: "🇯🇵"),
        .init(name: "Sydney", country: "Úc", tzID: "Australia/Sydney", flag: "🇦🇺"),
        .init(name: "Auckland", country: "New Zealand", tzID: "Pacific/Auckland", flag: "🇳🇿"),
        .init(name: "Seoul", country: "Hàn Quốc", tzID: "Asia/Seoul", flag: "🇰🇷"),
        .init(name: "Berlin", country: "Đức", tzID: "Europe/Berlin", flag: "🇩🇪"),
        .init(name: "Toulouse", country: "Pháp", tzID: "Europe/Paris", flag: "🇫🇷"),
        .init(name: "Torino", country: "Ý", tzID: "Europe/Rome", flag: "🇮🇹"),
        .init(name: "Townsville", country: "Úc", tzID: "Australia/Brisbane", flag: "🇦🇺"),
        .init(name: "Bangkok", country: "Thái Lan", tzID: "Asia/Bangkok", flag: "🇹🇭"),
        .init(name: "Jakarta", country: "Indonesia", tzID: "Asia/Jakarta", flag: "🇮🇩"),
        .init(name: "Manila", country: "Philippines", tzID: "Asia/Manila", flag: "🇵🇭"),
        .init(name: "Kuala Lumpur", country: "Malaysia", tzID: "Asia/Kuala_Lumpur", flag: "🇲🇾"),
        .init(name: "Thượng Hải", country: "Trung Quốc", tzID: "Asia/Shanghai", flag: "🇨🇳"),
        .init(name: "Bắc Kinh", country: "Trung Quốc", tzID: "Asia/Shanghai", flag: "🇨🇳"),
        .init(name: "Đài Bắc", country: "Đài Loan", tzID: "Asia/Taipei", flag: "🇹🇼"),
        .init(name: "TP. Hồ Chí Minh", country: "Việt Nam", tzID: "Asia/Ho_Chi_Minh", flag: "🇻🇳"),
        .init(name: "Đà Nẵng", country: "Việt Nam", tzID: "Asia/Ho_Chi_Minh", flag: "🇻🇳"),
        .init(name: "Moscow", country: "Nga", tzID: "Europe/Moscow", flag: "🇷🇺"),
        .init(name: "Madrid", country: "Tây Ban Nha", tzID: "Europe/Madrid", flag: "🇪🇸"),
        .init(name: "Amsterdam", country: "Hà Lan", tzID: "Europe/Amsterdam", flag: "🇳🇱"),
        .init(name: "Vienna", country: "Áo", tzID: "Europe/Vienna", flag: "🇦🇹"),
        .init(name: "Lisbon", country: "Bồ Đào Nha", tzID: "Europe/Lisbon", flag: "🇵🇹"),
        .init(name: "Johannesburg", country: "Nam Phi", tzID: "Africa/Johannesburg", flag: "🇿🇦"),
        .init(name: "Nairobi", country: "Kenya", tzID: "Africa/Nairobi", flag: "🇰🇪"),
        .init(name: "Chicago", country: "Mỹ", tzID: "America/Chicago", flag: "🇺🇸"),
        .init(name: "San Francisco", country: "Mỹ", tzID: "America/Los_Angeles", flag: "🇺🇸"),
        .init(name: "Vancouver", country: "Canada", tzID: "America/Vancouver", flag: "🇨🇦"),
        .init(name: "Buenos Aires", country: "Argentina", tzID: "America/Argentina/Buenos_Aires", flag: "🇦🇷"),
        .init(name: "Bogotá", country: "Colombia", tzID: "America/Bogota", flag: "🇨🇴"),
        .init(name: "Melbourne", country: "Úc", tzID: "Australia/Melbourne", flag: "🇦🇺"),
        .init(name: "Perth", country: "Úc", tzID: "Australia/Perth", flag: "🇦🇺"),
        .init(name: "Karachi", country: "Pakistan", tzID: "Asia/Karachi", flag: "🇵🇰"),
        .init(name: "Dhaka", country: "Bangladesh", tzID: "Asia/Dhaka", flag: "🇧🇩"),
        .init(name: "Phnom Penh", country: "Campuchia", tzID: "Asia/Phnom_Penh", flag: "🇰🇭"),
        .init(name: "Vientiane", country: "Lào", tzID: "Asia/Vientiane", flag: "🇱🇦"),
        .init(name: "Osaka", country: "Nhật Bản", tzID: "Asia/Tokyo", flag: "🇯🇵"),
    ]
}

/// A city the user has added; look is stored, never derived from the hour.
struct SavedCity: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var country: String
    var tzID: String
    var flag: String
    var colorIndex: Int
    var accessory: String = MochiAccessory.none.rawValue
    var sleeping = false

    var card: CardColor { CardColor.all[colorIndex % CardColor.all.count] }
    var mochiAccessory: MochiAccessory { MochiAccessory(rawValue: accessory) ?? .none }
    var timeZone: TimeZone { TimeZone(identifier: tzID) ?? .current }

    init(id: UUID = UUID(), name: String, country: String, tzID: String, flag: String,
         colorIndex: Int, accessory: String = MochiAccessory.none.rawValue, sleeping: Bool = false) {
        self.id = id; self.name = name; self.country = country; self.tzID = tzID; self.flag = flag
        self.colorIndex = colorIndex; self.accessory = accessory; self.sleeping = sleeping
    }

    // Fields added later must not make an older world.json unreadable.
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decode(String.self, forKey: .name)
        country = try c.decodeIfPresent(String.self, forKey: .country) ?? ""
        tzID = try c.decode(String.self, forKey: .tzID)
        flag = try c.decodeIfPresent(String.self, forKey: .flag) ?? "🌍"
        colorIndex = max(0, try c.decodeIfPresent(Int.self, forKey: .colorIndex) ?? 0)
        accessory = try c.decodeIfPresent(String.self, forKey: .accessory) ?? MochiAccessory.none.rawValue
        sleeping = try c.decodeIfPresent(Bool.self, forKey: .sleeping) ?? false
    }
}

@MainActor
final class WorldStore: ObservableObject {
    @Published var cities: [SavedCity] { didSet { if !reordering { save() } } }
    private var reordering = false   // dragging a card: the order is saved once, when it is let go
    @Published var selectedID: UUID?

    private static var fileURL: URL { JSONFile.url("world.json") }

    init() {
        // Unreadable file: JSONFile keeps it as a backup instead of overwriting the user's list.
        cities = JSONFile.load([SavedCity].self, from: Self.fileURL).flatMap { $0 } ?? Self.seed()
        selectedID = cities.first?.id
    }

    private func save() {
        JSONFile.save(cities, to: Self.fileURL)
    }

    private static func seed() -> [SavedCity] {
        func make(_ n: String, _ c: Int, _ a: MochiAccessory, _ sleep: Bool) -> SavedCity {
            let i = CityInfo.catalog.first { $0.name == n }!
            return SavedCity(name: i.name, country: i.country, tzID: i.tzID, flag: i.flag,
                             colorIndex: c, accessory: a.rawValue, sleeping: sleep)
        }
        return [make("Hà Nội", 0, .none, false), make("Tokyo", 1, .hat, true), make("Sydney", 1, .glasses, true),
                make("London", 2, .band, false), make("New York", 3, .bow, false), make("Paris", 2, .none, false)]
    }

    var selected: SavedCity? { cities.first { $0.id == selectedID } ?? cities.first }

    func contains(_ info: CityInfo) -> Bool { cities.contains { $0.name == info.name } }

    /// Color is picked in the dialog (random by default); the accessory is random.
    func add(_ info: CityInfo, colorIndex: Int) {
        if let existing = cities.first(where: { $0.name == info.name }) { selectedID = existing.id; return }
        let accessories: [MochiAccessory] = [.none, .hat, .glasses, .band, .bow]
        let c = SavedCity(name: info.name, country: info.country, tzID: info.tzID, flag: info.flag,
                          colorIndex: colorIndex, accessory: accessories.randomElement()!.rawValue)
        cities.append(c)
        selectedID = c.id
    }

    func remove(_ id: UUID) {
        cities.removeAll { $0.id == id }
        if selectedID == id { selectedID = cities.first?.id }
    }

    /// Drag to reorder: moves city `id` to where `target` is. Saved by `commitOrder()`.
    func move(_ id: UUID, to target: UUID) {
        reordering = true; defer { reordering = false }
        cities.moveElement(id, to: target)
    }

    func commitOrder() { save() }

    func update(_ c: SavedCity) {
        if let i = cities.firstIndex(where: { $0.id == c.id }) { cities[i] = c }
    }
}

/// City and country names as shown in the current language. The saved data keeps the Vietnamese names; the others are looked up here.
enum PlaceText {
    static let cityEn: [String: String] = [
        "Hà Nội": "Hanoi", "Thượng Hải": "Shanghai", "Bắc Kinh": "Beijing", "Đài Bắc": "Taipei",
        "TP. Hồ Chí Minh": "Ho Chi Minh City", "Đà Nẵng": "Da Nang",
    ]
    static let countryEn: [String: String] = [
        "Mỹ": "USA", "Anh": "UK", "Pháp": "France", "Ý": "Italy", "Ai Cập": "Egypt", "Thổ Nhĩ Kỳ": "Türkiye",
        "Ấn Độ": "India", "Việt Nam": "Vietnam", "Hồng Kông": "Hong Kong", "Nhật Bản": "Japan", "Úc": "Australia",
        "Hàn Quốc": "South Korea", "Đức": "Germany", "Thái Lan": "Thailand", "Trung Quốc": "China",
        "Đài Loan": "Taiwan", "Nga": "Russia", "Tây Ban Nha": "Spain", "Hà Lan": "Netherlands", "Áo": "Austria",
        "Bồ Đào Nha": "Portugal", "Nam Phi": "South Africa", "Campuchia": "Cambodia", "Lào": "Laos",
    ]

    /// Index into the [zh, ko, ja, th] rows of `PlaceNames`.
    private static func column(_ lang: AppLanguage) -> Int? {
        switch lang {
        case .zh: 0
        case .ko: 1
        case .ja: 2
        case .th: 3
        case .vi, .en: nil
        }
    }

    @MainActor static func city(_ name: String) -> String {
        let lang = Lang.shared.current
        if let c = column(lang) { return PlaceNames.cities[name]?[c] ?? name }
        return lang == .vi ? name : (cityEn[name] ?? name)
    }

    @MainActor static func country(_ name: String) -> String {
        let lang = Lang.shared.current
        if let c = column(lang) {
            if let code = PlaceNames.regions[name] { return lang.locale.localizedString(forRegionCode: code) ?? name }
            return PlaceNames.otherCountries[name]?[c] ?? name
        }
        return lang == .vi ? name : (countryEn[name] ?? name)
    }

    /// Every spelling of a city, in every language: the add-city search looks through all of them.
    static func allNames(city: String, country: String) -> [String] {
        var names = [city, country, cityEn[city] ?? "", countryEn[country] ?? ""]
        names += PlaceNames.cities[city] ?? []
        for lang in [AppLanguage.zh, .ko, .ja, .th] {
            if let code = PlaceNames.regions[country] { names.append(Locale(identifier: lang.localeID).localizedString(forRegionCode: code) ?? "") }
        }
        names += PlaceNames.otherCountries[country] ?? []
        return names
    }
}

/// Time formatting helpers, in the current language.
@MainActor
enum TimeText {
    private static var calendars: [String: Calendar] = [:]
    private static var formatters: [String: DateFormatter] = [:]
    private static let calendarLock = NSLock()

    /// One calendar per zone and language, built once: the detail views ask for it several times a second.
    /// Always Gregorian, so Thai dates read 2026, not the Buddhist year.
    static func calendar(_ tz: TimeZone) -> Calendar {
        let key = tz.identifier + "|" + Lang.shared.current.rawValue
        calendarLock.lock(); defer { calendarLock.unlock() }
        if let hit = calendars[key] { return hit }
        var c = Calendar(identifier: .gregorian); c.timeZone = tz; c.locale = Lang.shared.locale
        calendars[key] = c
        return c
    }

    /// A formatter with a fixed pattern in this zone and language, kept for reuse.
    private static func formatter(_ tz: TimeZone, _ pattern: String) -> DateFormatter {
        let cal = calendar(tz)
        let key = tz.identifier + "|" + Lang.shared.current.rawValue + "|" + pattern
        calendarLock.lock(); defer { calendarLock.unlock() }
        if let hit = formatters[key] { return hit }
        let f = DateFormatter()
        f.calendar = cal; f.locale = cal.locale; f.timeZone = tz; f.dateFormat = pattern
        formatters[key] = f
        return f
    }

    static func hm(_ d: Date, _ tz: TimeZone) -> String {
        let c = calendar(tz).dateComponents([.hour, .minute], from: d)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }
    static func seconds(_ d: Date, _ tz: TimeZone) -> String {
        String(format: "%02d", calendar(tz).component(.second, from: d))
    }

    private static let enMonths = ["", "January", "February", "March", "April", "May", "June", "July", "August",
                                   "September", "October", "November", "December"]
    static let shortMonths: [AppLanguage: [String]] = [
        .en: ["", "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"],
        .th: ["", "ม.ค.", "ก.พ.", "มี.ค.", "เม.ย.", "พ.ค.", "มิ.ย.", "ก.ค.", "ส.ค.", "ก.ย.", "ต.ค.", "พ.ย.", "ธ.ค."],
    ]

    /// T2…T7, CN / Mon…Sun / 周一… / 월… / 月… / จ.…
    static func weekdayShort(_ d: Date, _ tz: TimeZone) -> String {
        let w = calendar(tz).component(.weekday, from: d)
        switch Lang.shared.current {
        case .vi: return w == 1 ? "CN" : "T\(w)"
        case .en: return ["", "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][w]
        default: return formatter(tz, "EEE").string(from: d)
        }
    }
    static func weekdayLong(_ d: Date, _ tz: TimeZone) -> String {
        let w = calendar(tz).component(.weekday, from: d)
        switch Lang.shared.current {
        case .vi: return w == 1 ? "Chủ Nhật" : "Thứ " + ["", "", "Hai", "Ba", "Tư", "Năm", "Sáu", "Bảy"][w]
        case .en: return ["", "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"][w]
        default: return formatter(tz, "EEEE").string(from: d)
        }
    }
    static func longDate(_ d: Date, _ tz: TimeZone) -> String {
        let c = calendar(tz).dateComponents([.day, .month, .year], from: d)
        switch Lang.shared.current {
        case .vi: return "\(weekdayLong(d, tz)), \(c.day!) tháng \(c.month!), \(c.year!)"
        case .en: return "\(weekdayLong(d, tz)), \(enMonths[c.month!]) \(c.day!), \(c.year!)"
        case .zh, .ja: return formatter(tz, "y'年'M'月'd'日' EEEE").string(from: d)
        case .ko: return formatter(tz, "y'년' M'월' d'일' EEEE").string(from: d)
        case .th: return formatter(tz, "EEEE'ที่' d MMMM y").string(from: d)
        }
    }
    /// "25 Th12", "25 Dec", "12月25日", "12월 25일", "25 ธ.ค."
    static func dayMonth(_ day: Int, _ month: Int) -> String {
        switch Lang.shared.current {
        case .vi: return "\(day) Th\(month)"
        case .en: return "\(day) \(shortMonths[.en]![month])"
        case .zh, .ja: return "\(month)月\(day)日"
        case .ko: return "\(month)월 \(day)일"
        case .th: return "\(day) \(shortMonths[.th]![month])"
        }
    }
    static func utc(_ tz: TimeZone, _ d: Date) -> String {
        let s = tz.secondsFromGMT(for: d)
        let sign = s < 0 ? "-" : "+"
        let h = abs(s) / 3600, m = abs(s) % 3600 / 60
        return "UTC" + sign + (m == 0 ? "\(h)" : String(format: "%d:%02d", h, m))
    }
    static func relation(_ tz: TimeZone, _ d: Date) -> String {
        let diff = tz.secondsFromGMT(for: d) - TimeZone.autoupdatingCurrent.secondsFromGMT(for: d)
        let u = utc(tz, d)
        if diff == 0 { return tr("Cùng múi giờ với máy của bạn · {0}", "Same time zone as your Mac · {0}", u) }
        let h = abs(diff) / 3600, m = abs(diff) % 3600 / 60
        let amount = m == 0 ? tr("{0} giờ", "{0}h", h) : tr("{0} giờ {1} phút", "{0}h {1}m", h, m)
        return diff > 0
            ? tr("Nhanh hơn máy của bạn {0} · {1}", "{0} ahead of your Mac · {1}", amount, u)
            : tr("Chậm hơn máy của bạn {0} · {1}", "{0} behind your Mac · {1}", amount, u)
    }
    static func mood(_ d: Date, _ tz: TimeZone) -> String {
        switch calendar(tz).component(.hour, from: d) {
        case 5..<11: return tr("Buổi sáng. Một ngày mới bắt đầu.", "Morning. A new day begins.")
        case 11..<14: return tr("Buổi trưa. Đến giờ ăn rồi.", "Midday. Time to eat.")
        case 14..<18: return tr("Buổi chiều. Nắng đã dịu bớt.", "Afternoon. The sun has softened.")
        case 18..<22: return tr("Buổi tối. Mọi người đang về nhà.", "Evening. Everyone is heading home.")
        default: return tr("Đêm khuya. Phố đã yên giấc.", "Late night. The streets are asleep.")
        }
    }
}
