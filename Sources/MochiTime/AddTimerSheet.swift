import SwiftUI

struct AddTimerSheet: View {
    @EnvironmentObject var store: TimerStore
    @Environment(\.dismiss) private var dismiss
    let theme: TabTheme
    let existing: TimerItem?

    @State private var hours = 0
    @State private var minutes = 3
    @State private var seconds = 0
    @State private var name = ""
    @State private var emoji = "🍵"
    @State private var colorIndex = 5
    @State private var sound = "Chuông nhẹ"
    @State private var moreEmoji = false
    @State private var saved = false
    @State private var confirmReset = false
    @State private var nameAuto = true          // name is empty or still the preset suggestion
    @FocusState private var nameFocused: Bool
    @State private var openedClean = false
    @State private var editingField: TimeField?   // the Giờ / Phút / Giây box being typed in
    @State private var typed = ""                  // what has been typed in it so far

    private var quick: [(String, Int)] {
        [60, 180, 300, 600, 900, 1500, 2700].map { (tr("{0} phút", "{0} min", $0 / 60), $0) } + [(tr("1 giờ", "1 hr"), 3600)]
    }
    private let baseEmoji = ["🍵", "🍅", "☕", "🍜", "💪", "🧘", "📚", "🍳", "🧺"]
    private let moreEmojiList = ["🥚", "📖", "🧹", "🛁", "🎮", "🏃", "🧼", "📞", "💊", "🚿", "🍕", "🎧"]
    private let sounds = [("🔔", "Chuông nhẹ"), ("🐔", "Gà gáy"), ("🎹", "Piano"), ("🔕", "Im lặng")]

