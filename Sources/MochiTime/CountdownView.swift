import SwiftUI

// MARK: - Countdown tab

struct CountdownView: View {
    @ObservedObject var store: CountdownStore
    let add: () -> Void
    let edit: (CountEvent) -> Void
    @Environment(\.requestDelete) private var requestDelete
    let theme = TabTheme.countdown

    var body: some View {
        VStack(spacing: 0) {
            if store.events.isEmpty {
                EmptyCountdown(theme: theme, add: add)
            } else {
                cards
                detailAndScene
            }
        }
    }

    /// Tall window: the picture sits under the detail. Short window: it tucks into the free corner at the bottom right.
    private var detailAndScene: some View {
        GeometryReader { geo in
            let full = min(geo.size.width - 48, 630)
            let corner = min(full, (geo.size.width - 24) * 0.42)
            ViewThatFits(in: .vertical) {
                stacked(width: full)
                stacked(width: full * 0.78)
                ZStack(alignment: .bottomTrailing) {
                    // The text under the picture stops short of it instead of running behind it.
                    let contentW = min(636, geo.size.width - 44)
                    let textRight = (geo.size.width + contentW) / 2
                    let sceneLeft = geo.size.width - 20 - corner
                    detail(avoid: max(0, textRight - sceneLeft + 16)).frame(maxHeight: .infinity, alignment: .top)
                    CountScene(dot: "#F6B3B8").frame(width: corner, height: corner * 250 / 460)
                        .padding(.trailing, 20).padding(.bottom, 16).allowsHitTesting(false)
                }
            }
        }
    }

    private func stacked(width: CGFloat) -> some View {
        VStack(spacing: 0) {
            detail()
            Spacer(minLength: 8)
            CountScene(dot: "#F6B3B8").frame(width: width, height: width * 250 / 460).padding(.bottom, 24)
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private func detail(avoid: CGFloat = 0) -> some View {
        if let e = store.selected {
            EventDetail(event: e, theme: theme, avoidTrailing: avoid, edit: { edit(e) }, delete: { requestDelete(store.deleteRequest(e)) })
        }
    }

    private func menuItems(_ e: CountEvent) -> [RightClickMenu.Item] {
        [.init(title: tr("Sửa", "Edit")) { edit(e) },
         .separator,
         .init(title: tr("Xóa {0}", "Delete {0}", e.name)) { requestDelete(store.deleteRequest(e)) }]
    }

    private var cards: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                TimelineView(.periodic(from: .now, by: 30)) { ctx in
                    let selectedID = store.selected?.id
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(store.sorted(now: ctx.date)) { e in
                            EventCard(event: e, now: ctx.date, selected: e.id == selectedID, theme: theme)
                                .id(e.id)
                                .contentShape(Rectangle())
                                .onTapGesture { if store.selectedID != e.id { UISound.play(.selectCard) }; store.selectedID = e.id }
                                .cardAccessibility("\(e.name), \(CountText.cardCaption(e, e.occurrence(now: ctx.date), now: ctx.date))", selected: e.id == selectedID) { store.selectedID = e.id }
                                .overlay(RightClickMenu(items: menuItems(e)))
                        }
                    }
                    .padding(.horizontal, 22).padding(.top, 22).padding(.bottom, 12)
                }
            }
            .scrollClipDisabled()
            .onChange(of: store.selectedID) { _, id in
                guard let id else { return }
                withAnimation(.easeOut(duration: 0.15)) { proxy.scrollTo(id, anchor: .center) }
            }
        }
        .frame(height: 22 + 190 + 12 + 8)
    }
}

struct EventCard: View {
    let event: CountEvent
    let now: Date
    let selected: Bool
    let theme: TabTheme

    var body: some View {
        let o = event.occurrence(now: now)
        let days = o.isPast ? event.daysSince(o, now: now) : Remaining(until: o.date, now: now).days
        MochiCard(number: "\(days)", numberSize: days >= 1000 ? 34 : 44, color: event.card,
                  caption1: o.isPast ? tr("đã qua", "past") + " · " + CountText.shortDate(o.date) : CountText.cardCaption(event, o, now: now),
                  caption2: "\(event.icon) \(event.name)", accessory: event.mochiAccessory, sleeping: false,
                  selected: selected, dimmed: o.isPast, theme: theme)
    }
}

