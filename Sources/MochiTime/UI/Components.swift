import SwiftUI

/// App logo: a pose cropped to a rounded square (design: viewBox 30 14 220 226, 44pt, radius 12).
struct MochiLogo: View {
    var pose: String = "flight"
    var size: CGFloat = 44
    var body: some View {
        Group {
            if let doc = MochiArt.pose(pose) {
                SVGView(doc: doc, viewBox: CGRect(x: 30, y: 14, width: 220, height: 226))
            } else { Color.clear }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 12 / 44, style: .continuous))
        .accessibilityLabel("Logo Mochi Time")
    }
}

extension View {
    /// Makes a tappable card reachable by VoiceOver and the keyboard: one button element with a spoken label.
    func cardAccessibility(_ label: String, selected: Bool, action: @escaping () -> Void) -> some View {
        self.accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction(.default, action)
    }
}

/// Mochi's face on a card, drawn once per look and reused: timelines redraw cards several times a second.
struct MochiFace: View {
    let accessory: MochiAccessory
    let sleeping: Bool

    private static var cache: [String: Image] = [:]

    var body: some View {
        if let img = Self.image(accessory, sleeping) {
            img.interpolation(.high).frame(width: 118, height: 88)
        } else {
            SVGView(doc: MochiArt.cardDocument(accessory: accessory, sleeping: sleeping), alignment: .bottom)
        }
    }

    @MainActor private static func image(_ accessory: MochiAccessory, _ sleeping: Bool) -> Image? {
        let key = "\(accessory.rawValue)-\(sleeping)"
        if let hit = cache[key] { return hit }
        let face = SVGView(doc: MochiArt.cardDocument(accessory: accessory, sleeping: sleeping), alignment: .bottom)
            .frame(width: 118, height: 88)
        let r = ImageRenderer(content: face)
        r.scale = 2
        guard let ns = r.nsImage else { return nil }
        let img = Image(nsImage: ns)
        cache[key] = img
        return img
    }
}

/// The 118×190 card used by all four tabs.
struct MochiCard: View {
    var number: String
    var numberSize: CGFloat = 34
    var color: CardColor
    var caption1: String
    var caption2: String
    var accessory: MochiAccessory = .none
    var sleeping = false
    var selected = false
    var dimmed = false
    var theme: TabTheme

    var body: some View {
        VStack(spacing: 14) {
            ZStack(alignment: .top) {
                RoundedRectangle(cornerRadius: 16, style: .continuous).fill(color.bg)
                MochiFace(accessory: accessory, sleeping: sleeping)
                    .frame(width: 118, height: 88)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                Text(number)
                    .font(MochiFont.baloo(numberSize, 800))
                    .foregroundStyle(color.fg)
                    .lineLimit(1)
                    .padding(.top, numberSize >= 40 ? 12 : numberSize >= 30 ? 16 : 20)
            }
            .frame(width: 118, height: 152)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(theme.bg, lineWidth: selected ? 8 : 0).padding(-4)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(theme.accent.readable(on: theme.bg, fallback: theme.head), lineWidth: selected ? 4 : 0).padding(-6)
            )
            .offset(y: selected ? -3 : 0)

            VStack(spacing: 2) {
                Text(caption1).font(MochiFont.nunito(12, 700)).foregroundStyle(theme.text)
                Text(caption2).font(MochiFont.nunito(13.5, 800)).foregroundStyle(theme.head)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(width: 118)
        }
        .frame(width: 118, height: 190, alignment: .top)
        .opacity(dimmed ? 0.5 : 1)
    }
}

/// The "Add new" pill under an empty tab's picture.
struct AddNewButton: View {
    let theme: TabTheme
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(tr("Thêm mới", "Add new")).font(MochiFont.nunito(16, 800)).foregroundStyle(theme.bg)
                .padding(.horizontal, 26).padding(.vertical, 12)
                .background(Capsule().fill(theme.text))
        }
        .buttonStyle(.plain)
    }
}

/// The "Edit" button at the top right of a detail: opens Edit / Delete.
struct EditMenu: View {
    let name: String
    let theme: TabTheme
    let edit: () -> Void
    let delete: () -> Void
    var body: some View {
        Menu {
            Button(tr("Sửa", "Edit"), action: edit)
            Divider()
            Button(tr("Xóa {0}", "Delete {0}", name), role: .destructive, action: delete)
        } label: { NavButtonLabel(title: tr("Sửa", "Edit"), theme: theme) }
            .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
    }
}

// MARK: - Drag to reorder

extension Array where Element: Identifiable {
    /// Moves the element `id` to where `target` is now (the others shift over by one).
    mutating func moveElement(_ id: Element.ID, to target: Element.ID) {
        guard let from = firstIndex(where: { $0.id == id }), let to = firstIndex(where: { $0.id == target }), from != to else { return }
        insert(remove(at: from), at: to)
    }
}

/// State of the card being dragged in one row of cards.
struct ReorderDrag {
    var id: UUID?
    var start = 0                 // its index when the drag began
    var target = 0                // the slot it would take if let go now
    var translation: CGFloat = 0  // pointer travel since the drag began, in the row's coordinate space
    var lifted = false            // raised and shadowed; false while it settles into its slot
}

enum Reorder {
    static let space = "cardRow"
    static let step: CGFloat = 118 + 12   // card width + gap of the row
}

