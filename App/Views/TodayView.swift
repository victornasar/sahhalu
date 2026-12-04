import AppKit
import SahhaluCore
import SwiftUI

/// One thing on screen at a time: a quiet notebook page on Paper ground.
struct TodayView: View {
    @Environment(AppStore.self) private var store

    /// Held briefly after a dua finishes so the quiet "Made dua · time · Undo" line shows before moving on.
    @State private var justCompletedDua: DuaItem?
    @State private var justCompletedAt: Date?
    @State private var advanceTask: Task<Void, Never>?
    /// Current part index when a long dua is split into parts at `\n` boundaries.
    @State private var partIndex: Int = 0

    var body: some View {
        Group {
            switch store.activePage {
            case .today:
                todayPage
            case .list:
                DuaListView(
                    onBack: {
                        withAnimation(SahhaluTheme.settle) {
                            store.activePage = .today
                        }
                    }
                )
            case .stats:
                StatsView(
                    onBack: {
                        withAnimation(SahhaluTheme.settle) {
                            store.activePage = .today
                        }
                    }
                )
            case .settings:
                SettingsView(
                    onBack: {
                        withAnimation(SahhaluTheme.settle) {
                            store.activePage = .today
                        }
                    }
                )
            }
        }
        .frame(width: 640, height: 600, alignment: .topLeading)
        .background(SahhaluTheme.paper)
        .background(MainWindowConfigurator())
    }

    /// Re-reads the clock every minute, so the page moves on when the part of the day changes.
    private var todayPage: some View {
        TimelineView(.everyMinute) { _ in
            todayContent(store.todayPlan)
        }
    }

    private func todayContent(_ plan: TodayPlan) -> some View {
        let isCompleteScreen = plan.isSetComplete && !plan.continuedWithDhikr && justCompletedAt == nil
        let displayedDua = justCompletedDua ?? plan.dua
        let fit = displayedDua.map { computeFit(for: $0, plan: plan) }
        let totalParts = max(fit?.parts.count ?? 1, 1)
        let activePartIndex = min(partIndex, totalParts - 1)

        return VStack(alignment: .leading, spacing: 0) {
            // Header: fixed height + layoutPriority(1) so it never gets squeezed.
            HStack(alignment: .top, spacing: 12) {
                SahhaluMark()
                    .frame(height: 24)
                VStack(alignment: .leading, spacing: 5) {
                    Text(headerTitle(plan: plan, isCompleteScreen: isCompleteScreen))
                        .font(.subheadline)
                        .foregroundStyle(SahhaluTheme.graphite)
                        .lineLimit(1)
                    HStack(spacing: 8) {
                        if !plan.isFallback, let total = plan.sittingTotal, total > 1 {
                            progressDots(completed: plan.completedCount, total: total)
                        } else if isCompleteScreen, plan.completedCount > 1 {
                            progressDots(completed: plan.completedCount, total: plan.completedCount)
                        }
                        if !isCompleteScreen, totalParts > 1 {
                            Text("Part \(activePartIndex + 1)/\(totalParts)")
                                .font(.caption)
                                .foregroundStyle(SahhaluTheme.graphite)
                        }
                    }
                }
                Spacer()
                Text(headerLabel)
                    .font(.subheadline)
                    .foregroundStyle(SahhaluTheme.graphite)
                    .lineLimit(1)
            }
            .frame(height: 44, alignment: .top)
            .padding(.bottom, 10)
            .layoutPriority(1)

            // Centerpiece: fills remaining height, vertically centred, clipped so it never pushes the bottom bar.
            Group {
                if isCompleteScreen {
                    completeBlock(plan)
                } else if let dua = displayedDua, let fit {
                    fittedDuaBlock(dua, fit: fit, partIndex: activePartIndex)
                        .id("\(dua.id)-\(activePartIndex)")
                        .transition(.opacity)
                } else {
                    emptyBlock
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .clipped()

            // Bottom bar (action row + divider + footer): fixed height + layoutPriority(1), always visible.
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 10) {
                    if isCompleteScreen {
                        completeActionRow
                    } else {
                        activeActionRow(
                            plan: plan,
                            hasDua: displayedDua != nil,
                            isLastPart: activePartIndex >= totalParts - 1
                        )
                    }

                    if let error = store.saveError {
                        Text("Couldn't save: \(error)")
                            .font(.footnote)
                            .foregroundStyle(SahhaluTheme.graphite)
                    }
                }
                .padding(.top, 8)

                Rectangle()
                    .fill(SahhaluTheme.hairline)
                    .frame(height: 1)
                    .padding(.top, 18)
                    .padding(.bottom, 16)

                // Quiet footer
                HStack(spacing: 18) {
                    Button("My duas (\(store.state.duaItems.count))") {
                        withAnimation(SahhaluTheme.settle) {
                            store.activePage = .list
                        }
                    }
                    .buttonStyle(.plain)
                    .font(.footnote)
                    .foregroundStyle(SahhaluTheme.graphite)

                    Button("Consistency") {
                        withAnimation(SahhaluTheme.settle) {
                            store.activePage = .stats
                        }
                    }
                    .buttonStyle(.plain)
                    .font(.footnote)
                    .foregroundStyle(SahhaluTheme.graphite)

                    Spacer()

                    Button("Settings") {
                        withAnimation(SahhaluTheme.settle) {
                            store.activePage = .settings
                        }
                    }
                    .buttonStyle(.plain)
                    .font(.footnote)
                    .foregroundStyle(SahhaluTheme.graphite)
                }
            }
            .layoutPriority(1)
        }
        .padding(36)
    }

