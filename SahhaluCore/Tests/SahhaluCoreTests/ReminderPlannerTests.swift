import Foundation
import Testing
@testable import SahhaluCore

private let utc: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return calendar
}()

private func at(_ year: Int, _ month: Int, _ d: Int, hour: Int, minute: Int = 0) -> Date {
    utc.date(from: DateComponents(year: year, month: month, day: d, hour: hour, minute: minute))!
}

@Suite("ReminderPlanner")
struct ReminderPlannerTests {
    private let now = at(2026, 12, 3, hour: 9)

    @Test("Plans only future times")
    func skipsPastTimes() {
        let plan = ReminderPlanner.plan(
            settings: ReminderSettings(),
            duaDoneToday: false,
            now: now,
            calendar: utc
        )
        let today = plan.filter { utc.isDate($0.fireDate, inSameDayAs: now) }

        #expect(today.allSatisfy { $0.fireDate > now })
        #expect(!today.contains { utc.component(.hour, from: $0.fireDate) == 7 })
        #expect(today.contains { utc.component(.hour, from: $0.fireDate) == 12 })
    }

    @Test("Dua done today removes today's reminders but leaves tomorrow intact")
    func duaDoneSilencesTodayOnly() {
        let plan = ReminderPlanner.plan(
            settings: ReminderSettings(),
            duaDoneToday: true,
            now: now,
            calendar: utc
        )

        #expect(!plan.contains { utc.isDate($0.fireDate, inSameDayAs: now) })
        #expect(plan.contains { !utc.isDate($0.fireDate, inSameDayAs: now) })
    }

    @Test("Disabled schedule plans nothing")
    func disabledPlansNothing() {
        let settings = ReminderSettings(isEnabled: false)
        let plan = ReminderPlanner.plan(
            settings: settings,
            duaDoneToday: false,
            now: now,
            calendar: utc
        )
        #expect(plan.isEmpty)
    }

    @Test("Planned identifiers are unique and carry the sahhalu prefix")
    func identifiersAreUniqueAndPrefixed() {
        let plan = ReminderPlanner.plan(
            settings: ReminderSettings(),
            duaDoneToday: false,
            now: now,
            calendar: utc
        )
        let ids = plan.map(\.id)

        #expect(Set(ids).count == ids.count)
        #expect(ids.allSatisfy { $0.hasPrefix(ReminderPlanner.identifierPrefix) })
    }

    @Test("Plans the configured number of days ahead")
    func respectsHorizon() {
        let settings = ReminderSettings(isEnabled: true, times: [TimeOfDay(hour: 12, minute: 0)])
        let plan = ReminderPlanner.plan(
            settings: settings,
            duaDoneToday: false,
            now: now,
            calendar: utc,
            horizonDays: 3
        )
        #expect(plan.count == 3)
    }
}
