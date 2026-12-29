// ConnectionHandler of ExtensionFoundation, newer than iOS 17.0: what an extension does with a connection. Module ExtensionFoundation (module-abi-name).
import ExtensionFoundation
import Foundation
import XPC

@MainActor @preconcurrency public struct ConnectionHandler: AppExtensionConfiguration {
    let handler: @Sendable (NSXPCConnection) -> Bool
    // iOS 17 hands extensions NSXPCConnection only: one that wants sessions gets none.
    @MainActor @preconcurrency public init(onSessionRequest requestHandler: @escaping @Sendable (XPCListener.IncomingSessionRequest) -> XPCListener.IncomingSessionRequest.Decision) {
        handler = { _ in false }
    }
    @MainActor @preconcurrency public init(onConnection connectionHandler: @escaping @Sendable (NSXPCConnection) -> Bool) { handler = connectionHandler }
    nonisolated public func accept(connection: NSXPCConnection) -> Bool { handler(connection) }
}
