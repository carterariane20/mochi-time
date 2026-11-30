import SwiftUI
import AppKit

/// Moves the real traffic-light buttons to the design's spot (20pt from the top and left edges, pitch 20),
/// so the "100%" pill sits level with them. Re-applied whenever AppKit re-lays out the title bar.
struct TrafficLightPlacement: NSViewRepresentable {
    static let inset: CGFloat = 20   // buttons sit 20pt from the left edge
    static let topInset: CGFloat = 16 // and 16pt from the top edge
    static let barHeight: CGFloat = 48

    func makeNSView(context: Context) -> NSView { HookView() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class HookView: NSView {
        private var observers: [NSObjectProtocol] = []

        override func viewDidMoveToWindow() {
            observers.forEach(NotificationCenter.default.removeObserver)
            observers = []
            guard let w = window else { return }
            let names: [Notification.Name] = [
                NSWindow.didResizeNotification, NSWindow.didEndLiveResizeNotification, NSWindow.didBecomeKeyNotification,
                NSWindow.didExitFullScreenNotification, NSWindow.didEnterFullScreenNotification,
            ]
            for n in names {
                observers.append(NotificationCenter.default.addObserver(forName: n, object: w, queue: .main) { [weak self] _ in
                    self?.apply()
                })
            }
            if let c = w.standardWindowButton(.closeButton)?.superview?.superview {
                c.postsFrameChangedNotifications = true
                observers.append(NotificationCenter.default.addObserver(forName: NSView.frameDidChangeNotification, object: c, queue: .main) { [weak self] _ in
                    self?.apply()
                })
            }
            apply()
            DispatchQueue.main.async { [weak self] in self?.apply() }
        }

        private func apply() {
            guard let w = window, let close = w.standardWindowButton(.closeButton),
                  let titlebar = close.superview, let container = titlebar.superview else { return }
            let h = TrafficLightPlacement.barHeight
            let want = NSRect(x: 0, y: w.frame.height - h, width: w.frame.width, height: h)
            if container.frame != want { container.frame = want }   // guard: the frame observer calls back here
            if titlebar.frame != container.bounds { titlebar.frame = container.bounds }
            let buttons: [NSWindow.ButtonType] = [.closeButton, .miniaturizeButton, .zoomButton]
            for (i, t) in buttons.enumerated() {
                guard let b = w.standardWindowButton(t) else { continue }
                b.setFrameOrigin(NSPoint(x: TrafficLightPlacement.inset + CGFloat(i) * 20, y: h - TrafficLightPlacement.topInset - b.frame.height))
            }
        }

        deinit { observers.forEach(NotificationCenter.default.removeObserver) }
    }
}

/// The expand-arrows glyph of the "100%" pill (design: 12×12, stroke 1.6, round).
struct ResetArrowsIcon: View {
    var color: Color
    var body: some View {
        SVGPath.parse("M1.5 4.5V1.5h3M10.5 7.5v3h-3M1.5 1.5l3.5 3.5M10.5 10.5L7 7")
            .stroke(color, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
            .frame(width: 12, height: 12)
    }
}
