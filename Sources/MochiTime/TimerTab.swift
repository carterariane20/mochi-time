import SwiftUI

struct TimerTab: View {
    @EnvironmentObject var store: TimerStore
    let theme: TabTheme
    @Binding var editing: TimerItem?
    @Binding var adding: Bool
    @Environment(\.requestDelete) private var requestDelete
    @State private var expanded = false
    @State private var drag = ReorderDrag()

    var body: some View {
        if store.items.isEmpty {
            EmptyTimers(theme: theme) { adding = true }
        } else {
            VStack(spacing: 0) {
                cardRow
                content
                    .frame(maxWidth: 680)
                    .padding(.horizontal, 22)
                    .padding(.top, 8)
                Spacer(minLength: 0)
                MochiTea()
                    .frame(maxWidth: 360)
                    .padding(.bottom, 24)
            }
            .background(
                Button("") { if let sel = store.selected { UISound.play(sel.state == .running ? .timerPause : .timerStart); store.toggle(sel.id) } }
                    .keyboardShortcut(.space, modifiers: [])
                    .disabled(!store.doneQueue.isEmpty)   // not while the "time's up" screen is in front
                    .opacity(0).frame(width: 0, height: 0).accessibilityHidden(true)
            )
        }
    }

    // MARK: Card row

    private var cardRow: some View {
        ScrollViewReader { proxy in
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 12) {
                ForEach(store.items) { item in
                    TimerCard(item: item, selected: item.id == store.selected?.id, theme: theme)
                        .id(item.id)
                        .contentShape(Rectangle())
                        .onTapGesture { if store.selectedID != item.id { UISound.play(.selectCard) }; store.selectedID = item.id }
                        .cardAccessibility("\(item.title), \(TimerText.duration(item.total))", selected: item.id == store.selected?.id) { store.selectedID = item.id }
                        .overlay(RightClickMenu(items: cardMenu(item)))
                        .reorderable(id: item.id, ids: store.items.map(\.id), drag: $drag, move: store.move,
                                     commit: store.commitOrder) { id in
                            withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(id) }
                        }
                }
            }
            .coordinateSpace(name: Reorder.space)
            .padding(.horizontal, 22).padding(.top, 22).padding(.bottom, 12)
        }
        .scrollClipDisabled()
        }
    }

    /// Right-click menu of a card; a finished timer can be run again ("Báo lại").
    private func cardMenu(_ item: TimerItem) -> [RightClickMenu.Item] {
        var items: [RightClickMenu.Item] = []
        if item.state == .done {
            items.append(.init(title: tr("Báo lại", "Run again")) { store.snoozeAgain(item.id) })
            items.append(.separator)
        }
        items.append(.init(title: tr("Sửa", "Edit")) { editing = item })
        items.append(.separator)
        items.append(.init(title: tr("Xóa {0}", "Delete {0}", item.name)) { requestDelete(store.deleteRequest(item)) })
        return items
    }

    // MARK: Detail / multi

    @ViewBuilder private var content: some View {
        if let sel = store.selected {
            if sel.state == .running && store.running.count >= 2 {
                MultiTimerView(theme: theme, expanded: $expanded)
            } else {
                TimerDetail(item: sel, theme: theme, onEdit: { editing = sel }, onDelete: { requestDelete(store.deleteRequest(sel)) })
            }
        }
    }
}

// MARK: - Card

struct TimerCard: View {
    let item: TimerItem
    let selected: Bool
    let theme: TabTheme

    var body: some View {
        // Only a running timer changes by itself; the others redraw when their state changes.
        TimelineView(.periodic(from: .now, by: item.state == .running ? 0.25 : 3600)) { ctx in
            MochiCard(number: TimerText.clock(item.remaining(at: ctx.date)),
                      color: CardColor.all[item.colorIndex % CardColor.all.count],
                      caption1: TimerText.cardCaption(item),
                      caption2: item.title,
                      accessory: MochiAccessory(rawValue: item.accessory) ?? .none,
                      sleeping: false, selected: selected,
                      dimmed: item.state == .done, theme: theme)
        }
    }
}

// MARK: - Detail

struct TimerDetail: View {
    @EnvironmentObject var store: TimerStore
    let item: TimerItem
    let theme: TabTheme
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        let card = CardColor.all[item.colorIndex % CardColor.all.count]
        let barTheme = TabTheme(bg: theme.bg, text: theme.text, head: theme.head, accent: card.bg)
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

            TimelineView(.periodic(from: .now, by: 0.25)) { ctx in
                VStack(alignment: .leading, spacing: 4) {
                    Text(TimerText.clock(item.remaining(at: ctx.date)))
                        .font(MochiFont.display(96)).monospacedDigit().minimumScaleFactor(0.5).lineLimit(1)
                        .foregroundStyle(card.fg.readable(on: theme.bg, fallback: theme.head))
                        .padding(.top, 12)
                    ProgressTrack(fraction: item.remainingFraction(at: ctx.date), theme: barTheme)
                    status(at: ctx.date)
                }
            }

