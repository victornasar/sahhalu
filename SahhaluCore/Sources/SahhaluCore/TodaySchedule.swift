import Foundation

/// A part of the day. Each one decides which duas Today offers.
public enum DayMoment: String, Codable, CaseIterable, Equatable, Sendable {
    case morning = "Morning"
    case throughTheDay = "Throughout the day"
    case evening = "Evening"
    case night = "Night"
    case beforeSleep = "Before sleep"
    /// Not a time of day. These duas stay in My duas and never appear on Today by the clock.
    case doneForToday = "Done for today"
    /// The personal Istighfar and dua routine. It has its own page, not a place on Today's clock.
    case routine = "Istighfar routine"

    public var label: String { rawValue }
}

/// Maps the clock to a moment, and each dua to the moments it can appear in.
///
/// Windows are the defaults from the duas file: Morning 4:00–11:00, Throughout the day 11:00–16:00,
/// Evening 16:00–20:30, Night 20:30 until bedtime, and Before sleep from bedtime until 4:00.
public enum DaySchedule {
    public static let defaultMorningStart = TimeOfDay(hour: 4, minute: 0)
    public static let defaultEveningStart = TimeOfDay(hour: 16, minute: 0)
    public static let defaultBedtime = TimeOfDay(hour: 22, minute: 30)

    /// Morning start is kept between 3:00 and 9:00 so it stays before midday.
    public static func clampedMorningStart(_ time: TimeOfDay) -> TimeOfDay {
        let minutes = min(max(time.hour * 60 + time.minute, 3 * 60), 9 * 60)
        return TimeOfDay(hour: minutes / 60, minute: minutes % 60)
    }

    /// Evening start is kept between 14:00 and 19:00 so it stays between midday and night.
    public static func clampedEveningStart(_ time: TimeOfDay) -> TimeOfDay {
        let minutes = min(max(time.hour * 60 + time.minute, 14 * 60), 19 * 60)
        return TimeOfDay(hour: minutes / 60, minute: minutes % 60)
    }

    /// Bedtime can be set between 18:00 and 23:59. Earlier values would hide the morning sitting.
    public static func clampedBedtime(_ time: TimeOfDay) -> TimeOfDay {
        let minutes = min(max(time.hour * 60 + time.minute, 18 * 60), 23 * 60 + 59)
        return TimeOfDay(hour: minutes / 60, minute: minutes % 60)
    }

    static let morningStart = 4 * 60
    static let throughTheDayStart = 11 * 60
    static let eveningStart = 16 * 60
    static let nightStart = 20 * 60 + 30

    public static func minutesOfDay(_ date: Date, calendar: Calendar) -> Int {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }

    /// The moment in effect at `date`. Once bedtime arrives it is Before sleep, including after midnight.
    public static func moment(
        at date: Date,
        morningStart: TimeOfDay = defaultMorningStart,
        eveningStart: TimeOfDay = defaultEveningStart,
        bedtime: TimeOfDay = defaultBedtime,
        calendar: Calendar
    ) -> DayMoment {
        let minutes = minutesOfDay(date, calendar: calendar)
        let morning = clampedMorningStart(morningStart)
        let evening = clampedEveningStart(eveningStart)
        let bed = clampedBedtime(bedtime)
        let morningMinutes = morning.hour * 60 + morning.minute
        let eveningMinutes = evening.hour * 60 + evening.minute
        let bedMinutes = bed.hour * 60 + bed.minute
        if minutes >= bedMinutes || minutes < morningMinutes { return .beforeSleep }
        if minutes < throughTheDayStart { return .morning }
        if minutes < eveningMinutes { return .throughTheDay }
        if minutes < nightStart { return .evening }
        return .night
    }

