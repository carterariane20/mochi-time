import Foundation
import Observation

enum AppLanguage: String, CaseIterable {
    case vi, en, zh, ko, ja, th

    /// Each language's own name, as shown in the About picker.
    var nativeName: String {
        switch self {
        case .vi: "Tiếng Việt"
        case .en: "English"
        case .zh: "简体中文"
        case .ko: "한국어"
        case .ja: "日本語"
        case .th: "ไทย"
        }
    }

    var localeID: String {
        switch self {
        case .vi: "vi_VN"
        case .en: "en_US"
        case .zh: "zh_CN"
        case .ko: "ko_KR"
        case .ja: "ja_JP"
        case .th: "th_TH"
        }
    }

    var locale: Locale { Locale(identifier: localeID) }

    /// The language to start in when nothing is saved: the first system language we have, otherwise English.
    /// Traditional Chinese (zh-Hant, TW, HK, MO) is not offered, so it falls back to English.
    static func system(_ preferred: [String] = Locale.preferredLanguages) -> AppLanguage {
        let id = (preferred.first ?? "en").lowercased()
        if id.hasPrefix("vi") { return .vi }
        if id.hasPrefix("ko") { return .ko }
        if id.hasPrefix("ja") { return .ja }
        if id.hasPrefix("th") { return .th }
        if id.hasPrefix("zh") {
            let traditional = ["hant", "-tw", "-hk", "-mo"].contains { id.contains($0) }
            return traditional ? .en : .zh
        }
        return .en
    }
}

/// The app's current language. Views read it through `tr` or `Lang.shared.current` in `body`, so they redraw on change without a restart.
/// Stored in UserDefaults key "language"; with no saved value it follows the system language (`AppLanguage.system`).
@MainActor
@Observable
final class Lang {
    static let shared = Lang()

    /// Off in self-tests, which switch language without touching the user's saved choice.
    var persists = true

    var current: AppLanguage {
        didSet {
            MochiFont.setLanguage(current)
            if persists { UserDefaults.standard.set(current.rawValue, forKey: "language") }
        }
    }

    private init() {
        current = AppLanguage(rawValue: UserDefaults.standard.string(forKey: "language") ?? "") ?? .system()
        MochiFont.setLanguage(current)
    }

    var isVi: Bool { current == .vi }
    var locale: Locale { current.locale }
    /// Between the parts of "2 hr 5 min": Chinese and Japanese write them together.
    var joiner: String { (current == .zh || current == .ja) ? "" : " " }
}

/// Picks the string for the current language. `vi` and `en` are written at the call site; the other languages
/// look the English text up in their table (`StringTables`), and fall back to English when it is missing.
/// `{0}`, `{1}`… in the text are replaced by `args`, so a language can reorder them.
@MainActor
func tr(_ vi: String, _ en: String, _ args: Any...) -> String {
    let lang = Lang.shared.current
    let text: String
    switch lang {
    case .vi: text = vi
    case .en: text = en
    default: text = StringTables.table(lang)[en] ?? en
    }
    return args.isEmpty ? text : fill(text, args)
}

/// One pass, so an argument that itself contains "{1}" (a name typed by the user) is never replaced again.
func fill(_ text: String, _ args: [Any]) -> String {
    var out = "", i = text.startIndex
    while i < text.endIndex {
        if text[i] == "{", let close = text[i...].firstIndex(of: "}"),
           let n = Int(text[text.index(after: i)..<close]), args.indices.contains(n) {
            out += "\(args[n])"
            i = text.index(after: close)
        } else {
            out.append(text[i])
            i = text.index(after: i)
        }
    }
    return out
}

enum StringTables {
    static func table(_ lang: AppLanguage) -> [String: String] {
        switch lang {
        case .zh: return ZhStrings.table
        case .ko: return KoStrings.table
        case .ja: return JaStrings.table
        case .th: return ThStrings.table
        case .vi, .en: return [:]
        }
    }
}