struct EventDetail: View {
    let event: CountEvent
    let theme: TabTheme
    var avoidTrailing: CGFloat = 0   // keep the text lines clear of the picture in the corner
    let edit: () -> Void
    let delete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Text("\(event.icon) \(event.name)").font(MochiFont.baloo(28)).foregroundStyle(theme.head)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Menu {
                    Button(tr("Sửa", "Edit"), action: edit)
                    Divider()
                    Button(tr("Xóa {0}", "Delete {0}", event.name), role: .destructive, action: delete)
                } label: { NavButtonLabel(title: tr("Sửa", "Edit"), theme: theme) }
                    .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
            }
            .padding(.bottom, 8)
            .overlay(alignment: .bottom) { Rectangle().fill(theme.text.opacity(0.28)).frame(height: 1.5) }

            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                detailBody(now: ctx.date)
            }
        }
        .frame(maxWidth: 680 - 44)
        .padding(.horizontal, 22).padding(.top, 8)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private func detailBody(now: Date) -> some View {
        let o = event.occurrence(now: now)
        let left = Remaining(until: o.date, now: now)
        VStack(alignment: .leading, spacing: 0) {
            headline(o, left, now)
                .padding(.top, 8)
            if !o.isPast && (event.hasTime || !o.isToday) {
                HStack(spacing: 10) {
                    unit(left.hours, tr("giờ", "hr")); unit(left.minutes, tr("phút", "min")); unit(left.seconds, tr("giây", "sec"))
                }
                .padding(.top, 8).padding(.bottom, 10)
            }
            Group {
                Text((event.repeatRule != .none && !o.isToday ? tr("Kế tiếp: ", "Next: ") : "") + TimeText.longDate(o.date, .current))
                    .font(MochiFont.nunito(15, 800))
                if let r = CountText.repeatLine(event) { Text(r).font(MochiFont.nunito(15, 700)) }
            }
            .foregroundStyle(theme.text).padding(.vertical, 4)
            .padding(.trailing, avoidTrailing)
            if !event.note.isEmpty {
                HStack(spacing: 12) {
                    MochiLogo(pose: "gift", size: 42)
                    Text(event.note).font(MochiFont.nunito(18, 800)).foregroundStyle(theme.head)
                    Spacer(minLength: 0)
                }
                .padding(.top, 12).padding(.trailing, avoidTrailing)
            }
        }
    }

    @ViewBuilder private func headline(_ o: Occurrence, _ left: Remaining, _ now: Date) -> some View {
        if o.isPast {
            let d = event.daysSince(o, now: now)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(d == 0 ? tr("Đã qua", "Past") : "\(d)").font(MochiFont.baloo(96)).foregroundStyle(theme.head).frame(height: 96)
                if d > 0 { Text(tr("ngày trước", d == 1 ? "day ago" : "days ago")).font(MochiFont.baloo(40)).foregroundStyle(theme.accent) }
            }
        } else if o.isToday {
            Text(tr("Hôm nay!", "Today!")).font(MochiFont.baloo(96)).foregroundStyle(theme.accent).frame(height: 96)
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(left.days)").font(MochiFont.baloo(96)).foregroundStyle(theme.head).frame(height: 96)
                Text(tr("ngày nữa", left.days == 1 ? "day to go" : "days to go")).font(MochiFont.baloo(40)).foregroundStyle(theme.accent)
            }
        }
    }

    private func unit(_ v: Int, _ label: String) -> some View {
        VStack(spacing: 0) {
            Text(String(format: "%02d", v)).font(MochiFont.baloo(34)).foregroundStyle(theme.head).frame(height: 38)
            Text(label.uppercased()).font(MochiFont.nunito(12, 800)).tracking(0.7).foregroundStyle(theme.text)
        }
        .frame(minWidth: 84).padding(.top, 8).padding(.bottom, 6).padding(.horizontal, 14)
        .background(RoundedRectangle(cornerRadius: 14).fill(theme.text.opacity(0.14)))
    }
}

struct EmptyCountdown: View {
    let theme: TabTheme
    let add: () -> Void
    var body: some View {
        VStack(spacing: 6) {
            Spacer()
            CountScene(dot: "#F6B3B8").frame(maxWidth: 420)
            Text(tr("Chưa có sự kiện nào", "No events yet")).font(MochiFont.baloo(26)).foregroundStyle(theme.head)
            Text(tr("Thêm sự kiện để đếm ngược đến ngày quan trọng", "Add an event to count down to a special day")).font(MochiFont.nunito(15, 700)).foregroundStyle(theme.text.opacity(0.8))
            Button(action: add) {
                Text(tr("Thêm mới", "Add new")).font(MochiFont.nunito(16, 800)).foregroundStyle(theme.bg)
                    .padding(.horizontal, 26).padding(.vertical, 12)
                    .background(Capsule().fill(theme.text))
            }
            .buttonStyle(.plain).padding(.top, 12)
            Spacer()
        }
    }
}