    /// The moment in effect at `date` using local salat times:
    /// Morning = Fajr→Dhuhr, Throughout the day = Dhuhr→Asr, Evening = Asr→Isha,
    /// Night = Isha→Bedtime, Before sleep = Bedtime→Fajr.
    public static func moment(
        at date: Date,
        prayerSchedule: PrayerSchedule,
        bedtime: TimeOfDay = defaultBedtime,
        calendar: Calendar
    ) -> DayMoment {
        let minutes = minutesOfDay(date, calendar: calendar)
        let bed = clampedBedtime(bedtime)
        let fajrMinutes = prayerSchedule.fajr.hour * 60 + prayerSchedule.fajr.minute
        let dhuhrMinutes = prayerSchedule.dhuhr.hour * 60 + prayerSchedule.dhuhr.minute
        let asrMinutes = prayerSchedule.asr.hour * 60 + prayerSchedule.asr.minute
        let ishaMinutes = prayerSchedule.isha.hour * 60 + prayerSchedule.isha.minute
        let bedMinutes = bed.hour * 60 + bed.minute

        if minutes >= bedMinutes || minutes < fajrMinutes { return .beforeSleep }
        if minutes < dhuhrMinutes { return .morning }
        if minutes < asrMinutes { return .throughTheDay }
        if minutes < ishaMinutes { return .evening }
        return .night
    }

    /// Whether a dua was explicitly set to Done for today.
    public static func isDoneForToday(_ item: DuaItem) -> Bool {
        item.scheduleMoment == DayMoment.doneForToday.rawValue
    }

    /// Whether a dua belongs to the Istighfar routine page, so it never appears on Today.
    public static func isRoutine(_ item: DuaItem) -> Bool {
        item.scheduleMoment == DayMoment.routine.rawValue
    }

    /// The clock moments where a dua appears. An explicit moment wins; otherwise its type decides.
    /// A dua with neither (a personal dua with no type) shows Throughout the day.
    public static func moments(for item: DuaItem) -> [DayMoment] {
        if let raw = item.scheduleMoment, let explicit = DayMoment(rawValue: raw) {
            return explicit == .doneForToday || explicit == .routine ? [] : [explicit]
        }
        switch item.category {
        case .morning: return [.morning]
        case .morningAndEvening: return [.morning, .evening]
        case .evening: return [.evening]
        case .beforeSleep: return [.beforeSleep]
        case .repentance, .dhikr: return [.throughTheDay, .night]
        case .ease, .general, nil: return [.throughTheDay]
        }
    }

    /// The all-day dhikr that Today falls back to once a sitting is finished.
    public static func isAllDayDhikr(_ item: DuaItem) -> Bool {
        item.category == .dhikr && !isDoneForToday(item) && !isRoutine(item)
    }

    /// The single group a dua sits under in My duas: its first clock moment, or Done for today.
    public static func groupMoment(for item: DuaItem) -> DayMoment {
        if isDoneForToday(item) { return .doneForToday }
        if isRoutine(item) { return .routine }
        return moments(for: item).first ?? .doneForToday
    }
}

/// Orders duas so the one made longest ago (or never made) comes first. Ties keep list order.
public enum DuaRotation {
    public static func ordered(_ items: [DuaItem]) -> [DuaItem] {
        items.enumerated()
            .sorted { lhs, rhs in
                let lhsDate = lhs.element.lastMadeAt ?? .distantPast
                let rhsDate = rhs.element.lastMadeAt ?? .distantPast
                if lhsDate != rhsDate {
                    return lhsDate < rhsDate
                }
                return lhs.offset < rhs.offset
            }
            .map(\.element)
    }
}

/// What has been said in one sitting: one moment on one day. Held in memory, so a new moment or day starts fresh.
public struct SittingProgress: Codable, Equatable, Sendable {
    /// One saying of a dua, kept so Undo can take it back.
    public struct Press: Codable, Equatable, Sendable {
        public let duaID: UUID
        public let previousCount: Int
        public let completedDua: Bool
        public let previousLastMadeAt: Date?
    }

