// The rest of ContactProvider (iOS 18), as its protocols are declared. Nothing on iOS 17 starts such an extension: its types only
// have to be complete. Beside shims/contact-provider/Availability.swift, in the module of that name.
import Contacts
import ExtensionFoundation
import Foundation

public protocol ContactItemEnumerating {
    func enumerator(for collection: ContactItem.Identifier) -> any ContactItemEnumerator
}
public protocol ContactItemEnumerator {
    func enumerateContent(in page: ContactItemPage, for observer: any ContactItemContentObserver) async
    func enumerateChanges(startingAt syncAnchor: ContactItemSyncAnchor, for observer: any ContactItemChangeObserver) async
    func invalidate() async
}
public protocol ContactItemContentObserver {
    func didEnumerate(_: [ContactItem])
    func didFinishEnumeratingPage(upTo nextPage: ContactItemPage)
    func didFinishEnumeratingContent(upTo generationMarker: Data)
    func didFinishEnumeratingContentWithError(_: any Error)
    var suggestedPageSize: Int { get }
}
public protocol ContactItemChangeObserver {
    func didUpdate(_ items: [ContactItem])
    func didDelete(_ identifiers: [ContactItem.Identifier])
    func didFinishEnumeratingChanges(upTo syncAnchor: ContactItemSyncAnchor, moreComing: Bool)
    func didFinishEnumeratingChangesWithError(_: any Error)
    var suggestedBatchSize: Int { get }
}
public struct ContactItemPage: Equatable, Codable {
    public var generationMarker: Data
    public var offset: Int
    public init(generationMarker: Data, offset: Int) { self.generationMarker = generationMarker; self.offset = offset }
    public static let initialPage = ContactItemPage(generationMarker: Data(), offset: 0)
}
public struct ContactItemSyncAnchor: Equatable, Codable {
    public var generationMarker: Data
    public var offset: Int
    public init(generationMarker: Data, offset: Int) { self.generationMarker = generationMarker; self.offset = offset }
}
public protocol ContactProviderExtension: ContactItemEnumerating, AppExtension {
    func configure(for domain: any ContactProviderDomain)
    func invalidate() async throws
}
private struct Refusing: AppExtensionConfiguration {
    nonisolated func accept(connection: NSXPCConnection) -> Bool { false }
}
extension ContactProviderExtension {
    public var configuration: some AppExtensionConfiguration { Refusing() }
}
