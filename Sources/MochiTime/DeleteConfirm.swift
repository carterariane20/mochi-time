import SwiftUI
import AppKit

enum DeleteChoice { case delete, keep }

/// One question "delete this card?", built by the tab's store and shown by `RootView`.
struct PendingDelete: Identifiable {
    let id = UUID()
    let tab: AppTab
    let title: String
    let item: String
    let message: String
    let confirm: @MainActor () -> Void
}

private struct RequestDeleteKey: EnvironmentKey {
    static let defaultValue: (PendingDelete) -> Void = { _ in }
}

extension EnvironmentValues {
    /// Tabs ask `RootView` to show the delete question (card menu, detail menu, Delete key).
    var requestDelete: (PendingDelete) -> Void {
        get { self[RequestDeleteKey.self] }
        set { self[RequestDeleteKey.self] = newValue }
    }
}

/// After deleting the selected card the next one is selected, or the one before it at the end of the row.
private func neighbor<ID: Equatable>(of id: ID, in ids: [ID]) -> ID? {
    guard let i = ids.firstIndex(of: id) else { return nil }
    if i + 1 < ids.count { return ids[i + 1] }
    return i > 0 ? ids[i - 1] : nil
}

@MainActor extension WorldStore {
    func deleteRequest(_ c: SavedCity) -> PendingDelete {
        PendingDelete(tab: .world, title: tr("Xóa thành phố này?", "Delete this city?"), item: "\(c.flag) \(PlaceText.city(c.name))",
                      message: tr("Thành phố sẽ biến mất khỏi danh sách.", "The city will disappear from the list.")) { [self] in
            let wasSelected = selected?.id == c.id
            let next = neighbor(of: c.id, in: cities.map(\.id))
            remove(c.id)
            if wasSelected { selectedID = next }
        }
    }
}

@MainActor extension CountdownStore {
    func deleteRequest(_ e: CountEvent) -> PendingDelete {
        PendingDelete(tab: .countdown, title: tr("Xóa sự kiện này?", "Delete this event?"), item: "\(e.icon) \(e.name)",
                      message: tr("Sự kiện sẽ biến mất khỏi danh sách đếm ngược.", "The event will disappear from the countdown list.")) { [self] in
            let wasSelected = selected?.id == e.id
            let next = neighbor(of: e.id, in: sorted().map(\.id))
            remove(e.id)
            if wasSelected { selectedID = next }
        }
    }
}

@MainActor extension TimerStore {
    func deleteRequest(_ t: TimerItem) -> PendingDelete {
        let running = items.first(where: { $0.id == t.id })?.state == .running
        return PendingDelete(tab: .timer, title: tr("Xóa hẹn giờ này?", "Delete this timer?"), item: t.title,
                             message: running ? tr("Hẹn giờ này đang chạy và sẽ dừng.", "This timer is running and will stop.") : tr("Hẹn giờ sẽ biến mất khỏi danh sách.", "The timer will disappear from the list.")) { [self] in
            let wasSelected = selected?.id == t.id
            let next = neighbor(of: t.id, in: items.map(\.id))
            delete(t.id)
            if wasSelected { selectedID = next }
        }
    }
}

@MainActor extension AlarmStore {
    func deleteRequest(_ a: AlarmItem) -> PendingDelete {
        PendingDelete(tab: .alarm, title: tr("Xóa báo thức này?", "Delete this alarm?"), item: "\(a.title) · \(a.timeText)",
                      message: tr("Báo thức sẽ không reo nữa.", "The alarm will no longer ring.")) { [self] in
            let wasSelected = selected?.id == a.id
            let next = neighbor(of: a.id, in: sorted.map(\.id))
            delete(a.id)
            if wasSelected { selectedID = next }
        }
    }
}

