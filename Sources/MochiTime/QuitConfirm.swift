import SwiftUI
import AppKit

enum QuitChoice { case quit, stay }

/// Which button Enter will press.
@MainActor
final class QuitChoiceModel: ObservableObject {
    @Published var choice: QuitChoice = .quit   // "Thoát" is selected when the question opens
}

/// Quit confirmation shown while alarms are on: same look as the menu-bar panel (world theme, pill buttons).
/// `selection` marks the button Enter will press (solid, ring, ↵). nil keeps the first design (no selection).
struct QuitConfirmView: View {
    let count: Int
    var selection: QuitChoice? = nil
    var confirm: () -> Void = {}
    var cancel: () -> Void = {}
    private let theme = TabTheme.world

    var body: some View {
        VStack(spacing: 6) {
            MochiLogo(pose: "sleep", size: 64)
            Text(tr("Còn {0} báo thức đang bật", count == 1 ? "1 alarm is on" : "{0} alarms are on", count))
                .font(MochiFont.baloo(26)).foregroundStyle(theme.head).padding(.top, 8)
                .multilineTextAlignment(.center)
            Text(tr("Thoát Mochi Time thì các báo thức sẽ không reo. Thoát luôn?", "If you quit Mochi Time, alarms will not ring. Quit anyway?"))
                .font(MochiFont.nunito(14, 700)).foregroundStyle(theme.text)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: selection == nil ? 10 : 16) {
                choiceButton(tr("Thoát", "Quit"), choice: .quit, isSelected: selection == .quit, primary: selection == nil ? false : nil, action: confirm)
                choiceButton(tr("Không thoát", "Stay"), choice: .stay, isSelected: selection == .stay, primary: selection == nil ? true : nil, action: cancel)
            }
            .padding(.top, selection == nil ? 14 : 20)
            if selection != nil { hints.padding(.top, 14) }
        }
        .padding(.horizontal, 32).padding(.vertical, 26)
        .frame(width: 360)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous).fill(theme.bg)
                .shadow(color: .black.opacity(0.28), radius: 22, y: 8)   // shadow on the card only, not on its contents
        )
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(theme.text.opacity(0.22), lineWidth: 1.5))
    }

    /// Selected: solid accent, white text, a focus ring and the ↵ key glyph. Not selected: faint tint, no ring.
    /// `primary` is only used by the old look (selection == nil).
    @ViewBuilder private func choiceButton(_ title: String, choice: QuitChoice, isSelected: Bool, primary: Bool?, action: @escaping () -> Void) -> some View {
        let old = selection == nil
        let filled = old ? (primary ?? false) : isSelected
        Button(action: action) {
            HStack(spacing: 8) {
                Text(title).font(MochiFont.nunito(15, 800))
                if !old && isSelected {
                    Text("↵").font(MochiFont.nunito(14, 800)).opacity(0.85)
                }
            }
            .foregroundStyle(filled ? Color.white : theme.head)
            .padding(.horizontal, 24).padding(.vertical, 10)
            .background(Capsule().fill(filled ? theme.accent : theme.accent.opacity(old ? 0.18 : 0.14)))
            .overlay {
                if !old && isSelected {
                    Capsule().stroke(theme.accent.opacity(0.35), lineWidth: 3).padding(-6)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(!old && isSelected ? .isSelected : [])
    }

    /// "← →  chọn · ↵  xác nhận · esc  ở lại", with the keys drawn as small caps.
    private var hints: some View {
        HStack(spacing: 10) {
            hint(["←", "→"], tr("chọn", "select"))
            dot
            hint(["↵"], tr("xác nhận", "confirm"))
            dot
            hint(["esc"], tr("ở lại", "stay"))
        }
    }
    private var dot: some View { Text("·").font(MochiFont.nunito(12, 800)).foregroundStyle(theme.text.opacity(0.5)) }
    private func hint(_ keys: [String], _ label: String) -> some View {
        HStack(spacing: 4) {
            ForEach(keys, id: \.self) { k in
                Text(k).font(MochiFont.nunito(11, 800)).foregroundStyle(theme.head)
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(theme.text.opacity(0.12)))
            }
            Text(label).font(MochiFont.nunito(12, 700)).foregroundStyle(theme.text.opacity(0.85)).lineLimit(1).fixedSize()
        }
    }
}

/// The panel's content: follows the model so arrow keys and hover redraw the selection.
private struct QuitConfirmLive: View {
    let count: Int
    @ObservedObject var model: QuitChoiceModel
    let confirm: () -> Void
    let cancel: () -> Void
    @MainActor var body: some View {
        QuitConfirmView(count: count, selection: model.choice, confirm: confirm, cancel: cancel)
            .padding(40)   // room for the shadow
    }
}

/// Borderless panels refuse key status by default; the dialog needs it for Return and Esc.
private final class QuitKeyPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

/// Shows `QuitConfirmView` in its own floating panel and reports the choice once.
@MainActor
enum QuitConfirmPanel {
    private static var panel: NSPanel?
    static var isShowing: Bool { panel != nil }

    /// `completion(true)` = quit, `completion(false)` = stay. Does nothing if the panel is already up.
    static func present(count: Int, completion: @escaping (Bool) -> Void) {
        guard panel == nil else { return }
        let p = QuitKeyPanel(contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: false)
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false                 // the card draws its own shadow
        p.level = .modalPanel
        p.isMovableByWindowBackground = true
        p.isReleasedWhenClosed = false
        p.hidesOnDeactivate = false        // NSPanel hides when the app is not active; the question must stay up
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        let model = QuitChoiceModel()
        var monitor: Any?
        var finished = false
        func finish(_ quit: Bool) {
            guard !finished else { return }
            finished = true
            if let m = monitor { NSEvent.removeMonitor(m) }
            UISound.play(quit ? .deleteConfirm : .dialogCancel)
            p.orderOut(nil)
            panel = nil
            completion(quit)
        }
        // Keys are read here, not through SwiftUI focus: a borderless panel has no reliable key view.
        @MainActor func handle(_ e: NSEvent) -> NSEvent? {
            guard e.window === p else { return e }
            func select(_ c: QuitChoice) { if model.choice != c { model.choice = c; UISound.play(.arrowStep) } }
            switch e.keyCode {
            case 123: select(.quit)                                     // ←
            case 124: select(.stay)                                     // →
            case 48: select(model.choice == .quit ? .stay : .quit)      // Tab
            case 36, 76: finish(model.choice == .quit)                  // Return, keypad Enter
            case 53: finish(false)                                      // Esc stays
            default: return e
            }
            return nil
        }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in MainActor.assumeIsolated { handle(e) } }
        let view = QuitConfirmLive(count: count, model: model, confirm: { finish(true) }, cancel: { finish(false) })
        let host = NSHostingView(rootView: view)
        p.contentView = host
        let size = host.fittingSize
        p.setContentSize(size.width > 100 ? size : NSSize(width: 440, height: 430))
        p.center()
        panel = p
        NSApp.activate(ignoringOtherApps: true)
        p.makeKeyAndOrderFront(nil)
        UISound.play(.deletePopup)
    }
}
