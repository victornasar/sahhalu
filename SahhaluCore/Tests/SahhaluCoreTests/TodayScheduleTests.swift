import Foundation
import Testing
@testable import SahhaluCore

@Suite("TodaySchedule")
struct TodayScheduleTests {
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private static func at(_ hour: Int, _ minute: Int, day: Int = 3) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    private static func moment(_ hour: Int, _ minute: Int, bedtime: TimeOfDay = DaySchedule.defaultBedtime) -> DayMoment {
        DaySchedule.moment(at: at(hour, minute), bedtime: bedtime, calendar: calendar)
    }

    private static func dua(
        _ text: String,
        category: DuaCategory? = nil,
        moment: DayMoment? = nil,
        repeatCount: Int = 1,
        lastMadeAt: Date? = nil
    ) -> DuaItem {
        DuaItem(
            text: text,
            category: category,
            repeatCount: repeatCount,
            scheduleMoment: moment?.rawValue,
            isStarter: true,
            createdAt: at(0, 0),
            lastMadeAt: lastMadeAt
        )
    }

    // MARK: - Clock windows

    @Test("Each part of the day starts and ends at the documented times")
    func windowsFollowTheClock() {
        #expect(Self.moment(3, 59) == .beforeSleep)
        #expect(Self.moment(4, 0) == .morning)
        #expect(Self.moment(10, 59) == .morning)
        #expect(Self.moment(11, 0) == .throughTheDay)
        #expect(Self.moment(15, 59) == .throughTheDay)
        #expect(Self.moment(16, 0) == .evening)
        #expect(Self.moment(20, 29) == .evening)
        #expect(Self.moment(20, 30) == .night)
        #expect(Self.moment(22, 29) == .night)
        #expect(Self.moment(22, 30) == .beforeSleep)
        #expect(Self.moment(0, 30) == .beforeSleep)
    }

    @Test("A later bedtime moves Night and Before sleep together")
    func customBedtime() {
        let late = TimeOfDay(hour: 23, minute: 0)
        #expect(Self.moment(22, 45, bedtime: late) == .night)
        #expect(Self.moment(23, 0, bedtime: late) == .beforeSleep)
    }

    @Test("Bedtime is kept between 18:00 and 23:59 so the morning sitting always appears")
    func bedtimeIsClamped() {
        #expect(DaySchedule.clampedBedtime(TimeOfDay(hour: 2, minute: 0)) == TimeOfDay(hour: 18, minute: 0))
        #expect(DaySchedule.clampedBedtime(TimeOfDay(hour: 23, minute: 30)) == TimeOfDay(hour: 23, minute: 30))
        #expect(Self.moment(9, 0, bedtime: TimeOfDay(hour: 2, minute: 0)) == .morning)
    }

    // MARK: - Which duas belong where

    @Test("Morning and Evening duas appear in both their moments, and never at night")
    func morningAndEveningShowsTwice() {
        let both = Self.dua("both", category: .morningAndEvening)
        #expect(DaySchedule.moments(for: both) == [.morning, .evening])
        #expect(DaySchedule.moments(for: Self.dua("m", category: .morning)) == [.morning])
        #expect(DaySchedule.moments(for: Self.dua("e", category: .evening)) == [.evening])
    }

    @Test("Dhikr and repentance show throughout the day and at night")
    func dhikrShowsAllDayAndNight() {
        #expect(DaySchedule.moments(for: Self.dua("d", category: .dhikr)) == [.throughTheDay, .night])
        #expect(DaySchedule.moments(for: Self.dua("r", category: .repentance)) == [.throughTheDay, .night])
        #expect(DaySchedule.moments(for: Self.dua("g", category: .general)) == [.throughTheDay])
        #expect(DaySchedule.moments(for: Self.dua("s", category: .beforeSleep)) == [.beforeSleep])
    }

    @Test("An explicit moment in the file overrides its type")
    func explicitMomentWins() {
        let night = Self.dua("waking-in-the-night", category: .general, moment: .night)
        #expect(DaySchedule.moments(for: night) == [.night])
        #expect(DaySchedule.groupMoment(for: night) == .night)
    }