/// The question itself: same look as `QuitConfirmView`, in the colours of the tab it was opened from.
/// `selection` is the button Enter will press; the ring and fill slide to the other button when it changes.
struct DeleteConfirmCard: View {
    let theme: TabTheme
    let pose: String
    let title: String
    let item: String
    let message: String
    var selection: DeleteChoice = .delete
    var primaryLabel = tr("Xóa", "Delete")
    var secondaryLabel = tr("Không xóa", "Keep")
    var escHint = tr("không xóa", "keep")
    var confirm: () -> Void = {}
    var cancel: () -> Void = {}
    @Namespace private var ns
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// White on the accent, or dark ink when the accent is light (mint, orange).
    private var onAccent: Color {
        let ink = Color(hex: "#1B1B1B")!
        return theme.accent.contrast(with: .white) >= theme.accent.contrast(with: ink) ? .white : ink
    }

    private var move: Animation { reduceMotion ? .easeOut(duration: 0.12) : .spring(duration: 0.28, bounce: 0.15) }

    var body: some View {
        VStack(spacing: 6) {
            MochiLogo(pose: pose, size: 64)
            Text(title).font(MochiFont.baloo(26)).foregroundStyle(theme.head).padding(.top, 8)
                .multilineTextAlignment(.center)
            if !item.isEmpty {
                Text(item).font(MochiFont.nunito(16, 800)).foregroundStyle(theme.text)
                    .multilineTextAlignment(.center).lineLimit(2)
            }
            Text(message).font(MochiFont.nunito(14, 700)).foregroundStyle(theme.text.opacity(0.85))
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 16) {
                choiceButton(primaryLabel, .delete, action: confirm)
                choiceButton(secondaryLabel, .keep, action: cancel)
            }
            .padding(.top, 20)
            KeyHints(theme: theme, escHint: escHint).padding(.top, 14)
        }
        .padding(.horizontal, 32).padding(.vertical, 26)
        .frame(width: 384)   // a little wider than the quit card: "esc  không xóa" must fit on one line
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous).fill(theme.bg)
                .shadow(color: .black.opacity(0.28), radius: 22, y: 8)
        )
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(theme.text.opacity(0.22), lineWidth: 1.5))
        .animation(move, value: selection)
    }

    @ViewBuilder private func choiceButton(_ label: String, _ choice: DeleteChoice, action: @escaping () -> Void) -> some View {
        let on = selection == choice
        Button(action: action) {
            HStack(spacing: 8) {
                Text(label).font(MochiFont.nunito(15, 800))
                if on { Text("↵").font(MochiFont.nunito(14, 800)).opacity(0.85).transition(.opacity) }
            }
            .foregroundStyle(on ? onAccent : theme.head)
            .padding(.horizontal, 24).padding(.vertical, 10)
            .background {
                ZStack {
                    Capsule().fill(theme.accent.opacity(0.14))
                    if on { Capsule().fill(theme.accent).matchedGeometryEffect(id: "fill", in: ns) }
                }
            }
            .overlay {
                if on {
                    Capsule().stroke(theme.accent.opacity(0.35), lineWidth: 3).padding(-6)
                        .matchedGeometryEffect(id: "ring", in: ns)
                }
            }
        }
        .buttonStyle(PressScaleStyle(enabled: !reduceMotion))
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// "← →  chọn · ↵  xác nhận · esc  …" under the quit and delete questions, with the keys drawn as small caps.
struct KeyHints: View {
    let theme: TabTheme
    let escHint: String

    var body: some View {
        HStack(spacing: 10) {
            hint(["←", "→"], tr("chọn", "select"))
            dot
            hint(["↵"], tr("xác nhận", "confirm"))
            dot
            hint(["esc"], escHint)
        }
    }
    private var dot: some View { Text("·").font(MochiFont.nunito(12, 800)).foregroundStyle(theme.text.opacity(0.5)) }
    private func hint(_ keys: [String], _ label: String) -> some View {
        HStack(spacing: 4) {
            ForEach(keys, id: \.self) { k in
                Text(k).font(MochiFont.nunito(11, 800)).foregroundStyle(theme.head).lineLimit(1).fixedSize()
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(theme.text.opacity(0.12)))
            }
            Text(label).font(MochiFont.nunito(12, 700)).foregroundStyle(theme.text.opacity(0.85)).lineLimit(1).fixedSize()
        }
    }
}

