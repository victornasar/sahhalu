import CoreText
import Foundation
import Testing
@testable import SahhaluCore

@Suite("BundledFonts")
struct BundledFontsTests {
    private static let repoRoot: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()  // SahhaluCoreTests
        .deletingLastPathComponent()  // Tests
        .deletingLastPathComponent()  // SahhaluCore
        .deletingLastPathComponent()  // sahhalu

    @Test("Noto Naskh Arabic is bundled with the app and registers under its family name")
    func notoBundledAndRegisters() {
        let url = Self.repoRoot.appending(path: "App/Resources/NotoNaskhArabic.ttf")
        #expect(FileManager.default.fileExists(atPath: url.path))

        var error: Unmanaged<CFError>?
        _ = CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error)

        let font = CTFontCreateWithName(BundledFonts.arabicFamily as CFString, 20, nil)
        let family = CTFontCopyFamilyName(font) as String
        #expect(family == BundledFonts.arabicFamily)
    }

    @Test("Noto Naskh Arabic covers every Arabic character in the starter duas")
    func notoCoversStarterDuas() {
        // Register explicitly so this test does not depend on another test running first.
        let url = Self.repoRoot.appending(path: "App/Resources/NotoNaskhArabic.ttf")
        var error: Unmanaged<CFError>?
        _ = CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error)

        for dua in StarterDuas.initial() {
            #expect(BundledFonts.covers(dua.arabic, fontName: BundledFonts.arabicFamily), "missing glyph in \(dua.title)")
        }
    }

    @Test("Coverage reports missing glyphs for a font without Arabic")
    func coverageDetectsMissingGlyphs() {
        #expect(!BundledFonts.covers("لا", fontName: "Helvetica"))
    }

    @Test("Arabic line spacing gives a 1.9em line pitch above the font's natural height")
    func arabicLineSpacingTargetsPitch() {
        let size: CGFloat = 34
        let pitch = BundledFonts.arabicNaturalLineHeight * size + BundledFonts.arabicLineSpacing(size: size)
        #expect(abs(pitch - 1.9 * size) < 0.001)
        #expect(BundledFonts.arabicLineSpacing(size: 0) == 0)
    }
}