    @Test("Closing a sitting is kept out of the clock and grouped under Done for today")
    func doneForTodayIsNotOnTheClock() {
        let closing = Self.dua("end-of-sitting", category: .dhikr, moment: .doneForToday)
        #expect(DaySchedule.moments(for: closing).isEmpty)
        #expect(DaySchedule.groupMoment(for: closing) == .doneForToday)
        #expect(!DaySchedule.isAllDayDhikr(closing))
    }

    @Test("A personal dua with no type or moment shows Throughout the day")
    func untypedPersonalDuaDefaultsToDay() {
        let personal = DuaItem(text: "Mine", createdAt: Self.at(0, 0))
        #expect(DaySchedule.moments(for: personal) == [.throughTheDay])
    }

    // MARK: - Sittings

    @Test("Morning shows its duas in order, and Made dua moves to the next one")
    func sittingWalksThroughTheSet() {
        let first = Self.dua("first", category: .morning)
        let second = Self.dua("second", category: .morning)
        let items = [first, second]
        var sitting = SittingProgress(key: "day|Morning")

        var plan = TodayPlanner.plan(items: items, moment: .morning, sitting: sitting)
        #expect(plan.dua?.id == first.id)
        #expect(plan.position == 1)
        #expect(plan.sittingTotal == 2)

        sitting.press(first)
        plan = TodayPlanner.plan(items: items, moment: .morning, sitting: sitting)
        #expect(plan.dua?.id == second.id)
        #expect(plan.position == 2)
        #expect(!plan.isFallback)
    }

    @Test("Once the sitting is finished, Today falls back to all-day dhikr")
    func fallsBackToDhikr() {
        let morning = Self.dua("morning", category: .morning)
        let dhikr = Self.dua("dhikr", category: .dhikr)
        let items = [morning, dhikr]
        var sitting = SittingProgress(key: "day|Morning")
        sitting.press(morning)

        let plan = TodayPlanner.plan(items: items, moment: .morning, sitting: sitting)
        #expect(plan.isFallback)
        #expect(plan.dua?.id == dhikr.id)
        #expect(plan.position == nil)
    }

    @Test("A dua with a repeat count finishes only on its last saying")
    func repeatCounterFinishesOnLastSaying() {
        let surah = Self.dua("ikhlas", category: .morning, repeatCount: 3)
        let other = Self.dua("other", category: .morning)
        var sitting = SittingProgress(key: "day|Morning")

        #expect(sitting.press(surah) == false)
        #expect(sitting.count(for: surah.id) == 1)
        #expect(TodayPlanner.plan(items: [surah, other], moment: .morning, sitting: sitting).dua?.id == surah.id)

        #expect(sitting.press(surah) == false)
        #expect(sitting.count(for: surah.id) == 2)

        #expect(sitting.press(surah) == true)
        #expect(sitting.completedIDs.contains(surah.id))
        #expect(sitting.count(for: surah.id) == 0)
        #expect(TodayPlanner.plan(items: [surah, other], moment: .morning, sitting: sitting).dua?.id == other.id)
    }

    @Test("Counts above the tally limit finish with one press; counts up to it are tapped out")
    func longCountsFinishInOnePress() {
        let astaghfirullah = Self.dua("astaghfirullah", category: .morning, repeatCount: 70)
        let tahlil = Self.dua("tahlil", category: .morning, repeatCount: 100)
        let salawat = Self.dua("salawat", category: .morning, repeatCount: DuaItem.tallyLimit)

        #expect(astaghfirullah.pressesToFinish == 1)
        #expect(astaghfirullah.countIsGuidance)
        #expect(tahlil.pressesToFinish == 1)
        #expect(salawat.pressesToFinish == DuaItem.tallyLimit)
        #expect(!salawat.countIsGuidance)
        #expect(Self.dua("once", repeatCount: 0).pressesToFinish == 1)

        var sitting = SittingProgress(key: "day|Morning")
        let plan = TodayPlanner.plan(items: [astaghfirullah, salawat], moment: .morning, sitting: sitting)
        #expect(plan.repeatCount == 70)
        #expect(plan.pressesToFinish == 1)

        #expect(sitting.press(astaghfirullah) == true)
        #expect(sitting.completedIDs.contains(astaghfirullah.id))

        for _ in 1..<DuaItem.tallyLimit {
            #expect(sitting.press(salawat) == false)
        }
        #expect(sitting.press(salawat) == true)
    }

