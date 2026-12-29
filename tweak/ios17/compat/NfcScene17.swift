// _CoreNFC_UIKit, newer than iOS 17.3: what opened a scene, if a card reader did. Module _CoreNFC_UIKit (module-abi-name). Here none does.
import UIKit

public enum NFCWindowSceneEvent: Hashable, Codable, CustomStringConvertible {
    case readerDetected, presentation
    public var description: String { self == .readerDetected ? "readerDetected" : "presentation" }
}
public protocol NFCWindowSceneDelegate {
    func windowScene(_ windowScene: UIWindowScene, didReceiveNFCWindowSceneEvent event: NFCWindowSceneEvent)
}
extension UIScene.ConnectionOptions {
    @MainActor @preconcurrency public var nfcEvent: NFCWindowSceneEvent? { nil }
}
