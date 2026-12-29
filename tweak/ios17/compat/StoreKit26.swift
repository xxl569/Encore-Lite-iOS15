// StoreKit of iOS 26. Module StoreKit (module-abi-name).
import Foundation
import StoreKit

// iOS 17 never throws it.
public struct InvalidRequestError: Error, Sendable {
    public let code: Int64
    public let message: String
}
