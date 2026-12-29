// What iOS 18 added to a type of StoreKit that iOS 17 has. Module StoreKit (module-abi-name).
import StoreKit

extension PurchaseIntent {
    // The win-back offer a purchase began with: the App Store of iOS 17 makes none.
    public var offer: Product.SubscriptionOffer? { nil }
}
