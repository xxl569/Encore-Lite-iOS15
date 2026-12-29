// HealthKit's moods (iOS 18), of which iOS 17 stores none. Module HealthKit (module-abi-name).
import Foundation
import HealthKit

extension HKStateOfMind {
    public var labels: [HKStateOfMind.Label] { [] }
    public var associations: [HKStateOfMind.Association] { [] }
}
extension HKSamplePredicate {
    // A question that nothing answers. The type it is about is in the name only: the layout is the same for all of them.
    public static func stateOfMind(_ predicate: NSPredicate? = nil) -> HKSamplePredicate<HKStateOfMind> {
        let none: HKSamplePredicate<HKWorkout> = .workout(NSPredicate(value: false))
        return unsafeBitCast(none, to: HKSamplePredicate<HKStateOfMind>.self)
    }
}