            HStack(spacing: 10) {
                switch item.state {
                case .running:
                    TimerPill(title: tr("Tạm dừng", "Pause"), style: .primary, theme: theme) { UISound.play(.timerPause); store.pause(item.id) }
                case .paused:
                    TimerPill(title: tr("Tiếp tục", "Resume"), style: .primary, theme: theme) { UISound.play(.timerStart); store.start(item.id) }
                case .idle, .done:
                    TimerPill(title: tr("Bắt đầu", "Start"), style: .primary, theme: theme) { UISound.play(.timerStart); store.start(item.id) }
                }
                TimerPill(title: tr("Đặt lại", "Reset"), theme: theme) { UISound.play(.timerReset); store.reset(item.id) }
                TimerPill(title: tr("+1 phút", "+1 min"), theme: theme) { UISound.play(.timerReset); store.addMinute(item.id) }
            }
            .padding(.top, 14)
        }
    }

    @ViewBuilder private func status(at now: Date) -> some View {
        let line: String = switch item.state {
        case .idle: tr("Tổng thời gian: {0}", "Total time: {0}", TimerText.duration(item.total))
        case .running: tr("Còn {0} · kết thúc lúc {1}", "{0} left · ends at {1}", TimerText.clock(item.remaining(at: now)), TimerText.hhmm(item.endDate ?? now))
        case .paused: tr("Đã tạm dừng · tổng {0}", "Paused · total {0}", TimerText.duration(item.total))
        case .done: tr("Hết giờ rồi · tổng {0}", "Time's up · total {0}", TimerText.duration(item.total))
        }
        Text(line).font(MochiFont.body(15, 700)).foregroundStyle(theme.text).padding(.top, 2)
    }
}

struct ProgressTrack: View {
    let fraction: Double
    let theme: TabTheme
    var scale: CGFloat = 1

