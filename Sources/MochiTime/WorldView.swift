import SwiftUI

// MARK: - Nav

enum AppTab: String, CaseIterable {
    case world = "Giờ thế giới", countdown = "Đếm ngược", timer = "Hẹn giờ", alarm = "Báo thức"

    /// The raw value is the saved key; this is what the user reads.
    @MainActor var title: String {
        switch self {
        case .world: return tr("Giờ thế giới", "World Clock")
        case .countdown: return tr("Đếm ngược", "Countdown")
        case .timer: return tr("Hẹn giờ", "Timer")
        case .alarm: return tr("Báo thức", "Alarm")
        }
    }
}

struct NavButton: View {
    let title: String
    var active = false
    var barAfter = false
    let theme: TabTheme
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                if !barAfter { bar }
                Text(title).font(MochiFont.nunito(15, 800)).lineLimit(1).fixedSize()
                if barAfter { bar }
            }
            .foregroundStyle(theme.head)
            .padding(.horizontal, 10).padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 10).fill(active ? theme.accent.opacity(0.24) : .clear))
            .contentShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
    }
    private var bar: some View { RoundedRectangle(cornerRadius: 2).fill(theme.accent).frame(width: 3, height: 14) }
}

// MARK: - World tab

/// One card; it owns its own clock so the context menu on the outside is not rebuilt every second.
struct LiveCityCard: View {
    let city: SavedCity
    let selected: Bool
    let theme: TabTheme
    var body: some View {
        TimelineView(.everyMinute) { ctx in
            let tz = city.timeZone
            MochiCard(number: TimeText.hm(ctx.date, tz), color: city.card,
                      caption1: "\(TimeText.weekdayShort(ctx.date, tz)) | \(TimeText.utc(tz, ctx.date))",
                      caption2: "\(city.flag) \(PlaceText.city(city.name))", accessory: city.mochiAccessory, sleeping: city.sleeping,
                      selected: selected, theme: theme)
        }
    }
}

struct WorldView: View {
    @ObservedObject var store: WorldStore
    @Binding var showAdd: Bool
    let theme = TabTheme.world
    @Environment(\.requestDelete) private var requestDelete
    @State private var drag = ReorderDrag()

