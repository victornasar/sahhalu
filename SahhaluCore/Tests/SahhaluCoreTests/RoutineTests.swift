import Foundation
import Testing
@testable import SahhaluCore

@Suite("Istighfar routine")
struct RoutineTests {
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private static func at(_ hour: Int, _ minute: Int, day: Int = 3) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    private static func routineDua(_ name: String, repeatCount: Int = 1) -> DuaItem {
        DuaItem(
            title: name,
            text: name,
            category: .dhikr,
            repeatCount: repeatCount,
            scheduleMoment: DayMoment.routine.rawValue,
            isStarter: true,
            createdAt: at(0, 0)
        )
    }

    private static func clockDua(_ name: String, category: DuaCategory, moment: DayMoment? = nil) -> DuaItem {
        DuaItem(
            title: name,
            text: name,
            category: category,
            scheduleMoment: moment?.rawValue,
            isStarter: true,
            createdAt: at(0, 0)
        )
    }

    // MARK: - Keeping the routine off Today

    @Test("Routine duas never appear on the clock, even with a dhikr category")
    func routineIsOffTheClock() {
        let routine = Self.routineDua("subhan")
        #expect(DaySchedule.moments(for: routine).isEmpty)
        #expect(!DaySchedule.isAllDayDhikr(routine))
        #expect(DaySchedule.isRoutine(routine))
    }

    @Test("Today's plan skips routine duas at every time of day")
    func todayIgnoresRoutine() {
        let items = [Self.routineDua("one"), Self.routineDua("two")]
        for hour in [5, 13, 18, 21, 1] {
            let moment = DaySchedule.moment(at: Self.at(hour, 0), calendar: Self.calendar)
            let plan = TodayPlanner.plan(items: items, moment: moment, sitting: SittingProgress(key: "k"))
            #expect(plan.dua == nil)
        }
    }

    @Test("My duas group routine duas under their own heading, not a clock moment")
    func groupsUnderRoutine() {
        #expect(DaySchedule.groupMoment(for: Self.routineDua("one")) == .routine)
        #expect(DaySchedule.groupMoment(for: Self.clockDua("ikhlas", category: .morning)) == .morning)
    }

    // MARK: - Plan

    @Test("The routine walks its duas in list order, one at a time")
    func walksInOrder() {
        let first = Self.routineDua("first")
        let second = Self.routineDua("second")
        let items = [first, Self.clockDua("ikhlas", category: .morning), second]
        var progress = SittingProgress(key: "day|routine")

        var plan = RoutinePlanner.plan(items: items, progress: progress)
        #expect(plan.dua?.id == first.id)
        #expect(plan.position == 1)
        #expect(plan.total == 2)
        #expect(plan.completedCount == 0)
        #expect(!plan.isComplete)

        progress.press(first)
        plan = RoutinePlanner.plan(items: items, progress: progress)
        #expect(plan.dua?.id == second.id)
        #expect(plan.position == 2)
        #expect(plan.completedCount == 1)

        progress.press(second)
        plan = RoutinePlanner.plan(items: items, progress: progress)
        #expect(plan.dua == nil)
        #expect(plan.position == nil)
        #expect(plan.isComplete)
        #expect(plan.completedCount == 2)
    }

    @Test("An empty routine is not complete and has nothing to say")
    func emptyRoutine() {
        let plan = RoutinePlanner.plan(items: [Self.clockDua("ikhlas", category: .morning)], progress: SittingProgress(key: "k"))
        #expect(plan.total == 0)
        #expect(plan.dua == nil)
        #expect(!plan.isComplete)
    }

    @Test("Routine progress is keyed by calendar day, so each new day starts fresh")
    func resetsEachDay() {
        let morningKey = SittingProgress.key(at: Self.at(9, 0, day: 3), moment: .routine, calendar: Self.calendar)
        let nextKey = SittingProgress.key(at: Self.at(2, 0, day: 4), moment: .routine, calendar: Self.calendar)
        #expect(morningKey != nextKey)
    }

    // MARK: - Persistence

    @Test("Routine progress survives a save and reload")
    func routineProgressPersists() throws {
        let first = Self.routineDua("first")
        var progress = SittingProgress(key: "day|routine")
        progress.press(first)
        var state = AppState(duaItems: [first])
        state.routineSitting = progress

        let data = try JSONEncoder().encode(state)
        let decoded = try JSONDecoder().decode(AppState.self, from: data)
        #expect(decoded.routineSitting == progress)
        #expect(RoutinePlanner.plan(items: decoded.duaItems, progress: decoded.routineSitting!).isComplete)
    }

    @Test("A notebook saved before the routine loads with no routine progress")
    func oldNotebookHasNoRoutine() throws {
        let state = AppState(duaItems: [Self.routineDua("first")])
        var object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(state)) as! [String: Any]
        object.removeValue(forKey: "routineSitting")
        let data = try JSONSerialization.data(withJSONObject: object)
        let decoded = try JSONDecoder().decode(AppState.self, from: data)
        #expect(decoded.routineSitting == nil)
    }

    // MARK: - Starters

    @Test("Only routine duas are added to a notebook at starter version 3 or 4")
    func upgradeAddsOnlyRoutineStarters() {
        #expect(StarterDuas.currentVersion == 5)
        #expect(StarterDuas.introduced(after: 5).isEmpty)
        let added = StarterDuas.introduced(after: 4)
        #expect(added.count == 12)
        #expect(added.allSatisfy(DaySchedule.isRoutine))
    }
}