    @Test("A long-count dua left part-way under the old counter finishes on the next press")
    func partWayLongCountFinishesNext() throws {
        let astaghfirullah = Self.dua("astaghfirullah", category: .morning, repeatCount: 70)
        // Sayings saved while the dua was still tapped out one at a time.
        var oldCounter = astaghfirullah
        oldCounter.repeatCount = 5
        var sitting = SittingProgress(key: "day|Morning")
        for _ in 0..<3 { sitting.press(oldCounter) }
        #expect(sitting.count(for: astaghfirullah.id) == 3)
        #expect(sitting.press(astaghfirullah) == true)
        #expect(sitting.count(for: astaghfirullah.id) == 0)
    }

    @Test("A note that only repeats the virtue is not shown twice")
    func duplicateNoteIsHidden() {
        let same = DuaItem(text: "t", virtue: "Seventy times a day.", note: " Seventy times a day.", createdAt: Self.at(0, 0))
        let different = DuaItem(text: "t", virtue: "A reward.", note: "Say it after Fajr.", createdAt: Self.at(0, 0))
        #expect(same.displayNote.isEmpty)
        #expect(different.displayNote == "Say it after Fajr.")
    }

    @Test("Undo steps back one saying and restores the finished dua")
    func undoStepsBack() {
        let surah = Self.dua("ikhlas", category: .morning, repeatCount: 2)
        var sitting = SittingProgress(key: "day|Morning")

        sitting.press(surah)
        #expect(sitting.count(for: surah.id) == 1)

        let press = sitting.undoLastPress()
        #expect(press?.duaID == surah.id)
        #expect(sitting.count(for: surah.id) == 0)

        sitting.press(surah)
        sitting.press(surah)
        #expect(sitting.completedIDs.contains(surah.id))
        sitting.undoLastPress()
        #expect(!sitting.completedIDs.contains(surah.id))
        #expect(sitting.count(for: surah.id) == 1)
    }

    @Test("Next dua moves to the next dua in the set and wraps around")
    func nextMovesThroughTheSet() {
        let a = Self.dua("a", category: .morning)
        let b = Self.dua("b", category: .morning)
        let items = [a, b]
        let sitting = SittingProgress(key: "day|Morning")

        let toB = TodayPlanner.nextFocus(after: a.id, items: items, moment: .morning, sitting: sitting)
        #expect(toB == b.id)

        var moved = sitting
        moved.focus(on: toB)
        #expect(TodayPlanner.plan(items: items, moment: .morning, sitting: moved).dua?.id == b.id)
        #expect(TodayPlanner.nextFocus(after: b.id, items: items, moment: .morning, sitting: sitting) == a.id)
    }

    @Test("Next dua does nothing when there is only one dua to show")
    func nextWithOneDuaStaysPut() {
        let only = Self.dua("only", category: .morning)
        let next = TodayPlanner.nextFocus(
            after: only.id,
            items: [only],
            moment: .morning,
            sitting: SittingProgress(key: "day|Morning")
        )
        #expect(next == nil)
    }

    @Test("Before sleep after midnight belongs to the sitting that began the evening before")
    func beforeSleepAfterMidnightKeepsItsSitting() {
        let late = Self.at(0, 30)
        let evening = Self.at(23, 0, day: 2)
        let beforeKey = SittingProgress.key(at: late, moment: .beforeSleep, calendar: Self.calendar)
        let eveningKey = SittingProgress.key(at: evening, moment: .beforeSleep, calendar: Self.calendar)
        #expect(beforeKey == eveningKey)

        let morningKey = SittingProgress.key(at: Self.at(9, 0), moment: .morning, calendar: Self.calendar)
        #expect(morningKey != beforeKey)
    }

