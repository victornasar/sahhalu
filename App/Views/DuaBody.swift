import AppKit
import SahhaluCore
import SwiftUI

/// Fitting and layout shared by every notebook page that shows one dua (Today and the Istighfar routine).
enum DuaFitting {
    /// Width and height the dua area gets inside the fixed 640×600 window.
    static let width: CGFloat = 568
    static let height: CGFloat = 365

    static func fit(for dua: DuaItem) -> DuaLayoutFit {
        let arabic = ArabicText.breakAtPause(dua.arabic)
        let virtueLine = combinedVirtueLine(virtue: dua.virtue, citation: citation(for: dua))
        return DuaLayoutFitter.fit(
            arabic: arabic,
            translation: dua.text,
            virtueLine: virtueLine,
            note: dua.displayNote,
            verseNumbers: dua.verseNumbers,
            availableWidth: width,
            availableHeight: height
        )
    }

    /// The short citation under the reward line, for example "al-Bukhārī 5009 · Ṣaḥīḥ".
    static func citation(for dua: DuaItem) -> String {
        ArabicText.shortDisplaySource(displaySource: dua.displaySource, source: dua.source, grade: dua.grade)
    }

    static func combinedVirtueLine(virtue: String, citation: String) -> String {
        switch (virtue.isEmpty, citation.isEmpty) {
        case (false, false): return "\(virtue) · \(citation)"
        case (false, true): return virtue
        case (true, false): return citation
        case (true, true): return ""
        }
    }
}

/// One dua, laid out to its fit: Arabic, translation (or Show meaning), reward line, and note when the meaning is shown.
struct DuaBody: View {
    @Environment(AppStore.self) private var store

    let dua: DuaItem
    let fit: DuaLayoutFit
    let partIndex: Int

    var body: some View {
        let part = fit.parts.isEmpty
            ? DuaLayoutPart(arabic: "", translation: dua.text)
            : fit.parts[min(partIndex, fit.parts.count - 1)]
        let citation = DuaFitting.citation(for: dua)

        // When a dua needed shrinking or parts, Show meaning (T) swaps in place — never stacks.
        let swapsInPlace = fit.hidesTranslationByDefault
        let showingMeaning = swapsInPlace
            ? store.translationVisible(for: dua.id, defaultVisible: false)
            : !part.translation.isEmpty

        VStack(alignment: .leading, spacing: 14) {
            if swapsInPlace {
                if showingMeaning {
                    if !part.translation.isEmpty {
                        Text(part.translation)
                            .font(.system(size: 14, weight: .regular))
                            .foregroundStyle(SahhaluTheme.midad)
                            .lineSpacing(4.5)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if !dua.displayNote.isEmpty {
                        Text(dua.displayNote)
                            .font(.caption)
                            .foregroundStyle(SahhaluTheme.graphite.opacity(0.75))
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else if !part.arabic.isEmpty {
                    arabicBlock(part.arabic)
                }

                if !part.translation.isEmpty {
                    Button(showingMeaning ? "Show Arabic (T)" : "Show meaning (T)") {
                        withAnimation(SahhaluTheme.settle) {
                            store.setTranslationVisible(!showingMeaning, for: dua.id)
                        }
                    }
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundStyle(SahhaluTheme.graphite)
                    .keyboardShortcut("t", modifiers: [])
                }
            } else {
                if !part.arabic.isEmpty {
                    arabicBlock(part.arabic)
                }

                if !part.translation.isEmpty {
                    Text(part.translation)
                        .font(.system(size: 14, weight: .regular))
                        .foregroundStyle(SahhaluTheme.graphite)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if !dua.virtue.isEmpty {
                rewardLine(dua: dua, citation: citation)
            } else if !citation.isEmpty {
                Text(citation)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(SahhaluTheme.graphite)
            }

            if !swapsInPlace && showingMeaning && !dua.displayNote.isEmpty {
                Text(dua.displayNote)
                    .font(.caption)
                    .foregroundStyle(SahhaluTheme.graphite.opacity(0.65))
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Lines are right-aligned, one stored phrase per line; Flowing is one justified RTL paragraph. Both use the
    /// same measurement as the fitter, so the frame height matches what is drawn.
    private func arabicBlock(_ text: String) -> some View {
        let justified = fit.mode == .flowing
        let height = DuaLayoutFitter.measureArabicHeight(
            text,
            size: fit.arabicFontSize,
            width: DuaFitting.width,
            justified: justified
        )
        return ArabicParagraphView(text: text, fontSize: fit.arabicFontSize, justified: justified)
            .frame(width: DuaFitting.width, height: height + 6)
    }

    private func rewardLine(dua: DuaItem, citation: String) -> some View {
        let isSunnahOnly = dua.virtueKind == .sunnah
        let dotColor = isSunnahOnly ? SahhaluTheme.graphite.opacity(0.6) : SahhaluTheme.fajr
        let virtueColor = isSunnahOnly ? SahhaluTheme.graphite : SahhaluTheme.midad

        return HStack(alignment: .firstTextBaseline, spacing: 8) {
            Circle()
                .fill(dotColor)
                .frame(width: 6, height: 6)
                .offset(y: -1)
            rewardText(virtue: dua.virtue, virtueColor: virtueColor, citation: citation)
                .font(.system(size: 13, weight: .regular))
                .lineSpacing(3.5)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func rewardText(virtue: String, virtueColor: Color, citation: String) -> Text {
        let base = Text(virtue).foregroundColor(virtueColor)
        guard !citation.isEmpty else { return base }
        let suffix = Text(" · \(citation)").foregroundColor(SahhaluTheme.graphite)
        return Text("\(base)\(suffix)")
    }
}

/// Row of small dots: filled Fajr for finished items, hairline for the rest.
struct ProgressDots: View {
    let completed: Int
    let total: Int

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<total, id: \.self) { index in
                Circle()
                    .fill(index < completed ? SahhaluTheme.fajr : SahhaluTheme.hairline)
                    .frame(width: 5, height: 5)
            }
        }
    }
}

/// The primary action: a hollow Graphite ring that fills Fajr on completion, Paper label, quiet border and hover.
struct DoneButton: View {
    let title: String
    /// True while the press is being acknowledged (the ring fills Fajr).
    let isCompleting: Bool
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(SahhaluTheme.fajr)
                        .opacity(isCompleting ? 1 : 0)
                    Circle()
                        .strokeBorder(
                            isCompleting ? SahhaluTheme.fajr : SahhaluTheme.graphite,
                            lineWidth: 1.25
                        )
                }
                .frame(width: 9, height: 9)
                .animation(.easeInOut(duration: 0.3), value: isCompleting)

                Text(title)
                    .font(.body.weight(.medium))
                Text("↩")
                    .font(.caption)
                    .foregroundStyle(SahhaluTheme.graphite.opacity(0.65))
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(
                isHovered ? Color.white.opacity(0.04) : Color.clear,
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(border, lineWidth: 1)
            )
            .foregroundStyle(SahhaluTheme.midad)
        }
        .buttonStyle(.plain)
        .keyboardShortcut(.return, modifiers: [])
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.16)) {
                isHovered = hovering
            }
        }
    }

    private var border: Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            if appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
                return NSColor(srgbRed: 0x3A / 255.0, green: 0x3A / 255.0, blue: 0x40 / 255.0, alpha: 1)
            }
            return NSColor(SahhaluTheme.hairline)
        })
    }
}

