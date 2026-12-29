// AppIntents of iOS 18 that apps count on. Module AppIntents (module-abi-name).
import AppIntents
import Foundation

extension ControlConfigurationIntent {
    // The intent of a control only holds its settings; no one performs it.
    public func perform() async throws -> Self.NeverResult { throw CancellationError() }
}
extension URLRepresentableEnum {
    public var urlRepresentationParameter: String? { nil }
}

// iOS 18 lets a parameter go without a title. The declarations ask for constants; these say what the functions really take.
extension IntentParameter where Value.ValueType == String {
    @_silgen_name("$s10AppIntents15IntentParameterCAASS9ValueTypeRtzrlE5title11description7default12inputOptions07requestE6Dialog0J18ConnectionBehaviorACyxG10Foundation23LocalizedStringResourceV_AOSg09UnwrappedF0QzSgYtSSAAE0c5InputK0VSgAA0cM0VSgAA0unO0OYttcfC")
    private convenience init(ios17Title title: LocalizedStringResource, description: LocalizedStringResource?, default defaultValue: Value.UnwrappedType?,
                             inputOptions: String.IntentInputOptions?, requestValueDialog: IntentDialog?, inputConnectionBehavior: InputConnectionBehavior)

    @_silgen_name("$s10AppIntents15IntentParameterCAASS9ValueTypeRtzrlE11description7default12inputOptions07requestE6Dialog0I18ConnectionBehaviorACyxG10Foundation23LocalizedStringResourceVSg_09UnwrappedF0QzSgYtSSAAE0c5InputJ0VSgAA0cL0VSgAA0tmN0OYttcfC")
    public convenience init(encoreDescription description: LocalizedStringResource?, defaultValue: Value.UnwrappedType?,
                            inputOptions: String.IntentInputOptions?, requestValueDialog: IntentDialog?, inputConnectionBehavior: InputConnectionBehavior) {
        self.init(ios17Title: "", description: description, default: defaultValue, inputOptions: inputOptions,
                  requestValueDialog: requestValueDialog, inputConnectionBehavior: inputConnectionBehavior)
    }
}
