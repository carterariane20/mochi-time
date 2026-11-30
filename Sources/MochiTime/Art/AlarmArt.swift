import Foundation

/// Generated from the design's SceneAlarm artboard (viewBox 0 0 460 250), split into layers so the ring mode can
/// animate them separately (the SVG renderer itself has no animation).
extension Art {
    enum AlarmLayer: String { case base, mochi, zzz, clock, waves, waves2, pip }

    private static var alarmCache: [String: SVGDocument] = [:]

    static func alarmLayer(_ layer: AlarmLayer, ring: Bool, hourAngle: Double = 195, minuteAngle: Double = 180, ink: String = "#6B4210") -> SVGDocument? {
        let key = "\(layer.rawValue)|\(ring)|\(layer == .clock ? "\(hourAngle)|\(minuteAngle)" : "")|\(layer == .zzz ? ink : "")"
        if let hit = alarmCache[key] { return hit }
        let body = alarmBody(layer, ring: ring, hourAngle: hourAngle, minuteAngle: minuteAngle, ink: ink)
        let svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 460 250\"><g stroke=\"#1b1b1b\" stroke-linejoin=\"round\" stroke-linecap=\"round\">" + body + "</g></svg>"
        guard let doc = SVGDocument.load(svg) else { return nil }
        if alarmCache.count >= 64 { alarmCache.removeAll() }   // the clock hands make the key space large; keep it bounded
        alarmCache[key] = doc
        return doc
    }