/// While the card is held, the order does not change: the held card is only offset by the pointer (so it never jumps)
/// and the cards between it and its target slot are offset by one step. On release it glides into the target slot,
/// and only then is the order really changed, with the offsets dropped in the same frame so nothing moves.
private struct ReorderModifier: ViewModifier {
    let id: UUID
    let ids: [UUID]
    @Binding var drag: ReorderDrag
    let move: (UUID, UUID) -> Void
    let commit: () -> Void
    let reveal: (UUID) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var spring: Animation { reduceMotion ? .easeOut(duration: 0.12) : .spring(duration: 0.25, bounce: 0.1) }
    /// The other cards sliding aside: slower and without bounce, so each hand-over is easy to follow.
    private var shift: Animation { reduceMotion ? .easeOut(duration: 0.15) : .spring(duration: 0.45, bounce: 0) }

    func body(content: Content) -> some View {
        let mine = drag.id == id
        let lift = mine && drag.lifted && !reduceMotion
        let index = ids.firstIndex(of: id) ?? 0
        let aside: CGFloat = {
            guard drag.id != nil, !mine else { return 0 }
            if drag.start < drag.target, index > drag.start, index <= drag.target { return -Reorder.step }
            if drag.target < drag.start, index >= drag.target, index < drag.start { return Reorder.step }
            return 0
        }()
        content
            .offset(x: mine ? drag.translation : aside)
            .transaction { if mine && drag.lifted { $0.animation = nil } }   // held card follows the pointer exactly
            .scaleEffect(lift ? 1.05 : 1)
            .shadow(color: .black.opacity(lift ? 0.28 : 0), radius: lift ? 10 : 0, y: lift ? 6 : 0)
            .zIndex(mine ? 1 : 0)
            .animation(spring, value: lift)
            .simultaneousGesture(
                DragGesture(minimumDistance: 6, coordinateSpace: .named(Reorder.space))
                    .onChanged { v in
                        if drag.id != id {
                            guard drag.id == nil, let at = ids.firstIndex(of: id) else { return }   // one card at a time
                            drag = ReorderDrag(id: id, start: at, target: at, translation: 0, lifted: true)
                        }
                        guard drag.lifted else { return }
                        drag.translation = v.translation.width
                        let want = max(0, min(ids.count - 1, drag.start + Int((v.translation.width / Reorder.step).rounded())))
                        guard want != drag.target else { return }
                        let beyond = want > drag.target ? want + 1 : want - 1
                        withAnimation(shift) { drag.target = want }
                        if ids.indices.contains(beyond) { reveal(ids[beyond]) }   // keep the neighbour in view near the edge
                    }
                    .onEnded { _ in
                        guard drag.id == id, drag.lifted else { return }
                        // Glide into the target slot, then really move the card.
                        withAnimation(spring) {
                            drag.translation = CGFloat(drag.target - drag.start) * Reorder.step
                            drag.lifted = false
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
                            guard drag.id == id, !drag.lifted else { return }
                            let moved = drag.target != drag.start && ids.indices.contains(drag.target)
                            var plain = Transaction(); plain.disablesAnimations = true
                            withTransaction(plain) {
                                if moved { move(id, ids[drag.target]) }
                                drag = ReorderDrag()
                            }
                            if moved { commit(); UISound.play(.selectCard) }
                        }
                    }
            )
    }
}

extension View {
    /// A card that can be dragged along its row to take another card's place. It follows the pointer, the other cards
    /// slide aside, and on release it glides into its slot. `move` changes the order in memory while dragging;
    /// `commit` saves it once on release. The row must set `.coordinateSpace(name: Reorder.space)` and use a fixed `Reorder.step`.
    func reorderable(id: UUID, ids: [UUID], drag: Binding<ReorderDrag>, move: @escaping (UUID, UUID) -> Void,
                     commit: @escaping () -> Void, reveal: @escaping (UUID) -> Void) -> some View {
        modifier(ReorderModifier(id: id, ids: ids, drag: drag, move: move, commit: commit, reveal: reveal))
    }
}

/// A − / + button that keeps going while it is held: one step on press, then (after a short wait) steps that speed up.
/// `step` returns false when it cannot go any further (the end of a range that does not wrap): the repeat stops there,
/// and a step that changes nothing makes no sound. Each step that does change something clicks (`UISound.stepper`).
private struct HoldRepeat: ViewModifier {
    let step: () -> Bool
    @State private var task: Task<Void, Never>?
    @State private var down = false

    func body(content: Content) -> some View {
        content
            .opacity(down ? 0.6 : 1)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { _ in if !down { down = true; start() } }
                .onEnded { _ in down = false; stop() })
            .onDisappear { stop() }
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { _ = fire() }
    }

    @MainActor private func fire() -> Bool {
        let moved = step()
        if moved { UISound.play(.stepper) }
        return moved
    }

    private func start() {
        stop()
        task = Task { @MainActor in
            guard fire() else { return }
            try? await Task.sleep(nanoseconds: 400_000_000)   // a click is a single step; holding starts after this
            var n = 0
            while !Task.isCancelled {
                guard fire() else { return }
                n += 1
                // 8 per second, then 12, then 16 (never faster than the click sound's 50 ms limit)
                try? await Task.sleep(nanoseconds: (n < 8 ? 125 : n < 20 ? 85 : 62) * 1_000_000)
            }
        }
    }

    private func stop() { task?.cancel(); task = nil }
}

extension View {
    func holdRepeat(_ step: @escaping () -> Bool) -> some View { modifier(HoldRepeat(step: step)) }
}
