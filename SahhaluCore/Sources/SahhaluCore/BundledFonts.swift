import CoreText
import Foundation

/// Registers font files shipped inside an app or extension bundle, so SwiftUI can use them by family name.
public enum BundledFonts {
    /// Family name for Arabic dua text, as used by `Font.custom(_:size:)`. Noto Naskh Arabic (SIL OFL).
    public static let arabicFamily = "Noto Naskh Arabic"

    /// Natural line height of Noto Naskh Arabic, in em: (hhea ascent 1069 + descent 634) / 1000 upm.
    public static let arabicNaturalLineHeight: CGFloat = 1.703

    /// Target line pitch for Arabic, in em. Vowel marks above and below need room.
    public static let arabicLineHeight: CGFloat = 1.9

    /// Extra spacing for `Text.lineSpacing(_:)` so each Arabic line has `arabicLineHeight` em of pitch.
    public static func arabicLineSpacing(size: CGFloat) -> CGFloat {
        max(0, size * (arabicLineHeight - arabicNaturalLineHeight))
    }

    /// Registers every `.ttf` at the top level of `bundle`. Returns how many registered successfully.
    @discardableResult
    public static func register(in bundle: Bundle = .main) -> Int {
        let urls = bundle.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? []
        var count = 0
        for url in urls {
            var error: Unmanaged<CFError>?
            if CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error) {
                count += 1
            }
        }
        return count
    }

    /// True when the named font has a glyph for every character in `text`.
    public static func covers(_ text: String, fontName: String, size: CGFloat = 16) -> Bool {
        let font = CTFontCreateWithName(fontName as CFString, size, nil)
        let characters = Array(text.utf16)
        var glyphs = [CGGlyph](repeating: 0, count: characters.count)
        guard CTFontGetGlyphsForCharacters(font, characters, &glyphs, characters.count) else {
            return false
        }
        return !glyphs.contains(0)
    }
}
