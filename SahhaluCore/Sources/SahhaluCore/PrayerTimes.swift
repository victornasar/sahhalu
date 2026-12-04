import Foundation

/// A saved geographic location used to compute local salat times.
public struct LocationCoordinate: Codable, Equatable, Sendable {
    public var latitude: Double
    public var longitude: Double
    public var label: String

    public init(latitude: Double, longitude: Double, label: String = "") {
        self.latitude = latitude
        self.longitude = longitude
        self.label = label
    }

    /// Parses a manual `"lat, lon"` string (for example `"32.7157, -117.1611"`).
    public static func parseCoordinates(_ input: String) -> LocationCoordinate? {
        let parts = input.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard parts.count == 2,
              let lat = Double(parts[0]),
              let lon = Double(parts[1]),
              (-90.0...90.0).contains(lat),
              (-180.0...180.0).contains(lon)
        else {
            return nil
        }
        return LocationCoordinate(
            latitude: lat,
            longitude: lon,
            label: String(format: "%.2f, %.2f", lat, lon)
        )
    }
}

/// Prayer-time calculation conventions.
public enum PrayerCalculationMethod: String, Codable, CaseIterable, Equatable, Sendable {
    case automatic = "Automatic"
    case isna = "ISNA (North America)"
    case mwl = "Muslim World League"
    case ummAlQura = "Umm al-Qura"
    case egyptian = "Egyptian"
    case karachi = "Karachi"

    public var label: String { rawValue }

    /// Resolves `.automatic` to a regional convention based on coordinates.
    public func resolved(for coordinate: LocationCoordinate) -> PrayerCalculationMethod {
        guard self == .automatic else { return self }
        if (15.0...72.0).contains(coordinate.latitude) && (-170.0 ... -50.0).contains(coordinate.longitude) {
            return .isna
        }
        if (12.0...33.0).contains(coordinate.latitude) && (34.0...60.0).contains(coordinate.longitude) {
            return .ummAlQura
        }
        return .mwl
    }
}

/// The daily salat times in local wall-clock time.
public struct PrayerSchedule: Equatable, Sendable {
    public let fajr: TimeOfDay
    public let sunrise: TimeOfDay
    public let dhuhr: TimeOfDay
    public let asr: TimeOfDay
    public let maghrib: TimeOfDay
    public let isha: TimeOfDay

    public init(
        fajr: TimeOfDay,
        sunrise: TimeOfDay,
        dhuhr: TimeOfDay,
        asr: TimeOfDay,
        maghrib: TimeOfDay,
        isha: TimeOfDay
    ) {
        self.fajr = fajr
        self.sunrise = sunrise
        self.dhuhr = dhuhr
        self.asr = asr
        self.maghrib = maghrib
        self.isha = isha
    }
}

/// Offline astronomical salat-time calculator (NOAA/Meeus solar equations).
public enum PrayerTimeCalculator {
    public static func calculate(
        for date: Date,
        coordinate: LocationCoordinate,
        method: PrayerCalculationMethod = .automatic,
        calendar: Calendar
    ) -> PrayerSchedule {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        let year = components.year ?? 2026
        let month = components.month ?? 1
        let day = components.day ?? 1

        let timeZoneHours = Double(calendar.timeZone.secondsFromGMT(for: date)) / 3600.0
        let jd = julianDay(year: year, month: month, day: day) - coordinate.longitude / (15.0 * 24.0)
        let (declination, eqTime) = sunPosition(jd: jd)

        let solarNoon = 12.0 + timeZoneHours - coordinate.longitude / 15.0 - eqTime
        let latRad = degreesToRadians(coordinate.latitude)
        let declRad = degreesToRadians(declination)

        let sunriseAngle = -0.833
        let sunriseOffset = hourAngle(latitude: latRad, declination: declRad, altitudeDegrees: sunriseAngle)
        let sunriseHours = solarNoon - (sunriseOffset ?? 6.0)
        let maghribHours = solarNoon + (sunriseOffset ?? 6.0)

        // Standard (Shafi'i / Maliki / Hanbali) Asr: shadow length = 1 + tan(|lat - decl|).
        let asrAltitude = radiansToDegrees(atan(1.0 / (1.0 + tan(abs(latRad - declRad)))))
        let asrOffset = hourAngle(latitude: latRad, declination: declRad, altitudeDegrees: asrAltitude) ?? 3.5
        let asrHours = solarNoon + asrOffset

        let resolved = method.resolved(for: coordinate)
        let fajrAngle: Double
        let ishaAngle: Double?
        let ishaMinutesAfterMaghrib: Double?

        switch resolved {
        case .isna:
            fajrAngle = 15.0
            ishaAngle = 15.0
            ishaMinutesAfterMaghrib = nil
        case .mwl, .automatic:
            fajrAngle = 18.0
            ishaAngle = 17.0
            ishaMinutesAfterMaghrib = nil
        case .ummAlQura:
            fajrAngle = 18.5
            ishaAngle = nil
            ishaMinutesAfterMaghrib = 90.0
        case .egyptian:
            fajrAngle = 19.5
            ishaAngle = 17.5
            ishaMinutesAfterMaghrib = nil
        case .karachi:
            fajrAngle = 18.0
            ishaAngle = 18.0
            ishaMinutesAfterMaghrib = nil
        }

        let fajrHours: Double
        if let offset = hourAngle(latitude: latRad, declination: declRad, altitudeDegrees: -fajrAngle) {
            fajrHours = solarNoon - offset
        } else {
            // High-latitude fallback: 1/7th of the night before sunrise.
            fajrHours = max(sunriseHours - 1.5, 2.0)
        }

        let ishaHours: Double
        if let fixedMinutes = ishaMinutesAfterMaghrib {
            ishaHours = maghribHours + fixedMinutes / 60.0
        } else if let angle = ishaAngle,
                  let offset = hourAngle(latitude: latRad, declination: declRad, altitudeDegrees: -angle) {
            ishaHours = solarNoon + offset
        } else {
            ishaHours = min(maghribHours + 1.5, 23.75)
        }

        return PrayerSchedule(
            fajr: timeOfDay(fromHours: fajrHours),
            sunrise: timeOfDay(fromHours: sunriseHours),
            dhuhr: timeOfDay(fromHours: solarNoon),
            asr: timeOfDay(fromHours: asrHours),
            maghrib: timeOfDay(fromHours: maghribHours),
            isha: timeOfDay(fromHours: ishaHours)
        )
    }