    private var total: Int { hours * 3600 + minutes * 60 + seconds }
    private var trimmed: String { name.trimmingCharacters(in: .whitespaces) }
    private var error: String? {
        if total == 0 { return tr("Chọn thời gian lớn hơn 0.", "Choose a time greater than 0.") }
        if trimmed.isEmpty { return tr("Nhập tên cho hẹn giờ.", "Enter a name for the timer.") }
        return nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(existing == nil ? tr("⏱️ Hẹn giờ mới", "⏱️ New timer") : tr("⏱️ Sửa hẹn giờ", "⏱️ Edit timer")).font(MochiFont.display(30)).foregroundStyle(theme.head)

                section(tr("Chọn nhanh", "Quick pick")) {
                    FlowRow(spacing: 8) {
                        ForEach(quick, id: \.1) { label, secs in
                            chip(label, on: total == secs) { set(secs) }
                        }
                    }
                }
                section(tr("Thời gian", "Time")) {
                    HStack(alignment: .bottom, spacing: 8) {
                        NumberStepper(label: tr("Giờ", "Hours"), value: $hours, range: 0...23, theme: theme, editing: $editingField, text: $typed, id: .hours, move: moveFocus)
                        TimeColon(color: theme.head)
                        NumberStepper(label: tr("Phút", "Minutes"), value: $minutes, range: 0...59, theme: theme, editing: $editingField, text: $typed, id: .minutes, move: moveFocus)
                        TimeColon(color: theme.head)
                        NumberStepper(label: tr("Giây", "Seconds"), value: $seconds, range: 0...59, theme: theme, editing: $editingField, text: $typed, id: .seconds, move: moveFocus)
                    }
                }
                section(tr("Tên", "Name")) {
                    TextField(tr("Pha trà", "Brew tea"), text: Binding(get: { name }, set: { new in if new != name { name = String(new.prefix(Limits.name)); nameAuto = new.isEmpty } }))
                        .focused($nameFocused)
                        .focusable(openedClean)   // not before the sheet is on screen: it would pick the name and select it mid-animation
                        .onSubmit { if error == nil { save() } }
                        .onHover { inside in
                            // Hovering the name selects it so it can be retyped at once.
                            guard inside, openedClean, editingField == nil else { return }   // never steal the focus from a number being typed
                            nameFocused = true
                            DispatchQueue.main.async { NSApp.sendAction(#selector(NSResponder.selectAll(_:)), to: nil, from: nil) }
                        }
                        .textFieldStyle(.plain).font(MochiFont.body(16))
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 12).fill(.white.opacity(0.55)))
                        .foregroundStyle(theme.head)
                }
                section(tr("Biểu tượng", "Icon")) {
                    FlowRow(spacing: 8) {
                        ForEach(moreEmoji ? baseEmoji + moreEmojiList : baseEmoji, id: \.self) { e in
                            Button { UISound.play(.chipSelect); emoji = e } label: {
                                Text(e).font(.system(size: 22)).frame(width: 44, height: 44)
                                    .background(RoundedRectangle(cornerRadius: 12).fill(emoji == e ? theme.accent.opacity(0.35) : theme.head.opacity(0.08)))
                            }.buttonStyle(.plain)
                            .accessibilityLabel(tr("Biểu tượng {0}", "Icon {0}", e)).accessibilityAddTraits(emoji == e ? .isSelected : [])
                        }
                        chip(moreEmoji ? tr("Thu gọn", "Show less") : tr("Xem thêm", "Show more"), on: false) { moreEmoji.toggle() }
                    }
                }
                section(tr("Màu thẻ", "Card color")) {
                    HStack(spacing: 10) {
                        ForEach(CardColor.all.indices, id: \.self) { i in
                            Button { UISound.play(.chipSelect); colorIndex = i } label: {
                                Circle().fill(CardColor.all[i].bg).frame(width: 32, height: 32)
                                    .overlay(Circle().stroke(theme.head, lineWidth: colorIndex == i ? 3 : 0).padding(-3))
                            }.buttonStyle(.plain)
                            .accessibilityLabel(tr("Màu thẻ {0}", "Card color {0}", i + 1)).accessibilityAddTraits(colorIndex == i ? .isSelected : [])
                        }
                    }
                }
                section(tr("Âm báo", "Ring tone")) {
                    FlowRow(spacing: 8) {
                        ForEach(sounds, id: \.1) { icon, label in
                            chip("\(icon) \(RingTones.label(label))", on: sound == label, click: false) { sound = label; RingTones.preview(label) }
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(TimerText.clock(Double(total))).font(MochiFont.display(40)).monospacedDigit().foregroundStyle(theme.head)
                    Text(total > 0 ? tr("Nếu bắt đầu bây giờ, chuông reo lúc {0}", "If you start now, it rings at {0}", TimerText.hhmm(Date().addingTimeInterval(Double(total)))) : "—")
                        .font(MochiFont.body(14, 700)).foregroundStyle(theme.text)
                    if let error { Text(error).font(MochiFont.body(13)).foregroundStyle(Color(h: 0x8F1008)) }
                }

                HStack(spacing: 10) {
                    Spacer()
                    TimerPill(title: tr("Hủy", "Cancel"), theme: theme) { UISound.play(.dialogCancel); dismiss() }
                        .keyboardShortcut(.cancelAction)
                    TimerPill(title: existing == nil ? tr("Thêm hẹn giờ", "Add timer") : tr("Lưu", "Save"), style: .primary, theme: theme, action: save)
                        .opacity(error == nil ? 1 : 0.45).disabled(error != nil)
                        .keyboardShortcut(.defaultAction)
                }
            }
            .padding(28)
        }
        .frame(width: 560, height: 720)
        .background(theme.bg)
        .onDisappear { RingTones.stopPreview() }
        .disabled(confirmReset)
        .accessibilityHidden(confirmReset)
        .overlay {
            if confirmReset {
                ConfirmOverlay(theme: theme, pose: AppTab.timer.logoPose,
                               title: tr("Đổi thời gian sẽ đặt lại hẹn giờ này", "Changing the time will reset this timer"),
                               message: tr("Hẹn giờ đang chạy hoặc tạm dừng sẽ quay về trạng thái chưa bắt đầu.", "A running or paused timer goes back to not started."),
                               primaryLabel: tr("Đặt lại và lưu", "Reset and save"), secondaryLabel: tr("Hủy", "Cancel"), escHint: tr("hủy", "cancel"),
                               confirmSound: false, confirm: commit, dismiss: { confirmReset = false })
            }
        }
        .onAppear(perform: load)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { note in
            // The sheet takes the first text field for itself when it becomes key (the name, selected). Let go of it once:
            // the name is picked by clicking or hovering it, like the numbers.
            guard !openedClean, let window = note.object as? NSWindow else { return }
            openedClean = true
            DispatchQueue.main.async { nameFocused = false; window.makeFirstResponder(nil) }
        }
        .onChange(of: total) { _, _ in applyPreset() }
    }

