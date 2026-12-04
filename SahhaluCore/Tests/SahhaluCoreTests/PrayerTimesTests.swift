import Foundation
import Testing
@testable import SahhaluCore

@Suite("PrayerTimes")
struct PrayerTimesTests {
    private static func calendar(offsetHours: Int) -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: offsetHours * 3600)!
        return cal
    }

    private static func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12, minute: Int = 0, calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    @Test("San Diego in December produces realistic ISNA prayer times in order")
    func sanDiegoDecember() {
        let cal = Self.calendar(offsetHours: -8)
        let d = Self.date(2026, 12, 3, calendar: cal)
        let sanDiego = LocationCoordinate(latitude: 32.7157, longitude: -117.1611, label: "San Diego")

        #expect(PrayerCalculationMethod.automatic.resolved(for: sanDiego) == .isna)

        let times = PrayerTimeCalculator.calculate(for: d, coordinate: sanDiego, method: .automatic, calendar: cal)
        #expect(times.fajr < times.sunrise)
        #expect(times.sunrise < times.dhuhr)
        #expect(times.dhuhr < times.asr)
        #expect(times.asr < times.maghrib)
        #expect(times.maghrib < times.isha)

        #expect((4...6).contains(times.fajr.hour))
        #expect((11...12).contains(times.dhuhr.hour))
        #expect((14...15).contains(times.asr.hour))
        #expect((16...17).contains(times.maghrib.hour))
        #expect((17...19).contains(times.isha.hour))
    }

    @Test("Makkah auto-selects Umm al-Qura and sets Isha 90 minutes after Maghrib")
    func makkahUmmAlQura() {
        let cal = Self.calendar(offsetHours: 3)
        let d = Self.date(2026, 6, 15, calendar: cal)
        let makkah = LocationCoordinate(latitude: 21.4225, longitude: 39.8262, label: "Makkah")

        #expect(PrayerCalculationMethod.automatic.resolved(for: makkah) == .ummAlQura)

        let times = PrayerTimeCalculator.calculate(for: d, coordinate: makkah, method: .automatic, calendar: cal)
        let maghribMinutes = times.maghrib.hour * 60 + times.maghrib.minute
        let ishaMinutes = times.isha.hour * 60 + times.isha.minute
        #expect(ishaMinutes - maghribMinutes == 90)
    }

    @Test("London auto-selects MWL and handles high-latitude summer cleanly")
    func londonSummer() {
        let cal = Self.calendar(offsetHours: 1)
        let d = Self.date(2026, 6, 21, calendar: cal)
        let london = LocationCoordinate(latitude: 51.5072, longitude: -0.1276, label: "London")

        #expect(PrayerCalculationMethod.automatic.resolved(for: london) == .mwl)

        let times = PrayerTimeCalculator.calculate(for: d, coordinate: london, method: .automatic, calendar: cal)
        #expect(times.fajr < times.sunrise)
        #expect(times.sunrise < times.dhuhr)
        #expect(times.dhuhr < times.asr)
        #expect(times.asr < times.maghrib)
        #expect(times.maghrib < times.isha)
    }

    @Test("Manual coordinate strings parse when valid and reject out-of-range values")
    func parseCoordinates() {
        let parsed = LocationCoordinate.parseCoordinates("32.7157, -117.1611")
        #expect(parsed?.latitude == 32.7157)
        #expect(parsed?.longitude == -117.1611)
        #expect(LocationCoordinate.parseCoordinates("San Diego") == nil)
        #expect(LocationCoordinate.parseCoordinates("95, 0") == nil)
    }

    @Test("DaySchedule maps salat times to Sahhalu moments")
    func prayerScheduleMapsToMoments() {
        let cal = Self.calendar(offsetHours: -8)
        let schedule = PrayerSchedule(
            fajr: TimeOfDay(hour: 5, minute: 20),
            sunrise: TimeOfDay(hour: 6, minute: 35),
            dhuhr: TimeOfDay(hour: 11, minute: 45),
            asr: TimeOfDay(hour: 14, minute: 25),
            maghrib: TimeOfDay(hour: 16, minute: 45),
            isha: TimeOfDay(hour: 18, minute: 5)
        )
        let bed = TimeOfDay(hour: 22, minute: 30)

        #expect(DaySchedule.moment(at: Self.date(2026, 12, 3, hour: 5, minute: 19, calendar: cal), prayerSchedule: schedule, bedtime: bed, calendar: cal) == .beforeSleep)
        #expect(DaySchedule.moment(at: Self.date(2026, 12, 3, hour: 5, minute: 20, calendar: cal), prayerSchedule: schedule, bedtime: bed, calendar: cal) == .morning)
        #expect(DaySchedule.moment(at: Self.date(2026, 12, 3, hour: 11, minute: 45, calendar: cal), prayerSchedule: schedule, bedtime: bed, calendar: cal) == .throughTheDay)
        #expect(DaySchedule.moment(at: Self.date(2026, 12, 3, hour: 14, minute: 25, calendar: cal), prayerSchedule: schedule, bedtime: bed, calendar: cal) == .evening)
        #expect(DaySchedule.moment(at: Self.date(2026, 12, 3, hour: 18, minute: 5, calendar: cal), prayerSchedule: schedule, bedtime: bed, calendar: cal) == .night)
        #expect(DaySchedule.moment(at: Self.date(2026, 12, 3, hour: 22, minute: 30, calendar: cal), prayerSchedule: schedule, bedtime: bed, calendar: cal) == .beforeSleep)
    }
}