/// Mochi in a party hat with the calendar and Pip (design: SceneCount, 460×250).
struct CountScene: View {
    let dot: String
    var body: some View {
        Group { if let d = Art.sceneCount(dot: dot) { SVGView(doc: d) } else { Color.clear } }
            .aspectRatio(460.0 / 250.0, contentMode: .fit)
            .accessibilityLabel(tr("Mochi đội nón tiệc bên tờ lịch và Pip", "Mochi in a party hat beside a calendar and Pip"))
    }
}

// MARK: - Add / edit dialog (design: AddEvent, AddEventMore)

struct AddEventDialog: View {
    @ObservedObject var store: CountdownStore
    let editing: CountEvent?
    @Binding var isPresented: Bool

    @State private var name = ""
    @State private var icon = "🎂"
    @State private var day = 1
    @State private var month = 1
    @State private var year = 2026
    @State private var hasTime = false
    @State private var hour = 9
    @State private var minute = 0
    @State private var rule: EventRepeat = .none
    @State private var colorIndex = Int.random(in: 0..<CardColor.all.count)
    @State private var note = ""
    @State private var upcoming = Holidays.upcoming()
    @State private var moreSuggestions = false
    @State private var moreIcons = false
    @FocusState private var nameFocused: Bool

    private let panel = Color(hex: "#2E0005")!, ink = Color(hex: "#F6B3B8")!, mint = Color(hex: "#2DE0B5")!
    private let mintText = Color(hex: "#062B21")!
    private static let icons = ["🎂", "🎄", "🧧", "💝", "✈️", "🎓", "💍", "🏖️", "🎆", "📝", "🐣", "🎁", "🏠", "👶", "🏆", "🎤", "🩺", "🚗",
                                "🎬", "🎮", "⚽", "🏀", "🎸", "🎡", "🏔️", "🛍️", "🎃", "🕯️", "🌸", "💼", "📅"]
    private var field: Color { ink.opacity(0.14) }
    private var draft: CountEvent {
        CountEvent(id: editing?.id ?? UUID(), name: name, icon: icon, day: day, month: month, year: year,
                   hasTime: hasTime, hour: hour, minute: minute, repeatRule: rule, colorIndex: colorIndex,
                   accessory: editing?.accessory ?? [MochiAccessory.none, .hat, .glasses, .band, .bow].randomElement()!.rawValue,
                   note: note)
    }
    private var canSave: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        ZStack(alignment: .top) {
            Color(red: 20/255, green: 0, blue: 3/255).opacity(0.6).onTapGesture { UISound.play(.dialogCancel); isPresented = false }
            VStack(spacing: 0) {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(editing == nil ? tr("🎉 Sự kiện mới", "🎉 New event") : tr("✏️ Sửa sự kiện", "✏️ Edit event")).font(MochiFont.baloo(28)).foregroundStyle(.white)
                        if editing == nil { suggestions }
                        label(tr("Tên sự kiện", "Event name"))
                        HStack(spacing: 8) {
                            Text(icon).font(.system(size: 18))
                            TextField("", text: $name).textFieldStyle(.plain).focused($nameFocused)
                                .font(MochiFont.nunito(16, 800)).foregroundStyle(.white)
                                .onSubmit { if canSave { save() } }
                                .onChange(of: name) { _, v in if v.count > Limits.name { name = String(v.prefix(Limits.name)) } }
                        }
                        .padding(.horizontal, 14).frame(minHeight: 38)
                        .background(RoundedRectangle(cornerRadius: 12).fill(field))
                        dateRow.padding(.top, 14)
                        label(tr("Giờ", "Time"))
                        timeRow
                        // Lunar New Year follows the lunar calendar by itself, so it has no repeat choice.
                        label(tr("Lặp lại", "Repeat"))
                        HStack(spacing: 6) {
                            // The lunar-calendar choice only shows while the Tết suggestion is applied; the others stay reachable.
                            ForEach(rule == .tet ? [EventRepeat.tet] + EventRepeat.choices : EventRepeat.choices, id: \.self) { r in
                                chip(r.title, on: rule == r) { rule = r }
                            }
                        }
                        label(tr("Biểu tượng", "Icon"))
                        iconGrid
                        label(tr("Màu thẻ", "Card color"))
                        HStack(spacing: 8) {
                            ForEach(Array(CardColor.all.enumerated()), id: \.offset) { i, c in
                                Button { colorIndex = i } label: {
                                    Circle().fill(c.bg).frame(width: 30, height: 30)
                                        .overlay(Circle().stroke(i == colorIndex ? Color.white : .clear, lineWidth: 3))
                                }.buttonStyle(.plain)
                                .accessibilityLabel(tr("Màu thẻ {0}", "Card color {0}", i + 1)).accessibilityAddTraits(i == colorIndex ? .isSelected : [])
                            }
                        }
                        label(tr("Ghi chú", "Note"))
                        TextField("", text: $note, axis: .vertical).textFieldStyle(.plain).lineLimit(1...3)
                            .font(MochiFont.nunito(15, 700)).foregroundStyle(.white)
                            .padding(.horizontal, 14).padding(.vertical, 9).frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 12).fill(field))
                            .onChange(of: note) { _, v in if v.count > Limits.note { note = String(v.prefix(Limits.note)) } }
                    }
                }
                HStack(spacing: 10) {
                    Text(canSave ? previewLine : tr("Nhập tên sự kiện.", "Enter an event name.")).font(MochiFont.nunito(14, 800)).foregroundStyle(mint).lineLimit(2)
                    Spacer(minLength: 8)
                    pill(tr("Hủy", "Cancel"), filled: false) { UISound.play(.dialogCancel); isPresented = false }
                    pill(editing == nil ? tr("Thêm sự kiện", "Add event") : tr("Lưu", "Save"), filled: true, enabled: canSave, save)
                }
                .padding(.top, 16)
            }
            .padding(.horizontal, 26).padding(.top, 22).padding(.bottom, 20)
            .frame(width: 580)
            .frame(maxHeight: 940)
            .background(RoundedRectangle(cornerRadius: 26).fill(panel))
            .padding(.top, 24)
        }
        .onAppear(perform: load)
        .onChange(of: month) { _, _ in clampDay() }
        .onChange(of: year) { _, _ in clampDay() }
        .onExitCommand { UISound.play(.dialogCancel); isPresented = false }
    }

    // MARK: sections

    private var suggestions: some View {
        let all = upcoming
        let shown = moreSuggestions ? all : Array(all.prefix(3))
        return VStack(alignment: .leading, spacing: 0) {
            label(tr("Gợi ý sắp tới", "Coming up"))
            FlowLayout(spacing: 6) {
                ForEach(shown) { s in
                    Button { apply(s) } label: {
                        HStack(spacing: 8) {
                            Text(s.icon).font(.system(size: 22))
                            VStack(alignment: .leading, spacing: 0) {
                                Text(s.name).font(MochiFont.nunito(14, 800)).lineLimit(1)
                                Text(suggestionDate(s.date)).font(MochiFont.nunito(12, 700)).opacity(0.7)
                            }
                        }
                        .foregroundStyle(.white).padding(.horizontal, 12)
                        .frame(width: 142, height: 54, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 14).fill(field))
                    }.buttonStyle(.plain)
                }
                Button { moreSuggestions.toggle() } label: {
                    Text(moreSuggestions ? tr("Thu gọn ⌃", "Show less ⌃") : tr("Thêm ⌄", "More ⌄")).font(MochiFont.nunito(13, 800)).foregroundStyle(mint)
                        .frame(width: 84, height: 54)
                        .background(RoundedRectangle(cornerRadius: 14).fill(mint.opacity(0.22)))
                }.buttonStyle(.plain)
            }
        }
    }

    private var dateRow: some View {
        HStack(alignment: .top, spacing: 14) {
            stepper(tr("Ngày", "Day"), $day, 1...CountCal.daysIn(month: month, year: year), valueWidth: 56)
            stepper(tr("Tháng", "Month"), $month, 1...12, valueWidth: 56)
            stepper(tr("Năm", "Year"), $year, 2000...2100, valueWidth: 84)
        }
    }

    private var timeRow: some View {
        HStack(spacing: 12) {
            Button { hasTime.toggle() } label: {
                ZStack(alignment: hasTime ? .trailing : .leading) {
                    Capsule().fill(hasTime ? mint : ink.opacity(0.25)).overlay(Capsule().stroke(ink.opacity(0.7), lineWidth: hasTime ? 0 : 1.5)).frame(width: 46, height: 26)
                    Circle().fill(hasTime ? mintText : ink).frame(width: 20, height: 20).padding(3)
                }
            }
            .buttonStyle(.plain).accessibilityLabel(tr("Thêm giờ cụ thể", "Add a specific time")).accessibilityAddTraits(hasTime ? .isSelected : [])
            Text(tr("Thêm giờ cụ thể", "Add a specific time")).font(MochiFont.nunito(15, 800)).foregroundStyle(ink)
            Spacer()
            if hasTime {
                HStack(spacing: 6) {
                    miniStepper($hour, 0...23)
                    Text(":").font(MochiFont.baloo(22)).foregroundStyle(.white)
                    miniStepper($minute, 0...59)
                }
            } else {
                Text("09:00").font(MochiFont.baloo(20)).foregroundStyle(ink).opacity(0.55)
                    .padding(.horizontal, 14).padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 12).fill(ink.opacity(0.08)))
            }
        }
    }

    private var iconGrid: some View {
        let shown = moreIcons ? Self.icons : Array(Self.icons.prefix(9))
        return FlowLayout(spacing: 6) {
            ForEach(shown, id: \.self) { i in
                Button { icon = i } label: {
                    Text(i).font(.system(size: 20)).frame(width: 40, height: 36)
                        .background(RoundedRectangle(cornerRadius: 10).fill(icon == i ? mint.opacity(0.45) : field))
                }.buttonStyle(.plain).accessibilityLabel(tr("Biểu tượng {0}", "Icon {0}", i)).accessibilityAddTraits(icon == i ? .isSelected : [])
            }
            Button { moreIcons.toggle() } label: {
                Text(moreIcons ? tr("Thu gọn ⌃", "Show less ⌃") : tr("Xem thêm ⌄", "Show more ⌄")).font(MochiFont.nunito(13, 800)).foregroundStyle(mint)
                    .padding(.horizontal, 12).frame(height: 36)
                    .background(RoundedRectangle(cornerRadius: 10).fill(mint.opacity(0.22)))
            }.buttonStyle(.plain)
        }
    }

    // MARK: pieces

    private func label(_ t: String) -> some View {
        Text(t.uppercased()).font(MochiFont.nunito(12, 800)).tracking(0.7).foregroundStyle(ink.opacity(0.8))
            .padding(.top, 14).padding(.bottom, 6)
    }

    private func chip(_ t: String, on: Bool, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            Text(t).font(MochiFont.nunito(14, 800)).foregroundStyle(on ? mintText : ink)
                .padding(.horizontal, 10).frame(minWidth: 70, minHeight: 32)
                .background(RoundedRectangle(cornerRadius: 10).fill(on ? mint : field))
        }.buttonStyle(.plain)
    }

    private func stepper(_ title: String, _ v: Binding<Int>, _ range: ClosedRange<Int>, valueWidth: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(MochiFont.nunito(12, 700)).foregroundStyle(ink.opacity(0.8))
            HStack(spacing: 6) {
                stepButton("−") { clampStep(v, -1, range) }
                Text(range.upperBound == 2100 ? "\(v.wrappedValue)" : String(format: "%02d", v.wrappedValue))
                    .font(MochiFont.baloo(22)).foregroundStyle(.white)
                    .frame(width: valueWidth, height: 38)
                    .background(RoundedRectangle(cornerRadius: 12).fill(field))
                stepButton("+") { clampStep(v, 1, range) }
            }
        }
    }

    private func miniStepper(_ v: Binding<Int>, _ range: ClosedRange<Int>) -> some View {
        HStack(spacing: 4) {
            stepButton("−") { v.wrappedValue = v.wrappedValue <= range.lowerBound ? range.upperBound : v.wrappedValue - 1; return true }
            Text(String(format: "%02d", v.wrappedValue)).font(MochiFont.baloo(22)).foregroundStyle(.white)
                .frame(width: 46, height: 38).background(RoundedRectangle(cornerRadius: 12).fill(field))
            stepButton("+") { v.wrappedValue = v.wrappedValue >= range.upperBound ? range.lowerBound : v.wrappedValue + 1; return true }
        }
    }

    /// Moves by one inside the range and says whether it moved (false at an end, so a held button stops there).
    private func clampStep(_ v: Binding<Int>, _ d: Int, _ range: ClosedRange<Int>) -> Bool {
        let new = min(range.upperBound, max(range.lowerBound, v.wrappedValue + d))
        guard new != v.wrappedValue else { return false }
        v.wrappedValue = new
        return true
    }

    private func stepButton(_ t: String, _ a: @escaping () -> Bool) -> some View {
        Text(t).font(MochiFont.nunito(20, 800)).foregroundStyle(ink)
            .frame(width: 34, height: 38).background(RoundedRectangle(cornerRadius: 12).fill(field))
            .holdRepeat(a)
            .accessibilityLabel(t == "+" ? tr("Tăng", "Increase") : tr("Giảm", "Decrease"))
    }

    private func pill(_ t: String, filled: Bool, enabled: Bool = true, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            Text(t).font(MochiFont.nunito(15, 800))
                .foregroundStyle(filled ? mintText : ink)
                .padding(.horizontal, filled ? 22 : 20).padding(.vertical, 10)
                .background(Capsule().fill(filled ? mint : ink.opacity(0.16)))
                .opacity(enabled ? 1 : 0.5)
        }.buttonStyle(.plain).disabled(!enabled)
    }

    // MARK: logic

    private var previewLine: String {
        let o = draft.occurrence()
        let date = TimeText.longDate(o.date, .current)
        if o.isPast { return tr("Đã qua", "Past") + " · \(date)" }
        if o.isToday { return tr("Hôm nay", "Today") + " · \(date)" }
        let n = Remaining(until: o.date, now: Date()).days
        return tr("{0} ngày nữa", n == 1 ? "1 day to go" : "{0} days to go", n) + " · \(date)"
    }

    private func suggestionDate(_ d: Date) -> String {
        let c = CountCal.cal.dateComponents([.day, .month, .year], from: d)
        let thisYear = CountCal.cal.component(.year, from: Date())
        let y = c.year == thisYear ? "" : String(format: " '%02d", (c.year ?? 0) % 100)
        return "\(c.day!) Th\(c.month!)\(y) · \(TimeText.weekdayShort(d, .current))"
    }

    private func apply(_ s: Holidays.Suggestion) {
        let c = CountCal.cal.dateComponents([.day, .month, .year], from: s.date)
        name = s.name; icon = s.icon; day = c.day!; month = c.month!; year = c.year!; rule = s.rule
    }

    private func clampDay() { day = min(day, CountCal.daysIn(month: month, year: year)) }

    private func load() {
        if let e = editing {
            name = e.name; icon = e.icon; day = e.day; month = e.month; year = e.year
            hasTime = e.hasTime; hour = e.hour; minute = e.minute; rule = e.repeatRule
            colorIndex = e.colorIndex; note = e.note
        } else {
            let c = CountCal.cal.dateComponents([.day, .month, .year], from: Date())
            day = c.day!; month = c.month!; year = c.year!
            if let n = DevEnv.vars["MOCHI_EVENT_NAME"] { name = n }
        }
        nameFocused = true
    }

    private func save() {
        var e = draft
        e.name = name.trimmingCharacters(in: .whitespaces)
        if editing == nil { store.add(e) } else { store.update(e) }
        UISound.play(.addConfirm)
        isPresented = false
    }
}

/// Wraps its children onto new lines, left to right.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(proposal.width ?? .infinity, subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let r = arrange(bounds.width, subviews)
        for (i, f) in r.frames.enumerated() {
            subviews[i].place(at: CGPoint(x: bounds.minX + f.minX, y: bounds.minY + f.minY), proposal: ProposedViewSize(f.size))
        }
    }

    private func arrange(_ width: CGFloat, _ subviews: Subviews) -> (frames: [CGRect], size: CGSize) {
        var frames: [CGRect] = []
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0, maxW: CGFloat = 0
        for s in subviews {
            let sz = s.sizeThatFits(.unspecified)
            if x > 0 && x + sz.width > width { x = 0; y += rowH + spacing; rowH = 0 }
            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: sz))
            x += sz.width + spacing; rowH = max(rowH, sz.height); maxW = max(maxW, x - spacing)
        }
        return (frames, CGSize(width: maxW, height: y + rowH))
    }
}