    /// A duration that matches a built-in timer suggests its name, icon and colour (until the user types a name).
    private func applyPreset() {
        guard existing == nil, nameAuto else { return }
        if let p = TimerPreset.forDuration(total) {
            name = p.name; emoji = p.emoji; colorIndex = p.colorIndex
        } else {
            name = ""
        }
    }

    private func load() {
        guard let e = existing else { applyPreset(); return }
        nameAuto = false
        hours = e.total / 3600; minutes = (e.total % 3600) / 60; seconds = e.total % 60
        name = e.name; emoji = e.emoji; colorIndex = e.colorIndex; sound = e.sound
    }

    /// Return / Tab in a number field: Giờ → Phút → Giây → Tên (Shift+Tab goes back).
    private func moveFocus(from field: TimeField, step: Int) {
        let order: [TimeField] = [.hours, .minutes, .seconds]
        let i = (order.firstIndex(of: field) ?? 0) + step
        if order.indices.contains(i) {
            editingField = order[i]
        } else if i >= order.count {
            editingField = nil
            nameFocused = true
            DispatchQueue.main.async { NSApp.sendAction(#selector(NSResponder.selectAll(_:)), to: nil, from: nil) }
        } else {
            editingField = nil
        }
    }

    private func set(_ secs: Int) { hours = secs / 3600; minutes = (secs % 3600) / 60; seconds = secs % 60 }

    /// Changing the duration of a timer that has been started would reset it, so ask first.
    /// "Lưu" does not take the focus out of a box, so a half-typed number has to be taken here (75 becomes 59, nothing usable is ignored).
    private func commitTyped() {
        guard let f = editingField else { return }
        switch f {
        case .hours: hours = NumberFieldLogic.commit(typed, range: 0...23, fallback: hours)
        case .minutes: minutes = NumberFieldLogic.commit(typed, range: 0...59, fallback: minutes)
        case .seconds: seconds = NumberFieldLogic.commit(typed, range: 0...59, fallback: seconds)
        }
        editingField = nil
    }

    private func save() {
        commitTyped()
        if let e = existing, let live = store.items.first(where: { $0.id == e.id }), live.state != .idle, live.total != total {
            confirmReset = true
            return
        }
        commit()
    }

    private func commit() {
        guard !saved else { return }
        saved = true
        UISound.play(.addConfirm)
        if var e = existing {
            e.name = trimmed; e.emoji = emoji; e.total = total; e.colorIndex = colorIndex; e.sound = sound
            store.replace(e)
            // Saving an edit runs the timer right away (a timer that is already running keeps going).
            if store.items.first(where: { $0.id == e.id })?.state != .running { store.start(e.id) }
            store.selectedID = e.id
        } else {
            let accessories = ["none", "hat", "glasses", "band", "bow"]
            let preset = TimerPreset.forDuration(total).flatMap { $0.name == trimmed ? $0 : nil }
            let item = TimerItem(name: trimmed, emoji: emoji, total: total, colorIndex: colorIndex, accessory: preset?.accessory ?? accessories.randomElement()!, sound: sound)
            store.add(item)
            store.start(item.id)   // a new timer starts running right away
        }
        dismiss()
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(MochiFont.body(13)).tracking(0.6).textCase(.uppercase).foregroundStyle(theme.text.opacity(0.85))
            content()
        }
    }

    private func chip(_ title: String, on: Bool, click: Bool = true, action: @escaping () -> Void) -> some View {
        Button(action: { if click { UISound.play(.chipSelect) }; action() }) {
            Text(title).font(MochiFont.body(14)).foregroundStyle(on ? theme.onAccent : theme.head)
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(Capsule().fill(on ? theme.accent : theme.head.opacity(0.1)))
        }.buttonStyle(.plain)
    }
}

enum TimeField: Hashable { case hours, minutes, seconds }

/// What a typed number becomes: nothing usable keeps the old value, too big or too small is pulled to the nearest end.
enum NumberFieldLogic {
    static func commit(_ text: String, range: ClosedRange<Int>, fallback: Int) -> Int {
        let digits = text.filter(\.isNumber)
        guard let n = Int(digits.prefix(2)) else { return fallback }
        return min(range.upperBound, max(range.lowerBound, n))
    }
}

/// The ":" between the fields: two dots, centred on the 38 pt number row (a text glyph sat high).
struct TimeColon: View {
    let color: Color
    var body: some View {
        VStack(spacing: 9) {
            Circle().frame(width: 5, height: 5)
            Circle().frame(width: 5, height: 5)
        }
        .foregroundStyle(color)
        .frame(width: 8, height: 38)
        .accessibilityHidden(true)
    }
}

/// One of the Giờ / Phút / Giây boxes. It is plain text until clicked: the text field only exists while a number is
/// being typed, so nothing can take the focus (and select itself) when the sheet opens.
struct NumberStepper: View {
    let label: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    let theme: TabTheme
    /// Which box is being typed in (one for the whole sheet).
    @Binding var editing: TimeField?
    /// The digits being typed; kept by the sheet so "Lưu" can take them too.
    @Binding var text: String
    let id: TimeField
    /// Asks the sheet to move on after Return / Tab: +1 next box, -1 previous.
    let move: (TimeField, Int) -> Void

