import CoreLocation
import Foundation
import SahhaluCore

/// Resolves a manual city/coordinate string or (when opted in) the Mac's current location.
@MainActor
final class LocationProvider: NSObject, CLLocationManagerDelegate {
    static let shared = LocationProvider()

    private let geocoder = CLGeocoder()
    private lazy var manager: CLLocationManager = {
        let m = CLLocationManager()
        m.delegate = self
        m.desiredAccuracy = kCLLocationAccuracyKilometer
        return m
    }()

    private var pendingContinuation: CheckedContinuation<LocationCoordinate, Error>?

    enum LookupError: LocalizedError {
        case emptyQuery
        case notFound
        case denied

        var errorDescription: String? {
            switch self {
            case .emptyQuery: return "Enter a city name or coordinates."
            case .notFound: return "Couldn't find that place. Try a city name or latitude, longitude."
            case .denied: return "Location access isn't enabled. You can enter a city manually instead."
            }
        }
    }

    /// Resolves `"lat, lon"` offline, or geocodes a city name without requiring Location Services permission.
    func resolve(query: String) async throws -> LocationCoordinate {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw LookupError.emptyQuery }
        if let parsed = LocationCoordinate.parseCoordinates(trimmed) {
            return parsed
        }
        let placemarks = try await geocoder.geocodeAddressString(trimmed)
        guard let placemark = placemarks.first, let loc = placemark.location else {
            throw LookupError.notFound
        }
        let label = [placemark.locality, placemark.administrativeArea, placemark.country]
            .compactMap { $0 }
            .prefix(2)
            .joined(separator: ", ")
        return LocationCoordinate(
            latitude: loc.coordinate.latitude,
            longitude: loc.coordinate.longitude,
            label: label.isEmpty ? trimmed : label
        )
    }

    /// Requests a one-shot location fix via macOS Location Services (opt-in only).
    func requestCurrentLocation() async throws -> LocationCoordinate {
        let status = manager.authorizationStatus
        if status == .denied || status == .restricted {
            throw LookupError.denied
        }
        return try await withCheckedThrowingContinuation { continuation in
            pendingContinuation = continuation
            if status == .notDetermined {
                manager.requestWhenInUseAuthorization()
            }
            manager.requestLocation()
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        Task { @MainActor in
            guard let continuation = pendingContinuation else { return }
            pendingContinuation = nil
            let placemarks = try? await geocoder.reverseGeocodeLocation(loc)
            let placemark = placemarks?.first
            let label = [placemark?.locality, placemark?.administrativeArea]
                .compactMap { $0 }
                .joined(separator: ", ")
            let fallback = String(format: "%.2f, %.2f", loc.coordinate.latitude, loc.coordinate.longitude)
            continuation.resume(returning: LocationCoordinate(
                latitude: loc.coordinate.latitude,
                longitude: loc.coordinate.longitude,
                label: label.isEmpty ? fallback : label
            ))
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            guard let continuation = pendingContinuation else { return }
            pendingContinuation = nil
            continuation.resume(throwing: error)
        }
    }
}
