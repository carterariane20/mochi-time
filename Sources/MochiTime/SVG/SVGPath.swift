import SwiftUI

/// Parses SVG path data ("M0 0 C..." with absolute and relative commands) into a SwiftUI Path.
enum SVGPath {
    static func parse(_ d: String) -> Path {
        var scanner = Scanner(d)
        var path = Path()
        var cur = CGPoint.zero, start = CGPoint.zero
        var lastCtrl: CGPoint? = nil
        var cmd: Character = "M"
        while let c = scanner.nextCommand(default: cmd) {
            cmd = c
            let rel = c.isLowercase
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { rel ? CGPoint(x: cur.x + x, y: cur.y + y) : CGPoint(x: x, y: y) }
            var newCtrl: CGPoint? = nil
            switch Character(c.uppercased()) {
            case "M":
                guard let x = scanner.number(), let y = scanner.number() else { return path }
                cur = pt(x, y); start = cur; path.move(to: cur)
                cmd = rel ? "l" : "L"
            case "L":
                guard let x = scanner.number(), let y = scanner.number() else { return path }
                cur = pt(x, y); path.addLine(to: cur)
            case "H":
                guard let x = scanner.number() else { return path }
                cur = CGPoint(x: rel ? cur.x + x : x, y: cur.y); path.addLine(to: cur)
            case "V":
                guard let y = scanner.number() else { return path }
                cur = CGPoint(x: cur.x, y: rel ? cur.y + y : y); path.addLine(to: cur)
            case "C":
                guard let a = scanner.number(), let b = scanner.number(), let c2 = scanner.number(),
                      let d2 = scanner.number(), let x = scanner.number(), let y = scanner.number() else { return path }
                let p1 = pt(a, b), p2 = pt(c2, d2), p3 = pt(x, y)
                path.addCurve(to: p3, control1: p1, control2: p2); newCtrl = p2; cur = p3
            case "S":
                guard let c2 = scanner.number(), let d2 = scanner.number(), let x = scanner.number(), let y = scanner.number() else { return path }
                let p1 = lastCtrl.map { CGPoint(x: 2 * cur.x - $0.x, y: 2 * cur.y - $0.y) } ?? cur
                let p2 = pt(c2, d2), p3 = pt(x, y)
                path.addCurve(to: p3, control1: p1, control2: p2); newCtrl = p2; cur = p3
            case "Q":
                guard let a = scanner.number(), let b = scanner.number(), let x = scanner.number(), let y = scanner.number() else { return path }
                let p1 = pt(a, b), p2 = pt(x, y)
                path.addQuadCurve(to: p2, control: p1); newCtrl = p1; cur = p2
            case "A":
                guard let rx = scanner.number(), let ry = scanner.number(), let rot = scanner.number(),
                      let large = scanner.flag(), let sweep = scanner.flag(),
                      let x = scanner.number(), let y = scanner.number() else { return path }
                let end = pt(x, y)
                addArc(&path, from: cur, to: end, rx: rx, ry: ry, rotation: rot, large: large, sweep: sweep)
                cur = end
            case "Z":
                path.closeSubpath(); cur = start
            default:
                return path
            }
            lastCtrl = newCtrl
        }
        return path
    }

    /// SVG endpoint arc -> cubic Béziers (spec F.6.5).
    private static func addArc(_ path: inout Path, from p0: CGPoint, to p1: CGPoint, rx rx0: CGFloat, ry ry0: CGFloat,
                               rotation: CGFloat, large: Bool, sweep: Bool) {
        var rx = abs(rx0), ry = abs(ry0)
        if rx == 0 || ry == 0 || p0 == p1 { path.addLine(to: p1); return }
        let phi = rotation * .pi / 180, cosP = cos(phi), sinP = sin(phi)
        let dx = (p0.x - p1.x) / 2, dy = (p0.y - p1.y) / 2
        let x1 = cosP * dx + sinP * dy, y1 = -sinP * dx + cosP * dy
        let lam = (x1 * x1) / (rx * rx) + (y1 * y1) / (ry * ry)
        if lam > 1 { rx *= sqrt(lam); ry *= sqrt(lam) }
        let num = rx * rx * ry * ry - rx * rx * y1 * y1 - ry * ry * x1 * x1
        let den = rx * rx * y1 * y1 + ry * ry * x1 * x1
        var coef = den == 0 ? 0 : sqrt(max(0, num / den))
        if large == sweep { coef = -coef }
        let cxp = coef * rx * y1 / ry, cyp = -coef * ry * x1 / rx
        let cx = cosP * cxp - sinP * cyp + (p0.x + p1.x) / 2
        let cy = sinP * cxp + cosP * cyp + (p0.y + p1.y) / 2
        func ang(_ ux: CGFloat, _ uy: CGFloat, _ vx: CGFloat, _ vy: CGFloat) -> CGFloat {
            let a = atan2(ux * vy - uy * vx, ux * vx + uy * vy); return a
        }
        let th1 = ang(1, 0, (x1 - cxp) / rx, (y1 - cyp) / ry)
        var dth = ang((x1 - cxp) / rx, (y1 - cyp) / ry, (-x1 - cxp) / rx, (-y1 - cyp) / ry)
        if !sweep && dth > 0 { dth -= 2 * .pi }
        if sweep && dth < 0 { dth += 2 * .pi }
        let segs = max(1, Int(ceil(abs(dth) / (.pi / 2))))
        let delta = dth / CGFloat(segs)
        let t = 4.0 / 3.0 * tan(delta / 4)
        var a = th1
        for _ in 0..<segs {
            let c1 = cos(a), s1 = sin(a), c2 = cos(a + delta), s2 = sin(a + delta)
            func map(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: cosP * rx * x - sinP * ry * y + cx, y: sinP * rx * x + cosP * ry * y + cy)
            }
            path.addCurve(to: map(c2, s2), control1: map(c1 - t * s1, s1 + t * c1), control2: map(c2 + t * s2, s2 - t * c2))
            a += delta
        }
    }

    private struct Scanner {
        let s: [Character]; var i = 0
        init(_ str: String) { s = Array(str) }
        mutating func skipSep() { while i < s.count, s[i] == " " || s[i] == "," || s[i] == "\n" || s[i] == "\t" { i += 1 } }
        mutating func nextCommand(default d: Character) -> Character? {
            skipSep()
            guard i < s.count else { return nil }
            if s[i].isLetter { defer { i += 1 }; return s[i] }
            return d
        }
        mutating func flag() -> Bool? {
            skipSep(); guard i < s.count, s[i] == "0" || s[i] == "1" else { return nil }
            defer { i += 1 }; return s[i] == "1"
        }
        mutating func number() -> CGFloat? {
            skipSep()
            let st = i
            if i < s.count, s[i] == "-" || s[i] == "+" { i += 1 }
            var dot = false
            while i < s.count {
                if s[i].isNumber { i += 1 }
                else if s[i] == ".", !dot { dot = true; i += 1 }
                else if s[i] == "e" || s[i] == "E", i + 1 < s.count { i += 1; if s[i] == "-" || s[i] == "+" { i += 1 } }
                else { break }
            }
            guard i > st, let v = Double(String(s[st..<i])) else { return nil }
            return CGFloat(v)
        }
    }
}