    private func progressDots(completed: Int, total: Int) -> some View {
        HStack(spacing: 4) {
            ForEach(0..<total, id: \.self) { index in
                Circle()
                    .fill(index < completed ? SahhaluTheme.fajr : SahhaluTheme.hairline)
                    .frame(width: 5, height: 5)
            }
        }
    }

    private func computeFit(for dua: DuaItem, plan: TodayPlan) -> DuaLayoutFit {
        let arabic = ArabicText.breakAtPause(dua.arabic)
        let citation = ArabicText.shortDisplaySource(
            displaySource: dua.displaySource,
            source: dua.source,
            grade: dua.grade
        )
        let virtueLine = combinedVirtueLine(virtue: dua.virtue, citation: citation)
        return DuaLayoutFitter.fit(
            arabic: arabic,
            translation: dua.text,
            virtueLine: virtueLine,
            note: dua.note,
            verseNumbers: dua.verseNumbers,
            availableWidth: 568,
            availableHeight: 365
        )
    }

    private func fittedDuaBlock(_ dua: DuaItem, fit: DuaLayoutFit, partIndex: Int) -> some View {
        let part = fit.parts.isEmpty
            ? DuaLayoutPart(arabic: "", translation: dua.text)
            : fit.parts[min(partIndex, fit.parts.count - 1)]
        let citation = ArabicText.shortDisplaySource(
            displaySource: dua.displaySource,
            source: dua.source,
            grade: dua.grade
        )

        // When a dua needed shrinking or parts, Show meaning (T) swaps in place — never stacks.
        let swapsInPlace = fit.hidesTranslationByDefault
        let showingMeaning = swapsInPlace
            ? store.translationVisible(for: dua.id, defaultVisible: false)
            : !part.translation.isEmpty

        return VStack(alignment: .leading, spacing: 14) {
            if swapsInPlace {
                if showingMeaning {
                    if !part.translation.isEmpty {
                        Text(part.translation)
                            .font(.system(size: 14, weight: .regular))
                            .foregroundStyle(SahhaluTheme.midad)
                            .lineSpacing(4.5)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if !dua.note.isEmpty {
                        Text(dua.note)
                            .font(.caption)
                            .foregroundStyle(SahhaluTheme.graphite.opacity(0.75))
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else if !part.arabic.isEmpty {
                    arabicBlock(part.arabic, fit: fit)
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
                    arabicBlock(part.arabic, fit: fit)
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

            if !swapsInPlace && showingMeaning && !dua.note.isEmpty {
                Text(dua.note)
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
    private func arabicBlock(_ text: String, fit: DuaLayoutFit) -> some View {
        let justified = fit.mode == .flowing
        let height = DuaLayoutFitter.measureArabicHeight(
            text,
            size: fit.arabicFontSize,
            width: 568,
            justified: justified
        )
        return ArabicParagraphView(text: text, fontSize: fit.arabicFontSize, justified: justified)
            .frame(width: 568, height: height + 6)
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
        return base + Text(" · \(citation)").foregroundColor(SahhaluTheme.graphite)
    }

    private func combinedVirtueLine(virtue: String, citation: String) -> String {
        switch (virtue.isEmpty, citation.isEmpty) {
        case (false, false): return "\(virtue) · \(citation)"
        case (false, true): return virtue
        case (true, false): return citation
        case (true, true): return ""
        }
    }

    private func completeBlock(_ plan: TodayPlan) -> some View {
        VStack(alignment: .center, spacing: 14) {
            Text("الْحَمْدُ لِلَّهِ")
                .font(SahhaluTheme.arabicFont(size: 32))
                .foregroundStyle(SahhaluTheme.midad)
                .lineSpacing(BundledFonts.arabicLineSpacing(size: 32))

            Text("Your \(plan.moment.rawValue.lowercased()) duas are complete")
                .font(.system(size: 16, weight: .regular))
                .foregroundStyle(SahhaluTheme.midad)

            if let completedAt = plan.completedAt {
                Text(completedAt.formatted(date: .omitted, time: .shortened))
                    .font(.footnote)
                    .foregroundStyle(SahhaluTheme.graphite)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var completeActionRow: some View {
        HStack(spacing: 14) {
            Button {
                NSApp.keyWindow?.close()
            } label: {
                Text("Close (esc)")
                    .font(.footnote)
                    .foregroundStyle(SahhaluTheme.graphite)
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.escape, modifiers: [])

            Spacer()

            Button {
                withAnimation(SahhaluTheme.settle) {
                    store.continueWithDhikr()
                }
            } label: {
                HStack(spacing: 4) {
                    Text("Continue with dhikr")
                    Text("→")
                }
                .font(.footnote.weight(.medium))
                .foregroundStyle(SahhaluTheme.midad)
            }
            .buttonStyle(.plain)
        }
    }

    private func activeActionRow(plan: TodayPlan, hasDua: Bool, isLastPart: Bool) -> some View {
        HStack(spacing: 14) {
            if let completedAt = justCompletedAt {
                HStack(spacing: 8) {
                    Circle()
                        .fill(SahhaluTheme.fajr)
                        .frame(width: 8, height: 8)
                    Text("Made dua · \(completedAt.formatted(date: .omitted, time: .shortened))")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(SahhaluTheme.graphite)
                    Button("Undo") {
                        undoJustCompleted()
                    }
                    .buttonStyle(.plain)
                    .font(.footnote)
                    .foregroundStyle(SahhaluTheme.graphite)
                    .padding(.leading, 4)
                }
            } else if hasDua {
                makeDuaButton(plan, isLastPart: isLastPart)
            }

            Spacer()

            Button {
                clearCompletionBanner()
                withAnimation(SahhaluTheme.settle) {
                    partIndex = 0
                    store.advanceDua()
                }
            } label: {
                HStack(spacing: 4) {
                    Text("Next dua")
                    Text("→")
                }
                .font(.footnote)
                .foregroundStyle(SahhaluTheme.graphite)
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.rightArrow, modifiers: [])
        }
    }

    private var emptyBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("A quiet moment for dua.")
                .font(.title2.weight(.regular))
                .foregroundStyle(SahhaluTheme.midad)
            Text("No words needed.")
                .font(.body)
                .foregroundStyle(SahhaluTheme.graphite)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func makeDuaButton(_ plan: TodayPlan, isLastPart: Bool) -> some View {
        HStack(spacing: 12) {
            Button {
                if isLastPart {
                    triggerMakeDua(plan)
                } else {
                    withAnimation(SahhaluTheme.settle) {
                        partIndex += 1
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    Circle()
                        .fill(SahhaluTheme.midad.opacity(0.25))
                        .frame(width: 8, height: 8)
                    Text(isLastPart ? "Made dua" : "Next part")
                        .font(.body.weight(.medium))
                    Text("↩")
                        .font(.caption)
                        .foregroundStyle(SahhaluTheme.graphite.opacity(0.65))
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(
                    SahhaluTheme.paperElevated,
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(SahhaluTheme.hairline, lineWidth: 1)
                )
                .foregroundStyle(SahhaluTheme.midad)
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.return, modifiers: [])

            if plan.repeatCount > 1 {
                repeatIndicator(sayings: plan.sayingsSoFar, total: plan.repeatCount)
            }
        }
    }

    private func repeatIndicator(sayings: Int, total: Int) -> some View {
        let pipCount = min(total, 10)
        let filledPips = total <= 10
            ? sayings
            : Int((Double(sayings) / Double(total) * Double(pipCount)).rounded(.down))

        return HStack(spacing: 8) {
            HStack(spacing: 4) {
                ForEach(0..<pipCount, id: \.self) { index in
                    Circle()
                        .fill(index < filledPips ? SahhaluTheme.fajr : SahhaluTheme.hairline)
                        .frame(width: 5, height: 5)
                }
            }
            Text("\(sayings) of \(total)")
                .font(.footnote)
                .foregroundStyle(SahhaluTheme.graphite)
        }
    }

    private func triggerMakeDua(_ plan: TodayPlan) {
        guard justCompletedAt == nil, let current = plan.dua else { return }
        let now = Date.now
        let willFinish = plan.sayingsSoFar + 1 >= max(plan.repeatCount, 1)

        if willFinish {
            advanceTask?.cancel()
            withAnimation(SahhaluTheme.settle) {
                justCompletedDua = current
                justCompletedAt = now
                partIndex = 0
                store.makeDua(at: now)
            }
            advanceTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(1200))
                guard !Task.isCancelled else { return }
                withAnimation(SahhaluTheme.settle) {
                    justCompletedDua = nil
                    justCompletedAt = nil
                }
            }
        } else {
            withAnimation(SahhaluTheme.settle) {
                partIndex = 0
                store.makeDua(at: now)
            }
        }
    }

    private func undoJustCompleted() {
        advanceTask?.cancel()
        advanceTask = nil
        withAnimation(SahhaluTheme.settle) {
            store.undoDuaToday()
            justCompletedDua = nil
            justCompletedAt = nil
            partIndex = 0
        }
    }

    private func clearCompletionBanner() {
        advanceTask?.cancel()
        advanceTask = nil
        justCompletedDua = nil
        justCompletedAt = nil
    }

    private func headerTitle(
        plan: TodayPlan,
        isCompleteScreen: Bool
    ) -> String {
        let momentName = plan.moment == .beforeSleep
            ? "Before sleep · working late"
            : plan.moment.rawValue
        if isCompleteScreen {
            return momentName
        }
        if !plan.isFallback, let position = plan.position, let total = plan.sittingTotal {
            return "\(momentName) · \(position) of \(total)"
        }
        return momentName
    }

    private var headerLabel: String {
        if store.isReturningAfterGap {
            return "Welcome back"
        }
        return HeaderDateFormatter.format(.now)
    }
}

/// Disables window resizing and full-screen mode on the main Sahhalu window.
private struct MainWindowConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { [weak view] in
            guard let window = view?.window else { return }
            window.styleMask.remove(.resizable)
            window.collectionBehavior.remove(.fullScreenPrimary)
            window.collectionBehavior.insert(.fullScreenNone)
            window.standardWindowButton(.zoomButton)?.isEnabled = false
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}

/// Renders Arabic as RTL text with the same line spacing the fitter measures. Lines are right-aligned; Flowing is
/// justified (its last line stays right-aligned). Qur'an verse markers `﴿n﴾` are drawn in Graphite.
private struct ArabicParagraphView: NSViewRepresentable {
    let text: String
    let fontSize: CGFloat
    let justified: Bool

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
    }
}
