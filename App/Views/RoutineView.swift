import SahhaluCore
import SwiftUI

/// The personal Istighfar and dua routine: its own page behind a footer icon, one dua at a time in notebook order.
/// Progress is kept per calendar day, so each new day starts again.
struct RoutineView: View {
    @Environment(AppStore.self) private var store

    var onBack: () -> Void

    /// Held briefly after a dua is finished so the header and the ring stay in step before the next dua appears.
    @State private var frozenPlan: RoutinePlan?
    @State private var frozenDua: DuaItem?
    @State private var partIndex = 0
    @State private var advanceTask: Task<Void, Never>?

    var body: some View {
        TimelineView(.everyMinute) { _ in
            routineContent(frozenPlan ?? store.routinePlan)
        }
        .padding(36)
    }

    private func routineContent(_ plan: RoutinePlan) -> some View {
        let showsComplete = plan.isComplete && frozenDua == nil
        let shown = frozenDua ?? plan.dua
        let fit = shown.map { DuaFitting.fit(for: $0) }
        let totalParts = max(fit?.parts.count ?? 1, 1)
        let activePart = min(partIndex, totalParts - 1)
        let isLastPart = activePart >= totalParts - 1

        return VStack(alignment: .leading, spacing: 0) {
            header

            progressRow(plan: plan, showsComplete: showsComplete, totalParts: totalParts, activePart: activePart)
                .padding(.bottom, 10)

            Group {
                if plan.total == 0 {
                    emptyBlock
                } else if showsComplete {
                    completeBlock
                } else if let dua = shown, let fit {
                    DuaBody(dua: dua, fit: fit, partIndex: activePart)
                        .id("\(dua.id)-\(activePart)")
                        .transition(.opacity)
                } else {
                    emptyBlock
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .clipped()

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 14) {
                    if let dua = shown, !showsComplete {
                        DoneButton(title: isLastPart ? "Done" : "Next part", isCompleting: frozenDua != nil) {
                            if isLastPart {
                                finish(dua, plan: plan)
                            } else {
                                withAnimation(SahhaluTheme.settle) {
                                    partIndex += 1
                                }
                            }
                        }
                    }

                    Spacer()

                    if store.canUndoRoutine {
                        QuietIconButton(
                            systemName: "arrow.uturn.backward",
                            tooltip: "Undo last",
                            accessibilityLabel: "Undo last"
                        ) {
                            undo()
                        }
                    }
                }

                if let error = store.saveError {
                    Text("Couldn't save: \(error)")
                        .font(.footnote)
                        .foregroundStyle(SahhaluTheme.graphite)
                }
            }
            .padding(.top, 8)
            .layoutPriority(1)
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            Button {
                onBack()
            } label: {
                HStack(spacing: 4) {
                    Text("←")
                    Text("Today")
                }
                .font(.footnote)
                .foregroundStyle(SahhaluTheme.graphite)
                .padding(.vertical, 6)
                .padding(.trailing, 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.escape, modifiers: [])

            Spacer()

            Text("Istighfar routine")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(SahhaluTheme.midad)

            Spacer()

            // Balances ← Today so the title sits optically centered
            Text("← Today")
                .font(.footnote)
                .padding(.vertical, 6)
                .padding(.trailing, 12)
                .opacity(0)
        }
        .padding(.bottom, 16)
    }

    private func progressRow(plan: RoutinePlan, showsComplete: Bool, totalParts: Int, activePart: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                if plan.total > 0 {
                    ProgressDots(completed: plan.completedCount, total: plan.total)
                    Text(progressText(plan: plan, showsComplete: showsComplete))
                        .font(.subheadline)
                        .foregroundStyle(SahhaluTheme.graphite)
                }
                if !showsComplete, totalParts > 1 {
                    Text("Part \(activePart + 1)/\(totalParts)")
                        .font(.caption)
                        .foregroundStyle(SahhaluTheme.graphite)
                }
            }
            Text("Best in the last third of the night, but any time works.")
                .font(.caption)
                .foregroundStyle(SahhaluTheme.graphite.opacity(0.85))
        }
    }

    private func progressText(plan: RoutinePlan, showsComplete: Bool) -> String {
        if showsComplete { return "\(plan.total) of \(plan.total)" }
        return "\(plan.position ?? plan.total) of \(plan.total)"
    }

    private var completeBlock: some View {
        VStack(alignment: .center, spacing: 14) {
            Text("الْحَمْدُ لِلَّهِ")
                .font(SahhaluTheme.arabicFont(size: 32))
                .foregroundStyle(SahhaluTheme.midad)
                .lineSpacing(BundledFonts.arabicLineSpacing(size: 32))

            Text("Your Istighfar routine is complete")
                .font(.system(size: 16, weight: .regular))
                .foregroundStyle(SahhaluTheme.midad)

            Text("It starts again tomorrow.")
                .font(.footnote)
                .foregroundStyle(SahhaluTheme.graphite)
        }
        .frame(maxWidth: .infinity)
    }

    private var emptyBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Your routine's duas will appear here.")
                .font(.title2.weight(.regular))
                .foregroundStyle(SahhaluTheme.midad)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func finish(_ dua: DuaItem, plan: RoutinePlan) {
        // Ignore a repeat press during the completion beat.
        guard frozenDua == nil else { return }
        advanceTask?.cancel()
        withAnimation(.easeInOut(duration: 0.3)) {
            frozenPlan = plan
            frozenDua = dua
            partIndex = 0
        }
        store.makeRoutineDua(dua.id, at: .now)
        advanceTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            withAnimation(SahhaluTheme.settle) {
                frozenPlan = nil
                frozenDua = nil
            }
        }
    }

    private func undo() {
        advanceTask?.cancel()
        advanceTask = nil
        withAnimation(SahhaluTheme.settle) {
            frozenPlan = nil
            frozenDua = nil
            partIndex = 0
            store.undoRoutinePress()
        }
    }
}
