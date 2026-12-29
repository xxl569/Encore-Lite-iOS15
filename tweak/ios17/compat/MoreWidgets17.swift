// Controls of iOS 18 for iOS 17.0, which has nowhere to show one: they only have to be there when a WidgetBundle names them.
// Module WidgetKit (module-abi-name).
import AppIntents
import SwiftUI
import WidgetKit

public protocol AppIntentControlValueProvider {
    associatedtype Value
    associatedtype Configuration: ControlConfigurationIntent
    func previewValue(configuration: Self.Configuration) -> Self.Value
    func currentValue(configuration: Self.Configuration) async throws -> Self.Value
}

@MainActor @preconcurrency public struct AppIntentControlConfiguration<Configuration: ControlConfigurationIntent, Content: ControlWidgetTemplate>: ControlWidgetConfiguration {
    let kind: String
    public var body: some ControlWidgetConfiguration { self }
    @MainActor @preconcurrency public init<Provider: EncoreWidgets17::AppIntentControlValueProvider>(kind: String, provider: Provider,
        @ControlWidgetTemplateBuilder content: @escaping (Provider.Value) -> Content) where Configuration == Provider.Configuration { self.kind = kind }
    @MainActor @preconcurrency public init(kind: String, intent: Configuration.Type = Configuration.self,
        @ControlWidgetTemplateBuilder content: @escaping (Configuration) -> Content) { self.kind = kind }
}

extension ControlWidgetTemplate {
    @MainActor @preconcurrency public func privacySensitive(_ sensitive: Bool = true) -> some ControlWidgetTemplate { self }
}
extension ControlWidgetConfiguration {
    @MainActor @preconcurrency public func promptsForUserConfiguration() -> some ControlWidgetConfiguration { self }
}
extension View {
    @MainActor @preconcurrency public func controlWidgetActionHint(_ hint: Text) -> some View { self }
    @MainActor @preconcurrency public func controlWidgetActionHint(_ hintKey: LocalizedStringKey) -> some View { self }
    @_disfavoredOverload @MainActor @preconcurrency public func controlWidgetActionHint<S: StringProtocol>(_ hint: S) -> some View { self }
}

private func button<Label: View, Action: AppIntent>(_ action: Action, _ label: @escaping () -> Label) -> ControlWidgetButton<Label, ControlWidgetButtonDefaultActionLabel, Action> {
    ControlWidgetButton(action: action, label: label)
}
extension ControlWidgetButton {
    @MainActor @preconcurrency public init(action: Action, @ViewBuilder label: @escaping () -> Label)
        where ActionLabel == ControlWidgetButtonDefaultActionLabel, Action: OpenIntent { self = button(action, label) }
    // The label for the time of the action is not kept: only the type tells of it.
    @MainActor @preconcurrency public init(action: Action, @ViewBuilder label: @escaping () -> Label, @ViewBuilder actionLabel: @escaping (Bool) -> ActionLabel)
        where Action: AppIntent { self = unsafeBitCast(button(action, label), to: Self.self) }
}
extension ControlWidgetButton where Label == Text {
    @MainActor @preconcurrency public init(_ titleKey: LocalizedStringKey, action: Action, @ViewBuilder actionLabel: @escaping (Bool) -> ActionLabel)
        where Action: AppIntent { self = unsafeBitCast(button(action) { Text(titleKey) }, to: Self.self) }
    @_disfavoredOverload @MainActor @preconcurrency public init(_ title: some StringProtocol, action: Action, @ViewBuilder actionLabel: @escaping (Bool) -> ActionLabel)
        where Action: AppIntent { let text = String(title); self = unsafeBitCast(button(action) { Text(verbatim: text) }, to: Self.self) }
}
extension ControlInfo {
    public func configurationIntent<Intent: ControlConfigurationIntent>(of intentType: Intent.Type = Intent.self) -> Intent? { nil }
}
