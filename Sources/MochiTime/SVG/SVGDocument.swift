import SwiftUI

/// Inheritable paint state, as in SVG.
struct SVGStyle {
    var fill: Color? = .black
    var stroke: Color? = nil
    var strokeWidth: CGFloat = 1
    var cap: CGLineCap = .butt
    var join: CGLineJoin = .miter
    var opacity: Double = 1
    var fillOpacity: Double = 1
    var dash: [CGFloat] = []
    var fontSize: CGFloat = 16
}

indirect enum SVGNode {
    case shape(Path, SVGStyle, CGAffineTransform)
    case text(String, CGPoint, SVGStyle, CGAffineTransform)
    case group([SVGNode])
}

/// A parsed SVG: a flat tree of drawable nodes plus its viewBox.
struct SVGDocument {
    var viewBox: CGRect
    var nodes: [SVGNode]

    static func load(_ string: String) -> SVGDocument? {
        let b = Builder()
        let p = XMLParser(data: Data(string.utf8))
        p.delegate = b
        guard p.parse() else { return nil }
        return SVGDocument(viewBox: b.viewBox, nodes: b.root)
    }

    private final class Builder: NSObject, XMLParserDelegate {
        var viewBox = CGRect(x: 0, y: 0, width: 100, height: 100)
        var root: [SVGNode] = []
        private var stack: [(nodes: [SVGNode], style: SVGStyle, tf: CGAffineTransform)] = []
        private var textBuf: String? = nil
        private var textPos = CGPoint.zero
        private var textStyle = SVGStyle()
        private var textTf = CGAffineTransform.identity

        func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?, attributes a: [String: String]) {
            let parent = stack.last
            var st = parent?.style ?? SVGStyle()
            apply(a, to: &st)
            var tf = parent?.tf ?? .identity
            if let t = a["transform"] { tf = parseTransform(t).concatenating(tf) }
            func num(_ k: String) -> CGFloat { CGFloat(Double(a[k] ?? "") ?? 0) }
            func add(_ p: Path) { stack[stack.count - 1].nodes.append(.shape(p, st, tf)) }
            switch name {
            case "svg":
                if let vb = a["viewBox"] {
                    let v = vb.split(whereSeparator: { " ,".contains($0) }).compactMap { Double($0) }
                    if v.count == 4 { viewBox = CGRect(x: v[0], y: v[1], width: v[2], height: v[3]) }
                }
                stack.append(([], st, .identity))
            case "g":
                stack.append(([], st, tf))
            case "path":
                stack.append(([], st, tf)); add(SVGPath.parse(a["d"] ?? ""))
            case "rect":
                let r = CGRect(x: num("x"), y: num("y"), width: num("width"), height: num("height"))
                let rx = a["rx"].flatMap { Double($0) }.map { CGFloat($0) } ?? 0
                stack.append(([], st, tf)); add(rx > 0 ? Path(roundedRect: r, cornerRadius: rx) : Path(r))
            case "circle":
                let r = num("r")
                stack.append(([], st, tf)); add(Path(ellipseIn: CGRect(x: num("cx") - r, y: num("cy") - r, width: 2 * r, height: 2 * r)))
            case "ellipse":
                stack.append(([], st, tf))
                add(Path(ellipseIn: CGRect(x: num("cx") - num("rx"), y: num("cy") - num("ry"), width: 2 * num("rx"), height: 2 * num("ry"))))
            case "polygon":
                let v = (a["points"] ?? "").split(whereSeparator: { " ,".contains($0) }).compactMap { Double($0) }
                var p = Path()
                for i in stride(from: 0, to: v.count - 1, by: 2) {
                    let pt = CGPoint(x: v[i], y: v[i + 1]); i == 0 ? p.move(to: pt) : p.addLine(to: pt)
                }
                p.closeSubpath(); stack.append(([], st, tf)); add(p)
            case "line":
                var p = Path(); p.move(to: CGPoint(x: num("x1"), y: num("y1"))); p.addLine(to: CGPoint(x: num("x2"), y: num("y2")))
                stack.append(([], st, tf)); add(p)
            case "text":
                if let fs = a["font-size"].flatMap({ Double($0) }) { st.fontSize = CGFloat(fs) }
                stack.append(([], st, tf))
                textBuf = ""; textPos = CGPoint(x: num("x"), y: num("y")); textStyle = st; textTf = tf
            default:
                stack.append(([], st, tf))
            }
        }

