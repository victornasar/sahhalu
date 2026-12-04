import SwiftUI
import SahhaluCore

/// Quiet GitHub-style consistency page in the main window. Fajr tones only; no streaks or miss counters.
struct StatsView: View {
    @Environment(AppStore.self) private var store

    var onBack: () -> Void

    @State private var hoveredDay: ConsistencyDay?

    private let cellSize: CGFloat = 14
    private let cellGap: CGFloat = 3
    private let weekdayLabelWidth: CGFloat = 28

    var body: some View {
        let summary = ConsistencyGrid.build(moments: store.state.dua.moments)

        VStack(alignment: .leading, spacing: 0) {
            // Header: ← Today · Consistency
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

                Text("Consistency")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(SahhaluTheme.midad)

                Spacer()

                // Balances ← Today so "Consistency" sits optically centered
                Text("← Today")
                    .font(.footnote)
                    .padding(.vertical, 6)
                    .padding(.trailing, 12)
                    .opacity(0)
            }
            .padding(.bottom, 24)

            // Summary line
            HStack(spacing: 4) {
                Text("\(summary.totalMoments)")
                    .font(.subheadline.weight(.medium).monospacedDigit())
                    .foregroundStyle(SahhaluTheme.midad)
                Text(summary.totalMoments == 1 ? "dua" : "duas")
                    .font(.subheadline)
                    .foregroundStyle(SahhaluTheme.graphite)
                Text("across")
                    .font(.subheadline)
                    .foregroundStyle(SahhaluTheme.graphite)
                Text("\(summary.activeDays)")
                    .font(.subheadline.weight(.medium).monospacedDigit())
                    .foregroundStyle(SahhaluTheme.midad)
                Text(summary.activeDays == 1 ? "day in the last 6 months" : "days in the last 6 months")
                    .font(.subheadline)
                    .foregroundStyle(SahhaluTheme.graphite)
            }
            .padding(.bottom, 16)

            // Grid container
            VStack(alignment: .leading, spacing: 10) {
                // Month labels row aligned with week columns
                ZStack(alignment: .topLeading) {
                    Color.clear.frame(height: 14)
                    ForEach(summary.monthLabels, id: \.column) { month in
                        Text(month.label)
                            .font(.caption2)
                            .foregroundStyle(SahhaluTheme.graphite.opacity(0.85))
                            .offset(x: weekdayLabelWidth + 6 + CGFloat(month.column) * (cellSize + cellGap))
                    }
                }

                // Weekday labels + week columns
                HStack(alignment: .top, spacing: 6) {
                    VStack(alignment: .leading, spacing: cellGap) {
                        ForEach(0..<7, id: \.self) { row in
                            Text(weekdayLabel(for: row))
                                .font(.caption2)
                                .foregroundStyle(SahhaluTheme.graphite.opacity(0.75))
                                .frame(width: weekdayLabelWidth, height: cellSize, alignment: .leading)
                        }
                    }

                    HStack(alignment: .top, spacing: cellGap) {
                        ForEach(Array(summary.weeks.enumerated()), id: \.offset) { _, week in
                            VStack(spacing: cellGap) {
                                ForEach(week) { day in
                                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                                        .fill(fillColor(for: day.level))
                                        .frame(width: cellSize, height: cellSize)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                                .strokeBorder(
                                                    hoveredDay?.id == day.id ? SahhaluTheme.midad.opacity(0.45) : Color.clear,
                                                    lineWidth: 1
                                                )
                                        )
                                        .onHover { hovering in
                                            hoveredDay = hovering ? day : (hoveredDay?.id == day.id ? nil : hoveredDay)
                                        }
                                }
                            }
                        }
                    }
                }

                // Bottom bar: hovered day caption on left, Less..More legend on right
                HStack(alignment: .center) {
                    Text(hoverCaption)
                        .font(.caption)
                        .foregroundStyle(SahhaluTheme.graphite)

                    Spacer()

                    HStack(spacing: 4) {
                        Text("Less")
                            .font(.caption2)
                            .foregroundStyle(SahhaluTheme.graphite.opacity(0.8))
                        ForEach(0..<5, id: \.self) { level in
                            RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                                .fill(fillColor(for: level))
                                .frame(width: 10, height: 10)
                        }
                        Text("More")
                            .font(.caption2)
                            .foregroundStyle(SahhaluTheme.graphite.opacity(0.8))
                    }
                }
                .padding(.top, 6)
            }
            .padding(16)
            .background(
                SahhaluTheme.paperElevated,
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(SahhaluTheme.hairline, lineWidth: 1)
            )

            Spacer()

            Text("Every square is a day you paused for dua. No streaks, no missed-day counts.")
                .font(.caption)
                .foregroundStyle(SahhaluTheme.graphite.opacity(0.75))
        }
        .padding(36)
    }

    private var hoverCaption: String {
        guard let day = hoveredDay else {
            return "Hover a day to inspect"
        }
        let dateText = day.date.formatted(.dateTime.month(.abbreviated).day())
        if day.count == 0 {
            return "No duas recorded on \(dateText)"
        }
        return "\(day.count) \(day.count == 1 ? "dua" : "duas") on \(dateText)"
    }

    private func weekdayLabel(for row: Int) -> String {
        switch row {
        case 1: return "Mon"
        case 3: return "Wed"
        case 5: return "Fri"
        default: return ""
        }
    }

    private func fillColor(for level: Int) -> Color {
        switch level {
        case 0: return SahhaluTheme.hairline
        case 1: return SahhaluTheme.fajr.opacity(0.30)
        case 2: return SahhaluTheme.fajr.opacity(0.52)
        case 3: return SahhaluTheme.fajr.opacity(0.76)
        default: return SahhaluTheme.fajr
        }
    }
}