/// Quiet icon button for secondary controls: Graphite at rest, Paper/ink on hover, with tooltip and VoiceOver label.
struct QuietIconButton: View {
    let systemName: String
    let tooltip: String
    let accessibilityLabel: String
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(isHovered ? SahhaluTheme.midad : SahhaluTheme.graphite)
                .frame(minWidth: 22, minHeight: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(tooltip)
        .accessibilityLabel(accessibilityLabel)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.16)) {
                isHovered = hovering
            }
        }
    }
}

/// Renders Arabic as RTL text with the same line spacing the fitter measures. Lines are right-aligned; Flowing is
/// justified (its last line stays right-aligned). Qur'an verse markers `﴿n﴾` are drawn in Graphite.
struct ArabicParagraphView: NSViewRepresentable {
    let text: String
    let fontSize: CGFloat
    let justified: Bool

    final class Coordinator {
        var lastText: String?
        var lastFontSize: CGFloat?
        var lastJustified: Bool?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSTextView {
        let view = NSTextView()
        view.isEditable = false
        view.isSelectable = false
        view.drawsBackground = false
        view.textContainerInset = .zero
        view.textContainer?.lineFragmentPadding = 0
        view.textContainer?.widthTracksTextView = true
        view.isVerticallyResizable = false
        view.isHorizontallyResizable = false
        return view
    }

    func updateNSView(_ textView: NSTextView, context: Context) {
        // Replacing an identical attributed string flashes the text back to the first line.
        let coordinator = context.coordinator
        if coordinator.lastText == text,
           coordinator.lastFontSize == fontSize,
           coordinator.lastJustified == justified {
            return
        }

        let font = NSFont(name: BundledFonts.arabicFamily, size: fontSize) ?? NSFont.systemFont(ofSize: fontSize)
        let style = NSMutableParagraphStyle()
        style.alignment = justified ? .justified : .right
        style.baseWritingDirection = .rightToLeft
        style.lineSpacing = BundledFonts.arabicLineSpacing(size: fontSize)

        let inkColor = NSColor(SahhaluTheme.midad)
        let markerColor = NSColor(SahhaluTheme.graphite)

        let attributed = NSMutableAttributedString(
            string: text,
            attributes: [
                .font: font,
                .foregroundColor: inkColor,
                .paragraphStyle: style,
            ]
        )

        // Color any Qur'an verse-end markers ﴿...﴾ in Graphite.
        let nsString = text as NSString
        var searchRange = NSRange(location: 0, length: nsString.length)
        while searchRange.length > 0 {
            let open = nsString.range(of: "﴿", options: [], range: searchRange)
            guard open.location != NSNotFound else { break }
            let afterOpen = NSRange(location: open.location, length: nsString.length - open.location)
            let close = nsString.range(of: "﴾", options: [], range: afterOpen)
            guard close.location != NSNotFound else { break }
            let markerRange = NSRange(location: open.location, length: close.location + close.length - open.location)
            attributed.addAttribute(.foregroundColor, value: markerColor, range: markerRange)
            let nextLoc = markerRange.location + markerRange.length
            searchRange = NSRange(location: nextLoc, length: nsString.length - nextLoc)
        }

        textView.textStorage?.setAttributedString(attributed)
        coordinator.lastText = text
        coordinator.lastFontSize = fontSize
        coordinator.lastJustified = justified
    }
}
