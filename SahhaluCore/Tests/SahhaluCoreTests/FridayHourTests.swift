import Foundation
import Testing
@testable import SahhaluCore

@Suite("FridayHour")
struct FridayHourTests {
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    /// 4 December 2026 is a Friday.
    private static func friday(_ hour: Int, _ minute: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 4, hour: hour, minute: minute))!
    }

    /// 3 December 2026 is a Thursday.
    private static func thursday(_ hour: Int, _ minute: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 3, hour: hour, minute: minute))!
    }

    private static let maghrib = TimeOfDay(hour: 16, minute: 42)

    @Test("Friday is detected from the calendar, and other days are not")
    func fridayDetection() {
        #expect(FridayHour.isFriday(Self.friday(12, 0), calendar: Self.calendar))
        #expect(!FridayHour.isFriday(Self.thursday(12, 0), calendar: Self.calendar))
    }

    @Test("The window is the hour ending at Maghrib")
    func windowEndsAtMaghrib() {
        let window = FridayHour.window(maghrib: Self.maghrib)
        #expect(window.lowerBound == 15 * 60 + 42)
        #expect(window.upperBound == 16 * 60 + 42)
        #expect(window.count == FridayHour.lengthMinutes)
    }

    @Test("The window starts exactly one hour before Maghrib and ends at Maghrib")
    func boundaries() {
        #expect(!FridayHour.isActive(at: Self.friday(15, 41), maghrib: Self.maghrib, calendar: Self.calendar))
        #expect(FridayHour.isActive(at: Self.friday(15, 42), maghrib: Self.maghrib, calendar: Self.calendar))
        #expect(FridayHour.isActive(at: Self.friday(16, 41), maghrib: Self.maghrib, calendar: Self.calendar))
        #expect(!FridayHour.isActive(at: Self.friday(16, 42), maghrib: Self.maghrib, calendar: Self.calendar))
    }

    @Test("Never active on a day that is not Friday, even inside the same clock hour")
    func notOnOtherDays() {
        #expect(!FridayHour.isActive(at: Self.thursday(16, 0), maghrib: Self.maghrib, calendar: Self.calendar))
        #expect(FridayHour.status(at: Self.thursday(16, 0), maghrib: Self.maghrib, calendar: Self.calendar) == .notFriday)
    }

    @Test("Status moves from upcoming to now to passed across a Friday")
    func statusAcrossTheDay() {
        #expect(FridayHour.status(at: Self.friday(9, 0), maghrib: Self.maghrib, calendar: Self.calendar)
            == .upcoming(start: TimeOfDay(hour: 15, minute: 42), maghrib: Self.maghrib))
        #expect(FridayHour.status(at: Self.friday(16, 0), maghrib: Self.maghrib, calendar: Self.calendar)
            == .now(maghrib: Self.maghrib))
        #expect(FridayHour.status(at: Self.friday(18, 0), maghrib: Self.maghrib, calendar: Self.calendar) == .passed)
    }

    @Test("Without a location there is no Maghrib, so Friday asks for one")
    func needsLocationOnFriday() {
        #expect(FridayHour.status(at: Self.friday(16, 0), maghrib: nil, calendar: Self.calendar) == .needsLocation)
        #expect(FridayHour.status(at: Self.thursday(16, 0), maghrib: nil, calendar: Self.calendar) == .notFriday)
    }

    @Test("A Maghrib just after midnight keeps the window from going negative")
    func earlyMaghribDoesNotUnderflow() {
        let window = FridayHour.window(maghrib: TimeOfDay(hour: 0, minute: 30))
        #expect(window == 0..<30)
    }
}
