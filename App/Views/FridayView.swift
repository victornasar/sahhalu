import SahhaluCore
import SwiftUI

/// The Friday hour: a reference page for the last hour before Maghrib on Fridays, with salawāt, Sūrat al-Kahf,
/// and the Qur'anic duʿāʾ. Read-only, in the same notebook style as the guide.
struct FridayView: View {
    @Environment(AppStore.self) private var store

    var onBack: () -> Void

    var body: some View {
        TimelineView(.everyMinute) { _ in
            content(store.fridayHourStatus())
        }
        .padding(36)
    }

    private func content(_ status: FridayHourStatus) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header: ← Today · Friday hour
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

                Text("Friday hour")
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

            statusCard(status)
                .padding(.bottom, 16)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 22) {
                    section("The hour before Maghrib") {
                        quote(
                            "There is an hour on Friday during which, if a Muslim happens to be standing in prayer and asks Allah for something, He will give it to him.",
                            source: "Ṣaḥīḥ al-Bukhārī 935 · Ṣaḥīḥ Muslim 852"
                        )
                        Text("Many scholars consider the time after ʿAṣr until Maghrib to be the most likely time for this hour.")
                            .font(.system(size: 14, weight: .regular))
                            .foregroundStyle(SahhaluTheme.graphite)
                            .lineSpacing(4)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    section("What to ask for") {
                        item("Forgiveness for your sins")
                        item("Jannah, and protection from Jahannam")
                        item("Rizq and financial independence")
                        item("Guidance and steadfastness")
                        item("A righteous spouse and family")
                        item("Relief from difficulties")
                        item("Whatever good you want in this life and the Hereafter")
                        Text("You can make duʿāʾ in Arabic or in your own language.")
                            .font(.system(size: 13, weight: .regular))
                            .foregroundStyle(SahhaluTheme.graphite)
                            .padding(.top, 4)
                    }

                    section("Send abundant salawāt") {
                        quote(
                            "Among the best of your days is Friday. So send abundant blessings upon me on that day.",
                            source: "Sunan Abī Dāwūd 1047"
                        )
                        arabicLine("اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّد")
                        Text("Allahumma salli wa sallim ʿala nabiyyina Muhammad. O Allah, send prayers and peace upon our Prophet Muhammad.")
                            .font(.system(size: 13, weight: .regular))
                            .foregroundStyle(SahhaluTheme.graphite)
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    section("Read Sūrat al-Kahf") {
                        Text("Reading Sūrat al-Kahf on Friday is recommended. You can read it from Thursday night, after Maghrib, until Friday Maghrib.")
                            .font(.system(size: 14, weight: .regular))
                            .foregroundStyle(SahhaluTheme.graphite)
                            .lineSpacing(4)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    section("A Qurʾānic duʿāʾ for Friday") {
                        arabicLine("رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ")
                        Text("Our Lord, give us good in this world and good in the Hereafter, and protect us from the punishment of the Fire.")
                            .font(.system(size: 14, weight: .regular))
                            .foregroundStyle(SahhaluTheme.graphite)
                            .lineSpacing(4)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("Qurʾān 2:201")
                            .font(.caption)
                            .foregroundStyle(SahhaluTheme.graphite)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 8)
            }
        }
    }

    @ViewBuilder
    private func statusCard(_ status: FridayHourStatus) -> some View {
        let isNow: Bool = {
            if case .now = status { return true }
            return false
        }()

        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Circle()
                .fill(isNow ? SahhaluTheme.fajr : SahhaluTheme.graphite.opacity(0.5))
                .frame(width: 6, height: 6)
                .offset(y: -1)
            Text(statusText(status))
                .font(.system(size: 14, weight: isNow ? .medium : .regular))
                .foregroundStyle(isNow ? SahhaluTheme.midad : SahhaluTheme.graphite)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func statusText(_ status: FridayHourStatus) -> String {
        switch status {
        case .notFriday:
            return "Every Friday, in the last hour before Maghrib."
        case .needsLocation:
            return "Set your location in Settings to see today's Friday hour."
        case .upcoming(let start, let maghrib):
            return "Today's hour: \(time(start)) to \(time(maghrib))."
        case .now(let maghrib):
            return "The Friday hour is now. It ends at \(time(maghrib))."
        case .passed:
            return "Today's hour has passed. Next Friday, from the last hour before Maghrib."
        }
    }

    private func time(_ value: TimeOfDay) -> String {
        value.date.formatted(date: .omitted, time: .shortened)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(SahhaluTheme.midad)
            content()
        }
    }

    private func quote(_ text: String, source: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("“\(text)”")
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(SahhaluTheme.midad)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
            Text(source)
                .font(.caption)
                .foregroundStyle(SahhaluTheme.graphite)
        }
    }

    private func arabicLine(_ text: String) -> some View {
        Text(text)
            .font(SahhaluTheme.arabicFont(size: 22))
            .foregroundStyle(SahhaluTheme.midad)
            .lineSpacing(SahhaluTheme.arabicLineSpacing(size: 22))
            .frame(maxWidth: .infinity, alignment: .trailing)
            .multilineTextAlignment(.trailing)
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
