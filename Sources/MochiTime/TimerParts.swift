import SwiftUI

/// Small helpers shared by the timer tab (hex ints, fonts, pill buttons).
extension Color {
    init(h: UInt32) {
        self.init(.sRGB, red: Double((h >> 16) & 0xFF) / 255, green: Double((h >> 8) & 0xFF) / 255, blue: Double(h & 0xFF) / 255, opacity: 1)
    }
}

extension MochiFont {
    static func display(_ size: CGFloat) -> Font { baloo(size, 800) }
    static func body(_ size: CGFloat, _ weight: CGFloat = 800) -> Font { nunito(size, weight) }
}

extension TabTheme {
    var onAccent: Color { .white }
}

struct TimerPill: View {
    enum Style { case primary, secondary, danger }
    let title: String
    var style: Style = .secondary
    var size: CGFloat = 15
    var vPad: CGFloat = 10
    var hPad: CGFloat = 22
    var onAccent: Color? = nil
    let theme: TabTheme
    let action: () -> Void

    private var foreground: Color {
        switch style {
        case .primary: onAccent ?? theme.onAccent
        case .secondary: theme.head
        case .danger: .white
        }
    }

    private var fill: Color {
        switch style {
        case .primary: theme.accent
        case .secondary: theme.text.opacity(0.15)
        case .danger: Color(red: 0.86, green: 0.2, blue: 0.2)
        }
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(MochiFont.body(size))
                .padding(.horizontal, hPad).padding(.vertical, vPad)
                .foregroundStyle(foreground)
                .background(Capsule().fill(fill))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// Small Mochi face for the progress bar and empty state (the design's pose scene when available).
struct MochiTea: View {
    var body: some View {
        if let doc = MochiArt.pose("tea") { SVGView(doc: doc).aspectRatio(280.0 / 240.0, contentMode: .fit) }
    }
}
