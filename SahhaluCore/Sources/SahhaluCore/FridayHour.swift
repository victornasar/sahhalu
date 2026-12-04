import Foundation

/// Where the Friday hour stands right now.
public enum FridayHourStatus: Equatable, Sendable {
    /// Not Friday. The hour is described, not counted down.
    case notFriday
    /// Friday, but no location is set, so Maghrib (and so the hour) is unknown.
    case needsLocation
    /// Friday, before the hour begins.
    case upcoming(start: TimeOfDay, maghrib: TimeOfDay)
    /// Friday, inside the last hour before Maghrib.
    case now(maghrib: TimeOfDay)
    /// Friday, after Maghrib has come in.
    case passed
}

/// The last hour before Maghrib on Fridays, when the Prophet ﷺ said there is an hour in which a dua is answered.
public enum FridayHour {
    /// Length of the window, in minutes, ending at Maghrib.
    public static let lengthMinutes = 60

    /// Friday in the calendar's time zone (Gregorian weekday 6).
    public static func isFriday(_ date: Date, calendar: Calendar) -> Bool {
        calendar.component(.weekday, from: date) == 6
    }

    /// The window as minutes from midnight: one hour before Maghrib, up to (not including) Maghrib.
    public static func window(maghrib: TimeOfDay) -> Range<Int> {
        let end = maghrib.hour * 60 + maghrib.minute
        return max(0, end - lengthMinutes)..<end
    }

    /// Whether `date` falls inside the Friday hour for the given Maghrib.
    public static func isActive(at date: Date, maghrib: TimeOfDay, calendar: Calendar) -> Bool {
        guard isFriday(date, calendar: calendar) else { return false }
        return window(maghrib: maghrib).contains(DaySchedule.minutesOfDay(date, calendar: calendar))
    }

    /// The status to show at `date`. `maghrib` is today's Maghrib when a location is set, otherwise nil.
    public static func status(at date: Date, maghrib: TimeOfDay?, calendar: Calendar) -> FridayHourStatus {
        guard isFriday(date, calendar: calendar) else { return .notFriday }
        guard let maghrib else { return .needsLocation }

        let minutes = DaySchedule.minutesOfDay(date, calendar: calendar)
        let window = window(maghrib: maghrib)
        if window.contains(minutes) {
            return .now(maghrib: maghrib)
        }
        if minutes < window.lowerBound {
            let start = TimeOfDay(hour: window.lowerBound / 60, minute: window.lowerBound % 60)
            return .upcoming(start: start, maghrib: maghrib)
        }
        return .passed
    }
}
