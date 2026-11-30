import SwiftUI
import AppKit

/// Input limits shared by the add/edit dialogs.
enum Limits {
    static let name = 40
    static let note = 120
}

/// Fixed palette of one tab (the app has no light/dark mode).
struct TabTheme {
    let bg: Color        // window background
    let text: Color      // body text
    let head: Color      // headings, nav labels
    let accent: Color    // nav marker, selection ring, highlights

    static let world = TabTheme(bg: Color(hex: "#E1D6FF")!, text: Color(hex: "#4B3A8F")!, head: Color(hex: "#4A2DB8")!, accent: Color(hex: "#7A56E8")!)
    static let countdown = TabTheme(bg: Color(hex: "#4A0008")!, text: Color(hex: "#F6B3B8")!, head: Color(hex: "#FFFFFF")!, accent: Color(hex: "#2DE0B5")!)
    static let timer = TabTheme(bg: Color(hex: "#9CCFA3")!, text: Color(hex: "#1E4A2E")!, head: Color(hex: "#123522")!, accent: Color(hex: "#2A8250")!)
    static let alarm = TabTheme(bg: Color(hex: "#FFE2A8")!, text: Color(hex: "#6B4210")!, head: Color(hex: "#8F4F00")!, accent: Color(hex: "#F28C00")!)
}

extension Color {
    /// WCAG relative luminance (sRGB).
    var luminance: Double {
        guard let c = NSColor(self).usingColorSpace(.sRGB) else { return 0 }
        func lin(_ v: CGFloat) -> Double { let x = Double(v); return x <= 0.03928 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4) }
        return 0.2126 * lin(c.redComponent) + 0.7152 * lin(c.greenComponent) + 0.0722 * lin(c.blueComponent)
    }

    func contrast(with other: Color) -> Double {
        let a = luminance, b = other.luminance
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    /// Same hue and brightness with the saturation moved by `delta` (0...1 scale): a quieter or stronger shade of the same colour.
    func saturated(by delta: Double) -> Color {
        guard let c = NSColor(self).usingColorSpace(.sRGB) else { return self }
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        c.getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        return Color(hue: Double(h), saturation: min(1, max(0, Double(s) + delta)), brightness: Double(b), opacity: Double(a))
    }

    /// `self` when it reads on `bg` (at least `min`:1), otherwise `fallback`.
    func readable(on bg: Color, min: Double = 3, fallback: Color) -> Color {
        contrast(with: bg) >= min ? self : fallback
    }
}

/// Card colours: background plus the number colour that goes with it.
struct CardColor: Hashable {
    let bg: Color, fg: Color
    static let violet = CardColor(bg: Color(hex: "#4A12E8")!, fg: Color(hex: "#FF8FC2")!)
    static let blue = CardColor(bg: Color(hex: "#27579A")!, fg: Color(hex: "#8CC0FF")!)
    static let orange = CardColor(bg: Color(hex: "#F6B561")!, fg: Color(hex: "#6B3D14")!)
    static let yellow = CardColor(bg: Color(hex: "#F6D000")!, fg: Color(hex: "#1B6B2A")!)
    static let red = CardColor(bg: Color(hex: "#8F1008")!, fg: Color(hex: "#FFC27A")!)
    static let green = CardColor(bg: Color(hex: "#6FB07C")!, fg: Color(hex: "#16402A")!)
    static let pink = CardColor(bg: Color(hex: "#F2A3B5")!, fg: Color(hex: "#8A1F45")!)
    static let cyan = CardColor(bg: Color(hex: "#2CC7D6")!, fg: Color(hex: "#0B4A52")!)
    static let all: [CardColor] = [.violet, .blue, .orange, .yellow, .red, .green, .pink, .cyan]
}
