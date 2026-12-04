import SwiftUI
import SahhaluCore

/// Read-only list of the notebook's duas, grouped by moment.
struct DuaListView: View {
    @Environment(AppStore.self) private var store

    var onBack: () -> Void

    private var personalDuas: [DuaItem] {
        store.state.duaItems.filter { !$0.isStarter }
    }

    private var starterDuas: [DuaItem] {
        store.state.duaItems.filter { $0.isStarter }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header: ← Today · My duas · + New dua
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

                Text("My duas")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(SahhaluTheme.midad)

                Spacer()

                // Balances ← Today so "My duas" sits optically centered
                Text("← Today")
                    .font(.footnote)
                    .padding(.vertical, 6)
                    .padding(.trailing, 12)
                    .opacity(0)
            }
            .padding(.bottom, 20)

            if store.state.duaItems.isEmpty {
                Text("Your notebook is empty.")
                    .font(.subheadline)
                    .foregroundStyle(SahhaluTheme.graphite)
                    .frame(maxWidth: .infinity, minHeight: 220, alignment: .center)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        if !personalDuas.isEmpty {
                            sectionHeader("Your duas")
                            ForEach(personalDuas) { item in
                                duaRow(item)
                            }
                        }

                        // Starters grouped by the part of the day they belong to, in day order.
                        ForEach(DayMoment.allCases, id: \.self) { moment in
                            let duas = starterDuas.filter { DaySchedule.groupMoment(for: $0) == moment }
                            if !duas.isEmpty {
                                sectionHeader(moment.label)
                                    .padding(.top, 18)
                                ForEach(duas) { item in
                                    duaRow(item)
                                }
                            }
                        }
                    }
                    .padding(.bottom, 28)
                }
                .frame(maxHeight: .infinity)
                .mask(
                    VStack(spacing: 0) {
                        Color.black
                        LinearGradient(
                            colors: [.black, .clear],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .frame(height: 28)
                    }
                )
            }
        }
        .padding(36)
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.caption.weight(.medium))
            .foregroundStyle(SahhaluTheme.graphite.opacity(0.8))
            .padding(.bottom, 8)
    }

    private func duaRow(_ item: DuaItem) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                HStack(alignment: .center, spacing: 7) {
                    if item.virtueKind == .reward {
                        Circle()
                            .fill(SahhaluTheme.fajr)
                            .frame(width: 6, height: 6)
                    }
                    Text(rowTitle(for: item))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(SahhaluTheme.midad)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }

                if !item.arabic.isEmpty {
                    Text(ArabicText.openingPhrase(item.arabic))
                        .font(SahhaluTheme.arabicFont(size: 16))
                        .foregroundStyle(SahhaluTheme.graphite)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                } else {
                    Spacer(minLength: 0)
                }
            }
            .padding(.vertical, 9)

            Rectangle()
                .fill(SahhaluTheme.hairline)
                .frame(height: 1)
        }
    }

    private func rowTitle(for item: DuaItem) -> String {
        if !item.title.isEmpty { return item.title }
        if !item.text.isEmpty { return item.text }
        return "Untitled dua"
    }
}
