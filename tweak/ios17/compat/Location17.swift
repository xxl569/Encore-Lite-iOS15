// Why there is no location, as iOS 18 tells it with each update and event; iOS 17 is asked for its state instead.
// Module CoreLocation (module-abi-name).
import CoreLocation

private enum Now {
    nonisolated(unsafe) static let manager = CLLocationManager()
    static var status: CLAuthorizationStatus { manager.authorizationStatus }
    static var limited: Bool { manager.accuracyAuthorization == .reducedAccuracy }
}
extension CLLocationUpdate {
    public var accuracyLimited: Bool { Now.limited }
    public var authorizationDenied: Bool { Now.status == .denied }
    public var authorizationDeniedGlobally: Bool { !CLLocationManager.locationServicesEnabled() }
    public var authorizationRestricted: Bool { Now.status == .restricted }
    public var authorizationRequestInProgress: Bool { Now.status == .notDetermined }
    public var insufficientlyInUse: Bool { false }
    public var locationUnavailable: Bool { location == nil }
    public var serviceSessionRequired: Bool { false }
    public var stationary: Bool { isStationary }
}
extension CLMonitor.Event {
    public var accuracyLimited: Bool { Now.limited }
    public var authorizationDenied: Bool { Now.status == .denied }
    public var authorizationDeniedGlobally: Bool { !CLLocationManager.locationServicesEnabled() }
    public var authorizationRestricted: Bool { Now.status == .restricted }
    public var authorizationRequestInProgress: Bool { Now.status == .notDetermined }
    public var insufficientlyInUse: Bool { false }
    public var serviceSessionRequired: Bool { false }
    public var conditionLimitExceeded: Bool { false }
    public var conditionUnsupported: Bool { false }
    public var persistenceUnavailable: Bool { false }
}