    private static func julianDay(year: Int, month: Int, day: Int) -> Double {
        var y = year
        var m = month
        if m <= 2 {
            y -= 1
            m += 12
        }
        let a = floor(Double(y) / 100.0)
        let b = 2.0 - a + floor(a / 4.0)
        return floor(365.25 * Double(y + 4716))
            + floor(30.6001 * Double(m + 1))
            + Double(day) + b - 1524.5
    }

    private static func sunPosition(jd: Double) -> (declination: Double, equationOfTimeHours: Double) {
        let d = jd - 2451545.0
        let g = fixAngle(357.529 + 0.98560028 * d)
        let q = fixAngle(280.459 + 0.98564736 * d)
        let l = fixAngle(q + 1.915 * sin(degreesToRadians(g)) + 0.020 * sin(degreesToRadians(2.0 * g)))
        let e = 23.439 - 0.00000036 * d

        let ra = radiansToDegrees(atan2(cos(degreesToRadians(e)) * sin(degreesToRadians(l)), cos(degreesToRadians(l)))) / 15.0
        let raFixed = fixHour(ra)
        let declination = radiansToDegrees(asin(sin(degreesToRadians(e)) * sin(degreesToRadians(l))))
        var eqTime = q / 15.0 - raFixed
        if eqTime > 12.0 { eqTime -= 24.0 }
        if eqTime < -12.0 { eqTime += 24.0 }
        return (declination, eqTime)
    }

    /// Returns the hour angle in hours for a given solar altitude, or nil if the sun never reaches that altitude.
    private static func hourAngle(latitude: Double, declination: Double, altitudeDegrees: Double) -> Double? {
        let numerator = sin(degreesToRadians(altitudeDegrees)) - sin(latitude) * sin(declination)
        let denominator = cos(latitude) * cos(declination)
        guard abs(denominator) > 1e-9 else { return nil }
        let cosH = numerator / denominator
        guard (-1.0...1.0).contains(cosH) else { return nil }
        return radiansToDegrees(acos(cosH)) / 15.0
    }

    private static func timeOfDay(fromHours hours: Double) -> TimeOfDay {
        let clamped = min(max(hours, 0.0), 23.99)
        let totalMinutes = Int((clamped * 60.0).rounded())
        return TimeOfDay(hour: min(totalMinutes / 60, 23), minute: totalMinutes % 60)
    }

    private static func degreesToRadians(_ deg: Double) -> Double { deg * .pi / 180.0 }
    private static func radiansToDegrees(_ rad: Double) -> Double { rad * 180.0 / .pi }

    private static func fixAngle(_ a: Double) -> Double {
        let r = a.truncatingRemainder(dividingBy: 360.0)
        return r < 0 ? r + 360.0 : r
    }

    private static func fixHour(_ h: Double) -> Double {
        let r = h.truncatingRemainder(dividingBy: 24.0)
        return r < 0 ? r + 24.0 : r
    }
}
