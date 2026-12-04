import CoreText
import Foundation
import Testing
@testable import SahhaluCore

@Suite("DuaLayoutFitter")
struct DuaLayoutFitterTests {
    private static let repoRoot: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()  // SahhaluCoreTests
        .deletingLastPathComponent()  // Tests
        .deletingLastPathComponent()  // SahhaluCore
        .deletingLastPathComponent()  // sahhalu

    private static func registerArabicFont() {
        let url = repoRoot.appending(path: "App/Resources/NotoNaskhArabic.ttf")
        var error: Unmanaged<CFError>?
        _ = CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error)
    }

    @Test("Short dua stays in Lines mode at 28pt with translation shown")
    func shortDuaFitsAt28Lines() {
        Self.registerArabicFont()
        let fit = DuaLayoutFitter.fit(
            arabic: "سُبْحَانَ اللَّهِ وَبِحَمْدِهِ",
            translation: "Glory be to Allah and praise be to Him.",
            virtueLine: "Forgiven even if like sea foam · Sahih al-Bukhari 6405 · Ṣaḥīḥ",
            note: "",
            availableWidth: 568,
            availableHeight: 365
        )
        #expect(fit.mode == .lines)
        #expect(fit.arabicFontSize == 28)
        #expect(!fit.hidesTranslationByDefault)
        #expect(fit.parts.count == 1)
    }

    @Test("Every starter dua fits whole in 1 part at 640×600 without splitting")
    func everyStarterFitsInOnePart() {
        Self.registerArabicFont()
        for dua in StarterDuas.initial() {
            let arabic = ArabicText.breakAtPause(dua.arabic)
            let citation = ArabicText.shortDisplaySource(
                displaySource: dua.displaySource,
                source: dua.source,
                grade: dua.grade
            )
            let virtueLine = dua.virtue.isEmpty ? citation : "\(dua.virtue) · \(citation)"
            let fit = DuaLayoutFitter.fit(
                arabic: arabic,
                translation: dua.text,
                virtueLine: virtueLine,
                note: dua.note,
                verseNumbers: dua.verseNumbers,
                availableWidth: 568,
                availableHeight: 365
            )
            #expect(fit.parts.count == 1, "Starter dua '\(dua.title)' split into \(fit.parts.count) parts")
        }
    }

    @Test("Qur'an duas show a verse-end marker at the end of each verse, in Lines mode too")
    func quranVerseMarkersAppearInLines() throws {
        Self.registerArabicFont()
        let dua = try #require(StarterDuas.initial().first { $0.id == UUID(uuidString: "f6425eea-a813-52d3-8620-ba5fb24591f2")! })
        let fit = DuaLayoutFitter.fit(
            arabic: ArabicText.breakAtPause(dua.arabic),
            translation: dua.text,
            virtueLine: dua.virtue,
            note: "",
            verseNumbers: dua.verseNumbers,
            availableWidth: 568,
            availableHeight: 365
        )
        #expect(fit.parts.count == 1)
        // Exactly two verse-end markers: one for 285 and one for 286, whichever layout mode was chosen.
        let rendered = fit.parts[0].arabic
        #expect(rendered.components(separatedBy: "﴿").count - 1 == 2)
        #expect(rendered.contains("﴿٢٨٥﴾"))
        #expect(rendered.contains("﴿٢٨٦﴾"))

        // Verse 285 ends on stored line 3; verse 286 ends on stored line 9.
        let stored = DuaLayoutFitter.splitLines(dua.arabic)
        let marked = DuaLayoutFitter.displayLines(stored, verseNumbers: dua.verseNumbers)
        #expect(marked.count == 9)
        #expect(marked[2].hasSuffix("﴿٢٨٥﴾"))
        #expect(marked[8].hasSuffix("﴿٢٨٦﴾"))
        #expect(!marked[0].contains("﴿"))
        #expect(!marked[3].contains("﴿"))
    }

    @Test("Flowing mode inserts Arabic-Indic verse markers when verseNumbers are provided")
    func flowingInsertsVerseMarkers() {
        let text = DuaLayoutFitter.buildFlowingText(
            lines: ["آمَنَ الرَّسُولُ", "لَا يُكَلِّفُ اللَّهُ"],
            verseNumbers: [285, 286]
        )
        #expect(text.contains("﴿٢٨٥﴾"))
        #expect(text.contains("﴿٢٨٦﴾"))
    }

    @Test("Last-resort pagination still splits an artificially huge dua when Flowing at 20pt overflows")
    func lastResortPaginationSplits() {
        Self.registerArabicFont()
        let arabicLines = (1...14).map { "اللَّهُ لَا إِلَٰهَ إِلَّا هُوَ الْحَيُّ الْقَيُّومُ لَا تَأْخُذُهُ سِنَةٌ وَلَا نَوْمٌ \($0)" }
        let englishLines = (1...14).map { "Line \($0) meaning." }
        let fit = DuaLayoutFitter.fit(
            arabic: arabicLines.joined(separator: "\n"),
            translation: englishLines.joined(separator: "\n"),
            virtueLine: "Virtue",
            note: "",
            availableWidth: 568,
            availableHeight: 240
        )
        #expect(fit.mode == .flowing)
        #expect(fit.arabicFontSize == 20)
        #expect(fit.hidesTranslationByDefault)
        #expect(fit.parts.count >= 2)
        #expect(fit.parts[0].translation.contains("Line 1 meaning."))
        #expect(!fit.parts[0].translation.contains("Line 14 meaning."))
    }

    @Test("shortDisplaySource prefers displaySource and otherwise shortens multi-reference sources")
    func shortDisplaySourceFormatsCleanly() {
        let explicit = ArabicText.shortDisplaySource(
            displaySource: "Abū Dāwūd 5082 · Ḥasan ṣaḥīḥ",
            source: "Sunan Abī Dāwūd 5082; Musnad Aḥmad 20430",
            grade: "Ḥasan ṣaḥīḥ"
        )
        #expect(explicit == "Abū Dāwūd 5082 · Ḥasan ṣaḥīḥ")

        let shortened = ArabicText.shortDisplaySource(
            displaySource: nil,
            source: "Abū Dāwūd 5082; Aḥmad 20430",
            grade: "Ḥasan ṣaḥīḥ"
        )
        #expect(shortened == "Abū Dāwūd 5082 · Ḥasan ṣaḥīḥ")
    }

    @Test("Set completion records completedAt and supports Continue with dhikr")
    func setCompletionAndDhikrContinuation() throws {
        let finishedAt = Date(timeIntervalSince1970: 1_700_000_000)
        let morning = DuaItem(title: "Morning", arabic: "أَصْبَحْنَا", text: "We have reached the morning.", category: .morning, createdAt: finishedAt)
        let dhikr = DuaItem(title: "Dhikr", arabic: "سُبْحَانَ اللَّهِ", text: "Glory be to Allah.", category: .dhikr, createdAt: finishedAt)

        var sitting = SittingProgress(key: "day|Morning")
        sitting.press(morning, at: finishedAt)

        let planBeforeContinue = TodayPlanner.plan(items: [morning, dhikr], moment: .morning, sitting: sitting)
        #expect(planBeforeContinue.isSetComplete)
        #expect(planBeforeContinue.completedAt == finishedAt)
        #expect(!planBeforeContinue.continuedWithDhikr)

        sitting.continuedWithDhikr = true
        let planAfterContinue = TodayPlanner.plan(items: [morning, dhikr], moment: .morning, sitting: sitting)
        #expect(planAfterContinue.isSetComplete)
        #expect(planAfterContinue.continuedWithDhikr)
        #expect(planAfterContinue.dua?.id == dhikr.id)
    }

    @Test("Per-dua translation visibility override round-trips through JSON")
    func translationOverridePersists() throws {
        let id = UUID()
        var state = AppState(duaItems: [])
        state.translationVisibilityOverrides[id] = true

        let data = try JSONEncoder().encode(state)
        let decoded = try JSONDecoder().decode(AppState.self, from: data)
        #expect(decoded.translationVisibilityOverrides[id] == true)
    }
}
