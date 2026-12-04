import Foundation

public struct TimeOfDay: Codable, Hashable, Comparable, Sendable {
    public var hour: Int
    public var minute: Int

    public init(hour: Int, minute: Int) {
        self.hour = min(max(hour, 0), 23)
        self.minute = min(max(minute, 0), 59)
    }

    public static func < (lhs: TimeOfDay, rhs: TimeOfDay) -> Bool {
        (lhs.hour, lhs.minute) < (rhs.hour, rhs.minute)
    }
}

public struct ReminderSettings: Codable, Equatable, Sendable {
    /// How long a snoozed reminder waits before returning.
    public static let snoozeInterval: TimeInterval = 30 * 60

    public var isEnabled: Bool
    public var times: [TimeOfDay]
    /// When the Morning sitting begins.
    public var morningStart: TimeOfDay
    /// When the Evening sitting begins.
    public var eveningStart: TimeOfDay
    /// When Today switches to the Before sleep duas. Saved notebooks without it get the default.
    public var bedtime: TimeOfDay
    /// Optional geographic location for local salat times. When nil, manual moment times are used.
    public var location: LocationCoordinate?
    /// Calculation convention used when `location` is set.
    public var calculationMethod: PrayerCalculationMethod

    public init(
        isEnabled: Bool = true,
        times: [TimeOfDay] = [
            TimeOfDay(hour: 7, minute: 30),
            TimeOfDay(hour: 12, minute: 30),
            TimeOfDay(hour: 16, minute: 30),
        ],
        morningStart: TimeOfDay = DaySchedule.defaultMorningStart,
        eveningStart: TimeOfDay = DaySchedule.defaultEveningStart,
        bedtime: TimeOfDay = DaySchedule.defaultBedtime,
        location: LocationCoordinate? = nil,
        calculationMethod: PrayerCalculationMethod = .automatic
    ) {
        self.isEnabled = isEnabled
        self.times = times
        self.morningStart = DaySchedule.clampedMorningStart(morningStart)
        self.eveningStart = DaySchedule.clampedEveningStart(eveningStart)
        self.bedtime = DaySchedule.clampedBedtime(bedtime)
        self.location = location
        self.calculationMethod = calculationMethod
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        isEnabled = try container.decode(Bool.self, forKey: .isEnabled)
        times = try container.decode([TimeOfDay].self, forKey: .times)
        morningStart = DaySchedule.clampedMorningStart(
            try container.decodeIfPresent(TimeOfDay.self, forKey: .morningStart) ?? DaySchedule.defaultMorningStart
        )
        eveningStart = DaySchedule.clampedEveningStart(
            try container.decodeIfPresent(TimeOfDay.self, forKey: .eveningStart) ?? DaySchedule.defaultEveningStart
        )
        bedtime = DaySchedule.clampedBedtime(
            try container.decodeIfPresent(TimeOfDay.self, forKey: .bedtime) ?? DaySchedule.defaultBedtime
        )
        location = try container.decodeIfPresent(LocationCoordinate.self, forKey: .location)
        calculationMethod = try container.decodeIfPresent(PrayerCalculationMethod.self, forKey: .calculationMethod) ?? .automatic
    }
}

public struct PlannedReminder: Equatable, Sendable {
    public let id: String
    public let fireDate: Date
}

/// Decides which dua reminders should exist. Pure: callers pass in "now" and whether dua was made today.
///
/// Rules:
/// - Only future times are planned. Missed times are never queued as catch-up.
/// - Once dua is made today, no more reminders are planned for today. Tomorrow is unaffected.
public enum ReminderPlanner {
    public static let identifierPrefix = "sahhalu.plan."

    public static func plan(
        settings: ReminderSettings,
        duaDoneToday: Bool,
        now: Date,
        calendar: Calendar,
        horizonDays: Int = 7
    ) -> [PlannedReminder] {
        guard settings.isEnabled else { return [] }
        let startOfToday = calendar.startOfDay(for: now)
        var planned: [PlannedReminder] = []

        for offset in 0..<horizonDays {
            if offset == 0 && duaDoneToday { continue }
            guard let day = calendar.date(byAdding: .day, value: offset, to: startOfToday) else { continue }
            let key = dayKey(for: day, calendar: calendar)

            for time in settings.times.sorted() {
                guard
                    let fire = calendar.date(
                        bySettingHour: time.hour,
                        minute: time.minute,
                        second: 0,
                        of: day
                    ),
                    fire > now
                else { continue }

                let id = "\(identifierPrefix)\(key).dua.\(time.hour)-\(time.minute)"
                planned.append(PlannedReminder(id: id, fireDate: fire))
            }
        }
        return planned
    }

    static func dayKey(for day: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: day)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}