    @State private var hovering = false
    @FocusState private var focused: Bool

    private var shown: String { String(format: "%02d", value) }
    private var isEditing: Bool { editing == id }

    var body: some View {
        VStack(spacing: 4) {
            Text(label).font(MochiFont.body(12)).foregroundStyle(theme.text)
            HStack(spacing: 6) {
                btn("minus") { bump(-1) }
                box
                btn("plus") { bump(1) }
            }
        }
    }

    /// The sheet's own colour with the saturation raised: a little on hover, more while typing.
    private var fill: Color {
        isEditing ? theme.bg.saturated(by: 0.18) : (hovering ? theme.bg.saturated(by: 0.08) : .clear)
    }

    private var box: some View {
        Group {
            if isEditing { editor } else { display }
        }
        .frame(width: 56, height: 38)
        .background(RoundedRectangle(cornerRadius: 10).fill(fill))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(theme.accent.readable(on: fill, min: 3, fallback: theme.head), lineWidth: isEditing ? 2 : 0))
        .onHover { inside in
            hovering = inside
            if inside { NSCursor.iBeam.push() } else { NSCursor.pop() }
        }
        .onDisappear { if hovering { NSCursor.pop(); hovering = false } }
        .help(tr("Nhấn để nhập số", "Click to type a number"))
    }

    private var display: some View {
        Text(shown)
            .font(MochiFont.display(26)).monospacedDigit().foregroundStyle(theme.head)
            .frame(width: 56, height: 38)
            .contentShape(Rectangle())
            .onTapGesture { editing = id }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityValue(shown)
            .accessibilityHint(tr("Nhập số bằng bàn phím", "Type a number with the keyboard"))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { editing = id }
    }