    public let key: String
    public private(set) var completedIDs: Set<UUID> = []
    /// Sayings so far for duas with a repeat count (for example 2 of 3). Cleared once the dua finishes.
    public private(set) var counts: [UUID: Int] = [:]
    /// The dua the user moved to with Next. Cleared when a saying is made.
    public private(set) var focusID: UUID?
    public private(set) var presses: [Press] = []
    /// When the most recent dua in this sitting was finished.
    public private(set) var completedAt: Date?
    /// True once the user chose "Continue with dhikr →" after finishing the moment's set.
    public var continuedWithDhikr: Bool = false

    public init(key: String) {
        self.key = key
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        key = try container.decode(String.self, forKey: .key)
        completedIDs = try container.decodeIfPresent(Set<UUID>.self, forKey: .completedIDs) ?? []
        counts = try container.decodeIfPresent([UUID: Int].self, forKey: .counts) ?? [:]
        focusID = try container.decodeIfPresent(UUID.self, forKey: .focusID)
        presses = try container.decodeIfPresent([Press].self, forKey: .presses) ?? []
        completedAt = try container.decodeIfPresent(Date.self, forKey: .completedAt)
        continuedWithDhikr = try container.decodeIfPresent(Bool.self, forKey: .continuedWithDhikr) ?? false
    }

    /// Identifies the sitting: the day it belongs to and its moment. Before sleep after midnight belongs to the evening before.
    public static func key(
        at date: Date,
        moment: DayMoment,
        morningStartMinutes: Int = 4 * 60,
        calendar: Calendar
    ) -> String {
        var anchor = date
        if moment == .beforeSleep, DaySchedule.minutesOfDay(date, calendar: calendar) < morningStartMinutes {
            anchor = calendar.date(byAdding: .day, value: -1, to: date) ?? date
        }
        let day = Int(calendar.startOfDay(for: anchor).timeIntervalSince1970)
        return "\(day)|\(moment.rawValue)"
    }

    public func count(for id: UUID) -> Int {
        counts[id] ?? 0
    }

    /// Counts one saying of `dua`. Returns true when this saying finishes the dua.
    @discardableResult
    public mutating func press(_ dua: DuaItem, at moment: Date = .now) -> Bool {
        let previous = count(for: dua.id)
        let finishes = previous + 1 >= dua.pressesToFinish
        if finishes {
            counts[dua.id] = nil
            completedIDs.insert(dua.id)
            completedAt = moment
        } else {
            counts[dua.id] = previous + 1
        }
        presses.append(Press(
            duaID: dua.id,
            previousCount: previous,
            completedDua: finishes,
            previousLastMadeAt: dua.lastMadeAt
        ))
        focusID = nil
        return finishes
    }

    /// Takes back the most recent saying. The caller undoes the record when the press finished a dua.
    @discardableResult
    public mutating func undoLastPress() -> Press? {
        guard let last = presses.popLast() else { return nil }
        counts[last.duaID] = last.previousCount == 0 ? nil : last.previousCount
        if last.completedDua {
            completedIDs.remove(last.duaID)
            continuedWithDhikr = false
        }
        focusID = nil
        return last
    }

    public mutating func focus(on id: UUID?) {
        focusID = id
    }
}

/// What Today shows right now.
public struct TodayPlan: Equatable, Sendable {
    public let moment: DayMoment
    public let dua: DuaItem?
    /// True once every dua in this moment is finished, so Today shows all-day dhikr.
    public let isFallback: Bool
    /// Where the current dua sits in this moment, counting from 1. Nil in fallback.
    public let position: Int?
    /// How many duas this moment holds. Nil in fallback.
    public let sittingTotal: Int?
    /// How many duas in this moment have been completed so far.
    public let completedCount: Int
    /// Presses so far for the current dua, out of `pressesToFinish`.
    public let sayingsSoFar: Int
    /// How many times the dua is traditionally said (shown as guidance when above the tally limit).
    public let repeatCount: Int
    /// Presses of Done needed to finish the current dua.
    public let pressesToFinish: Int
    /// True when every dua in this moment has been completed.
    public let isSetComplete: Bool
    /// When the set finished, if known.
    public let completedAt: Date?
    /// True when the user chose to continue with all-day dhikr after finishing the set.
    public let continuedWithDhikr: Bool
}