    private static func alarmBody(_ layer: AlarmLayer, ring: Bool, hourAngle: Double, minuteAngle: Double, ink: String) -> String {
        switch layer {
        case .base:
            return #"""
<g fill="#000" stroke="none" opacity=".1"><ellipse cx="140" cy="236" rx="84" ry="6"/><ellipse cx="330" cy="236" rx="50" ry="6"/></g>
<ellipse cx="140" cy="226" rx="86" ry="14" fill="#ffd0dc" stroke-width="3.5"/>
"""#
        case .mochi:
            let eyes = ring
                ? ##"<path d="M-21 -70 a4 5.5 0 1 0 8 0 a4 5.5 0 1 0 -8 0 M13 -70 a4 5.5 0 1 0 8 0 a4 5.5 0 1 0 -8 0" fill="#1b1b1b" stroke="none" stroke-width="3"/>"##
                : ##"<path d="M-24 -70 Q-18 -63 -12 -70 M12 -70 Q18 -63 24 -70" fill="none" stroke="#1b1b1b" stroke-width="3"/>"##
            let mouth = ring
                ? ##"<ellipse cx="0" cy="-56" rx="4.5" ry="5.5" fill="#ff8aa0" stroke-width="2.5"/>"##
                : ##"<path d="M-6 -60 Q0 -53 6 -60" fill="none" stroke-width="3"/>"##
            return #"""
<g transform="translate(140 224) scale(1.2 1.2)">
<path d="M-52 0 C-64 -62 -42 -118 0 -118 C42 -118 64 -62 52 0 C28 7 -28 7 -52 0 Z" fill="#fff" stroke-width="3.5"/>
<path d="M0 -118 C-1 -128 -8 -136 -17 -135 C-16 -126 -9 -119 0 -118 Z" fill="#8ad07a" stroke-width="3"/>
<path d="M0 -118 C2 -128 9 -134 17 -132 C16 -124 9 -118 0 -118 Z" fill="#6fc063" stroke-width="3"/>
<ellipse cx="-31" cy="-57" rx="7" ry="4.5" fill="#ff9db0" stroke="none" opacity=".75"/>
<ellipse cx="31" cy="-57" rx="7" ry="4.5" fill="#ff9db0" stroke="none" opacity=".75"/>
"""# + eyes + mouth + "</g>"
        case .zzz:
            return ring ? "" : """
<g fill="\(ink)" stroke="none" font-family="Baloo 2" font-weight="800">
<text x="196" y="116" font-size="26">z</text>
<text x="214" y="96" font-size="20">z</text>
<text x="228" y="80" font-size="15">z</text>
</g>
"""
        case .clock:
            return #"""
<circle cx="296" cy="140" r="15" fill="#ff9a3c" stroke-width="3.2"/>
<circle cx="364" cy="140" r="15" fill="#ff9a3c" stroke-width="3.2"/>
<path d="M330 134 v-10" fill="none" stroke-width="3.5"/>
<circle cx="330" cy="121" r="5" fill="#1b1b1b" stroke="none"/>
<path d="M302 224 L292 238 M358 224 L368 238" fill="none" stroke-width="5"/>
<circle cx="330" cy="188" r="50" fill="#ffd43b" stroke-width="3.5"/>
<circle cx="330" cy="188" r="38" fill="#fff" stroke-width="3.2"/>
<g fill="none" stroke-width="2.4">
<path d="M330 158 L330 153"/><path d="M345 162 L347.5 157.7"/><path d="M356 173 L360.3 170.5"/><path d="M360 188 L365 188"/>
<path d="M356 203 L360.3 205.5"/><path d="M345 214 L347.5 218.3"/><path d="M330 218 L330 223"/><path d="M315 214 L312.5 218.3"/>
<path d="M304 203 L299.7 205.5"/><path d="M300 188 L295 188"/><path d="M304 173 L299.7 170.5"/><path d="M315 162 L312.5 157.7"/>
</g>
"""# + """
<path d="M330 188 L330 170" fill="none" stroke-width="4.5" transform="rotate(\(hourAngle) 330 188)"/>
<path d="M330 188 L330 160" fill="none" stroke-width="3" transform="rotate(\(minuteAngle) 330 188)"/>
<circle cx="330" cy="188" r="4" fill="#1b1b1b" stroke="none"/>
"""
        case .waves:
            return ##"<path d="M268 154 q-13 22 0 44 M392 154 q13 22 0 44" fill="none" stroke-width="3"/>"##
        case .waves2:
            return ring ? ##"<path d="M252 146 q-20 30 0 60 M408 146 q20 30 0 60" fill="none" stroke-width="3"/>"## : ""
        case .pip:
            let eyes = ring
                ? ##"<path d="M-12.8 -34 a2.8 2.8 0 1 0 5.6 0 a2.8 2.8 0 1 0 -5.6 0 M7.2 -34 a2.8 2.8 0 1 0 5.6 0 a2.8 2.8 0 1 0 -5.6 0" fill="#1b1b1b" stroke="none" stroke-width="2.6"/>"##
                : ##"<path d="M-14 -34 Q-10 -29 -6 -34 M6 -34 Q10 -29 14 -34" fill="none" stroke="#1b1b1b" stroke-width="2.6"/>"##
            return #"""
<g transform="translate(420 234) scale(-1.05 1.05)">
<path d="M24 -8 C48 -10 52 -38 40 -46" fill="none" stroke-width="13"/>
<path d="M24 -8 C48 -10 52 -38 40 -46" fill="none" stroke="#ffb454" stroke-width="7"/>
<path d="M-22 -46 L-28 -70 L-6 -54 Z" fill="#ffb454" stroke-width="3"/>
<path d="M22 -46 L28 -70 L6 -54 Z" fill="#ffb454" stroke-width="3"/>
<path d="M-27 0 C-34 -32 -22 -54 0 -54 C22 -54 34 -32 27 0 C14 5 -14 5 -27 0 Z" fill="#ffb454" stroke-width="3.2"/>
<ellipse cx="0" cy="-12" rx="14" ry="11" fill="#ffe3b8" stroke="none"/>
"""# + eyes + ##"<path d="M-3 -27 H3 L0 -23 Z" fill="#ff7d93" stroke="none"/></g>"##
        }
    }
}
