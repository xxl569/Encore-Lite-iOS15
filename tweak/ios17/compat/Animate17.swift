// UIView.animate with an Animation of SwiftUI (iOS 18): iOS 17.0 cannot tell its curve, so UIKit's usual one. Module SwiftUI (module-abi-name).
import SwiftUI
import UIKit

extension UIView {
    @MainActor @preconcurrency public static func animate(_ animation: Animation, changes: () -> Void, completion: (() -> Void)? = nil) {
        withoutActuallyEscaping(changes) { run in       // UIKit calls it before it returns
            UIView.animate(withDuration: 0.35, delay: 0, options: [.allowUserInteraction, .beginFromCurrentState], animations: run) { _ in completion?() }
        }
    }
}
