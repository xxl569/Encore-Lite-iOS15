// LockedCameraCapture of iOS 18: what an app's camera took while the iPhone was locked. iOS 17 has no such camera, so there never is
// anything. Only the side of the app, which camera apps ask as they open; the extension itself does not run. Module LockedCameraCapture
// (module-abi-name).
import Foundation

public final class LockedCameraCaptureManager: Sendable {
    public enum SessionContentUpdate: Sendable {
        case initial([URL])
        case added(URL)
        case removed(URL)
    }
    public static let shared = LockedCameraCaptureManager()
    private init() {}
    public var sessionContentURLs: [URL] { [] }
    public var sessionContentUpdates: some AsyncSequence { AsyncStream<SessionContentUpdate> { $0.yield(.initial([])) } }     // and stays open
    public func invalidateSessionContent(at url: URL) async throws {}
}
