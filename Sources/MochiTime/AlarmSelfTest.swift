#if DEV
import Foundation

/// Plain-text checks for the alarm rules (run with `MochiTime --selftest`).
enum AlarmSelfTest {
    @MainActor static func run() -> Bool {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Ho_Chi_Minh")!
        func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ mi: Int = 0, _ s: Int = 0, in c: Calendar? = nil) -> Date {
            (c ?? cal).date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: mi, second: s))!
        }
        func text(_ d: Date?, in c: Calendar? = nil) -> String {
            guard let d else { return "nil" }
            let k = (c ?? cal).dateComponents([.year, .month, .day, .hour, .minute], from: d)
            return String(format: "%d-%d-%d %02d:%02d", k.year!, k.month!, k.day!, k.hour!, k.minute!)
        }
        func next(_ h: Int, _ m: Int, _ w: Set<Int>, after: Date, in c: Calendar? = nil) -> String {
            text(AlarmLogic.nextFire(hour: h, minute: m, weekdays: w, after: after, calendar: c ?? cal), in: c)
        }

        var failed = 0
        func check(_ name: String, _ ok: Bool, _ detail: String = "") {
            print((ok ? "PASS " : "FAIL ") + name + (ok || detail.isEmpty ? "" : "  → " + detail))
            if !ok { failed += 1 }
        }
        func expect(_ name: String, _ got: String, _ want: String) { check(name, got == want, "got \(got), want \(want)") }

        let weekdays: Set<Int> = [1, 2, 3, 4, 5]                       // T2–T6
        let thursday = at(2026, 10, 29, 21, 36, 8)                     // Thursday 29/10/2026

        // Next ring
        expect("T2–T6, thứ Năm 21:36 → thứ Sáu 06:30", next(6, 30, weekdays, after: thursday), "2026-10-30 06:30")
        expect("T2–T6, thứ Sáu tối → thứ Hai", next(6, 30, weekdays, after: at(2026, 10, 30, 22, 0)), "2026-11-2 06:30")
        expect("T2–T6, thứ Hai 05:00 → cùng ngày 06:30", next(6, 30, weekdays, after: at(2026, 11, 2, 5, 0)), "2026-11-2 06:30")
        expect("T7 + CN, thứ Năm → thứ Bảy", next(8, 30, [6, 7], after: thursday), "2026-10-31 08:30")
        expect("CN (7) là Chủ nhật", next(9, 0, [7], after: thursday), "2026-11-1 09:00")
        expect("một lần, giờ còn tới → hôm nay", next(23, 0, [], after: thursday), "2026-10-29 23:00")
        expect("một lần, giờ đã qua → ngày mai", next(6, 30, [], after: thursday), "2026-10-30 06:30")
        expect("đúng giây reo → lần sau, không reo hai lần", next(6, 30, [], after: at(2026, 10, 30, 6, 30, 0)), "2026-10-31 06:30")
        expect("hằng ngày, 00:00", next(0, 0, [1, 2, 3, 4, 5, 6, 7], after: thursday), "2026-10-30 00:00")

        // Daylight saving (Berlin, clocks jump 02:00 → 03:00 on 28/3/2027; repeat 03:00 → 02:00 on 31/10/2027)
        var berlin = Calendar(identifier: .gregorian)
        berlin.timeZone = TimeZone(identifier: "Europe/Berlin")!
        expect("giờ không tồn tại (02:30 ngày chuyển giờ) → lấy giờ hợp lệ đầu tiên (03:00)",
               next(2, 30, [], after: at(2027, 3, 28, 0, 0, in: berlin), in: berlin), "2027-3-28 03:00")
        let fall = AlarmLogic.nextFire(hour: 2, minute: 30, weekdays: [], after: at(2027, 10, 31, 0, 0, in: berlin), calendar: berlin)
        check("giờ lặp (02:30 xuất hiện hai lần) → lần đầu", fall.map { $0.timeIntervalSince(at(2027, 10, 31, 0, 0, in: berlin)) } == 2.5 * 3600,
              "got \(String(describing: fall))")

        // Labels
        expect("nhãn T2–T6", AlarmLogic.repeatLabel([1, 2, 3, 4, 5]), "T2–T6")
        expect("nhãn T7, CN (chỉ 2 ngày, liệt kê)", AlarmLogic.repeatLabel([6, 7]), "T7, CN")
        expect("nhãn T2, T4, T6", AlarmLogic.repeatLabel([1, 3, 5]), "T2, T4, T6")
        expect("nhãn T6–CN", AlarmLogic.repeatLabel([5, 6, 7]), "T6–CN")
        expect("nhãn T2–T4, T6", AlarmLogic.repeatLabel([1, 2, 3, 5]), "T2–T4, T6")
        expect("nhãn hằng ngày", AlarmLogic.repeatLabel([1, 2, 3, 4, 5, 6, 7]), "Hằng ngày")
        expect("nhãn một lần", AlarmLogic.repeatLabel([]), "Một lần")
        expect("nhãn một ngày", AlarmLogic.repeatLabel([3]), "T4")

        // "Chuông reo sau …" rounds up to whole minutes (design: 21:36 → 06:30 = 8 giờ 54 phút)
        func until(_ s: TimeInterval) -> String { AlarmLogic.untilLabel(from: thursday, to: thursday.addingTimeInterval(s)) }
        expect("còn 8:53:52 → 8 giờ 54 phút", AlarmLogic.untilLabel(from: thursday, to: at(2026, 10, 30, 6, 30)), "8 giờ 54 phút")
        expect("dưới 1 phút", until(40), "chưa đầy 1 phút")
        expect("đúng 1 phút", until(60), "1 phút")
        expect("đúng 3 giờ", until(3 * 3600), "3 giờ")
        expect("1 ngày 2 giờ", until(26 * 3600), "1 ngày 2 giờ")
        expect("1 ngày 5 phút", until(86400 + 300), "1 ngày 5 phút")
        expect("59 phút 1 giây → 1 giờ", until(59 * 60 + 1), "1 giờ")

        // Clock hands
        check("kim 06:30 = 195° / 180°", AlarmLogic.hourAngle(hour: 6, minute: 30) == 195 && AlarmLogic.minuteAngle(minute: 30) == 180)
        check("kim 18:00 = 180° / 0°", AlarmLogic.hourAngle(hour: 18, minute: 0) == 180 && AlarmLogic.minuteAngle(minute: 0) == 0)
        check("kim 00:00 = 0° / 0°", AlarmLogic.hourAngle(hour: 0, minute: 0) == 0)

        // Order: on first by time of day, then off by time of day
        func item(_ n: String, _ h: Int, _ m: Int, on: Bool) -> AlarmItem {
            var a = AlarmItem(name: n, icon: "⏰", hour: h, minute: m, weekdays: [], colorIndex: 0); a.enabled = on; return a
        }
        let order = AlarmLogic.sorted([item("c", 22, 30, on: true), item("off", 8, 30, on: false), item("a", 6, 30, on: true), item("b", 7, 45, on: true)]).map(\.name)
        check("thứ tự: bật theo giờ, rồi tắt", order == ["a", "b", "c", "off"], "got \(order)")

        // Loud or missed
        let fire = at(2026, 10, 30, 6, 30)
        func missed(late: TimeInterval, away: Bool) -> Bool {
            AlarmLogic.isMissed(fire: fire, now: fire.addingTimeInterval(late), wasAway: { _ in away })
        }
        check("trễ 2 giây, không vắng → reo to", !missed(late: 2, away: false))
        check("trễ 59 giây → reo to", !missed(late: 59, away: false))
        check("trễ 90 giây → đã lỡ", missed(late: 90, away: false))
        check("đúng giờ nhưng Mac đang ngủ/khóa → đã lỡ", missed(late: 0, away: true))

        // Several misses of one repeating alarm collapse into the latest
        let latest = AlarmLogic.latestDue(first: at(2026, 10, 26, 6, 30), hour: 6, minute: 30, weekdays: weekdays,
                                          now: at(2026, 10, 30, 14, 0), calendar: cal)
        expect("lỡ T2, T3, T4, T5, T6 → chỉ lần gần nhất (T6 30/10)", text(latest), "2026-10-30 06:30")
        let single = AlarmLogic.latestDue(first: at(2026, 10, 30, 6, 30), hour: 6, minute: 30, weekdays: [], now: at(2026, 10, 30, 9, 0), calendar: cal)
        expect("một lần bị lỡ vẫn giữ nguyên giờ", text(single), "2026-10-30 06:30")

        // Saved data
        let old = #"[{"name":"A","hour":6,"minute":30}]"#.data(using: .utf8)!
        let decoded = try? JSONDecoder().decode([AlarmItem].self, from: old)
        check("đọc file cũ thiếu trường (nhạc chuông mặc định)", decoded?.first?.sound == "Chuông nhẹ" && decoded?.first?.name == "A" && decoded?.first?.enabled == true && decoded?.first?.weekdays.isEmpty == true)
        var a = item("rt", 6, 30, on: true); a.weekdays = [1, 5]; a.nextFire = fire; a.snoozeUntil = fire.addingTimeInterval(300)
        let round = (try? JSONEncoder().encode([a])).flatMap { try? JSONDecoder().decode([AlarmItem].self, from: $0) }
        check("lưu rồi đọc lại giữ nguyên (kể cả nextFire, snooze)", round == [a])
        let clamp = #"[{"name":"X","hour":99,"minute":-5}]"#.data(using: .utf8)!
        let c = (try? JSONDecoder().decode([AlarmItem].self, from: clamp))?.first
        check("giờ/phút ngoài khoảng bị kẹp", c?.hour == 23 && c?.minute == 0)

        print(failed == 0 ? "ALL PASS (alarm)" : "\(failed) FAILED (alarm)")
        return failed == 0
    }
}
#endif
