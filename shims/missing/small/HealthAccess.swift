import HealthKit
import SwiftUI

// HealthKitUI's request for health data (iOS 17). An app that needs iOS 17 puts it on a view without asking for the version. Its result type was
// nothing at all, and SwiftUI ended as it made that view (Bloomnote, issue 44). iOS 16's own request does the same: the system's sheet,
// if there is something to ask, each time the trigger changes. Module HealthKitUI.
extension View {
    @preconcurrency nonisolated public func healthDataAccessRequest(store: HKHealthStore, shareTypes: Set<HKSampleType>, readTypes: Set<HKObjectType>? = nil, trigger: some Equatable,
                                                    completion: @escaping @Sendable (Result<Bool, any Error>) -> Void) -> some View {
        modifier(HealthRequest(trigger: trigger) {
            guard canRequestHealthAccess(read: readTypes?.isEmpty == false, write: !shareTypes.isEmpty, completion: completion) else { return }
            store.requestAuthorization(toShare: shareTypes, read: readTypes) { completion(answer($0, $1)) }
        })
    }
    @preconcurrency nonisolated public func healthDataAccessRequest(store: HKHealthStore, readTypes: Set<HKObjectType>, trigger: some Equatable,
                                                    completion: @escaping @Sendable (Result<Bool, any Error>) -> Void) -> some View {
        modifier(HealthRequest(trigger: trigger) {
            guard canRequestHealthAccess(read: !readTypes.isEmpty, write: false, completion: completion) else { return }
            store.requestAuthorization(toShare: nil, read: readTypes) { completion(answer($0, $1)) }
        })
    }
    @preconcurrency nonisolated public func healthDataAccessRequest(store: HKHealthStore, objectType: HKObjectType, predicate: NSPredicate? = nil, trigger: some Equatable,
                                                    completion: @escaping @Sendable (Result<Bool, any Error>) -> Void) -> some View {
        modifier(HealthRequest(trigger: trigger) {
            guard canRequestHealthAccess(read: true, write: false, completion: completion) else { return }
            store.requestPerObjectReadAuthorization(for: objectType, predicate: predicate) { completion(answer($0, $1)) }
        })
    }
}
// A successful empty request means no prompt was needed. It says nothing about access to any type.
func canRequestHealthAccess(read: Bool, write: Bool, purpose: (String) -> Any? = Bundle.main.object(forInfoDictionaryKey:),
                            completion: @escaping @Sendable (Result<Bool, any Error>) -> Void) -> Bool {
    guard read || write else {
        DispatchQueue.global().async { completion(.success(true)) }
        return false
    }
    for (needed, key) in [(read, "NSHealthShareUsageDescription"), (write, "NSHealthUpdateUsageDescription")] where needed {
        guard let text = purpose(key) as? String, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            let error = NSError(domain: HKErrorDomain, code: HKError.Code.errorInvalidArgument.rawValue,
                                userInfo: [NSLocalizedDescriptionKey: "Missing or invalid \(key)"])
            DispatchQueue.global().async { completion(.failure(error)) }
            return false
        }
    }
    return true
}

private func answer(_ success: Bool, _ error: (any Error)?) -> Result<Bool, any Error> { error.map { .failure($0) } ?? .success(success) }

nonisolated private struct HealthRequest<Trigger: Equatable>: ViewModifier {
    let trigger: Trigger, ask: () -> Void
    nonisolated init(trigger: Trigger, ask: @escaping () -> Void) { self.trigger = trigger; self.ask = ask }
    func body(content: Content) -> some View { content.onChange(of: trigger) { _ in ask() } }
}
