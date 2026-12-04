import Foundation
import Testing
@testable import SahhaluCore

@Suite("ConsistencyGrid")
struct ConsistencyGridTests {
    private static let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        return cal
    }()

    private static func day(_ year: Int, _ month: Int, _ d: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: d, hour: hour))!
    }

    @Test("Empty log produces 26 Sunday-first weeks with zero totals")
    func emptyLog() {
        let today = Self.day(2026, 12, 3) // Thursday
        let summary = ConsistencyGrid.build(moments: [], today: today, calendar: Self.calendar)

        #expect(summary.weeks.count == 26)
        #expect(summary.totalMoments == 0)
        #expect(summary.activeDays == 0)
        // First week starts on Sunday; last week ends on Thursday (5 days: Sun..Thu).
        #expect(Self.calendar.component(.weekday, from: summary.weeks[0][0].date) == 1)
        #expect(summary.weeks.last?.count == 5)
    }

    @Test("Moments on the same day aggregate into counts and intensity levels")
    func aggregatesCountsAndLevels() {
        let today = Self.day(2026, 12, 3)
        let yesterday = Self.day(2026, 12, 2)
        let moments = [
            Self.day(2026, 12, 3, hour: 6),
            Self.day(2026, 12, 3, hour: 13),
            Self.day(2026, 12, 3, hour: 17),
            Self.day(2026, 12, 3, hour: 21),
            Self.day(2026, 12, 2, hour: 9),
        ]

        let summary = ConsistencyGrid.build(moments: moments, weekCount: 4, today: today, calendar: Self.calendar)
        let allDays = summary.weeks.flatMap { $0 }
        let todayCell = allDays.first { Self.calendar.isDate($0.date, inSameDayAs: today) }
        let yesterdayCell = allDays.first { Self.calendar.isDate($0.date, inSameDayAs: yesterday) }

        #expect(summary.totalMoments == 5)
        #expect(summary.activeDays == 2)
        #expect(todayCell?.count == 4)
        #expect(todayCell?.level == 3)
        #expect(yesterdayCell?.count == 1)
        #expect(yesterdayCell?.level == 1)
    }

    @Test("Moments older than the window are excluded and month labels mark the 1st of each month")
    func excludesOldMomentsAndLabelsMonths() {
        let today = Self.day(2026, 12, 3)
        let old = Self.day(2025, 1, 1)
        let summary = ConsistencyGrid.build(moments: [old, today], weekCount: 8, today: today, calendar: Self.calendar)

        #expect(summary.totalMoments == 1)
        #expect(summary.activeDays == 1)
        #expect(summary.monthLabels.contains { $0.label == "Nov" })
        #expect(summary.monthLabels.contains { $0.label == "Dec" })
    }
}
