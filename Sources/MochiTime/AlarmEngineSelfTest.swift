#if DEV
import Foundation

/// Checks the alarm engine itself (`AlarmStore`) on a temporary file with a fake clock: ring, snooze, edit, delete,
/// missed rings, restart. No timers, sounds or notifications run (`live: false`).
@MainActor
enum AlarmEngineSelfTest {
    static func run() -> Bool {
        let cal = AlarmLogic.calendar
        func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ mi: Int = 0, _ s: Int = 0) -> Date {
            cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: mi, second: s))!
        }
        var failed = 0
        func check(_ name: String, _ ok: Bool, _ detail: String = "") {
            print((ok ? "PASS " : "FAIL ") + name + (ok || detail.isEmpty ? "" : "  → " + detail))
            if !ok { failed += 1 }
        }

        var clock = at(2026, 10, 29, 5, 0)      // Thursday 05:00
        var away = false
        func file() -> URL { URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("mochi-alarms-\(UUID().uuidString).json") }
        func store(_ url: URL? = nil) -> AlarmStore { AlarmStore(fileURL: url ?? file(), now: { clock }, wasAway: { _ in away }, live: false) }
        func alarm(_ h: Int, _ m: Int, _ days: Set<Int> = [], name: String = "A") -> AlarmItem {
            AlarmItem(name: name, icon: "⏰", hour: h, minute: m, weekdays: days, colorIndex: 0)
        }
        func reset() { clock = at(2026, 10, 29, 5, 0); away = false }

        // 1. A one-time alarm rings once, then switches itself off.
        do {
            reset(); let s = store(); let a = alarm(6, 30); s.add(a)
            check("thêm báo thức một lần: lần reo là 06:30 hôm nay", s.items[0].nextFire == at(2026, 10, 29, 6, 30))
            clock = at(2026, 10, 29, 6, 29, 59); s.check()
            check("chưa tới giờ thì chưa reo", s.ringQueue.isEmpty)
            clock = at(2026, 10, 29, 6, 30, 2); s.check()
            check("tới giờ → reo to", s.ringQueue.count == 1 && !s.ringQueue[0].missed)
            check("một lần: tự tắt sau khi reo", !s.items[0].enabled && s.items[0].nextFire == nil)
            s.check()
            check("kiểm tra lại không reo thêm lần nữa", s.ringQueue.count == 1)
            s.dismiss(s.ringQueue[0])
            check("tắt chuông → hàng đợi trống", s.ringQueue.isEmpty)
        }

        // 2. Snooze must work for a one-time alarm too (it is already off when it rings).
        do {
            reset(); let s = store(); s.add(alarm(6, 30))
            clock = at(2026, 10, 29, 6, 30, 1); s.check()
            clock = at(2026, 10, 29, 6, 31, 0); if let e = s.ringQueue.first { s.snooze(e) }
            check("báo lại: hàng đợi trống, hẹn 5 phút sau lúc bấm", s.ringQueue.isEmpty && s.items[0].snoozeUntil == at(2026, 10, 29, 6, 36))
            check("báo thức một lần đang báo lại vẫn tính là đang hoạt động", s.activeCount == 1 && s.next?.date == at(2026, 10, 29, 6, 36))
            clock = at(2026, 10, 29, 6, 35, 59); s.check()
            check("chưa hết 5 phút thì chưa reo lại", s.ringQueue.isEmpty)
            clock = at(2026, 10, 29, 6, 36, 1); s.check()
            check("hết 5 phút → reo lại, to", s.ringQueue.count == 1 && !s.ringQueue[0].missed)
            check("sau khi reo lại, hết báo lại", s.items[0].snoozeUntil == nil)
            if let again = s.ringQueue.first { s.snooze(again) }
            check("báo lại hai lần liên tiếp vẫn được", s.items[0].snoozeUntil != nil)
        }

        // 3. A repeating alarm moves on to the next day by itself.
        do {
            reset(); let s = store(); s.add(alarm(6, 30, [1, 2, 3, 4, 5]))      // T2–T6, today is Thursday
            check("T2–T6 từ thứ Năm 05:00 → hôm nay 06:30", s.items[0].nextFire == at(2026, 10, 29, 6, 30))
            clock = at(2026, 10, 29, 6, 30, 1); s.check()
            check("lặp: vẫn bật, lần kế là thứ Sáu 30/10", s.items[0].enabled && s.items[0].nextFire == at(2026, 10, 30, 6, 30))
            clock = at(2026, 10, 30, 6, 30, 1); s.dismiss(s.ringQueue[0]); s.check()
            check("thứ Sáu reo xong → lần kế là thứ Hai 2/11", s.items[0].nextFire == at(2026, 11, 2, 6, 30))
        }

        // 4. Silent ("missed") rings.
        do {
            reset(); let s = store(); s.add(alarm(6, 30))
            clock = at(2026, 10, 29, 6, 30, 5); away = true; s.check()
            check("reo đúng lúc đang vắng (Mac ngủ/khóa) → im lặng", s.ringQueue.count == 1 && s.ringQueue[0].missed)
            reset(); let s2 = store(); s2.add(alarm(6, 30))
            clock = at(2026, 10, 29, 6, 32); s2.check()
            check("app mở lại trễ 2 phút → im lặng", s2.ringQueue.first?.missed == true)
            reset(); let s3 = store(); s3.add(alarm(6, 30))
            clock = at(2026, 10, 29, 6, 30, 40); s3.check()
            check("trễ 40 giây, không vắng → vẫn reo to", s3.ringQueue.first?.missed == false)
        }

        // 5. Several days offline: one silent entry for the latest miss; the schedule moves on.
        do {
            reset(); let url = file(); let s = store(url); s.add(alarm(6, 30, [1, 2, 3, 4, 5]))
            clock = at(2026, 11, 3, 14, 0)   // Tuesday afternoon; missed Thu, Fri, Mon, Tue
            let again = store(url); again.check()
            check("tắt app nhiều ngày: chỉ một màn", again.ringQueue.count == 1)
            check("… là lần gần nhất (thứ Ba 3/11 06:30), im lặng", again.ringQueue.first?.fireDate == at(2026, 11, 3, 6, 30) && again.ringQueue.first?.missed == true)
            check("… và lần kế tiếp là thứ Tư 4/11", again.items[0].nextFire == at(2026, 11, 4, 6, 30))
        }

        // 6. A one-time alarm missed long ago is still shown, once.
        do {
            reset(); let url = file(); let s = store(url); s.add(alarm(6, 30))
            clock = at(2026, 11, 20, 9, 0)
            let again = store(url); again.check()
            check("báo thức một lần bị lỡ 3 tuần vẫn hiện, im lặng", again.ringQueue.count == 1 && again.ringQueue[0].missed && !again.items[0].enabled)
        }

        // 7. Editing and switching off.
        do {
            reset(); let s = store(); s.add(alarm(6, 30, [1, 2, 3, 4, 5], name: "Chạy"))
            clock = at(2026, 10, 29, 6, 30, 1); s.check()
            let entry = s.ringQueue[0]; s.snooze(entry)
            var e = s.items[0]; e.name = "Chạy bộ"; s.replace(e)
            check("đổi tên: giữ nguyên báo lại", s.items[0].snoozeUntil != nil && s.items[0].name == "Chạy bộ")
            e = s.items[0]; e.hour = 7; s.replace(e)
            check("đổi giờ: bỏ báo lại, tính lại lần reo (07:30 hôm nay, còn tới)", s.items[0].snoozeUntil == nil && s.items[0].nextFire == at(2026, 10, 29, 7, 30), "got \(String(describing: s.items[0].nextFire))")
            clock = at(2026, 10, 29, 7, 30, 1); s.check()
            check("đang reo", s.ringQueue.count == 1)
            s.setEnabled(s.items[0].id, false)
            check("tắt báo thức: gỡ khỏi màn reo, xóa lần reo, xóa báo lại", s.ringQueue.isEmpty && s.items[0].nextFire == nil && s.items[0].snoozeUntil == nil)
            clock = at(2026, 10, 30, 12, 0); s.setEnabled(s.items[0].id, true)
            check("bật lại thứ Sáu 12:00 → thứ Hai 2/11 07:30", s.items[0].nextFire == at(2026, 11, 2, 7, 30), "got \(String(describing: s.items[0].nextFire))")
            s.toggleWeekday(s.items[0].id, 1)
            check("bỏ chip T2 → bỏ T2 khỏi các ngày", !s.items[0].weekdays.contains(1))
            s.items[0].weekdays = []; clock = at(2026, 10, 30, 12, 0)
        }

        do {
            reset(); let s = store(); s.add(alarm(6, 30, [1, 2, 3, 4, 5]))
            clock = at(2026, 10, 29, 6, 30, 1); s.check(); s.snooze(s.ringQueue[0])
            let id = s.items[0].id
            s.toggleWeekday(id, 6)
            check("bật thêm chip T7 không hủy báo lại", s.items[0].snoozeUntil != nil)
            s.toggleWeekday(id, 99)
            check("chip ngoài 1…7 bị bỏ qua", !s.items[0].weekdays.contains(99))
            s.delete(id)
            check("xóa báo thức: không còn gì", s.items.isEmpty && s.ringQueue.isEmpty && s.next == nil)
        }

        // 8. Two alarms in the same minute; a loud one goes ahead of a silent one.
        do {
            reset(); let s = store(); s.add(alarm(6, 30, name: "A")); s.add(alarm(6, 30, name: "B"))
            clock = at(2026, 10, 29, 6, 30, 1); s.check()
            check("hai báo thức cùng phút → hai mục trong hàng đợi", s.ringQueue.count == 2)
            s.dismiss(s.ringQueue[0])
            check("tắt cái đầu → cái sau lên", s.ringQueue.count == 1)

            reset(); let t = store(); t.add(alarm(6, 0, name: "lỡ")); t.add(alarm(8, 0, name: "to"))
            clock = at(2026, 10, 29, 6, 10); t.check()                  // 06:00 is 10 min late → silent
            clock = at(2026, 10, 29, 8, 0, 1); t.check()                // 08:00 on time → loud
            check("báo thức đang reo to đứng trước báo thức đã lỡ", t.ringQueue.count == 2 && !t.ringQueue[0].missed && t.ringQueue[1].missed)
        }

        // 9. Ring limit.
        do {
            reset(); let s = store(); s.add(alarm(6, 30))
            clock = at(2026, 10, 29, 6, 30, 1); s.check()
            s.expireRings(at: clock.addingTimeInterval(AlarmPolicy.ringLimit - 1))
            check("chưa quá 5 phút → vẫn reo", s.ringQueue.count == 1)
            s.expireRings(at: clock.addingTimeInterval(AlarmPolicy.ringLimit + 1))
            check("quá 5 phút không ai tắt → tự dừng", s.ringQueue.isEmpty)
            reset(); let m = store(); m.add(alarm(6, 30)); clock = at(2026, 10, 29, 9, 0); m.check()
            m.expireRings(at: clock.addingTimeInterval(3600))
            check("màn 'đã lỡ' không tự biến mất", m.ringQueue.count == 1)
        }

        // 10. Saved file.
        do {
            reset(); let url = file(); let s = store(url); s.add(alarm(6, 30, [1, 3])); s.add(alarm(7, 0))
            clock = at(2026, 10, 29, 6, 30, 1)
            let back = store(url)
            check("đóng mở lại app: giữ đủ báo thức và lần reo", back.items == s.items)
            try? "không phải json".write(to: url, atomically: true, encoding: .utf8)
            let broken = store(url)
            check("file hỏng: bắt đầu trống, giữ bản .bak", broken.items.isEmpty && FileManager.default.fileExists(atPath: url.appendingPathExtension("bak").path))
            let hand = #"[{"name":"Tay","hour":6,"minute":30,"weekdays":[0,3,9],"colorIndex":-4}]"#
            try? hand.write(to: url, atomically: true, encoding: .utf8)
            let edited = store(url)
            check("file sửa tay: ngày ngoài 1…7 bị bỏ, màu âm được kẹp", edited.items.first?.weekdays == [3] && edited.items.first?.colorIndex == 0)
            check("… và báo thức đang bật tự có lần reo kế", edited.items.first?.nextFire != nil)
        }

        // 11. Order and menu-bar line.
        do {
            reset(); let s = store(); s.add(alarm(22, 30, name: "tối")); s.add(alarm(6, 30, name: "sáng")); s.add(alarm(12, 0, name: "trưa"))
            check("menu bar: báo thức kế tiếp là 06:30", s.next?.item.name == "sáng" && s.next?.date == at(2026, 10, 29, 6, 30))
            s.setEnabled(s.items.first { $0.name == "sáng" }!.id, false)
            check("tắt cái sớm nhất → kế tiếp là 12:00", s.next?.item.name == "trưa")
            check("danh sách: bật theo giờ, rồi tắt", s.sorted.map(\.name) == ["trưa", "tối", "sáng"])
        }

        print(failed == 0 ? "ALL PASS (engine)" : "\(failed) FAILED (engine)")
        return failed == 0
    }
}
#endif
