import SwiftUI

/// Full-window "time's up" screen for the first entry in the done queue.
struct DoneView: View {
    @EnvironmentObject var store: TimerStore
    let entry: DoneEntry
    let theme: TabTheme

    var body: some View {
        if let item = store.items.first(where: { $0.id == entry.id }) {
            GeometryReader { geo in
                VStack(spacing: 0) {
                    Spacer().frame(height: 40)
                    Text(entry.missed ? tr("Đã lỡ lúc {0}", "Missed at {0}", TimerText.hhmm(entry.finishedAt)) : tr("Hết giờ rồi!", "Time's up!"))
                        .font(MochiFont.body(16)).tracking(1.3).textCase(.uppercase)
                        .foregroundStyle(Color(h: 0x2A6B41).readable(on: theme.bg, min: 4.5, fallback: theme.text))
                    Text(item.title).font(MochiFont.display(40)).foregroundStyle(theme.head).padding(.top, 6)
                    Text("00:00").font(MochiFont.display(min(200, geo.size.width * 0.22))).monospacedDigit()
                        .foregroundStyle(Color(h: 0xE8F7EA).readable(on: theme.bg, fallback: theme.head)).minimumScaleFactor(0.5).lineLimit(1)
                    HStack(spacing: 14) {
                        Button { store.addMinute(item.id) } label: {
                            Text(tr("Thêm 1 phút", "Add 1 minute")).font(MochiFont.body(18)).foregroundStyle(Color(h: 0xCFEBD6))
                                .padding(.horizontal, 34).padding(.vertical, 14).background(Capsule().fill(theme.head))
                        }.buttonStyle(.plain)
                        Button { store.dismissDone(item.id) } label: {
                            Text(tr("Tắt", "Dismiss")).font(MochiFont.body(18)).foregroundStyle(theme.head)
                                .padding(.horizontal, 34).padding(.vertical, 14).background(Capsule().fill(theme.head.opacity(0.16)))
                        }.buttonStyle(.plain).keyboardShortcut(.defaultAction)
                    }
                    .padding(.top, 24)
                    Spacer()
                    MochiTea().frame(maxWidth: 420).padding(.bottom, 24)
                }
                .frame(maxWidth: .infinity)
            }
            .background(theme.bg)
        }
    }
}
