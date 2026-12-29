// The protocols of Control Center controls (iOS 18), as SwiftUI declares them. iOS 17.0 has no place for a control: an app's are declared
// in its WidgetBundle and never evaluated. shims/widgets/ControlWidget.swift with every requirement. Module SwiftUI (module-abi-name).
import SwiftUI

@MainActor @preconcurrency public protocol ControlWidgetConfiguration {
    associatedtype Body: ControlWidgetConfiguration
    @MainActor @preconcurrency var body: Body { get }
    @MainActor @preconcurrency static func _makeWidgetControlConfiguration(control: _GraphValue<Self>, inputs: _WidgetInputs) -> _WidgetOutputs
}
extension ControlWidgetConfiguration {
    @MainActor @preconcurrency public static func _makeWidgetControlConfiguration(control: _GraphValue<Self>, inputs: _WidgetInputs) -> _WidgetOutputs { fatalError("no controls") }
}

@MainActor @preconcurrency public protocol ControlWidgetTemplate {
    associatedtype Body: ControlWidgetTemplate
    @MainActor @preconcurrency var body: Body { get }
    @MainActor @preconcurrency static var _controlType: any Any.Type { get }
    @MainActor @preconcurrency static func _makeControlWidgetTemplate(control: _GraphValue<Self>, inputs: _WidgetInputs) -> _WidgetOutputs
}
extension ControlWidgetTemplate {
    @MainActor @preconcurrency public static var _controlType: any Any.Type { Self.self }
    @MainActor @preconcurrency public static func _makeControlWidgetTemplate(control: _GraphValue<Self>, inputs: _WidgetInputs) -> _WidgetOutputs { fatalError("no controls") }
}

@MainActor @preconcurrency public protocol ControlWidget {
    @MainActor @preconcurrency init()
    associatedtype Body: ControlWidgetConfiguration
    @MainActor @preconcurrency var body: Body { get }
}

public struct _ControlWidgetAdaptor<Base: ControlWidget>: Widget {
    nonisolated public init() {}
    nonisolated public init(_ base: Base) {}
    public var body: some WidgetConfiguration { EmptyWidgetConfiguration() }
}