    // MARK: - Settings

    @Test("Reminder settings saved before bedtime existed get the default bedtime")
    func legacyReminderSettingsGetDefaultBedtime() throws {
        let legacy = Data(#"{"isEnabled":true,"times":[{"hour":10,"minute":30}]}"#.utf8)
        let decoded = try JSONDecoder().decode(ReminderSettings.self, from: legacy)
        #expect(decoded.morningStart == DaySchedule.defaultMorningStart)
        #expect(decoded.eveningStart == DaySchedule.defaultEveningStart)
        #expect(decoded.bedtime == DaySchedule.defaultBedtime)
        #expect(decoded.times == [TimeOfDay(hour: 10, minute: 30)])
    }

    @Test("Custom morning and evening start times shift the moment windows")
    func customMorningAndEveningStarts() {
        let morning = TimeOfDay(hour: 5, minute: 30)
        let evening = TimeOfDay(hour: 17, minute: 0)
        #expect(DaySchedule.moment(at: Self.at(5, 0), morningStart: morning, eveningStart: evening, calendar: Self.calendar) == .beforeSleep)
        #expect(DaySchedule.moment(at: Self.at(5, 30), morningStart: morning, eveningStart: evening, calendar: Self.calendar) == .morning)
        #expect(DaySchedule.moment(at: Self.at(16, 30), morningStart: morning, eveningStart: evening, calendar: Self.calendar) == .throughTheDay)
        #expect(DaySchedule.moment(at: Self.at(17, 0), morningStart: morning, eveningStart: evening, calendar: Self.calendar) == .evening)
    }

    @Test("ArabicText.fontSize scales down for medium and long duas")
    func arabicFontSizeScalesByLength() {
        #expect(ArabicText.fontSize(for: "سُبْحَانَ اللَّهِ وَبِحَمْدِهِ") == 34)
        #expect(ArabicText.fontSize(for: String(repeating: "ا", count: 100)) == 28)
        #expect(ArabicText.fontSize(for: String(repeating: "ا", count: 220)) == 25)
    }

    @Test("ArabicText.citationLine pairs source and short grade without duplication")
    func citationLineFormatting() {
        #expect(ArabicText.citationLine(source: "Sahih al-Bukhari 6306", grade: "Ṣaḥīḥ (al-Bukhārī)") == "Sahih al-Bukhari 6306 · Ṣaḥīḥ")
        #expect(ArabicText.citationLine(source: "Ṣaḥīḥ al-Bukhārī 6306", grade: "Ṣaḥīḥ (al-Bukhārī)") == "Ṣaḥīḥ al-Bukhārī 6306")
        #expect(ArabicText.citationLine(source: "Ṭā Hā 20:25–26", grade: "Qurʾān") == "Ṭā Hā 20:25–26 · Qurʾān")
    }

    @Test("Sitting progress survives saving and reloading the notebook")
    func sittingProgressPersists() throws {
        let surah = Self.dua("ikhlas", category: .morning, repeatCount: 3)
        var sitting = SittingProgress(key: "day|Morning")
        sitting.press(surah)
        var state = AppState(duaItems: [surah])
        state.sitting = sitting

        let data = try JSONEncoder().encode(state)
        let decoded = try JSONDecoder().decode(AppState.self, from: data)
        #expect(decoded.sitting == sitting)
        #expect(decoded.sitting?.count(for: surah.id) == 1)
    }

    @Test("Fresh state enables wake panel by default and aligns reminder times with moments")
    func freshDefaults() {
        let state = AppState()
        #expect(state.showPanelOnWake == true)
        #expect(state.reminders.times == [
            TimeOfDay(hour: 7, minute: 30),
            TimeOfDay(hour: 12, minute: 30),
            TimeOfDay(hour: 16, minute: 30),
        ])
    }
}
