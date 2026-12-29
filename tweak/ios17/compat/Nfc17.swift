// CardSession and NFCPresentmentIntentAssertion of CoreNFC, newer than iOS 17.3: an app acting as a contactless card. Module CoreNFC
// (module-abi-name). That takes a part of iOS that is not here, so it is not supported, nobody is eligible, and no session can be made.
import Foundation

public final class NFCPresentmentIntentAssertion: Sendable {
    public enum Error: Swift.Error { case systemEligibilityFailed, systemNotAvailable }
    init() {}
    public final var isValid: Bool { false }
    public static func acquire() async throws -> NFCPresentmentIntentAssertion { throw Error.systemNotAvailable }
}

open class CardSession {
    public enum Error: Swift.Error, Sendable {
        case invalidated, userInvalidated, maxSessionDurationReached, transmissionError, systemNotAvailable, accessNotAccepted
        case systemEligibilityFailed, emulationStopped, radioDisabled
    }
    public enum Event: Sendable {
        case sessionStarted, readerDetected, received(CardSession.APDU), readerDeselected, sessionInvalidated(reason: CardSession.Error)
    }
    public final class APDU: Sendable, Equatable {
        public final let payload: Data
        init(payload: Data) { self.payload = payload }
        public final func respond(response: Data) async throws { throw CardSession.Error.systemNotAvailable }
        public static func == (lhs: APDU, rhs: APDU) -> Bool { lhs === rhs }
    }
    public enum EmulationUIStatus { case success, failure }
    public final class EventStream: AsyncSequence {
        public typealias Element = CardSession.Event
        public typealias AsyncIterator = Iterator
        init() {}
        public final func makeAsyncIterator() -> Iterator { Iterator() }
        public class Iterator: AsyncIteratorProtocol {
            public typealias Element = CardSession.Event
            init() {}
            public func next() async throws -> CardSession.Event? { nil }
        }
    }
    public var isEmulationInProgress: Bool { get async { false } }
    public static var isEligible: Bool { get async { false } }
    public class var isSupported: Bool { false }
    public init() async throws { throw CardSession.Error.systemNotAvailable }
    public func startEmulation() async throws { throw CardSession.Error.systemNotAvailable }
    public func stopEmulation(status: EmulationUIStatus) async {}
    public func invalidate() {}
    public var alertMessage: String = ""
    public var eventStream: EventStream { EventStream() }
}
