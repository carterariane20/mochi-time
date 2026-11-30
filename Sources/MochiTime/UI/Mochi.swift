import SwiftUI

enum MochiAccessory: String { case none, hat, glasses, band, bow }

/// Mochi's face and body as SVG (design coordinates: feet at y=0, origin at bottom centre).
enum MochiArt {
    private static var cache: [String: SVGDocument] = [:]

    /// The card version: viewBox 118×88, Mochi shown from the waist up.
    static func cardDocument(accessory: MochiAccessory, sleeping: Bool) -> SVGDocument {
        let key = "card-\(accessory.rawValue)-\(sleeping)"
        if let d = cache[key] { return d }
        let eyes = sleeping
            ? ##"<path d="M-24 -70 Q-18 -63 -12 -70 M12 -70 Q18 -63 24 -70" fill="none" stroke="#1b1b1b" stroke-width="3"/>"##
            : ##"<path d="M-20.6 -70 a3.6 3.6 0 1 0 7.2 0 a3.6 3.6 0 1 0 -7.2 0 M13.4 -70 a3.6 3.6 0 1 0 7.2 0 a3.6 3.6 0 1 0 -7.2 0" fill="#1b1b1b" stroke="none"/>"##
        let sprout = accessory == .hat ? "" : #"""
        <path d="M0 -118 C-1 -128 -8 -136 -17 -135 C-16 -126 -9 -119 0 -118 Z" fill="#8ad07a" stroke-width="3"/>
        <path d="M0 -118 C2 -128 9 -134 17 -132 C16 -124 9 -118 0 -118 Z" fill="#6fc063" stroke-width="3"/>
        """#
        let acc: String
        switch accessory {
        case .none: acc = ""
        case .hat: acc = ##"<path d="M-12 -120 L2 -146 L16 -121 Z" fill="#ff6fae" stroke-width="3"/><circle cx="2" cy="-148" r="4.5" fill="#ffd43b" stroke-width="2.5"/>"##
        case .glasses: acc = ##"<circle cx="-17" cy="-70" r="11" fill="#ffffff" fill-opacity=".45" stroke-width="2.8"/><circle cx="17" cy="-70" r="11" fill="#ffffff" fill-opacity=".45" stroke-width="2.8"/><path d="M-6 -70 H6" fill="none" stroke-width="2.8"/>"##
        case .band: acc = ##"<g fill="none"><path d="M-47 -92 Q0 -112 47 -92" stroke-width="11"/><path d="M-47 -92 Q0 -112 47 -92" stroke="#e8453c" stroke-width="6"/></g>"##
        case .bow: acc = ##"<path d="M30 -108 L48 -118 L48 -98 Z M30 -108 L12 -118 L12 -98 Z" fill="#ff6fae" stroke-width="2.8"/><circle cx="30" cy="-108" r="4.5" fill="#ff3f8e" stroke-width="2.5"/>"##
        }
        let svg = """
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 118 88">
        <g transform="translate(59 122) scale(0.82)" stroke="#1b1b1b" stroke-linejoin="round" stroke-linecap="round" fill="#fff">
        <path d="M-52 0 C-64 -62 -42 -118 0 -118 C42 -118 64 -62 52 0 C28 7 -28 7 -52 0 Z" fill="#fff" stroke-width="3.5"/>
        \(sprout)
        <ellipse cx="-31" cy="-57" rx="7" ry="4.5" fill="#ff9db0" stroke="none" opacity=".75"/>
        <ellipse cx="31" cy="-57" rx="7" ry="4.5" fill="#ff9db0" stroke="none" opacity=".75"/>
        \(eyes)
        <path d="M-6 -60 Q0 -53 6 -60" fill="none" stroke-width="3"/>
        \(acc)
        </g></svg>
        """
        let doc = SVGDocument.load(svg)!
        cache[key] = doc
        return doc
    }

    /// One of the ten scenes (viewBox 280×240) shipped in Resources/Svg.
    static func pose(_ name: String) -> SVGDocument? {
        let key = "pose-\(name)"
        if let d = cache[key] { return d }
        guard let url = Bundle.main.url(forResource: key, withExtension: "svg", subdirectory: "Svg"),
              let s = try? String(contentsOf: url, encoding: .utf8), let d = SVGDocument.load(s) else { return nil }
        cache[key] = d
        return d
    }
}
