import SwiftUI
import AppKit
import CoreText

/// Baloo 2 (display) and Nunito (text): bundled variable fonts, weight picked on the `wght` axis.
enum MochiFont {
    static func register() {
        guard let dir = Bundle.main.resourceURL?.appendingPathComponent("Fonts"),
              let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { return }
        for url in files where url.pathExtension == "ttf" {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    static func baloo(_ size: CGFloat, _ weight: CGFloat = 800) -> Font { font("Baloo 2", size, weight) }
    static func nunito(_ size: CGFloat, _ weight: CGFloat = 700) -> Font { font("Nunito", size, weight) }

    private static var cache: [String: Font] = [:]
    private static let lock = NSLock()
    private static var language = AppLanguage.en

    /// Set by `Lang` whenever the language changes. Baloo 2 and Nunito only draw Latin and Vietnamese, so for Chinese, Japanese,
    /// Korean and Thai each font falls back to a system face picked per language (this also keeps Han characters in the right regional shape).
    static func setLanguage(_ lang: AppLanguage) {
        lock.lock(); defer { lock.unlock() }
        language = lang
    }

    private static func cascade(for lang: AppLanguage) -> [String] {
        switch lang {
        case .zh: ["PingFang SC"]
        case .ja: ["Hiragino Maru Gothic ProN", "Hiragino Sans"]
        case .ko: ["Apple SD Gothic Neo"]
        case .th: ["Thonburi"]
        case .vi, .en: []
        }
    }

    private static func nsWeight(_ wght: CGFloat) -> NSFont.Weight {
        switch wght {
        case ..<450: .regular
        case ..<550: .medium
        case ..<650: .semibold
        case ..<750: .bold
        case ..<850: .heavy
        default: .black
        }
    }

    /// Building a variable-weight NSFont is slow and every `Text` asks for one on each redraw, so keep the result.
    private static func font(_ family: String, _ size: CGFloat, _ weight: CGFloat) -> Font {
        let key = "\(family)|\(size)|\(weight)|\(language.rawValue)"
        lock.lock(); defer { lock.unlock() }
        if let hit = cache[key] { return hit }
        let f = make(family, size, weight, language)
        // Some sizes follow the window width, so resizing could add keys without end: keep the table bounded.
        if cache.count >= 256 { cache.removeAll() }
        cache[key] = f
        return f
    }

    private static func make(_ family: String, _ size: CGFloat, _ weight: CGFloat, _ lang: AppLanguage) -> Font {
        let wght = 0x77676874 // 'wght'
        var attrs: [NSFontDescriptor.AttributeName: Any] = [
            .family: family,
            NSFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String): [wght: weight],
        ]
        let fallbacks = cascade(for: lang)
        if !fallbacks.isEmpty {
            attrs[.cascadeList] = fallbacks.map {
                NSFontDescriptor(fontAttributes: [.family: $0, .traits: [NSFontDescriptor.TraitKey.weight: nsWeight(weight)]])
            }
        }
        let desc = NSFontDescriptor(fontAttributes: attrs)
        if let f = NSFont(descriptor: desc, size: size) { return Font(f as CTFont) }
        return .system(size: size, weight: .heavy, design: .rounded)
    }
}
