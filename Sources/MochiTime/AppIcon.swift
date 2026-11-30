#if DEV
import SwiftUI
import AppKit

/// App icon: Mochi's logo scene on a rounded square with the usual margin.
struct AppIconView: View {
    var size: CGFloat
    var body: some View {
        ZStack {
            MochiLogo(pose: "flight", size: size * 0.8125)
                .clipShape(RoundedRectangle(cornerRadius: size * 0.8125 * 0.2237, style: .continuous))
                .shadow(color: .black.opacity(0.25), radius: size * 0.012, y: size * 0.01)
        }
        .frame(width: size, height: size)
    }

    /// Writes `icon_*.png` files named for `iconutil -c icns`.
    @MainActor static func writeIconset(to dir: String) {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        let sizes: [(String, CGFloat)] = [
            ("16x16", 16), ("16x16@2x", 32), ("32x32", 32), ("32x32@2x", 64), ("128x128", 128), ("128x128@2x", 256),
            ("256x256", 256), ("256x256@2x", 512), ("512x512", 512), ("512x512@2x", 1024),
        ]
        for (name, px) in sizes {
            let r = ImageRenderer(content: AppIconView(size: px))
            r.scale = 1
            if let img = r.nsImage, let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
               let png = rep.representation(using: .png, properties: [:]) {
                try? png.write(to: URL(fileURLWithPath: dir + "/icon_\(name).png"))
            }
        }
    }
}
#endif
