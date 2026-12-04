import SwiftUI
import SahhaluCore

/// One thing on screen at a time: a quiet notebook page on Paper ground.
struct TodayView: View {
    @Environment(AppStore.self) private var store

    /// Held briefly after a dua finishes so the quiet "Made dua · time · Undo" line shows before moving on.
    @State private var justCompletedDua: DuaItem?
    @State private var justCompletedAt: Date?
    @State private var advanceTask: Task<Void, Never>?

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
        .frame(width: 600, height: 470, alignment: .topLeading)
        .background(SahhaluTheme.paper)
    }

    /// Re-reads the clock every minute, so the page moves on when the part of the day changes.
    private var todayPage: some View {
        TimelineView(.everyMinute) { _ in
            todayContent(store.todayPlan)
        }
    }

    private func todayContent(_ plan: TodayPlan) -> some View {
        let displayedDua = justCompletedDua ?? plan.dua

        return VStack(alignment: .leading, spacing: 0) {
            // Header: D mark + moment label (with progress dots) on the left; date (or "Welcome back") on the right
            HStack(alignment: .top, spacing: 12) {
                SahhaluMark()
                    .frame(height: 24)
                VStack(alignment: .leading, spacing: 5) {
                    Text(momentLabel(plan))
                        .font(.subheadline)
                        .foregroundStyle(SahhaluTheme.graphite)
                    if !plan.isFallback, let total = plan.sittingTotal, total > 1 {
                        progressDots(completed: plan.completedCount, total: total)
                    }
                }
                Spacer()
                Text(headerLabel)
                    .font(.subheadline)
                    .foregroundStyle(SahhaluTheme.graphite)
            }
            .padding(.bottom, 10)

            // Centerpiece: only the dua scrolls, with soft fades top and bottom.
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    if plan.moment == .beforeSleep {
                        Text("Working late? These are for when you lie down.")
                            .font(.caption)
                            .foregroundStyle(SahhaluTheme.graphite)
                    }
                    if let dua = displayedDua {
                        duaBlock(dua)
                    } else {
                        emptyBlock
                    }
                }
                .padding(.vertical, 14)
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .clipped()
            .mask(
                VStack(spacing: 0) {
                    LinearGradient(
                        colors: [.clear, .black],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 14)
                    Color.black
                    LinearGradient(
                        colors: [.black, .clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 14)
                }
            )

            // Action area: show either the quiet done line with Undo, or the Made dua button — never both.
            VStack(alignment: .leading, spacing: 10) {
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
                    } else if displayedDua != nil {
                        makeDuaButton(plan)
                    }

                    Spacer()

                    Button {
                        clearCompletionBanner()
                        withAnimation(SahhaluTheme.settle) {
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

    private func duaBlock(_ dua: DuaItem) -> some View {
        let arabicSize = CGFloat(ArabicText.fontSize(for: dua.arabic))
        let citation = ArabicText.citationLine(source: dua.source, grade: dua.grade)

        return VStack(alignment: .leading, spacing: 14) {
            if !dua.arabic.isEmpty {
                // Arabic reads right to left: trailing alignment, no layout-direction override
                // (overriding direction flips .trailing to the left edge).
                Text(ArabicText.breakAtPause(dua.arabic))
                    .font(SahhaluTheme.arabicFont(size: arabicSize))
                    .lineSpacing(SahhaluTheme.arabicLineSpacing(size: arabicSize))
                    .foregroundStyle(SahhaluTheme.midad)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !dua.text.isEmpty {
                Text(dua.text)
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(SahhaluTheme.graphite)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !dua.virtue.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Circle()
                        .fill(SahhaluTheme.fajr)
                        .frame(width: 6, height: 6)
                        .offset(y: -1)
                    Text(dua.virtue)
                        .font(.system(size: 13.5, weight: .regular))
                        .foregroundStyle(SahhaluTheme.midad)
                        .lineSpacing(3.5)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if !citation.isEmpty {
                Text(citation)
                    .font(.caption)
                    .foregroundStyle(SahhaluTheme.graphite.opacity(0.8))
            }

            if !dua.note.isEmpty {
                Text(dua.note)
                    .font(.caption)
                    .foregroundStyle(SahhaluTheme.graphite.opacity(0.65))
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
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
    }

    private func makeDuaButton(_ plan: TodayPlan) -> some View {
        HStack(spacing: 10) {
            Button {
                triggerMakeDua(plan)
            } label: {
                HStack(spacing: 8) {
                    Circle()
                        .fill(SahhaluTheme.midad.opacity(0.25))
                        .frame(width: 8, height: 8)
                    Text("Made dua")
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

            if plan.repeatCount > 1 && plan.sayingsSoFar > 0 {
                Text("\(plan.sayingsSoFar) of \(plan.repeatCount)")
                    .font(.footnote)
                    .foregroundStyle(SahhaluTheme.graphite)
            }
        }
    }

    private func triggerMakeDua(_ plan: TodayPlan) {
        let current = plan.dua
        let now = Date.now
        let finished = store.makeDua(at: now)
        guard finished else { return }

        advanceTask?.cancel()
        withAnimation(SahhaluTheme.settle) {
            justCompletedDua = current
            justCompletedAt = now
        }
        advanceTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1200))
            guard !Task.isCancelled else { return }
            withAnimation(SahhaluTheme.settle) {
                justCompletedDua = nil
                justCompletedAt = nil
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
        }
    }

    private func clearCompletionBanner() {
        advanceTask?.cancel()
        advanceTask = nil
        justCompletedDua = nil
        justCompletedAt = nil
    }

    /// "Morning · 3 of 9" while a sitting is under way; the part of the day alone once all-day dhikr is showing.
    private func momentLabel(_ plan: TodayPlan) -> String {
        guard !plan.isFallback, let position = plan.position, let total = plan.sittingTotal else {
            return plan.moment.label
        }
        return "\(plan.moment.label) · \(position) of \(total)"
    }

    private var headerLabel: String {
        if store.isReturningAfterGap {
            return "Welcome back"
        }
        return HeaderDateFormatter.format(.now)
    }
}
