import CoreLocation
import Foundation
import Observation

/// One-shot, when-in-use location for prayer times. The result is rounded to about 1 km and kept on the device.
@MainActor @Observable
final class LocationService {
    enum State: Equatable {
        case idle, locating, denied, failed, done
    }

    private enum Fix: Sendable {
        case location(Double, Double)
        case denied
        case failed
    }

    private(set) var state: State = .idle
    private let manager = CLLocationManager()

    func locateOnce() async -> PrayerLocation? {
        state = .locating
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
        let fix = await withTaskGroup(of: Fix.self) { group -> Fix in
            group.addTask { await Self.firstFix() }
            group.addTask {
                try? await Task.sleep(for: .seconds(30))
                return .failed
            }
            let first = await group.next() ?? .failed
            group.cancelAll()
            return first
        }
        switch fix {
        case let .location(lat, lon):
            state = .done
            return PrayerLocation(latitude: lat, longitude: lon, timeZoneID: TimeZone.current.identifier).coarse
        case .denied:
            state = .denied
            return nil
        case .failed:
            state = .failed
            return nil
        }
    }

    private nonisolated static func firstFix() async -> Fix {
        let session = CLServiceSession(authorization: .whenInUse)
        defer { session.invalidate() }
        do {
            for try await update in CLLocationUpdate.liveUpdates() {
                if update.authorizationDenied || update.authorizationDeniedGlobally { return .denied }
                if let location = update.location {
                    return .location(location.coordinate.latitude, location.coordinate.longitude)
                }
            }
        } catch {
            return .failed
        }
        return .failed
    }
}
