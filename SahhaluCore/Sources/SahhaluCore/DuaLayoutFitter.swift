import CoreText
import Foundation

/// How the Arabic text of a dua is laid out on Today.
public enum DuaArabicLayoutMode: Equatable, Sendable {
    /// One stored `\n` phrase per line, right-aligned (28 → 22pt).
    case lines
    /// Whole Arabic as one justified RTL paragraph, wrapping normally (24 → 20pt).
    case flowing
}

/// One rendered page of a dua, with its Arabic text and corresponding translation.
public struct DuaLayoutPart: Equatable, Sendable {
    public let arabic: String
    public let translation: String

    public init(arabic: String, translation: String) {
        self.arabic = arabic
        self.translation = translation
    }
}

/// The layout mode, typography, translation visibility, and part pagination chosen so a dua fits without scrolling.
public struct DuaLayoutFit: Equatable, Sendable {
    public let mode: DuaArabicLayoutMode
    public let arabicFontSize: CGFloat
    /// True when the dua needed shrinking (< 28pt), flowing mode, or parts; translation swaps in place on `T`.
    public let hidesTranslationByDefault: Bool
    /// Almost always 1 part; > 1 only as a last resort if Flowing still doesn't fit at 20pt.
    public let parts: [DuaLayoutPart]

    public init(
        mode: DuaArabicLayoutMode,
        arabicFontSize: CGFloat,
        hidesTranslationByDefault: Bool,
        parts: [DuaLayoutPart]
    ) {
        self.mode = mode
        self.arabicFontSize = arabicFontSize
        self.hidesTranslationByDefault = hidesTranslationByDefault
        self.parts = parts
    }
}

/// Measures a dua with the real Noto Naskh Arabic font so the Today page never scrolls and never jumps.
public enum DuaLayoutFitter {
    /// Step-down sizes for Lines mode (28pt down to 22pt minimum).
    public static let linesSizes: [CGFloat] = [28, 26, 24, 22]
    /// Step-down sizes for Flowing mode (24pt down to 20pt minimum).
    public static let flowingSizes: [CGFloat] = [24, 22, 21, 20]