    var body: some View {
        GeometryReader { geo in
            let m = WorldLayout(size: geo.size)
            VStack(spacing: 0) {
                if store.cities.isEmpty {
                    EmptyWorld(theme: theme) { showAdd = true }
                } else {
                    cards
                    if let c = store.selected { CityDetail(city: c, store: store, theme: theme, layout: m) }
                    Spacer(minLength: 8)
                    WorldScene().frame(maxWidth: 630 * m.zoom).padding(.horizontal, 24).padding(.bottom, 24)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    private func cityMenuItems(_ c: SavedCity) -> [RightClickMenu.Item] {
        [.init(title: c.sleeping ? tr("Đánh thức Mochi", "Wake Mochi") : tr("Cho Mochi ngủ", "Put Mochi to sleep")) { var n = c; n.sleeping.toggle(); store.update(n) },
         .separator,
         .init(title: tr("Xóa {0}", "Delete {0}", PlaceText.city(c.name))) { requestDelete(store.deleteRequest(c)) }]
    }

    private var cards: some View {
        ScrollViewReader { proxy in
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 12) {
                ForEach(store.cities) { c in
                    LiveCityCard(city: c, selected: c.id == store.selected?.id, theme: theme)
                        .id(c.id)
                        .contentShape(Rectangle())
                        .onTapGesture { if store.selectedID != c.id { UISound.play(.selectCard) }; store.selectedID = c.id }
                        .cardAccessibility("\(PlaceText.city(c.name)), \(TimeText.hm(Date(), c.timeZone))", selected: c.id == store.selected?.id) { store.selectedID = c.id }
                        .overlay(RightClickMenu(items: cityMenuItems(c)))
                        .reorderable(id: c.id, ids: store.cities.map(\.id), drag: $drag, move: store.move,
                                     commit: store.commitOrder) { id in
                            withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(id) }
                        }
                }
            }
            .coordinateSpace(name: Reorder.space)
            .padding(.horizontal, 22).padding(.top, 22).padding(.bottom, 12)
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

/// Right-click / "Thành phố" menu: sleep toggle and delete only (color and accessory are random on add).
struct CityMenu: View {
    let city: SavedCity
    @ObservedObject var store: WorldStore
    @Environment(\.requestDelete) private var requestDelete
    var body: some View {
        Button(city.sleeping ? tr("Đánh thức Mochi", "Wake Mochi") : tr("Cho Mochi ngủ", "Put Mochi to sleep")) {
            UISound.play(.sleepToggle)
            var n = city; n.sleeping.toggle(); store.update(n)
        }
        Divider()
        Button(tr("Xóa {0}", "Delete {0}", PlaceText.city(city.name)), role: .destructive) { requestDelete(store.deleteRequest(city)) }
    }
}

/// How the city detail adapts to the room it gets.
///  - 100% (the design size) is the reference: `tight` = 0, `zoom` = 1.
///  - Toward the smallest window the block tightens (clock and date move up, the city picture grows and drops
///    beside the date lines), which also gives Mochi's scene more height.
///  - Past 100% everything on the page scales up together, at most 1.5×.
struct WorldLayout {
    /// Height WorldView gets in the 920×1000 window, and in the ~830×800 window the compact arrangement was set for.
    static let regularHeight: CGFloat = 898, compactHeight: CGFloat = 696
    let tight: CGFloat
    let zoom: CGFloat

    init(size: CGSize) {
        tight = min(1, max(0, (Self.regularHeight - size.height) / (Self.regularHeight - Self.compactHeight)))
        zoom = min(1.5, max(1, min(size.width / 920, size.height / Self.regularHeight)))
    }
}

struct CityDetail: View {
    let city: SavedCity
    @ObservedObject var store: WorldStore
    let theme: TabTheme
    var layout = WorldLayout(size: CGSize(width: 920, height: WorldLayout.regularHeight))

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Text("\(city.flag) \(PlaceText.city(city.name))").font(MochiFont.baloo(28 * layout.zoom)).foregroundStyle(theme.head)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Menu { CityMenu(city: city, store: store) } label: {
                    NavButtonLabel(title: tr("Thành phố", "City"), theme: theme)
                }
                .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
            }
            .padding(.bottom, 8)
            .overlay(alignment: .bottom) { Rectangle().fill(theme.text.opacity(0.28)).frame(height: 1.5) }
            ZStack(alignment: .topTrailing) {
            if let art = CityArt.document(for: city.name) {
                // City illustration from the design (CityCards): upper-right of the clock, "4–5 o'clock".
                SVGView(doc: art)
                    .aspectRatio(3, contentMode: .fit)
                    .frame(width: 350 * layout.zoom * (1 + 0.26 * layout.tight))
                    .padding(.top, 32 + 10 * layout.tight)
                    .padding(.trailing, -77 * layout.tight)
                    .accessibilityLabel(tr("Hình thành phố {0}", "Picture of {0}", PlaceText.city(city.name)))
            }
            TimelineView(.periodic(from: Date(timeIntervalSinceReferenceDate: Date().timeIntervalSinceReferenceDate.rounded(.down)), by: 1)) { ctx in
                let now = ctx.date, tz = city.timeZone
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(TimeText.hm(now, tz)).font(MochiFont.baloo(96 * layout.zoom)).foregroundStyle(theme.head)
                        Text(TimeText.seconds(now, tz)).font(MochiFont.baloo(40 * layout.zoom)).foregroundStyle(theme.accent)
                    }
                    .padding(.top, 8 - 27 * layout.tight)
                    Group {
                        Text(TimeText.longDate(now, tz)).font(MochiFont.nunito(15 * layout.zoom, 800)).padding(.top, 8 - 21 * layout.tight)
                        Text(TimeText.relation(tz, now)).font(MochiFont.nunito(15 * layout.zoom, 700))
                        Text(TimeText.mood(now, tz)).font(MochiFont.nunito(15 * layout.zoom, 700))
                    }
                    .foregroundStyle(theme.text).padding(.vertical, 4)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            }
        }
        .frame(maxWidth: (680 - 44) * layout.zoom)
        .padding(.horizontal, 22).padding(.top, 8)
        .frame(maxWidth: .infinity)
    }
}

struct NavButtonLabel: View {
    let title: String
    let theme: TabTheme
    var body: some View {
        HStack(spacing: 7) {
            Text(title).font(MochiFont.nunito(15, 800)).lineLimit(1).fixedSize()
            RoundedRectangle(cornerRadius: 2).fill(theme.accent).frame(width: 3, height: 14)
        }
        .foregroundStyle(theme.head)
        .padding(.horizontal, 10).padding(.vertical, 7)
    }
}

struct EmptyWorld: View {
    let theme: TabTheme
    let add: () -> Void
    var body: some View {
        VStack(spacing: 6) {
            Spacer()
            WorldScene().frame(maxWidth: 420)
            Text(tr("Chưa có thành phố nào", "No cities yet")).font(MochiFont.baloo(26)).foregroundStyle(theme.text)
            Text(tr("Thêm thành phố để xem giờ ở nơi khác", "Add a city to see the time elsewhere")).font(MochiFont.nunito(15, 700)).foregroundStyle(theme.text.opacity(0.8))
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

/// Mochi with the globe, Pip and the suitcase (design: SceneWorld, 460×250).
struct WorldScene: View {
    private static let doc = Art.sceneWorld(dot: "#4B3A8F")
    var body: some View {
        Group { if let d = Self.doc { SVGView(doc: d) } else { Color.clear } }
            .aspectRatio(460.0 / 250.0, contentMode: .fit)
            .accessibilityLabel(tr("Mochi cầm quả địa cầu bên Pip và chiếc vali", "Mochi holding a globe next to Pip and a suitcase"))
    }
}

// MARK: - Add city dialog (design: AddCity)

struct AddCityDialog: View {
    @ObservedObject var store: WorldStore
    @Binding var isPresented: Bool
    @State private var query = ""
    @State private var picked: CityInfo?
    @State private var colorIndex = Int.random(in: 0..<CardColor.all.count)
    @FocusState private var focused: Bool

    private let panel = Color(hex: "#4A2DB8")!, ink = Color(hex: "#E1D6FF")!
    private static let skyline = Art.skyline()
    private let popular = ["Seoul", "Singapore", "Dubai", "Berlin", "Los Angeles"]

    private var results: [CityInfo] {
        let q = CityInfo.fold(query)
        return CityInfo.catalog.filter { q.isEmpty || $0.searchKey.contains(q) }
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color(red: 40/255, green: 20/255, blue: 100/255).opacity(0.55)
                .onTapGesture { UISound.play(.dialogCancel); isPresented = false }
            VStack(alignment: .leading, spacing: 0) {
                Text(tr("🌍 Thêm thành phố", "🌍 Add a city")).font(MochiFont.baloo(28)).foregroundStyle(.white)
                label(tr("Tìm thành phố", "Search cities"))
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass").font(.system(size: 15, weight: .bold)).foregroundStyle(ink)
                    TextField("", text: $query).textFieldStyle(.plain).focused($focused)
                        .font(MochiFont.nunito(17, 800)).foregroundStyle(.white)
                        .onSubmit {
                            // Return adds the picked city, or the only match.
                            let c = picked ?? (results.count == 1 ? results[0] : nil)
                            if let c, !store.contains(c) { UISound.play(.addConfirm); store.add(c, colorIndex: colorIndex); isPresented = false }
                        }
                }
                .padding(.horizontal, 14).frame(height: 44)
                .background(RoundedRectangle(cornerRadius: 14).fill(ink.opacity(0.14)))
                label(tr("Kết quả", "Results"))
                ScrollView {
                    TimelineView(.everyMinute) { ctx in
                        VStack(spacing: 4) {
                            if results.isEmpty {
                                Text(tr("Không tìm thấy thành phố", "No city found")).font(MochiFont.nunito(14, 700)).foregroundStyle(ink.opacity(0.9)).padding(.top, 20)
                            }
                            ForEach(results) { row($0, now: ctx.date) }
                        }
                    }
                }
                .frame(height: 5 * 54)
                label(tr("Thành phố phổ biến", "Popular cities"))
                HStack(spacing: 6) {
                    ForEach(popular, id: \.self) { n in
                        if let c = CityInfo.catalog.first(where: { $0.name == n }) {
                            let has = store.contains(c)
                            Button { picked = c; query = PlaceText.city(c.name) } label: {
                                Text("\(c.flag) \(PlaceText.city(c.name))").font(MochiFont.nunito(14, 800)).foregroundStyle(ink)
                                    .padding(.horizontal, 10).frame(height: 32)
                                    .background(RoundedRectangle(cornerRadius: 10).fill(ink.opacity(0.14)))
                                    .opacity(has ? 0.4 : 1)
                            }.buttonStyle(.plain).disabled(has)
                        }
                    }
                }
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
                Group {
                    if let name = picked?.name, let d = CityArt.document(for: name) { SVGView(doc: d) }
                    else if let d = Self.skyline { SVGView(doc: d) }
                    else { Color.clear }
                }
                .aspectRatio(3, contentMode: .fit).padding(.top, 14)
                .accessibilityLabel(picked.map { tr("Hình thành phố {0}", "Picture of {0}", PlaceText.city($0.name)) } ?? tr("Hình thành phố", "City picture"))
                HStack(spacing: 10) {
                    Spacer()
                    pill(tr("Hủy", "Cancel"), filled: false) { UISound.play(.dialogCancel); isPresented = false }
                    pill(picked.map { tr("Thêm {0}", "Add {0}", PlaceText.city($0.name)) } ?? tr("Thêm", "Add"), filled: true,
                         enabled: picked.map { !store.contains($0) } ?? false) {
                        if let p = picked { UISound.play(.addConfirm); store.add(p, colorIndex: colorIndex); isPresented = false }
                    }
                }
                .padding(.top, 20)
            }
            .padding(.horizontal, 26).padding(.top, 22).padding(.bottom, 20)
            .frame(width: 580)
            .background(RoundedRectangle(cornerRadius: 26).fill(panel))
            .padding(.top, 30)
        }
        .onAppear {
            focused = true
            #if DEBUG
            if let n = DevEnv.vars["MOCHI_SHOW_ADD"], let c = CityInfo.catalog.first(where: { $0.name == n }), !store.contains(c) { picked = c }
            #endif
        }
        .onChange(of: query) { _, _ in
            if let p = picked, !results.contains(p) { picked = nil }
        }
        .onExitCommand { UISound.play(.dialogCancel); isPresented = false }
    }

    private func label(_ t: String) -> some View {
        Text(t.uppercased()).font(MochiFont.nunito(12, 800)).tracking(0.7).foregroundStyle(ink.opacity(0.8))
            .padding(.top, 14).padding(.bottom, 6)
    }

    private func row(_ c: CityInfo, now: Date) -> some View {
        let has = store.contains(c), sel = picked == c
        let tz = TimeZone(identifier: c.tzID) ?? .current
        return HStack(spacing: 12) {
            HStack(spacing: 12) {
                Text(c.flag).font(.system(size: 26)).frame(width: 34)
                VStack(alignment: .leading, spacing: 0) {
                    Text(PlaceText.city(c.name)).font(MochiFont.nunito(16, 800)).foregroundStyle(.white)
                    Text("\(PlaceText.country(c.country)) · \(TimeText.utc(tz, now)) · \(TimeText.weekdayShort(now, tz))")
                        .font(MochiFont.nunito(13, 700)).foregroundStyle(ink.opacity(0.8))
                }
                Spacer()
                Text(TimeText.hm(now, tz)).font(MochiFont.nunito(24, 800)).foregroundStyle(.white)
            }
            .contentShape(Rectangle())
            .onTapGesture { if !has { UISound.play(.selectCard); picked = c } }
            // The pill adds this city straight away, with the color chosen below.
            Button {
                guard !has else { return }
                UISound.play(.addConfirm)
                store.add(c, colorIndex: colorIndex)
                isPresented = false
            } label: {
                Text(has ? tr("Đã thêm ✓", "Added ✓") : tr("Thêm", "Add")).font(MochiFont.nunito(13, 800))
                    .foregroundStyle(has ? ink.opacity(0.85) : (sel ? panel : ink))
                    .padding(.horizontal, 14).padding(.vertical, 6)
                    .background(Capsule().fill(has ? .clear : (sel ? ink : ink.opacity(0.18))))
            }
            .buttonStyle(.plain).disabled(has)
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 14).fill(sel ? ink.opacity(0.22) : .clear))
        .opacity(has ? 0.6 : 1)
    }

    private func pill(_ t: String, filled: Bool, enabled: Bool = true, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            Text(t).font(MochiFont.nunito(15, 800))
                .foregroundStyle(filled ? panel : ink)
                .padding(.horizontal, filled ? 26 : 22).padding(.vertical, 10)
                .background(Capsule().fill(filled ? ink : ink.opacity(0.16)))
                .opacity(enabled ? 1 : 0.5)
        }
        .buttonStyle(.plain).disabled(!enabled)
    }
}
