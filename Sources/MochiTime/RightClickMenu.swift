import SwiftUI
import AppKit

/// A right-click menu made of an AppKit NSMenu, so SwiftUI redraws (the clock) can never dismiss it.
/// The overlay only takes right-clicks; left clicks pass through to the view below.
struct RightClickMenu: NSViewRepresentable {
    struct Item {
        let title: String
        let isSeparator: Bool
        let action: () -> Void
        init(title: String, action: @escaping () -> Void) { self.title = title; isSeparator = false; self.action = action }
        private init() { title = ""; isSeparator = true; action = {} }
        static let separator = Item()
    }

    let items: [Item]

    func makeNSView(context: Context) -> HostView { let v = HostView(); v.items = items; return v }
    func updateNSView(_ v: HostView, context: Context) { v.items = items }

    final class HostView: NSView {
        var items: [Item] = []

        override func isAccessibilityElement() -> Bool { false }   // an empty click-catcher, not something to read out

        override func hitTest(_ point: NSPoint) -> NSView? {
            guard let e = NSApp.currentEvent else { return nil }
            let isRight = e.type == .rightMouseDown || (e.type == .leftMouseDown && e.modifierFlags.contains(.control))
            return isRight ? super.hitTest(point) : nil
        }

        override func rightMouseDown(with event: NSEvent) { popUp(event) }
        override func mouseDown(with event: NSEvent) { popUp(event) } // control-click

        private func popUp(_ event: NSEvent) {
            UISound.play(.menuOpen)
            let menu = NSMenu()
            for it in items {
                if it.isSeparator { menu.addItem(.separator()); continue }
                let mi = NSMenuItem(title: it.title, action: #selector(run(_:)), keyEquivalent: "")
                mi.target = self
                mi.representedObject = Box(it.action)
                menu.addItem(mi)
            }
            NSMenu.popUpContextMenu(menu, with: event, for: self)
        }

        @objc private func run(_ sender: NSMenuItem) { (sender.representedObject as? Box)?.fn() }
        private final class Box { let fn: () -> Void; init(_ f: @escaping () -> Void) { fn = f } }
    }
}
