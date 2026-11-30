import SwiftUI

/// Full-window "wake up" screen for the first alarm in the ring queue (design: AlarmRing).
/// An alarm that went off while the user was away shows the same screen, silently, with "Đã lỡ lúc …".
struct AlarmRingView: View {
    @EnvironmentObject var store: AlarmStore
    let entry: RingEntry

    private let orange = Color(h: 0xF28C00), dark = Color(h: 0x2B1700), cream = Color(h: 0xFFF1D0), brown = Color(h: 0x6B3D14)

    var body: some View {
        if let item = store.items.first(where: { $0.id == entry.alarmID }) {
            GeometryReader { geo in
                VStack(spacing: 0) {
                    Spacer().frame(height: 60)
                    Text(heading).font(MochiFont.body(16)).tracking(1.3).textCase(.uppercase).foregroundStyle(brown.readable(on: orange, min: 4.5, fallback: dark))
                    Text(item.title).font(MochiFont.display(40)).foregroundStyle(dark).lineLimit(1).padding(.top, 6)
                    Text(item.timeText).font(MochiFont.display(min(200, geo.size.width * 0.22))).monospacedDigit()
                        .foregroundStyle(cream.readable(on: orange, fallback: dark)).minimumScaleFactor(0.5).lineLimit(1).padding(.top, 4)
                    HStack(spacing: 14) {
                        Button { store.dismiss(entry) } label: {
                            Text(entry.missed ? tr("Tắt", "Dismiss") : tr("Tắt chuông", "Stop alarm")).font(MochiFont.body(18)).foregroundStyle(cream)
                                .padding(.horizontal, 34).padding(.vertical, 14).background(Capsule().fill(dark))
                        }.buttonStyle(.plain).keyboardShortcut(.defaultAction)
                        Button { store.snooze(entry) } label: {
                            Text(tr("Báo lại {0} phút", "Snooze {0} min", AlarmPolicy.snoozeMinutes)).font(MochiFont.body(18)).foregroundStyle(dark)
                                .padding(.horizontal, 34).padding(.vertical, 14).background(Capsule().fill(dark.opacity(0.16)))
                        }.buttonStyle(.plain).keyboardShortcut(.cancelAction)
                    }
                    .padding(.top, 24)
                    Spacer()
                    AlarmScene(ring: !entry.missed,
                               hourAngle: AlarmLogic.hourAngle(hour: item.hour, minute: item.minute),
                               minuteAngle: AlarmLogic.minuteAngle(minute: item.minute),
                               ink: "#2B1700")
                        .frame(maxWidth: 780)
                        .padding(.bottom, 28)
                }
                .frame(maxWidth: .infinity)
            }
            .background(orange)
        }
    }

    private var heading: String {
        guard entry.missed else { return tr("Dậy thôi nào!", "Wake up!") }
        let cal = AlarmLogic.calendar
        let day = cal.isDateInToday(entry.fireDate) ? "" : " · " + Self.dayFormat.string(from: entry.fireDate)
        return tr("Đã lỡ lúc {0}{1}", "Missed at {0}{1}", AlarmLogic.hhmm(entry.fireDate), day)
    }

    private static let dayFormat: DateFormatter = {
        let f = DateFormatter(); f.locale = Locale(identifier: "vi_VN"); f.dateFormat = "d/M"; f.timeZone = .autoupdatingCurrent; return f
    }()
}
