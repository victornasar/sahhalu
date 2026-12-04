import Foundation
import Testing
@testable import SahhaluCore

private let utc: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return calendar
}()

private func day(_ year: Int, _ month: Int, _ d: Int, hour: Int = 12) -> Date {
    utc.date(from: DateComponents(year: year, month: month, day: d, hour: hour))!
}

@Suite("DuaLog")
struct DuaLogTests {
    @Test("Recording a moment counts as dua made that day only")
    func recordMarksOnlyThatDay() {
        var log = DuaLog()
        log.record(at: day(2026, 12, 3, hour: 13))

        #expect(log.madeDua(on: day(2026, 12, 3), calendar: utc))
        #expect(!log.madeDua(on: day(2026, 12, 4), calendar: utc))
    }

    @Test("Returning after missing at least one full day is detected for Welcome back")
    func returningAfterGap() {
        var log = DuaLog()
        #expect(!log.isReturningAfterGap(on: day(2026, 12, 3), calendar: utc))

        log.record(at: day(2026, 12, 2))
        #expect(!log.isReturningAfterGap(on: day(2026, 12, 3), calendar: utc))

        #expect(log.isReturningAfterGap(on: day(2026, 12, 4), calendar: utc))
    }

    @Test("Undo removes the latest moment when it is from the given day")
    func undoLastRemovesToday() {
        var log = DuaLog()
        log.record(at: day(2026, 12, 3))
        log.undoLast(on: day(2026, 12, 3), calendar: utc)

        #expect(log.moments.isEmpty)
    }

    @Test("Undo ignores a moment from another day")
    func undoLastIgnoresOtherDay() {
        var log = DuaLog()
        log.record(at: day(2026, 12, 1))
        log.undoLast(on: day(2026, 12, 3), calendar: utc)

        #expect(log.moments.count == 1)
    }

    @Test("The log keeps only the most recent moments")
    func capsHistory() {
        var log = DuaLog()
        for i in 0..<(DuaLog.maxMoments + 25) {
            log.record(at: Date(timeIntervalSince1970: TimeInterval(i)))
        }

        #expect(log.moments.count == DuaLog.maxMoments)
        #expect(log.moments.first == Date(timeIntervalSince1970: 25))
    }
}
