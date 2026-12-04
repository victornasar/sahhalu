import Foundation

/// One calendar day in the consistency grid.
public struct ConsistencyDay: Equatable, Identifiable, Sendable {
    public var id: Date { date }
    public let date: Date
    public let count: Int
    /// Intensity level from 0 (no duas) to 4 (many duas).
    public let level: Int

    public init(date: Date, count: Int, level: Int) {
        self.date = date
        self.count = count
        self.level = level
    }
}

/// Month heading positioned above the week column that holds the 1st of that month.
public struct ConsistencyMonthLabel: Equatable, Sendable {
    public let column: Int
    public let label: String

    public init(column: Int, label: String) {
        self.column = column
        self.label = label
    }
}

/// Summary of dua consistency over a rolling window of weeks. No streaks or miss counters.
public struct ConsistencySummary: Equatable, Sendable {
    public let weeks: [[ConsistencyDay]]
    public let monthLabels: [ConsistencyMonthLabel]
    public let totalMoments: Int
    public let activeDays: Int

    public init(
        weeks: [[ConsistencyDay]],
        monthLabels: [ConsistencyMonthLabel],
        totalMoments: Int,
        activeDays: Int
    ) {
        self.weeks = weeks
        self.monthLabels = monthLabels
        self.totalMoments = totalMoments
        self.activeDays = activeDays
    }
}

/// Builds a Sunday-first GitHub-style consistency grid from `DuaLog.moments`.
public enum ConsistencyGrid {
    public static let defaultWeeks = 26

    private static let shortMonths = [
        "Jan", "Feb", "Mar", "Apr", "May", "Jun",
        "Jul", "Aug", "Sep", "Oct", "Nov", "Dec",
    ]

    public static func level(for count: Int) -> Int {
        switch count {
        case ...0: return 0
        case 1: return 1
        case 2...3: return 2
        case 4...6: return 3
        default: return 4
        }
    }

    public static func build(
        moments: [Date],
        weekCount: Int = defaultWeeks,
        today: Date = .now,
        calendar: Calendar = .current
    ) -> ConsistencySummary {
        let clampedWeeks = max(weekCount, 1)
        let todayStart = calendar.startOfDay(for: today)

        // Calendar.weekday is 1 = Sunday ... 7 = Saturday.
        let weekday = calendar.component(.weekday, from: todayStart)
        let daysSinceSunday = weekday - 1
        let currentWeekSunday = calendar.date(byAdding: .day, value: -daysSinceSunday, to: todayStart) ?? todayStart
        let firstSunday = calendar.date(byAdding: .day, value: -7 * (clampedWeeks - 1), to: currentWeekSunday) ?? currentWeekSunday

        // Bucket moments by start of day within [firstSunday, todayStart].
        var countsByDay: [Date: Int] = [:]
        for moment in moments {
            let day = calendar.startOfDay(for: moment)
            guard day >= firstSunday && day <= todayStart else { continue }
            countsByDay[day, default: 0] += 1
        }

        var weeks: [[ConsistencyDay]] = []
        var monthLabels: [ConsistencyMonthLabel] = []
        var totalMoments = 0
        var activeDays = 0

        for column in 0..<clampedWeeks {
            guard let weekStart = calendar.date(byAdding: .day, value: column * 7, to: firstSunday) else { continue }
            var week: [ConsistencyDay] = []
            for offset in 0..<7 {
                guard let day = calendar.date(byAdding: .day, value: offset, to: weekStart), day <= todayStart else {
                    continue
                }
                let count = countsByDay[day] ?? 0
                totalMoments += count
                if count > 0 { activeDays += 1 }
                week.append(ConsistencyDay(date: day, count: count, level: level(for: count)))

                if column > 0 && calendar.component(.day, from: day) == 1 {
                    let monthIndex = calendar.component(.month, from: day) - 1
                    if shortMonths.indices.contains(monthIndex) {
                        monthLabels.append(ConsistencyMonthLabel(column: column, label: shortMonths[monthIndex]))
                    }
                }
            }
            if !week.isEmpty {
                weeks.append(week)
            }
        }

        return ConsistencySummary(
            weeks: weeks,
            monthLabels: monthLabels,
            totalMoments: totalMoments,
            activeDays: activeDays
        )
    }
}
