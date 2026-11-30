import SwiftUI

/// Draws a parsed SVG scaled to fit its frame ("meet"), anchored at `alignment`.
struct SVGView: View {
    let doc: SVGDocument
    var viewBox: CGRect? = nil
    var alignment: Alignment = .center

    var body: some View {
        Canvas { ctx, size in
            let vb = viewBox ?? doc.viewBox
            let s = min(size.width / vb.width, size.height / vb.height)
            let w = vb.width * s, h = vb.height * s
            let ox: CGFloat = alignment == .bottom || alignment == .center ? (size.width - w) / 2 : 0
            let oy: CGFloat = alignment == .bottom ? size.height - h : (alignment == .center ? (size.height - h) / 2 : 0)
            var base = ctx
            base.clip(to: Path(CGRect(x: ox, y: oy, width: w, height: h)))
            base.translateBy(x: ox, y: oy)
            base.scaleBy(x: s, y: s)
            base.translateBy(x: -vb.minX, y: -vb.minY)
            Self.draw(doc.nodes, in: base)
        }
    }

    private static func draw(_ nodes: [SVGNode], in base: GraphicsContext) {
        for node in nodes {
            switch node {
            case .group(let kids):
                draw(kids, in: base)
            case .shape(let path, let st, let tf):
                var c = base
                c.concatenate(tf)
                c.opacity = st.opacity
                if let f = st.fill { c.fill(path, with: .color(f.opacity(st.fillOpacity))) }
                if let s = st.stroke, st.strokeWidth > 0 {
                    c.stroke(path, with: .color(s),
                             style: StrokeStyle(lineWidth: st.strokeWidth, lineCap: st.cap, lineJoin: st.join, dash: st.dash))
                }
            case .text(let t, let p, let st, let tf):
                var c = base
                c.concatenate(tf)
                c.opacity = st.opacity
                let text = Text(t).font(MochiFont.baloo(st.fontSize, 800)).foregroundColor(st.fill ?? .black)
                c.draw(text, at: p, anchor: .bottomLeading)
            }
        }
    }
}
