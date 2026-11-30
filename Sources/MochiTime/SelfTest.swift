#if DEV
import SwiftUI
import AppKit

/// Plain-text checks for the countdown date logic (no test target: the package has one executable).
enum CountdownSelfTest {
    static func run() -> Bool {
        let cal = CountCal.cal
        func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ mi: Int = 0) -> Date {
            cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: mi))!
        }
        func ymd(_ d: Date) -> String {
            let c = cal.dateComponents([.year, .month, .day], from: d)
            return "\(c.year!)-\(c.month!)-\(c.day!)"
        }
        func event(_ y: Int, _ m: Int, _ d: Int, rule: EventRepeat = .none, time: (Int, Int)? = nil) -> CountEvent {
            CountEvent(name: "t", icon: "📅", day: d, month: m, year: y, hasTime: time != nil,
                       hour: time?.0 ?? 9, minute: time?.1 ?? 0, repeatRule: rule, colorIndex: 0)
        }

        var failed = 0
        func check(_ name: String, _ ok: Bool, _ detail: String = "") {
            print((ok ? "PASS " : "FAIL ") + name + (ok || detail.isEmpty ? "" : "  → " + detail))
            if !ok { failed += 1 }
        }
        func expect(_ name: String, _ e: CountEvent, now: Date, _ date: String, past: Bool = false, today: Bool = false) {
            let o = e.occurrence(now: now)
            check(name, ymd(o.date) == date && o.isPast == past && o.isToday == today,
                  "got \(ymd(o.date)) past=\(o.isPast) today=\(o.isToday), want \(date) past=\(past) today=\(today)")
        }

        let now = at(2026, 10, 30, 10, 0)   // Friday
        expect("một lần, ở tương lai", event(2026, 12, 25), now: now, "2026-12-25")
        check("một lần: số ngày nguyên", Remaining(until: at(2026, 12, 25), now: now).days == 55)
        expect("một lần, đã qua", event(2026, 10, 1), now: now, "2026-10-1", past: true)
        expect("một lần, hôm nay không giờ", event(2026, 10, 30), now: now, "2026-10-30", today: true)
        expect("một lần, hôm nay giờ đã qua", event(2026, 10, 30, time: (9, 0)), now: now, "2026-10-30", past: true, today: true)
        expect("một lần, hôm nay giờ chưa tới", event(2026, 10, 30, time: (18, 0)), now: now, "2026-10-30", today: true)

        expect("hằng năm, năm nay chưa tới", event(2026, 12, 25, rule: .yearly), now: now, "2026-12-25")
        expect("hằng năm, năm nay đã qua", event(2020, 10, 20, rule: .yearly), now: now, "2027-10-20")
        expect("hằng năm, bắt đầu năm 2030", event(2030, 5, 1, rule: .yearly), now: now, "2030-5-1")
        expect("hằng năm, 29/2 bắt đầu 2028", event(2028, 2, 29, rule: .yearly), now: now, "2028-2-29")
        expect("hằng năm, 29/2 năm không nhuận", event(2024, 2, 29, rule: .yearly), now: at(2026, 11, 1), "2027-2-28")

        expect("hằng tháng, ngày 31 trong tháng 10", event(2026, 1, 31, rule: .monthly), now: now, "2026-10-31")
        expect("hằng tháng, ngày 31 sang tháng 11", event(2026, 1, 31, rule: .monthly), now: at(2026, 11, 1), "2026-11-30")
        expect("hằng tháng, bắt đầu 3/2027", event(2027, 3, 15, rule: .monthly), now: now, "2027-3-15")

        expect("hằng tuần, hôm nay đúng thứ", event(2026, 10, 23, rule: .weekly), now: now, "2026-10-30", today: true)
        expect("hằng tuần, giờ hôm nay đã qua", event(2026, 10, 23, rule: .weekly, time: (9, 0)), now: now, "2026-11-6")
        expect("hằng tuần, bắt đầu 4/1/2027", event(2027, 1, 4, rule: .weekly), now: now, "2027-1-4")

        expect("Tết sau 30/10/2026 → 6/2/2027", event(2027, 2, 6, rule: .tet), now: now, "2027-2-6")
        expect("Tết đúng ngày 6/2/2027", event(2027, 2, 6, rule: .tet), now: at(2027, 2, 6, 8), "2027-2-6", today: true)
        expect("Tết qua rồi → 26/1/2028", event(2027, 2, 6, rule: .tet), now: at(2027, 2, 7), "2028-1-26")

        expect("Tết 2030 theo lịch Việt = 2/2 (macOS ra 3/2)", event(2027, 2, 6, rule: .tet), now: at(2029, 3, 1), "2030-2-2")
        expect("Tết sau Tết 2030 → 23/1/2031", event(2027, 2, 6, rule: .tet), now: at(2030, 2, 3), "2031-1-23")
        expect("Tết 2046 (cuối bảng 20 năm)", event(2027, 2, 6, rule: .tet), now: at(2045, 3, 1), "2046-2-6")
        expect("Tết ngoài bảng (2048) dùng lịch macOS", event(2027, 2, 6, rule: .tet), now: at(2047, 3, 1), "2048-2-14")
        check("bảng Tết phủ 2027–2046", (2027...2046).allSatisfy { Holidays.tetTable[$0] != nil })

        // A file written by an older version (missing fields) must still load.
        let old = #"[{"name":"A","icon":"🎂","day":1,"month":2,"year":2027,"colorIndex":3}]"#.data(using: .utf8)!
        let decoded = try? JSONDecoder().decode([CountEvent].self, from: old)
        check("đọc file cũ thiếu trường", decoded?.first?.name == "A" && decoded?.first?.repeatRule == EventRepeat.none)

        // A damaged file must not crash: out-of-range numbers are clamped on load.
        let bad = #"[{"name":"B","day":99,"month":0,"year":9223372036854775807,"hour":99,"minute":-5,"repeatRule":"yearly"}]"#.data(using: .utf8)!
        if let b = (try? JSONDecoder().decode([CountEvent].self, from: bad))?.first {
            _ = b.occurrence(now: at(2026, 10, 30))
            check("file hỏng: số ngoài khoảng được kẹp", b.year == 2200 && b.month == 1 && b.day == 31 && b.hour == 23 && b.minute == 0)
        } else {
            check("file hỏng: số ngoài khoảng được kẹp", false, "không đọc được")
        }

        // Typed numbers in the timer sheet (hours/minutes/seconds).
        let m = 0...59, h = 0...23
        check("ô số: gõ 7 → 7", NumberFieldLogic.commit("7", range: m, fallback: 3) == 7)
        check("ô số: gõ 05 → 5", NumberFieldLogic.commit("05", range: m, fallback: 3) == 5)
        check("ô số: gõ 75 phút → kẹp 59", NumberFieldLogic.commit("75", range: m, fallback: 3) == 59)
        check("ô số: gõ 30 giờ → kẹp 23", NumberFieldLogic.commit("30", range: h, fallback: 0) == 23)
        check("ô số: để trống → giữ số cũ", NumberFieldLogic.commit("", range: m, fallback: 3) == 3)
        check("ô số: gõ chữ → giữ số cũ", NumberFieldLogic.commit("abc", range: m, fallback: 3) == 3)
        check("ô số: 00 → 0", NumberFieldLogic.commit("00", range: m, fallback: 3) == 0)

        // Timer sheet field colours: same hue and brightness as the sheet, only the saturation moves, and the digits stay readable.
        let sheetBG = TabTheme.timer.bg, typing = sheetBG.saturated(by: 0.18)
        func hsb(_ c: Color) -> (Double, Double, Double) {
            let n = NSColor(c).usingColorSpace(.sRGB)!
            var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            n.getHue(&h, saturation: &s, brightness: &b, alpha: &a)
            return (Double(h), Double(s), Double(b))
        }
        let (h0, s0, b0) = hsb(sheetBG), (h1, s1, b1) = hsb(typing)
        check("ô nhập: cùng sắc và độ sáng với khung", abs(h0 - h1) < 0.01 && abs(b0 - b1) < 0.01)
        check("ô nhập: độ bão hòa cao hơn khung", s1 > s0 + 0.1)
        check("ô nhập: chữ đọc được trên nền (≥ 4,5:1)", TabTheme.timer.head.contrast(with: typing) >= 4.5)

        print(failed == 0 ? "ALL PASS" : "\(failed) FAILED")
        return failed == 0
    }
}
#endif