public enum TodayPlanner {
    /// The plan for `moment`, given what has been said in this sitting.
    public static func plan(items: [DuaItem], moment: DayMoment, sitting: SittingProgress) -> TodayPlan {
        let members = items.filter { DaySchedule.moments(for: $0).contains(moment) }
        let (candidates, isFallback) = candidates(items: items, members: members, sitting: sitting)
        let current = candidates.first { $0.id == sitting.focusID } ?? candidates.first

        let done = members.filter { sitting.completedIDs.contains($0.id) }.count
        let isSetComplete = !members.isEmpty && done >= members.count
        var position: Int?
        var total: Int?
        if !isFallback {
            total = members.count
            position = min(done + 1, members.count)
        }

        return TodayPlan(
            moment: moment,
            dua: current,
            isFallback: isFallback,
            position: position,
            sittingTotal: total,
            completedCount: done,
            sayingsSoFar: current.map { sitting.count(for: $0.id) } ?? 0,
            repeatCount: max(current?.repeatCount ?? 1, 1),
            pressesToFinish: current?.pressesToFinish ?? 1,
            isSetComplete: isSetComplete,
            completedAt: sitting.completedAt,
            continuedWithDhikr: sitting.continuedWithDhikr
        )
    }

    /// The focus to set when "Next dua" is pressed, or nil when there is no other dua to move to.
    public static func nextFocus(
        after currentID: UUID?,
        items: [DuaItem],
        moment: DayMoment,
        sitting: SittingProgress
    ) -> UUID? {
        let members = items.filter { DaySchedule.moments(for: $0).contains(moment) }
        let (candidates, _) = candidates(items: items, members: members, sitting: sitting)
        guard candidates.count > 1 else { return nil }
        guard let currentID, let index = candidates.firstIndex(where: { $0.id == currentID }) else {
            return candidates.first?.id
        }
        return candidates[(index + 1) % candidates.count].id
    }

    /// Duas still to say in this moment, or all-day dhikr once they are finished.
    private static func candidates(
        items: [DuaItem],
        members: [DuaItem],
        sitting: SittingProgress
    ) -> (duas: [DuaItem], isFallback: Bool) {
        let remaining = members.filter { !sitting.completedIDs.contains($0.id) }
        if !remaining.isEmpty {
            return (remaining, false)
        }
        let dhikr = items.filter(DaySchedule.isAllDayDhikr)
        return (DuaRotation.ordered(dhikr), true)
    }
}

/// Where the Istighfar routine stands: the dua to say next, in list order, and how far through it the day is.
public struct RoutinePlan: Equatable, Sendable {
    /// The next dua to say, or nil once the routine is finished (or has no duas yet).
    public let dua: DuaItem?
    /// Where `dua` sits in the routine, counting from 1. Nil when there is no current dua.
    public let position: Int?
    /// How many duas the routine holds.
    public let total: Int
    /// How many duas in the routine have been completed today.
    public let completedCount: Int
    /// True once every dua in the routine is finished.
    public let isComplete: Bool
}

public enum RoutinePlanner {
    /// The routine's duas, in the order they appear in the notebook.
    public static func members(of items: [DuaItem]) -> [DuaItem] {
        items.filter(DaySchedule.isRoutine)
    }

    /// The routine plan for one day's progress. Progress is held per calendar day, so each new day starts again.
    public static func plan(items: [DuaItem], progress: SittingProgress) -> RoutinePlan {
        let members = members(of: items)
        let remaining = members.filter { !progress.completedIDs.contains($0.id) }
        let completed = members.count - remaining.count
        let current = remaining.first
        return RoutinePlan(
            dua: current,
            position: current == nil ? nil : completed + 1,
            total: members.count,
            completedCount: completed,
            isComplete: !members.isEmpty && remaining.isEmpty
        )
    }
}
