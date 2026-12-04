import AppKit
import SahhaluCore
import SwiftUI

/// One thing on screen at a time: a quiet notebook page on Paper ground.
struct TodayView: View {
    @Environment(AppStore.self) private var store

    /// Held briefly after a dua finishes so the ring fills Fajr before advancing.
    @State private var justCompletedPlan: TodayPlan?
    @State private var justCompletedAt: Date?
    @State private var lastAdvanceCompletedAt: Date = .distantPast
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
            case .guide:
                GuideView(
                    onBack: {
                        withAnimation(SahhaluTheme.settle) {
                            store.activePage = .today
                        }
                    }
                )
            case .friday:
                FridayView(
                    onBack: {
                        withAnimation(SahhaluTheme.settle) {
                            store.activePage = .today
                        }
                    }
                )
            case .routine:
                RoutineView(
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

    private func todayContent(_ livePlan: TodayPlan) -> some View {
        let plan = justCompletedPlan ?? livePlan
        let isCompleteScreen = plan.isSetComplete && !plan.continuedWithDhikr && justCompletedAt == nil
        let displayedDua = plan.dua
        let fit = displayedDua.map { DuaFitting.fit(for: $0) }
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
                            ProgressDots(completed: plan.completedCount, total: total)
                        } else if isCompleteScreen, plan.completedCount > 1 {
                            ProgressDots(completed: plan.completedCount, total: plan.completedCount)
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
                    DuaBody(dua: dua, fit: fit, partIndex: activePartIndex)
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

                // Quiet footer: three icons with tooltips and hover ink
                HStack(spacing: 18) {
                    QuietIconButton(
                        systemName: "text.alignleft",
                        tooltip: "How to make dua",
                        accessibilityLabel: "How to make dua"
                    ) {
                        withAnimation(SahhaluTheme.settle) {
                            store.activePage = .guide
                        }
                    }

                    QuietIconButton(
                        systemName: "moon.stars",
                        tooltip: "Istighfar routine · ideally after Tahajjud",
                        accessibilityLabel: "Istighfar routine"
                    ) {
                        withAnimation(SahhaluTheme.settle) {
                            store.activePage = .routine
                        }
                    }

                    QuietIconButton(
                        systemName: "sunset",
                        tooltip: "Friday hour",
                        accessibilityLabel: "Friday hour"
                    ) {
                        withAnimation(SahhaluTheme.settle) {
                            store.activePage = .friday
                        }
                    }

                    QuietIconButton(
                        systemName: "book.closed",
                        tooltip: "My duas (\(store.state.duaItems.count))",
                        accessibilityLabel: "My duas (\(store.state.duaItems.count))"
                    ) {
                        withAnimation(SahhaluTheme.settle) {
                            store.activePage = .list
                        }
                    }

                    QuietIconButton(
                        systemName: "calendar",
                        tooltip: "Consistency",
                        accessibilityLabel: "Consistency"
                    ) {
                        withAnimation(SahhaluTheme.settle) {
                            store.activePage = .stats
                        }
                    }

                    Spacer()

                    QuietIconButton(
                        systemName: "gearshape",
                        tooltip: "Settings · ⌘,",
                        accessibilityLabel: "Settings"
                    ) {
                        withAnimation(SahhaluTheme.settle) {
                            store.activePage = .settings
                        }
                    }
                }
            }
            .layoutPriority(1)
        }
        .padding(36)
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
            if hasDua {
                makeDuaButton(plan, isLastPart: isLastPart)
            }

            Spacer()

            QuietIconButton(
                systemName: "arrow.right",
                tooltip: "Next dua · →",
                accessibilityLabel: "Next dua"
            ) {
                clearCompletionBanner()
                withAnimation(SahhaluTheme.settle) {
                    partIndex = 0
                    store.advanceDua()
                }
            }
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
        let isCompleting = justCompletedAt != nil
        let displayedRepeatCount = max(plan.repeatCount, 1)
        let displayedSayings = isCompleting ? displayedRepeatCount : plan.sayingsSoFar

        return HStack(spacing: 12) {
            DoneButton(title: isLastPart ? "Done" : "Next part", isCompleting: isCompleting) {
                if isLastPart {
                    triggerMakeDua(plan)
                } else {
                    withAnimation(SahhaluTheme.settle) {
                        partIndex += 1
                    }
                }
            }

            if displayedRepeatCount > 1 {
                repeatIndicator(sayings: displayedSayings, total: displayedRepeatCount)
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
        let now = Date.now
        // Ignore rapid re-triggers during the completion beat or right as the next dua fades in.
        guard justCompletedAt == nil,
              now.timeIntervalSince(lastAdvanceCompletedAt) > 0.3,
              plan.dua != nil else { return }
        let willFinish = plan.sayingsSoFar + 1 >= max(plan.repeatCount, 1)

        if willFinish {
            advanceTask?.cancel()
            withAnimation(.easeInOut(duration: 0.3)) {
                justCompletedPlan = plan
                justCompletedAt = now
                partIndex = 0
                store.makeDua(at: now)
            }
            advanceTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(600))
                guard !Task.isCancelled else { return }
                withAnimation(SahhaluTheme.settle) {
                    justCompletedPlan = nil
                    justCompletedAt = nil
                    lastAdvanceCompletedAt = .now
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
            justCompletedPlan = nil
            justCompletedAt = nil
            partIndex = 0
        }
    }

    private func clearCompletionBanner() {
        advanceTask?.cancel()
        advanceTask = nil
        justCompletedPlan = nil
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

