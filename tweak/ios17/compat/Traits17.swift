// UITraitListEnvironment as Swift has it: a type of its own beside the class in Traits17.m. Without it iOS 17 reads through nothing when an app
// registers for changes of the trait (Microsoft Teams). Like a trait of an app: nothing sets it. Module UIKit (module-abi-name).
import UIKit

public struct UITraitListEnvironment: UITraitDefinition {
    public static var defaultValue: UIListEnvironment { .unspecified }
    public static var name: String { "ListEnvironment" }
    public static var identifier: String { "UITraitListEnvironment" }
    public static var affectsColorAppearance: Bool { false }
    public static var _isPrivate: Bool { false }
    public static var _defaultValueRepresentsUnspecified: Bool { true }
}