    private static let snail = SVGDocument.load(##"""
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 72 48"><g stroke="#1b1b1b" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"><path d="M4 44 Q2 38 7 34 Q11 30 11 25 Q11 19 16 20 Q21 21 20 28 Q20 36 28 38 L58 38 Q68 38 68 44 Z" fill="#ffe3b8"/><path d="M12 21 Q9 13 8 8 M18 21 Q20 14 21 10" fill="none"/><circle cx="8" cy="6" r="4" fill="#fff"/><circle cx="21.5" cy="8" r="4" fill="#fff"/><circle cx="7.2" cy="6" r="1.8" fill="#1b1b1b" stroke="none"/><circle cx="20.7" cy="8" r="1.8" fill="#1b1b1b" stroke="none"/><path d="M12 30 Q15 33 18 30" fill="none" stroke-width="2.2"/><ellipse cx="10" cy="29" rx="2.2" ry="1.6" fill="#ff9db0" stroke="none"/><circle cx="44" cy="26" r="17" fill="#ffb454"/><path d="M34 26 a10 10 0 1 1 10 10 M39.5 26 a4.5 4.5 0 1 1 4.5 4.5" fill="none" stroke-width="2.2"/></g></svg>
    """##)!

    private static let flag = SVGDocument.load(##"""
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 22 34"><g stroke="#1b1b1b" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M4 32 V3" fill="none"/><path d="M4 4 H19 L15 9 L19 14 H4 Z" fill="#ffd43b"/></g></svg>
    """##)!

    var body: some View {
        let k = scale
        GeometryReader { geo in
            let w = geo.size.width
            let x = max(0, min(w, w * fraction))   // the snail rides the end of the fill, heading for the flag
            let sw = 72 * k
            ZStack(alignment: .bottomLeading) {
                Capsule().fill(theme.text.opacity(0.16)).frame(height: 14 * k)
                Capsule().fill(.white.opacity(0.5)).frame(width: max(0, w - x), height: 6 * k)
                    .offset(x: x, y: -4 * k)
                Capsule().fill(theme.accent).frame(width: x, height: 14 * k)
                SVGView(doc: Self.flag).frame(width: 22 * k, height: 34 * k).offset(x: 4 * k, y: -12 * k)
                SVGView(doc: Self.snail).frame(width: sw, height: 48 * k)
                    .offset(x: max(0, min(w - sw, x - sw / 2)), y: -8 * k)
            }
        }
        .frame(height: 56 * k)
        .padding(.vertical, 2)
    }
}

// MARK: - Multi

struct MultiTimerView: View {
    @EnvironmentObject var store: TimerStore
    let theme: TabTheme
    @Binding var expanded: Bool

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { ctx in
            let now = ctx.date
            let sorted = store.running.sorted { a, b in
                if a.id == store.selectedID { return true }
                if b.id == store.selectedID { return false }
                return a.remaining(at: now) < b.remaining(at: now)
            }
            let soonest = store.running.map { $0.remaining(at: now) }.min() ?? 0
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(tr("{0} hẹn giờ đang chạy", sorted.count == 1 ? "1 timer running" : "{0} timers running", sorted.count)).font(MochiFont.display(24)).foregroundStyle(theme.head)
                    Text(tr("Hết sớm nhất: {0}", "Ends first: {0}", TimerText.clock(soonest))).font(MochiFont.body(13)).foregroundStyle(theme.text)
                }
                if expanded {
                    VStack(spacing: 8) {
                        ForEach(sorted) { t in runningCard(t, now: now) }
                    }
                } else {
                    stack(sorted, now: now)
                }
                if sorted.count > 1 {
                    Button { withAnimation(.easeInOut(duration: 0.2)) { expanded.toggle() } } label: {
                        Text(expanded ? tr("Thu gọn", "Collapse") : tr("+ {0} hẹn giờ khác · Nhấn để mở rộng", "+ {0} more · Click to expand", max(0, sorted.count - 1)))
                            .font(MochiFont.body(13)).foregroundStyle(theme.head)
                            .padding(.horizontal, 16).padding(.vertical, 6)
                            .background(Capsule().fill(theme.head.opacity(0.12)))
                    }
                    .buttonStyle(.plain)
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    /// Top card plus up to three strips peeking out below it; tapping a strip brings it to the front.
    private func stack(_ sorted: [TimerItem], now: Date) -> some View {
        let shown = Array(sorted.prefix(4))
        return VStack(spacing: -30) {
            ForEach(Array(shown.enumerated()), id: \.element.id) { rank, t in
                Group {
                    if rank == 0 { runningCard(t, now: now) }
                    else {
                        Button { withAnimation(.spring(duration: 0.4, bounce: 0.2)) { store.selectedID = t.id } } label: {
                            strip(t, now: now).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, CGFloat(14 * rank))
                        .accessibilityLabel(t.title)
                    }
                }
                .zIndex(Double(10 - rank))
                .transition(.opacity)
            }
        }
        .animation(.spring(duration: 0.4, bounce: 0.2), value: shown.map(\.id))
        .padding(.bottom, 30)
    }

    private func strip(_ t: TimerItem, now: Date) -> some View {
        let c = CardColor.all[t.colorIndex % CardColor.all.count]
        return HStack(alignment: .bottom) {
            Text(t.title).font(MochiFont.display(16)).lineLimit(1)
            Spacer()
            Text(TimerText.clock(t.remaining(at: now))).font(MochiFont.display(18)).monospacedDigit()
        }
        .foregroundStyle(c.fg)
        .padding(.horizontal, 16).padding(.bottom, 7)
        .frame(height: 60, alignment: .bottom)
        .background(RoundedRectangle(cornerRadius: 18).fill(c.bg).shadow(color: .black.opacity(0.15), radius: 5, y: 3))
    }

    /// A running timer as a card in its own colour (same as its card in the top row).
    private func runningCard(_ t: TimerItem, now: Date) -> some View {
        let c = CardColor.all[t.colorIndex % CardColor.all.count]
        let ct = TabTheme(bg: c.bg, text: c.fg, head: c.fg, accent: c.fg)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                Text(t.title).font(MochiFont.display(20)).foregroundStyle(c.fg).lineLimit(1)
                if t.remaining(at: now) < 15 {
                    Text(tr("Sắp hết giờ", "Almost done")).font(MochiFont.body(11)).foregroundStyle(c.bg)
                        .padding(.horizontal, 9).padding(.vertical, 3).background(Capsule().fill(c.fg))
                }
                Spacer()
                Text(TimerText.clock(t.remaining(at: now))).font(MochiFont.display(44)).monospacedDigit().foregroundStyle(c.fg)
            }
            ProgressTrack(fraction: t.remainingFraction(at: now), theme: ct, scale: 0.6)
            HStack(spacing: 8) {
                TimerPill(title: tr("Tạm dừng", "Pause"), style: .primary, size: 13, vPad: 6, hPad: 16, onAccent: c.bg, theme: ct) { UISound.play(.timerPause); store.pause(t.id) }
                TimerPill(title: tr("+1 phút", "+1 min"), size: 13, vPad: 6, hPad: 16, theme: ct) { UISound.play(.timerReset); store.addMinute(t.id) }
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 22).fill(c.bg).shadow(color: .black.opacity(0.25), radius: 10, y: 6))
        .onTapGesture { store.selectedID = t.id }
    }
}

// MARK: - Empty

struct EmptyTimers: View {
    let theme: TabTheme
    let add: () -> Void
    var body: some View {
        VStack(spacing: 8) {
            Spacer()
            MochiTea().frame(maxWidth: 420)
            Text(tr("Chưa có hẹn giờ nào", "No timers yet")).font(MochiFont.display(26)).foregroundStyle(theme.head)
            Text(tr("Đặt hẹn giờ cho việc bạn đang làm", "Set a timer for what you are doing")).font(MochiFont.body(15, 700)).foregroundStyle(theme.text)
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
