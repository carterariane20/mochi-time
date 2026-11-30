import SwiftUI

/// Mochi, Pip and the alarm clock (design: SceneAlarm, 460×250). `ring` makes them hop and the clock shake.
struct AlarmScene: View {
    var ring = false
    var hourAngle: Double = 195
    var minuteAngle: Double = 180
    var ink = "#6B4210"
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if ring && !reduceMotion {
                TimelineView(.animation) { ctx in stage(t: ctx.date.timeIntervalSinceReferenceDate) }
            } else {
                stage(t: 0)
            }
        }
        .aspectRatio(460.0 / 250.0, contentMode: .fit)
        .accessibilityLabel(ring ? tr("Mochi và Pip nhảy bên chiếc đồng hồ đang reo", "Mochi and Pip dancing beside a ringing clock") : tr("Mochi ngủ bên chiếc đồng hồ báo thức và Pip", "Mochi sleeping beside an alarm clock and Pip"))
    }

    private func stage(t: Double) -> some View {
        GeometryReader { geo in
            let s = geo.size.width / 460
            ZStack {
                layer(.base)
                layer(.mochi).offset(y: ring ? -16 * s * Self.hop(t, delay: 0) : 0)
                layer(.zzz)
                layer(.clock).rotationEffect(.degrees(ring ? Self.shake(t) : 0), anchor: UnitPoint(x: 330.0 / 460, y: 224.0 / 250))
                layer(.waves).opacity(ring ? Self.wave(t, delay: 0) : 0.55)
                if ring { layer(.waves2).opacity(Self.wave(t, delay: 0.3)) }
                layer(.pip).offset(y: ring ? -16 * s * Self.hop(t, delay: 0.2) : 0)
            }
        }
    }

    @ViewBuilder private func layer(_ l: Art.AlarmLayer) -> some View {
        if let d = Art.alarmLayer(l, ring: ring, hourAngle: hourAngle, minuteAngle: minuteAngle, ink: ink) { SVGView(doc: d) }
    }

    // Keyframes from the design: mtHop 0.55 s, mtShake 0.9 s (shakes for the first 45 %), mtWave 0.6 s.
    private static func hop(_ t: Double, delay: Double) -> Double {
        let p = (t - delay).truncatingRemainder(dividingBy: 0.55) / 0.55
        return (1 - cos(2 * .pi * (p < 0 ? p + 1 : p))) / 2
    }

    private static func shake(_ t: Double) -> Double {
        let keys: [(Double, Double)] = [(0, 0), (0.05, -7), (0.10, 7), (0.15, -7), (0.20, 7), (0.25, -5), (0.30, 5), (0.35, -3), (0.40, 3), (0.45, 0), (1, 0)]
        let p = t.truncatingRemainder(dividingBy: 0.9) / 0.9
        for i in 1..<keys.count where p <= keys[i].0 {
            let (p0, a0) = keys[i - 1], (p1, a1) = keys[i]
            return a0 + (a1 - a0) * (p - p0) / (p1 - p0)
        }
        return 0
    }

    private static func wave(_ t: Double, delay: Double) -> Double {
        0.15 + 0.7 * (1 - cos(2 * .pi * (t - delay) / 0.6)) / 2
    }
}

// MARK: - Tab

private let onAccentInk = Color(h: 0x2B1700)   // text on the orange accent (design)

struct AlarmTab: View {
    @EnvironmentObject var store: AlarmStore
    let theme: TabTheme
    let add: () -> Void
    let edit: (AlarmItem) -> Void
    @Environment(\.requestDelete) private var requestDelete

    var body: some View {
        if store.items.isEmpty {
            EmptyAlarms(theme: theme, add: add)
        } else {
            VStack(spacing: 0) {
                cardRow
                if let sel = store.selected {
                    AlarmDetail(item: sel, theme: theme, onEdit: { edit(sel) }, onDelete: { requestDelete(store.deleteRequest(sel)) })
                        .frame(maxWidth: 680)
                        .padding(.horizontal, 22)
                        .padding(.top, 8)
                }
                Spacer(minLength: 0)
                scene
                    .frame(maxWidth: 630)
                    .padding(.top, 8).padding(.bottom, 24)
            }
        }
    }

    /// The clock in the scene shows the selected alarm's time (06:30 → hands at 195° and 180°).
    private var scene: some View {
        let sel = store.selected
        return AlarmScene(hourAngle: AlarmLogic.hourAngle(hour: sel?.hour ?? 6, minute: sel?.minute ?? 30),
                          minuteAngle: AlarmLogic.minuteAngle(minute: sel?.minute ?? 30),
                          ink: "#6B4210")
    }