    public static func fit(
        arabic: String,
        translation: String,
        virtueLine: String,
        note: String,
        verseNumbers: [Int]? = nil,
        availableWidth: CGFloat,
        availableHeight: CGFloat
    ) -> DuaLayoutFit {
        let trimmedArabic = arabic.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedTranslation = translation.trimmingCharacters(in: .whitespacesAndNewlines)
        let storedLines = splitLines(trimmedArabic)
        let lines = displayLines(storedLines, verseNumbers: verseNumbers)

        guard availableWidth > 40, availableHeight > 40, !lines.isEmpty else {
            let fallbackParts: [DuaLayoutPart]
            if !lines.isEmpty {
                fallbackParts = [DuaLayoutPart(arabic: lines.joined(separator: "\n"), translation: trimmedTranslation)]
            } else if !trimmedTranslation.isEmpty {
                fallbackParts = [DuaLayoutPart(arabic: "", translation: trimmedTranslation)]
            } else {
                fallbackParts = []
            }
            return DuaLayoutFit(
                mode: .lines,
                arabicFontSize: linesSizes[0],
                hidesTranslationByDefault: false,
                parts: fallbackParts
            )
        }

        let translationLines = splitLines(trimmedTranslation)
        let hasAlignedTranslations = translationLines.count == storedLines.count

        let rewardHeight = measureSecondaryHeight(
            translation: "",
            virtueLine: virtueLine.trimmingCharacters(in: .whitespacesAndNewlines),
            note: "",
            availableWidth: availableWidth
        )
        // Note is only shown on Today when meaning is shown.
        let meaningAndNoteHeight = trimmedTranslation.isEmpty
            ? 0
            : measureSecondaryHeight(
                translation: trimmedTranslation,
                virtueLine: "",
                note: note.trimmingCharacters(in: .whitespacesAndNewlines),
                availableWidth: availableWidth
            )

        // 1. Lines mode at 28pt with translation stacked below Arabic.
        let defaultSize = linesSizes[0]
        let linesText = lines.joined(separator: "\n")
        if allLinesFitWidth(lines, size: defaultSize, maxWidth: availableWidth) {
            let arabicHeight = measureArabicHeight(linesText, size: defaultSize, width: availableWidth)
            if arabicHeight + meaningAndNoteHeight + rewardHeight <= availableHeight {
                return DuaLayoutFit(
                    mode: .lines,
                    arabicFontSize: defaultSize,
                    hidesTranslationByDefault: false,
                    parts: [DuaLayoutPart(arabic: linesText, translation: trimmedTranslation)]
                )
            }
        }

        // Long dua: hide translation by default (swaps in place on T).
        let hidesTranslation = !trimmedTranslation.isEmpty
        let toggleRowHeight: CGFloat = hidesTranslation ? 28 : 0
        let maxArabicHeight = max(40, availableHeight - rewardHeight - toggleRowHeight)

        // 2. Lines mode (28 -> 26 -> 24 -> 22pt) with translation hidden.
        for size in linesSizes {
            guard allLinesFitWidth(lines, size: size, maxWidth: availableWidth) else { continue }
            if measureArabicHeight(linesText, size: size, width: availableWidth) <= maxArabicHeight {
                return DuaLayoutFit(
                    mode: .lines,
                    arabicFontSize: size,
                    hidesTranslationByDefault: hidesTranslation,
                    parts: [DuaLayoutPart(arabic: linesText, translation: trimmedTranslation)]
                )
            }
        }

        // 3. Flowing mode (24 -> 22 -> 21 -> 20pt): one justified RTL paragraph, wrapping normally.
        let flowingText = lines.joined(separator: " ")
        for size in flowingSizes {
            if measureArabicHeight(flowingText, size: size, width: availableWidth, justified: true) <= maxArabicHeight {
                return DuaLayoutFit(
                    mode: .flowing,
                    arabicFontSize: size,
                    hidesTranslationByDefault: hidesTranslation,
                    parts: [DuaLayoutPart(arabic: flowingText, translation: trimmedTranslation)]
                )
            }
        }

        // 4. Last resort: split greedily into parts at `\n` boundaries at 20pt.
        let floorSize = flowingSizes.last ?? 20
        let parts = paginate(
            lines,
            translationLines: hasAlignedTranslations ? translationLines : nil,
            fallbackTranslation: trimmedTranslation,
            size: floorSize,
            width: availableWidth,
            maxHeight: maxArabicHeight
        )
        return DuaLayoutFit(
            mode: .flowing,
            arabicFontSize: floorSize,
            hidesTranslationByDefault: hidesTranslation,
            parts: parts
        )
    }

    /// Splits stored Arabic (or translation) text on `\n`, trimming blank lines.
    public static func splitLines(_ text: String) -> [String] {
        text
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    /// Adds a verse-end marker `﴿n﴾` to the last line of each Qur'an verse.
    /// `verseNumbers` holds one verse number per stored line; hadith duas pass nil and are returned unchanged.
    public static func displayLines(_ lines: [String], verseNumbers: [Int]?) -> [String] {
        guard let verseNumbers, verseNumbers.count == lines.count else { return lines }
        return lines.indices.map { index in
            let isVerseEnd = index == lines.count - 1 || verseNumbers[index + 1] != verseNumbers[index]
            guard isVerseEnd else { return lines[index] }
            return "\(lines[index]) ﴿\(ArabicText.arabicIndic(verseNumbers[index]))﴾"
        }
    }

    /// Joins lines into one flowing paragraph, with verse markers at verse ends when `verseNumbers` are provided.
    public static func buildFlowingText(lines: [String], verseNumbers: [Int]?) -> String {
        displayLines(lines, verseNumbers: verseNumbers).joined(separator: " ")
    }

    /// Measures Arabic text using Noto Naskh Arabic with `BundledFonts.arabicLineSpacing(size:)`.
    public static func measureArabicHeight(_ text: String, size: CGFloat, width: CGFloat, justified: Bool = false) -> CGFloat {
        let font = CTFontCreateWithName(BundledFonts.arabicFamily as CFString, size, nil)
        let lineSpacing = BundledFonts.arabicLineSpacing(size: size)
        return measureTextHeight(text, font: font, lineSpacing: lineSpacing, width: width, isRTL: true, justified: justified)
    }

    /// Natural single-line width of an Arabic line in Noto Naskh Arabic.
    public static func measureArabicLineWidth(_ line: String, size: CGFloat) -> CGFloat {
        let font = CTFontCreateWithName(BundledFonts.arabicFamily as CFString, size, nil)
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
        ]
        let attributed = NSAttributedString(string: line, attributes: attributes)
        let ctLine = CTLineCreateWithAttributedString(attributed as CFAttributedString)
        return ceil(CGFloat(CTLineGetTypographicBounds(ctLine, nil, nil, nil)))
    }