/// A pressed button shrinks a little and springs back.
private struct PressScaleStyle: ButtonStyle {
    let enabled: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(enabled && configuration.isPressed ? 0.95 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

/// The question over the window: dimmed backdrop, the card, and the keys (read through a local monitor,
/// like the quit dialog: no SwiftUI focus needed).
struct DeleteConfirmOverlay: View {
    let pending: PendingDelete
    let dismiss: () -> Void

    var body: some View {
        ConfirmOverlay(theme: pending.tab.theme, pose: pending.tab.logoPose, title: pending.title,
                       item: pending.item, message: pending.message, confirm: pending.confirm, dismiss: dismiss)
    }
}

/// The overlay behind every question of this look. "Xóa" / "Không xóa" by default; other questions pass their own words.
struct ConfirmOverlay: View {
    let theme: TabTheme
    let pose: String
    let title: String
    var item = ""
    let message: String
    var primaryLabel = tr("Xóa", "Delete")
    var secondaryLabel = tr("Không xóa", "Keep")
    var escHint = tr("không xóa", "keep")
    var confirmSound = true     // the caller plays its own sound when confirming
    let confirm: @MainActor () -> Void
    let dismiss: () -> Void
    @State private var choice: DeleteChoice = .delete     // "Xóa" is selected when the question opens
    @State private var shown = false
    @State private var finished = false
    @State private var monitor: Any?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Color.black.opacity(shown ? 0.4 : 0).ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { finish(false) }
            DeleteConfirmCard(theme: theme, pose: pose, title: title,
                              item: item, message: message, selection: choice,
                              primaryLabel: primaryLabel, secondaryLabel: secondaryLabel, escHint: escHint,
                              confirm: { finish(true) }, cancel: { finish(false) })
                .scaleEffect(shown || reduceMotion ? 1 : 0.92)
                .opacity(shown ? 1 : 0)
        }
        .accessibilityAddTraits(.isModal)
        .onAppear {
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in MainActor.assumeIsolated { handle(e) } }
            withAnimation(reduceMotion ? .easeOut(duration: 0.12) : .spring(duration: 0.3, bounce: 0.2)) { shown = true }
            UISound.play(.deletePopup)
        }
        .onDisappear { removeMonitor() }
    }

    private func removeMonitor() {
        if let m = monitor { NSEvent.removeMonitor(m); monitor = nil }
    }

    private func select(_ c: DeleteChoice) {
        guard !finished, choice != c else { return }
        choice = c
        UISound.play(.arrowStep)
    }

    private func finish(_ delete: Bool) {
        guard !finished else { return }
        finished = true
        removeMonitor()
        if delete ? confirmSound : true { UISound.play(delete ? .deleteConfirm : .deleteCancel) }
        if delete { confirm() }
        withAnimation(.easeIn(duration: 0.12)) { shown = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { dismiss() }
    }

    /// ←/→/Tab choose, Return/Enter confirm, Esc keeps; Y/X pick "Xóa", N/K pick "Không xóa". Held keys do nothing twice.
    @MainActor private func handle(_ e: NSEvent) -> NSEvent? {
        guard e.modifierFlags.intersection([.command, .control, .option]).isEmpty else { return e }
        let letter = e.charactersIgnoringModifiers?.lowercased()
        let act: () -> Void
        switch (e.keyCode, letter) {
        case (123, _): act = { select(.delete) }
        case (124, _): act = { select(.keep) }
        case (48, _): act = { select(choice == .delete ? .keep : .delete) }
        case (36, _), (76, _): act = { finish(choice == .delete) }
        case (53, _): act = { finish(false) }
        case (_, "y"), (_, "x"): act = { select(.delete) }
        case (_, "n"), (_, "k"): act = { select(.keep) }
        default: return e
        }
        if !e.isARepeat { act() }
        return nil
    }
}