        func parser(_ parser: XMLParser, foundCharacters s: String) { textBuf? += s }

        func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
            if name == "text", let t = textBuf {
                stack[stack.count - 1].nodes.append(.text(t, textPos, textStyle, textTf)); textBuf = nil
            }
            guard let top = stack.popLast() else { return }
            if stack.isEmpty { root = top.nodes } else { stack[stack.count - 1].nodes.append(.group(top.nodes)) }
        }

        private func apply(_ a: [String: String], to st: inout SVGStyle) {
            if let f = a["fill"] { st.fill = f == "none" ? nil : Color(hex: f) }
            if let s = a["stroke"] { st.stroke = s == "none" ? nil : Color(hex: s) }
            if let w = a["stroke-width"].flatMap({ Double($0) }) { st.strokeWidth = CGFloat(w) }
            if let c = a["stroke-linecap"] { st.cap = c == "round" ? .round : c == "square" ? .square : .butt }
            if let j = a["stroke-linejoin"] { st.join = j == "round" ? .round : j == "bevel" ? .bevel : .miter }
            if let o = a["opacity"].flatMap({ Double($0) }) { st.opacity *= o }
            if let o = a["fill-opacity"].flatMap({ Double($0) }) { st.fillOpacity = o }
            if let d = a["stroke-dasharray"] { st.dash = d.split(whereSeparator: { " ,".contains($0) }).compactMap { Double($0) }.map { CGFloat($0) } }
        }

        private func parseTransform(_ s: String) -> CGAffineTransform {
            var result = CGAffineTransform.identity
            var rest = Substring(s)
            while let open = rest.firstIndex(of: "("), let close = rest.firstIndex(of: ")") {
                let name = rest[..<open].trimmingCharacters(in: .whitespaces)
                let v = rest[rest.index(after: open)..<close].split(whereSeparator: { " ,".contains($0) }).compactMap { Double($0) }.map { CGFloat($0) }
                var t = CGAffineTransform.identity
                switch name {
                case "translate": t = .init(translationX: v.first ?? 0, y: v.count > 1 ? v[1] : 0)
                case "scale": t = .init(scaleX: v.first ?? 1, y: v.count > 1 ? v[1] : (v.first ?? 1))
                case "rotate":
                    let r = (v.first ?? 0) * .pi / 180
                    if v.count == 3 {
                        t = CGAffineTransform(translationX: v[1], y: v[2]).rotated(by: r).translatedBy(x: -v[1], y: -v[2])
                    } else { t = .init(rotationAngle: r) }
                default: break
                }
                // "translate rotate scale" means p' = T·R·S·p; concatenating applies `t` first.
                result = t.concatenating(result)
                rest = rest[rest.index(after: close)...]
            }
            return result
        }
    }
}

extension Color {
    init?(hex: String) {
        var h = hex.trimmingCharacters(in: .whitespaces)
        guard h.hasPrefix("#") else {
            switch h { case "white": self = .white; case "black": self = .black; default: return nil }
            return
        }
        h.removeFirst()
        if h.count == 3 { h = h.map { "\($0)\($0)" }.joined() }
        guard h.count == 6 || h.count == 8, let v = UInt64(h, radix: 16) else { return nil }
        if h.count == 6 {
            self.init(.sRGB, red: Double((v >> 16) & 255) / 255, green: Double((v >> 8) & 255) / 255, blue: Double(v & 255) / 255)
        } else {
            self.init(.sRGB, red: Double((v >> 24) & 255) / 255, green: Double((v >> 16) & 255) / 255,
                      blue: Double((v >> 8) & 255) / 255, opacity: Double(v & 255) / 255)
        }
    }
}