    private var editor: some View {
        TextField("", text: $text)
            .textFieldStyle(.plain)
            .multilineTextAlignment(.center)
            .font(MochiFont.display(26)).monospacedDigit().foregroundStyle(theme.head)
            .tint(theme.head)
            .focused($focused)
            .onAppear {
                text = shown
                // One turn later: when Tab moves from one box to the next, the box that just went away hands the focus to
                // the next field in the sheet (the name) in this same turn, and that would win over ours.
                DispatchQueue.main.async {
                    focused = true
                    DispatchQueue.main.async { NSApp.sendAction(#selector(NSResponder.selectAll(_:)), to: nil, from: nil) }
                }
            }
            .onChange(of: value) { text = shown }   // a chip changed it: that wins over half-typed text
            .onChange(of: text) { _, new in
                let clean = String(new.filter(\.isNumber).prefix(2))
                if clean != new { text = clean }
            }
            .onChange(of: focused) { _, now in
                if !now, isEditing { finish(); editing = nil }   // clicked elsewhere
            }
            .onSubmit { finish(); move(id, 1) }
            .onExitCommand { editing = nil }   // drop what was typed, keep the old number
            .onKeyPress(.tab) {
                finish()
                move(id, NSEvent.modifierFlags.contains(.shift) ? -1 : 1)
                return .handled
            }
            .onKeyPress(.upArrow) { step(1); return .handled }
            .onKeyPress(.downArrow) { step(-1); return .handled }
            .accessibilityLabel(label)
            .accessibilityValue(text)
    }

    /// Takes what was typed (if usable).
    private func finish() {
        let new = NumberFieldLogic.commit(text, range: range, fallback: value)
        if new != value { UISound.play(.stepper); value = new }
    }

    private func wrapped(_ n: Int) -> Int {
        n > range.upperBound ? range.lowerBound : (n < range.lowerBound ? range.upperBound : n)
    }

    /// ↑ / ↓ while typing: steps the typed number (wrapping at both ends).
    private func step(_ d: Int) {
        let cur = NumberFieldLogic.commit(text, range: range, fallback: value)
        text = String(format: "%02d", wrapped(cur + d))
        DispatchQueue.main.async { NSApp.sendAction(#selector(NSResponder.selectAll(_:)), to: nil, from: nil) }
    }

    /// − / +: takes what was typed first, leaves the box, then steps.
    private func bump(_ d: Int) -> Bool {
        let cur = isEditing ? NumberFieldLogic.commit(text, range: range, fallback: value) : value
        editing = nil
        value = wrapped(cur + d)
        return true
    }

    private func btn(_ icon: String, _ action: @escaping () -> Bool) -> some View {
        Image(systemName: icon).font(.system(size: 12, weight: .heavy)).foregroundStyle(theme.head)
            .frame(width: 30, height: 30).background(Circle().fill(theme.head.opacity(0.12)))
            .holdRepeat(action)
            .accessibilityLabel("\(icon == "plus" ? tr("Tăng", "Increase") : tr("Giảm", "Decrease")) \(label.lowercased())")
    }
}

/// Wrapping row of items.
struct FlowRow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        layout(in: proposal.width ?? 500, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let r = layout(in: bounds.width, subviews: subviews)
        for (i, p) in r.points.enumerated() {
            subviews[i].place(at: CGPoint(x: bounds.minX + p.x, y: bounds.minY + p.y), proposal: .unspecified)
        }
    }

    private func layout(in width: CGFloat, subviews: Subviews) -> (size: CGSize, points: [CGPoint]) {
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0, maxW: CGFloat = 0
        var pts: [CGPoint] = []
        for s in subviews {
            let sz = s.sizeThatFits(.unspecified)
            if x > 0, x + sz.width > width { x = 0; y += rowH + spacing; rowH = 0 }
            pts.append(CGPoint(x: x, y: y))
            x += sz.width + spacing; rowH = max(rowH, sz.height); maxW = max(maxW, x - spacing)
        }
        return (CGSize(width: maxW, height: y + rowH), pts)
    }
}