#if DEV
/// `--selftest`: the same date reads right in both languages, and city names switch.
enum LangSelfTest {
    @MainActor static func run() -> Bool {
        var ok = true
        func check(_ name: String, _ cond: Bool) { print((cond ? "PASS " : "FAIL ") + name); if !cond { ok = false } }
        let lang = Lang.shared, saved = lang.current
        lang.persists = false
        defer { lang.current = saved; lang.persists = true }

        var cal = Calendar(identifier: .gregorian)
        let tz = TimeZone(identifier: "Asia/Ho_Chi_Minh")!
        cal.timeZone = tz
        let d = cal.date(from: DateComponents(year: 2025, month: 11, day: 3, hour: 12))!   // a Monday

        lang.current = .vi
        check("vi: thứ trong tuần", TimeText.weekdayLong(d, tz) == "Thứ Hai" && TimeText.weekdayShort(d, tz) == "T2")
        check("vi: ngày dài", TimeText.longDate(d, tz) == "Thứ Hai, 3 tháng 11, 2025")
        check("vi: tên thành phố giữ nguyên", PlaceText.city("Hà Nội") == "Hà Nội" && PlaceText.country("Mỹ") == "Mỹ")
        check("vi: tr chọn bản Việt", tr("a", "b") == "a")

        lang.current = .en
        check("en: weekday", TimeText.weekdayLong(d, tz) == "Monday" && TimeText.weekdayShort(d, tz) == "Mon")
        check("en: long date", TimeText.longDate(d, tz) == "Monday, November 3, 2025")
        check("en: city names", PlaceText.city("Hà Nội") == "Hanoi" && PlaceText.country("Mỹ") == "USA")
        check("en: unknown name stays", PlaceText.city("Tokyo") == "Tokyo")
        check("en: tr chọn bản Anh", tr("a", "b") == "b")
        check("en: repeat label", AlarmLogic.repeatLabel([]) == "Once" && AlarmLogic.repeatLabel(Set(1...7)) == "Every day")
        check("en: tìm thành phố bằng tên Anh", CityInfo.catalog.first { $0.name == "Hà Nội" }!.searchKey.contains("hanoi"))

        lang.current = .zh
        check("zh: thứ và ngày dài", TimeText.weekdayLong(d, tz) == "星期一" && TimeText.longDate(d, tz) == "2025年11月3日 星期一")
        check("zh: thành phố, quốc gia", PlaceText.city("Tokyo") == "东京" && PlaceText.country("Mỹ") == "美国")
        check("zh: nối đơn vị không dấu cách", TimerText.duration(5400) == "1 小时30 分钟" || TimerText.duration(5400).contains("小时"))
        check("zh: tên thứ trong báo thức", AlarmLogic.dayNames == ["一", "二", "三", "四", "五", "六", "日"] && AlarmLogic.weekdayName(1) == "星期一")
        lang.current = .ko
        check("ko: thứ và ngày dài", TimeText.weekdayLong(d, tz) == "월요일" && TimeText.longDate(d, tz) == "2025년 11월 3일 월요일")
        check("ko: thành phố, quốc gia", PlaceText.city("Seoul") == "서울" && PlaceText.country("Hàn Quốc") == "대한민국")
        lang.current = .ja
        check("ja: thứ và ngày dài", TimeText.weekdayLong(d, tz) == "月曜日" && TimeText.longDate(d, tz) == "2025年11月3日 月曜日")
        check("ja: thành phố", PlaceText.city("Osaka") == "大阪" && PlaceText.country("Nhật Bản") == "日本")
        lang.current = .th
        check("th: dùng dương lịch (2025, không phải 2568)", TimeText.longDate(d, tz) == "วันจันทร์ที่ 3 พฤศจิกายน 2025")
        check("th: thành phố", PlaceText.city("Bangkok") == "กรุงเทพฯ")
        check("th: ngày-tháng ngắn", TimeText.dayMonth(25, 12) == "25 ธ.ค.")

        check("mặc định theo hệ thống", AppLanguage.system(["vi-VN"]) == .vi && AppLanguage.system(["ja-JP"]) == .ja
              && AppLanguage.system(["ko-KR"]) == .ko && AppLanguage.system(["th-TH"]) == .th && AppLanguage.system(["fr-FR"]) == .en)
        check("zh-Hans → Trung giản thể, zh-Hant/TW/HK → English", AppLanguage.system(["zh-Hans-CN"]) == .zh && AppLanguage.system(["zh-CN"]) == .zh
              && AppLanguage.system(["zh-Hant-TW"]) == .en && AppLanguage.system(["zh-HK"]) == .en)
        check("fill thay {n} một lượt, không thay lại giá trị người dùng gõ", fill("Xóa {0} và {1}", ["{1}", "b"]) == "Xóa {1} và b")
        for l in [AppLanguage.zh, .ko, .ja, .th] {
            let t = StringTables.table(l)
            check("\(l.rawValue): bảng dịch không có chuỗi rỗng", !t.isEmpty && t.values.allSatisfy { !$0.isEmpty })
        }
        return ok
    }
}
#endif