    private var cardRow: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(store.sorted) { item in
                        MochiCard(number: item.timeText,
                                  color: CardColor.all[item.colorIndex % CardColor.all.count],
                                  caption1: "\(item.repeatText) | \(item.enabled ? tr("Bật", "On") : tr("Tắt", "Off"))",
                                  caption2: item.title,
                                  accessory: MochiAccessory(rawValue: item.accessory) ?? .none,
                                  sleeping: !item.enabled, selected: item.id == store.selected?.id,
                                  dimmed: !item.enabled, theme: theme)
                            .id(item.id)
                            .contentShape(Rectangle())
                            .onTapGesture { if store.selectedID != item.id { UISound.play(.selectCard) }; store.selectedID = item.id }
                            .cardAccessibility("\(item.title), \(item.timeText), \(item.enabled ? tr("bật", "on") : tr("tắt", "off"))", selected: item.id == store.selected?.id) { store.selectedID = item.id }
                            .overlay(RightClickMenu(items: [
                                .init(title: tr("Sửa", "Edit")) { edit(item) },
                                .separator,
                                .init(title: tr("Xóa {0}", "Delete {0}", item.name)) { requestDelete(store.deleteRequest(item)) },
                            ]))
                    }
                }
                .padding(.horizontal, 22).padding(.top, 22).padding(.bottom, 12)
            }
            .scrollClipDisabled()
            .onChange(of: store.selectedID) { _, id in
                if let id { withAnimation(.easeOut(duration: 0.15)) { proxy.scrollTo(id, anchor: .center) } }
            }
        }
    }
}

// MARK: - Detail

struct AlarmDetail: View {
    @EnvironmentObject var store: AlarmStore
    let item: AlarmItem
    let theme: TabTheme
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(item.title).font(MochiFont.display(28)).foregroundStyle(theme.head).lineLimit(1)
                Spacer()
                Menu {
                    Button(tr("Sửa", "Edit"), action: onEdit)
                    Divider()
                    Button(tr("Xóa {0}", "Delete {0}", item.name), role: .destructive, action: onDelete)
                } label: { NavButtonLabel(title: tr("Sửa", "Edit"), theme: theme) }
                    .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
            }
            .padding(.bottom, 8)
            .overlay(alignment: .bottom) { Rectangle().fill(theme.text.opacity(0.28)).frame(height: 1.5) }

            Text(item.timeText)
                .font(MochiFont.display(96)).monospacedDigit().minimumScaleFactor(0.5).lineLimit(1)
                .foregroundStyle(theme.head)
                .padding(.top, 12).padding(.bottom, 0)

            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                Text(status(at: ctx.date)).font(MochiFont.body(15, 800)).foregroundStyle(theme.text).padding(.top, 4)
            }

            HStack(spacing: 10) {
                segmented
                TimelineView(.periodic(from: .now, by: 0.2)) { _ in
                    let playing = RingTones.isPlaying
                    TimerPill(title: playing ? tr("Stop", "Stop") : tr("Thử chuông", "Test tone"), style: playing ? .danger : .secondary, theme: theme) {
                        store.testRing(item.sound)
                    }
                }
            }
            .padding(.top, 14)

            HStack(spacing: 6) {
                ForEach(1...7, id: \.self) { d in
                    let on = item.weekdays.contains(d)
                    Button { UISound.play(.chipSelect); store.toggleWeekday(item.id, d) } label: {
                        Text(AlarmLogic.dayNames[d - 1]).font(MochiFont.body(14, 800))
                            .foregroundStyle(on ? onAccentInk : theme.head)
                            .frame(width: 46, height: 38)
                            .background(RoundedRectangle(cornerRadius: 12).fill(on ? theme.accent : theme.text.opacity(0.13)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(AlarmLogic.weekdayName(d))
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .padding(.top, 14)
        }
    }

    private func status(at now: Date) -> String {
        if let snooze = item.snoozeUntil, snooze > now { return tr("Báo lại lúc {0}.", "Snoozed until {0}.", AlarmLogic.hhmm(snooze)) }
        guard item.enabled else { return tr("Đang tắt.", "Off.") }
        guard let fire = item.nextFire else { return tr("Đang tắt.", "Off.") }
        return tr("Chuông reo sau {0}.", "Rings in {0}.", AlarmLogic.untilLabel(from: now, to: fire))
    }

    private var segmented: some View {
        HStack(spacing: 0) {
            segment(tr("Tắt", "Off"), active: !item.enabled) { if item.enabled { UISound.play(.alarmOff) }; store.setEnabled(item.id, false) }
            segment(tr("Bật", "On"), active: item.enabled) { if !item.enabled { UISound.play(.alarmOn) }; store.setEnabled(item.id, true) }
        }
        .padding(3)
        .background(RoundedRectangle(cornerRadius: 14).fill(theme.text.opacity(0.15)))
    }

    private func segment(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(MochiFont.body(15, 800))
                .foregroundStyle(active ? onAccentInk : theme.head)
                .padding(.horizontal, 20).padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 11).fill(active ? theme.accent : .clear))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}

// MARK: - Empty

struct EmptyAlarms: View {
    let theme: TabTheme
    let add: () -> Void
    var body: some View {
        VStack(spacing: 8) {
            Spacer()
            AlarmScene().frame(maxWidth: 420)
            Text(tr("Chưa có báo thức nào", "No alarms yet")).font(MochiFont.display(26)).foregroundStyle(theme.text)
            Text(tr("Đặt báo thức để không bỏ lỡ việc quan trọng", "Set an alarm so you never miss what matters")).font(MochiFont.body(15, 700)).foregroundStyle(theme.text.opacity(0.8))
            Button(action: add) {
                Text(tr("Thêm mới", "Add new")).font(MochiFont.body(16))
                    .foregroundStyle(theme.bg)
                    .padding(.horizontal, 26).padding(.vertical, 12)
                    .background(Capsule().fill(theme.text))
            }
            .buttonStyle(.plain)
            .padding(.top, 8)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}
