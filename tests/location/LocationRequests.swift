// swiftc -parse-as-library shims/location/LocationSessions.swift tests/location/LocationRequests.swift -o /tmp/location
// Stand in for the bridging header and the main bundle. All callbacks are driven on the main queue.
import Foundation

enum Bundle {
    static let main = BundleValues()
    final class BundleValues {
        var info: [String: Any] = [:]
        func object(forInfoDictionaryKey key: String) -> Any? { info[key] }
    }
}
public final class CLLocation { public var speed = 1.0 }
enum CLAuthorizationStatus { case notDetermined, denied, restricted, authorizedWhenInUse, authorizedAlways }
enum CLAccuracyAuthorization { case reducedAccuracy, fullAccuracy }
enum CLActivityType { case other, automotiveNavigation, otherNavigation, fitness, airborne }
protocol CLLocationManagerDelegate: AnyObject {
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager)
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation])
}
extension CLLocationManagerDelegate {
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {}
}
final class CLLocationManager {
    static var initial = CLAuthorizationStatus.notDetermined
    static var last: CLLocationManager!
    init() { Self.last = self }
    weak var delegate: CLLocationManagerDelegate?
    var authorizationStatus = initial
    var accuracyAuthorization = CLAccuracyAuthorization.reducedAccuracy
    var activityType = CLActivityType.other
    var calls: [String] = []
    func requestWhenInUseAuthorization() { calls.append("when") }
    func requestAlwaysAuthorization() { calls.append("always") }
    func requestTemporaryFullAccuracyAuthorization(withPurposeKey key: String) { calls.append(key) }
    func startUpdatingLocation() { calls.append("start") }
    func stopUpdatingLocation() { calls.append("stop") }
    func change(_ status: CLAuthorizationStatus) {
        authorizationStatus = status
        delegate?.locationManagerDidChangeAuthorization(self)
    }
}

@main struct LocationTest {
    static func drain() async {
        await withCheckedContinuation { continuation in DispatchQueue.main.async { continuation.resume() } }
    }
    @MainActor static func main() async throws {
        let when = "NSLocationWhenInUseUsageDescription", always = "NSLocationAlwaysAndWhenInUseUsageDescription"
        let temporary = "NSLocationTemporaryUsageDescriptionDictionary"
        for info in [[:], [when: " \n"], [when: 42]] as [[String: Any]] {
            Bundle.main.info = info
            var updates = CLLocationUpdate.liveUpdates().makeAsyncIterator()
            let first = try await updates.next()
            precondition(first?.authorizationDenied == true && first?.authorizationRequestInProgress == false)
            let end = try await updates.next()
            precondition(end == nil && CLLocationManager.last.calls.isEmpty)
        }
        Bundle.main.info = [when: "Map"]
        var live = CLLocationUpdate.liveUpdates(.fitness).makeAsyncIterator()
        let pending = try await live.next()
        let manager = CLLocationManager.last!
        precondition(pending?.authorizationRequestInProgress == true && manager.calls == ["when"])
        manager.change(.authorizedWhenInUse)
        let location = CLLocation()
        manager.delegate?.locationManager(manager, didUpdateLocations: [location])
        let fix = try await live.next()
        precondition(fix?.location === location && manager.activityType == .fitness)
        manager.change(.denied)
        manager.delegate?.locationManager(manager, didUpdateLocations: [location])
        let denied = try await live.next()
        precondition(denied?.authorizationDenied == true && denied?.location == nil)
        manager.change(.authorizedAlways)
        precondition(manager.calls == ["when", "start", "stop", "start"])

        let incomplete = CLServiceSession(authorization: .always)
        await drain()
        precondition(CLLocationManager.last.calls.isEmpty)
        incomplete.invalidate()
        Bundle.main.info = [when: "Map", always: "Route", temporary: ["Trip": "Directions"]]
        let session = CLServiceSession(authorization: .always, fullAccuracyPurposeKey: "Trip")
        await drain()
        let service = CLLocationManager.last!
        precondition(service.calls == ["always"])
        service.change(.authorizedWhenInUse)
        service.change(.authorizedAlways)
        precondition(service.calls == ["always", "Trip"])
        session.invalidate()
        await drain()
        precondition(service.delegate == nil)

        CLLocationManager.initial = .authorizedWhenInUse
        let wrong = CLServiceSession(authorization: .none, fullAccuracyPurposeKey: "Other")
        await drain()
        precondition(CLLocationManager.last.calls.isEmpty)
        wrong.invalidate()
        Bundle.main.info = [:]
        do {
            var authorized = CLLocationUpdate.liveUpdates().makeAsyncIterator()
            _ = try await authorized.next()
            precondition(CLLocationManager.last.calls == ["start"])
        }
        await drain()
        precondition(CLLocationManager.last.calls == ["start", "stop"] && CLLocationManager.last.delegate == nil)
        let listener = Task {
            var iterator = CLLocationUpdate.liveUpdates().makeAsyncIterator()
            while let _ = try await iterator.next() {}
        }
        while CLLocationManager.last.delegate == nil { await Task.yield() }
        let running = CLLocationManager.last!
        precondition(running.calls == ["start"])
        listener.cancel()
        try await listener.value
        await drain()
        precondition(running.calls == ["start", "stop"] && running.delegate == nil)
        print("Location request tests passed")
    }
}
