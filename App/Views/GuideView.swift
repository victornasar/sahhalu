import SwiftUI

/// Reference page: how to make dua. Read-only, in the notebook style of the other main-window pages.
struct GuideView: View {
    var onBack: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header: ← Today · How to make dua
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

                Text("How to make dua")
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
            .padding(.bottom, 20)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 22) {
                    section("Presence of the heart") {
                        item("A strong need for Allah, a sense of your own insignificance, and of being weak without His help")
                    }

                    section("The six important times") {
                        item("The last third of the night")
                        item("Immediately after the adhān")
                        item("Between the adhān and the iqāmah")
                        item("After the obligatory prayers")
                        item("Friday")
                        item("The final hour of Friday, after ʿAṣr")
                    }

                    section("Before you begin") {
                        item("Facing the Qiblah")
                        item("Having wuḍū′")
                        item("Raising your hands")
                        item("Beginning with praise of Allah and ṣalāh upon the Prophet ﷺ")
                        item("Istighfār before dua")
                        item("Ṣadaqah before duʿāʾ")
                    }

                    section("While you ask") {
                        item("Persistence, from a sense of dependence on Him")
                        item("Asking with a balance of hope and fear, never leading to entitlement or despair")
                        item("Calling upon Allah through His Names and Attributes")
                        item("Using the duas taught in the Sunnah")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 8)
            }
        }
        .padding(36)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(SahhaluTheme.midad)
            content()
        }
    }

    private func item(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Circle()
                .fill(SahhaluTheme.graphite.opacity(0.5))
                .frame(width: 5, height: 5)
                .offset(y: -1)
            Text(text)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(SahhaluTheme.graphite)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
