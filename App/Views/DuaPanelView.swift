import AppKit
import SahhaluCore
import SwiftUI

/// Compact notebook panel shared by the menu bar popover and the floating hotkey/wake panel.
struct DuaPanelView: View {
    @Environment(AppStore.self) private var store

    var showMenuFooter: Bool = true
    var onUserInteraction: (() -> Void)? = nil
    var onDismiss: () -> Void = {}

    @State private var justMadeDua = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if justMadeDua {
                acknowledgementBody
            } else {
                duaBody
            }

            if showMenuFooter {
                Rectangle()
                    .fill(SahhaluTheme.hairline)
                    .frame(height: 1)
                    .padding(.top, 16)
                    .padding(.bottom, 12)

                HStack(spacing: 14) {
                    Button("Open Sahhalu") {
                        onDismiss()
                        store.showMainWindow()
                    }
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundStyle(SahhaluTheme.graphite)

                    Button("Settings") {
                        onDismiss()
                        store.openSettingsPage()
                    }
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundStyle(SahhaluTheme.graphite)

                    Spacer()

                    Button("Quit") {
                        NSApp.terminate(nil)
                    }
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundStyle(SahhaluTheme.graphite.opacity(0.75))
                }
            }
        }
        .padding(22)
        .frame(width: 380, alignment: .leading)
        .background(SahhaluTheme.paper)
        .contentShape(Rectangle())
        .onTapGesture {
            onUserInteraction?()
        }
        .onAppear {
            justMadeDua = false
        }
    }

    // MARK: - Dua view

    private var duaBody: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let dua = store.featuredDua {
                if !dua.arabic.isEmpty {
                    Text(ArabicText.breakAtPause(dua.arabic))
                        .font(SahhaluTheme.arabicFont(size: 24))
                        .lineSpacing(SahhaluTheme.arabicLineSpacing(size: 24))
                        .foregroundStyle(SahhaluTheme.midad)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }

                if !dua.text.isEmpty {
                    Text(dua.text)
                        .font(.system(size: 13.5, weight: .regular))
                        .foregroundStyle(SahhaluTheme.graphite)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if !dua.source.isEmpty || dua.category != nil {
                    HStack(spacing: 6) {
                        if !dua.source.isEmpty {
                            Text(dua.source)
                                .font(.caption)
                                .foregroundStyle(SahhaluTheme.graphite.opacity(0.8))
                        }
                        if let category = dua.category {
                            if !dua.source.isEmpty {
                                Text("·")
                                    .font(.caption)
                                    .foregroundStyle(SahhaluTheme.graphite.opacity(0.45))
                            }
                            Text(category.label)
                                .font(.caption)
                                .foregroundStyle(SahhaluTheme.graphite.opacity(0.8))
                        }
                    }
                }
            } else {
                Text("A quiet moment for dua.")
                    .font(.headline.weight(.regular))
                    .foregroundStyle(SahhaluTheme.midad)
            }

            HStack(spacing: 10) {
                Button {
                    triggerMakeDua()
                } label: {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(store.duaMadeToday ? SahhaluTheme.fajr : SahhaluTheme.midad.opacity(0.25))
                            .frame(width: 7, height: 7)
                        Text(panelMadeLabel)
                            .font(.subheadline.weight(.medium))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(
                        store.duaMadeToday ? SahhaluTheme.fajrTint : SahhaluTheme.paperElevated,
                        in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(
                                store.duaMadeToday ? SahhaluTheme.fajr.opacity(0.45) : SahhaluTheme.hairline,
                                lineWidth: 1
                            )
                    )
                    .foregroundStyle(store.duaMadeToday ? SahhaluTheme.fajr : SahhaluTheme.midad)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.return, modifiers: [])

                Spacer()

                Button {
                    onUserInteraction?()
                    withAnimation(SahhaluTheme.settle) {
                        store.advanceDua()
                    }
                } label: {
                    Image(systemName: "arrow.right")
                        .font(.caption)
                        .foregroundStyle(SahhaluTheme.graphite)
                        .padding(7)
                        .background(SahhaluTheme.paperElevated, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
                .help("Next dua (→)")
                .keyboardShortcut(.rightArrow, modifiers: [])
            }
            .padding(.top, 4)

            // Hidden Esc shortcut to dismiss cleanly
            Button("") { onDismiss() }
                .keyboardShortcut(.escape, modifiers: [])
                .frame(width: 0, height: 0)
                .opacity(0)
        }
    }

    // MARK: - Acknowledgement

    private var acknowledgementBody: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(SahhaluTheme.fajr)
                .frame(width: 9, height: 9)
            Text("Alhamdulillah.")
                .font(.title3.weight(.regular))
                .foregroundStyle(SahhaluTheme.fajr)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 28)
    }

    // MARK: - Actions

    private func triggerMakeDua() {
        guard !justMadeDua else { return }
        onUserInteraction?()
        // A dua with a repeat count only acknowledges on its last saying.
        guard store.makeDua() else { return }
        withAnimation(SahhaluTheme.settle) {
            justMadeDua = true
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1150))
            onDismiss()
        }
    }

    private var panelMadeLabel: String {
        let plan = store.todayPlan
        if plan.pressesToFinish > 1 && plan.sayingsSoFar > 0 {
            return "Made dua · \(plan.sayingsSoFar) of \(plan.pressesToFinish)"
        }
        return store.duaMadeToday ? "Made dua today" : "Made dua"
    }

}