    private static func allLinesFitWidth(_ lines: [String], size: CGFloat, maxWidth: CGFloat) -> Bool {
        lines.allSatisfy { measureArabicLineWidth($0, size: size) <= maxWidth }
    }

    /// Greedily packs display lines into parts so each part fits within `maxHeight` in flowing layout.
    private static func paginate(
        _ lines: [String],
        translationLines: [String]?,
        fallbackTranslation: String,
        size: CGFloat,
        width: CGFloat,
        maxHeight: CGFloat
    ) -> [DuaLayoutPart] {
        var groups: [[Int]] = []
        var current: [Int] = []

        for index in lines.indices {
            if current.isEmpty {
                current = [index]
                continue
            }
            let candidate = (current + [index]).map { lines[$0] }.joined(separator: " ")
            if measureArabicHeight(candidate, size: size, width: width, justified: true) <= maxHeight {
                current.append(index)
            } else {
                groups.append(current)
                current = [index]
            }
        }
        if !current.isEmpty {
            groups.append(current)
        }

        return groups.map { indices in
            let arabic = indices.map { lines[$0] }.joined(separator: " ")
            let translation: String
            if let translationLines {
                translation = indices.compactMap { $0 < translationLines.count ? translationLines[$0] : nil }
                    .joined(separator: "\n")
            } else {
                translation = fallbackTranslation
            }
            return DuaLayoutPart(arabic: arabic, translation: translation)
        }
    }

    private static func measureSecondaryHeight(
        translation: String,
        virtueLine: String,
        note: String,
        availableWidth: CGFloat
    ) -> CGFloat {
        var height: CGFloat = 0
        if !translation.isEmpty {
            let font = CTFontCreateUIFontForLanguage(.system, 14, nil) ?? CTFontCreateWithName("Helvetica" as CFString, 14, nil)
            height += measureTextHeight(translation, font: font, lineSpacing: 4, width: availableWidth, isRTL: false, justified: false) + 14
        }
        if !virtueLine.isEmpty {
            let font = CTFontCreateUIFontForLanguage(.system, 13, nil) ?? CTFontCreateWithName("Helvetica" as CFString, 13, nil)
            height += measureTextHeight(virtueLine, font: font, lineSpacing: 3.5, width: max(40, availableWidth - 14), isRTL: false, justified: false) + 14
        }
        if !note.isEmpty {
            let font = CTFontCreateUIFontForLanguage(.system, 11, nil) ?? CTFontCreateWithName("Helvetica" as CFString, 11, nil)
            height += measureTextHeight(note, font: font, lineSpacing: 3, width: availableWidth, isRTL: false, justified: false) + 12
        }
        return height
    }

    private static func measureTextHeight(
        _ text: String,
        font: CTFont,
        lineSpacing: CGFloat,
        width: CGFloat,
        isRTL: Bool,
        justified: Bool
    ) -> CGFloat {
        var spacing = lineSpacing
        var direction: CTWritingDirection = isRTL ? .rightToLeft : .natural
        var alignment: CTTextAlignment = justified ? .justified : (isRTL ? .right : .natural)

        let settings: [CTParagraphStyleSetting] = [
            CTParagraphStyleSetting(
                spec: .lineSpacingAdjustment,
                valueSize: MemoryLayout<CGFloat>.size,
                value: &spacing
            ),
            CTParagraphStyleSetting(
                spec: .baseWritingDirection,
                valueSize: MemoryLayout<CTWritingDirection>.size,
                value: &direction
            ),
            CTParagraphStyleSetting(
                spec: .alignment,
                valueSize: MemoryLayout<CTTextAlignment>.size,
                value: &alignment
            ),
        ]
        let paragraphStyle = CTParagraphStyleCreate(settings, settings.count)
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTParagraphStyleAttributeName as String): paragraphStyle,
        ]
        let attributed = NSAttributedString(string: text, attributes: attributes)
        let framesetter = CTFramesetterCreateWithAttributedString(attributed as CFAttributedString)
        let constraint = CGSize(width: width, height: .greatestFiniteMagnitude)
        let suggested = CTFramesetterSuggestFrameSizeWithConstraints(
            framesetter,
            CFRange(location: 0, length: attributed.length),
            nil,
            constraint,
            nil
        )
        return ceil(suggested.height)
    }
}
