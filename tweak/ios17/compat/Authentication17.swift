// Module LocalAuthentication (module-abi-name). iOS 17 knows no companion devices.
import LocalAuthentication

extension LADomainStateCompanion {
    public var availableCompanionTypes: Set<LACompanionType> { [] }
}
