import SwiftUI

/// Add / edit an alarm (design: AlarmAdd). A dark-amber panel over a dimmed window.
struct AddAlarmDialog: View {
    @EnvironmentObject var store: AlarmStore
    let editing: AlarmItem?
    @Binding var isPresented: Bool

    @State private var hour = 7
    @State private var minute = 0
    @State private var name = ""
    @State private var icon = "⏰"
    @State private var sound = "Chuông nhẹ"
    @State private var weekdays: Set<Int> = []
    @State private var saved = false
    @State private var colorIndex = Int.random(in: 0..<CardColor.all.count)
    @State private var editingMinute = false     // the "số phút tùy ý" box is being typed in
    @State private var typedMinute = ""
    @State private var hoverMinute = false
    @FocusState private var minuteFocused: Bool
    @FocusState private var nameFocused: Bool

    private let panel = Color(hex: "#8A5200")!, cream = Color(hex: "#FFF1D0")!
    private let accent = TabTheme.alarm.accent, onAccent = Color(hex: "#2B1700")!
    private static let icons = ["⏰", "🏃", "💼", "🍱", "😴", "💊", "📚", "🚌", "☕", "🧘", "🏋️", "🚿", "🍳", "🐶",
                                "🧺", "🎓", "🛒", "🎮", "🎵", "✈️", "🙏", "🍼", "🚰", "📞", "🌙", "🌞", "🧹", "🎒"]
    private var field: Color { cream.opacity(0.14) }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                Color(red: 43 / 255, green: 23 / 255, blue: 0).opacity(0.55).ignoresSafeArea()
                    .onTapGesture { UISound.play(.dialogCancel); isPresented = false }
                ScrollView(showsIndicators: false) {
                    content
                }
                .frame(width: 580)
                .frame(maxHeight: max(300, geo.size.height - 60))
                .fixedSize(horizontal: false, vertical: true)
                .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(panel))
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                .padding(.top, 40)
            }
        }
        .onAppear(perform: load)
        .onDisappear { RingTones.stopPreview() }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(editing == nil ? tr("⏰ Báo thức mới", "⏰ New alarm") : tr("✏️ Sửa báo thức", "✏️ Edit alarm")).font(MochiFont.baloo(28)).foregroundStyle(.white)

            label(tr("Giờ", "Hour"))
            FlowRow(spacing: 5) {
                ForEach(0..<24, id: \.self) { h in
                    cell(String(format: "%02d", h), on: hour == h) { hour = h }
                }
            }
            label(tr("Phút", "Minute"))
            FlowRow(spacing: 5) {
                ForEach(Array(stride(from: 0, to: 60, by: 5)), id: \.self) { m in
                    cell(String(format: "%02d", m), on: minute == m) { minute = m }
                }
            }
            label(tr("Hoặc nhập số phút tùy ý", "Or type any minute"))
            HStack(spacing: 6) {
                stepButton("−") { stepMinute(-1) }
                minuteBox
                stepButton("+") { stepMinute(1) }
                Text(tr("phút (0–59)", "minutes (0–59)")).font(MochiFont.nunito(14, 700)).foregroundStyle(cream.opacity(0.8)).padding(.leading, 6)
            }

            label(tr("Tên", "Name"))
            TextField(tr("Báo thức", "Alarm"), text: $name)
                .focused($nameFocused)
                .textFieldStyle(.plain).font(MochiFont.nunito(16, 800)).foregroundStyle(.white)
                .onSubmit(save)
                .onChange(of: name) { _, v in if v.count > Limits.name { name = String(v.prefix(Limits.name)) } }
                .padding(.horizontal, 14).frame(height: 38)
                .background(RoundedRectangle(cornerRadius: 12).fill(field))

            label(tr("Lặp lại", "Repeat"))
            HStack(spacing: 6) {
                ForEach(1...7, id: \.self) { d in
                    let on = weekdays.contains(d)
                    Button { UISound.play(.chipSelect); if on { weekdays.remove(d) } else { weekdays.insert(d) } } label: {
                        Text(AlarmLogic.dayNames[d - 1]).font(MochiFont.nunito(14, 800))
                            .foregroundStyle(on ? onAccent : cream)
                            .frame(minWidth: 46, minHeight: 32)
                            .background(RoundedRectangle(cornerRadius: 10).fill(on ? accent : field))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(AlarmLogic.weekdayName(d))
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }

            label(tr("Nhạc chuông", "Ring tone"))
            HStack(spacing: 8) {
                ForEach(AlarmSound.all, id: \.name) { s in
                    let on = sound == s.name
                    Button { sound = s.name; RingTones.preview(s.name) } label: {
                        Text("\(s.icon) \(RingTones.label(s.name))").font(MochiFont.nunito(14, 800))
                            .foregroundStyle(on ? onAccent : cream)
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(Capsule().fill(on ? accent : field))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }

            label(tr("Biểu tượng", "Icon"))
            FlowRow(spacing: 6) {
                ForEach(Self.icons, id: \.self) { e in
                    Button { UISound.play(.chipSelect); icon = e } label: {
                        Text(e).font(.system(size: 20)).frame(width: 40, height: 36)
                            .background(RoundedRectangle(cornerRadius: 10).fill(icon == e ? accent.opacity(0.55) : field))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(tr("Biểu tượng {0}", "Icon {0}", e)).accessibilityAddTraits(icon == e ? .isSelected : [])
                }
            }

            label(tr("Màu thẻ", "Card color"))
            HStack(spacing: 8) {
                ForEach(CardColor.all.indices, id: \.self) { i in
                    Button { UISound.play(.chipSelect); colorIndex = i } label: {
                        Circle().fill(CardColor.all[i].bg).frame(width: 30, height: 30)
                            .overlay(Circle().stroke(colorIndex == i ? cream : .clear, lineWidth: 3))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(tr("Màu thẻ {0}", "Card color {0}", i + 1)).accessibilityAddTraits(colorIndex == i ? .isSelected : [])
                }
            }

            if let fire = AlarmLogic.nextFire(hour: hour, minute: minute, weekdays: weekdays, after: Date()) {
                Text(tr("Chuông reo sau {0} (lúc {1})", "Rings in {0} (at {1})", AlarmLogic.untilLabel(from: Date(), to: fire), AlarmLogic.hhmm(fire)))
                    .font(MochiFont.nunito(14, 800)).foregroundStyle(cream).padding(.top, 16)
            }

            HStack(spacing: 10) {
                Spacer()
                Button { UISound.play(.dialogCancel); isPresented = false } label: {
                    Text(tr("Hủy", "Cancel")).font(MochiFont.nunito(15, 800)).foregroundStyle(cream)
                        .padding(.horizontal, 22).padding(.vertical, 10)
                        .background(Capsule().fill(cream.opacity(0.16)))
                }
                .buttonStyle(.plain).keyboardShortcut(editingMinute ? nil : KeyboardShortcut.cancelAction)   // Esc / Return belong to the box while typing
                Button(action: save) {
                    Text(tr("Lưu", "Save")).font(MochiFont.nunito(15, 800)).foregroundStyle(onAccent)
                        .padding(.horizontal, 26).padding(.vertical, 10)
                        .background(Capsule().fill(accent))
                }
                .buttonStyle(.plain).keyboardShortcut(editingMinute ? nil : KeyboardShortcut.defaultAction)
            }
            .padding(.top, 20)
        }
        .padding(EdgeInsets(top: 22, leading: 26, bottom: 20, trailing: 26))
        .foregroundStyle(cream)
    }

    // MARK: Parts

    private func label(_ title: String) -> some View {
        Text(title).font(MochiFont.nunito(12, 800)).tracking(0.72).textCase(.uppercase)
            .foregroundStyle(cream.opacity(0.8))
            .padding(.top, 14).padding(.bottom, 6)
    }

    private func cell(_ title: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(MochiFont.nunito(14, 800)).foregroundStyle(on ? onAccent : cream)
                .padding(.horizontal, 8).frame(minWidth: 38, minHeight: 32)
                .background(RoundedRectangle(cornerRadius: 10).fill(on ? accent : field))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    // MARK: Minute box (click to type)

    /// Same orange pill as the design; hover and typing only lighten it (#F5A13A, #F7B35A), typing adds a dark ring.
    private var minuteFill: Color {
        editingMinute ? Color(hex: "#F7B35A")! : (hoverMinute ? Color(hex: "#F5A13A")! : accent)
    }

    private var minuteBox: some View {
        Group {
            if editingMinute { minuteEditor } else { minuteDisplay }
        }
        .frame(width: 70, height: 38)
        .background(RoundedRectangle(cornerRadius: 12).fill(minuteFill))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(onAccent, lineWidth: editingMinute ? 2 : 0))
        .onHover { inside in
            hoverMinute = inside
            if inside { NSCursor.iBeam.push() } else { NSCursor.pop() }
        }
        .onDisappear { if hoverMinute { NSCursor.pop(); hoverMinute = false } }
        .help(tr("Nhấn để nhập số", "Click to type a number"))
    }

    private var minuteDisplay: some View {
        Text(String(format: "%02d", minute)).font(MochiFont.baloo(22)).foregroundStyle(onAccent)
            .frame(width: 70, height: 38)
            .contentShape(Rectangle())
            .onTapGesture { editingMinute = true }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(tr("Số phút", "Minutes"))
            .accessibilityValue(String(format: "%02d", minute))
            .accessibilityHint(tr("Nhập số bằng bàn phím", "Type a number with the keyboard"))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { editingMinute = true }
    }

    private var minuteEditor: some View {
        TextField("", text: $typedMinute)
            .textFieldStyle(.plain)
            .multilineTextAlignment(.center)
            .font(MochiFont.baloo(22)).monospacedDigit().foregroundStyle(onAccent)
            .tint(onAccent)
            .focused($minuteFocused)
            .onAppear {
                typedMinute = String(format: "%02d", minute)
                DispatchQueue.main.async { minuteFocused = true }
            }
            .onChange(of: minute) { typedMinute = String(format: "%02d", minute) }   // a chip changed it: that wins
            .onChange(of: typedMinute) { _, new in
                let clean = String(new.filter(\.isNumber).prefix(2))
                if clean != new { typedMinute = clean }
            }
            .onChange(of: minuteFocused) { _, now in
                if now {
                    // Select the number once the field really has the focus (not on a timer): typing then replaces it.
                    DispatchQueue.main.async { NSApp.sendAction(#selector(NSResponder.selectAll(_:)), to: nil, from: nil) }
                } else if editingMinute {
                    commitTypedMinute(); editingMinute = false   // clicked elsewhere
                }
            }
            .onSubmit { commitTypedMinute(); editingMinute = false; nameFocused = true }
            .onExitCommand { editingMinute = false }   // Esc: drop what was typed, the dialog stays
            .onKeyPress(.tab) { commitTypedMinute(); editingMinute = false; nameFocused = true; return .handled }
            .onKeyPress(.upArrow) { nudgeTyped(1); return .handled }
            .onKeyPress(.downArrow) { nudgeTyped(-1); return .handled }
            .accessibilityLabel(tr("Số phút", "Minutes"))
    }

    /// Takes what was typed in the box (75 becomes 59; nothing usable keeps the old number).
    private func commitTypedMinute() {
        guard editingMinute else { return }
        let new = NumberFieldLogic.commit(typedMinute, range: 0...59, fallback: minute)
        if new != minute { UISound.play(.stepper); minute = new }
    }

    private func nudgeTyped(_ d: Int) {
        let cur = NumberFieldLogic.commit(typedMinute, range: 0...59, fallback: minute)
        typedMinute = String(format: "%02d", min(59, max(0, cur + d)))
        DispatchQueue.main.async { NSApp.sendAction(#selector(NSResponder.selectAll(_:)), to: nil, from: nil) }
    }

    /// − / +: takes what was typed first, then steps (stops at 0 and 59).
    private func stepMinute(_ d: Int) -> Bool {
        commitTypedMinute()
        editingMinute = false
        let new = min(59, max(0, minute + d))
        guard new != minute else { return false }
        minute = new
        return true
    }

    private func stepButton(_ title: String, action: @escaping () -> Bool) -> some View {
        Text(title).font(MochiFont.nunito(20, 800)).foregroundStyle(cream)
            .frame(width: 34, height: 38)
            .background(RoundedRectangle(cornerRadius: 12).fill(field))
            .holdRepeat(action)
            .accessibilityLabel(title == "+" ? tr("Tăng phút", "Increase minutes") : tr("Giảm phút", "Decrease minutes"))
    }

    // MARK: Data

    private func load() {
        if let e = editing {
            hour = e.hour; minute = e.minute; name = e.name; icon = e.icon; weekdays = e.weekdays; colorIndex = e.colorIndex; sound = e.sound
        } else {
            // A new alarm starts at the next full hour, once.
            let h = AlarmLogic.calendar.component(.hour, from: Date())
            hour = (h + 1) % 24; minute = 0
        }
    }

    private func save() {
        commitTypedMinute()   // "Lưu" does not take the focus out of the box, so a half-typed number must be taken here
        guard !saved else { return }   // Return can reach both onSubmit and the default button
        saved = true
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        let finalName = trimmed.isEmpty ? tr("Báo thức", "Alarm") : trimmed
        if var e = editing {
            e.name = finalName; e.icon = icon; e.hour = hour; e.minute = minute; e.weekdays = weekdays; e.colorIndex = colorIndex; e.sound = sound
            store.replace(e)
        } else {
            let accessories = ["none", "hat", "glasses", "band", "bow"]
            var item = AlarmItem(name: finalName, icon: icon, hour: hour, minute: minute, weekdays: weekdays,
                                 colorIndex: colorIndex, accessory: accessories.randomElement()!)
            item.sound = sound
            store.add(item)
        }
        UISound.play(.addConfirm)
        isPresented = false
    }
}
