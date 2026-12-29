// iOS 15.6.1 完整 ActivityKit 安全兼容实现（-module-abi-name ActivityKit，开启 library evolution）。
// iOS 15 不存在 ActivityKit.framework；为 iOS 16-18 App 提供全套类型元数据、协议描述符与安全的空实现，
// 防止调用 Activity.activities / ActivityAuthorizationInfo / PushTokenUpdates 等符号时跳 NULL 崩溃。
import Foundation

public protocol ActivityAttributes: Decodable, Encodable {
    associatedtype ContentState: Decodable, Encodable, Hashable
}

public struct ActivityContent<State: Decodable & Encodable & Hashable> {
    public let state: State
    public let staleDate: Date?
    public let relevanceScore: Double

    public init(state: State, staleDate: Date?, relevanceScore: Double = 0.0) {
        self.state = state
        self.staleDate = staleDate
        self.relevanceScore = relevanceScore
    }
}

extension ActivityContent: Sendable where State: Sendable {}

extension ActivityContent: CustomStringConvertible {
    public var description: String {
        "ActivityContent(state: \(state), staleDate: \(String(describing: staleDate)), relevanceScore: \(relevanceScore))"
    }
}

public enum ActivityState: Equatable, Hashable, Sendable {
    case active
    case ended
    case dismissed
    case stale
    case pending
}

public struct PushType: Equatable, Hashable, Sendable {
    private let _raw: Int
    private init(_ raw: Int) { self._raw = raw }
    public static let token = PushType(1)
}

public enum ActivityStyle: Hashable, Sendable {
    case standard
    case transient
}

public struct ActivityUIDismissalPolicy: Sendable {
    private let _kind: Int
    private init(_ kind: Int) { self._kind = kind }
    public static var immediate: ActivityUIDismissalPolicy { ActivityUIDismissalPolicy(0) }
    public static var `default`: ActivityUIDismissalPolicy { ActivityUIDismissalPolicy(1) }
    public static func after(_ date: Date) -> ActivityUIDismissalPolicy {
        _ = date
        return ActivityUIDismissalPolicy(2)
    }
}

public struct AlertConfiguration: Equatable, Hashable, Sendable {
    public struct AlertSound: Equatable, Hashable, Sendable {
        private let _name: String
        private init(_ name: String) { self._name = name }
        public static let `default` = AlertSound("")
        public static func named(_ name: String) -> AlertSound { AlertSound(name) }
    }

    // 不存储 LocalizedStringResource 字段，避免 iOS 15 缺少 Foundation.LocalizedStringResource 元数据引用
    private let _sound: AlertSound

    public init(title: LocalizedStringResource, body: LocalizedStringResource, sound: AlertSound) {
        _ = title
        _ = body
        self._sound = sound
    }
}

public enum ActivityAuthorizationError: CustomNSError, LocalizedError, Hashable {
    case attributesTooLarge
    case unsupported
    case denied
    case globalMaximumExceeded
    case targetMaximumExceeded
    case unsupportedTarget
    case visibility
    case persistenceFailure
    case missingProcessIdentifier
    case unentitled
    case malformedActivityIdentifier
    case reconnectNotPermitted

    public static var errorDomain: String { "com.apple.ActivityKit.ActivityAuthorization" }

    public var errorCode: Int {
        switch self {
        case .attributesTooLarge: return 0
        case .unsupported: return 1
        case .denied: return 2
        case .globalMaximumExceeded: return 3
        case .targetMaximumExceeded: return 4
        case .unsupportedTarget: return 5
        case .visibility: return 6
        case .persistenceFailure: return 7
        case .missingProcessIdentifier: return 8
        case .unentitled: return 9
        case .malformedActivityIdentifier: return 10
        case .reconnectNotPermitted: return 11
        }
    }

    public var failureReason: String? { nil }
    public var recoverySuggestion: String? { nil }
}

public final class ActivityAuthorizationInfo: Sendable {
    public init() {}

    public var areActivitiesEnabled: Bool { false }
    public var frequentPushesEnabled: Bool { false }

    public var activityEnablementUpdates: ActivityEnablementUpdates {
        ActivityEnablementUpdates()
    }

    public var frequentPushEnablementUpdates: FrequentPushEnablementUpdates {
        FrequentPushEnablementUpdates()
    }

    public struct ActivityEnablementUpdates: AsyncSequence, Sendable {
        public typealias Element = Bool
        public init() {}
        public func makeAsyncIterator() -> Iterator { Iterator() }
        public struct Iterator: AsyncIteratorProtocol {
            public init() {}
            public mutating func next() async -> Bool? {
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 3_600_000_000_000)
                }
                return nil
            }
        }
    }

    public struct FrequentPushEnablementUpdates: AsyncSequence, Sendable {
        public typealias Element = Bool
        public init() {}
        public func makeAsyncIterator() -> Iterator { Iterator() }
        public struct Iterator: AsyncIteratorProtocol {
            public init() {}
            public mutating func next() async -> Bool? {
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 3_600_000_000_000)
                }
                return nil
            }
        }
    }
}

public class Activity<Attributes: ActivityAttributes> {
    public let id: String
    public let attributes: Attributes
    private let _content: ActivityContent<Attributes.ContentState>

    private init(id: String, attributes: Attributes, content: ActivityContent<Attributes.ContentState>) {
        self.id = id
        self.attributes = attributes
        self._content = content
    }

    public static var activities: [Activity<Attributes>] { [] }
    public static var pushToStartToken: Data? { nil }
    public static var pushToStartTokenUpdates: PushTokenUpdates { PushTokenUpdates() }
    public static var activityUpdates: ActivityUpdates { ActivityUpdates() }

    public var content: ActivityContent<Attributes.ContentState> { _content }
    public var contentState: Attributes.ContentState { _content.state }
    public var activityState: ActivityState { .ended }
    public var pushToken: Data? { nil }

    public var contentUpdates: ContentUpdates { ContentUpdates() }
    public var pushTokenUpdates: PushTokenUpdates { PushTokenUpdates() }
    public var activityStateUpdates: ActivityStateUpdates { ActivityStateUpdates() }

    public static func request(
        attributes: Attributes,
        content: ActivityContent<Attributes.ContentState>,
        pushType: PushType? = nil
    ) throws -> Activity<Attributes> {
        _ = (attributes, content, pushType)
        throw ActivityAuthorizationError.unsupported
    }

    public static func request(
        attributes: Attributes,
        content: ActivityContent<Attributes.ContentState>,
        pushType: PushType? = nil,
        style: ActivityStyle
    ) throws -> Activity<Attributes> {
        _ = (attributes, content, pushType, style)
        throw ActivityAuthorizationError.unsupported
    }

    public func update(_ content: ActivityContent<Attributes.ContentState>) async {
        _ = content
    }

    public func update(_ content: ActivityContent<Attributes.ContentState>, alertConfiguration: AlertConfiguration? = nil) async {
        _ = (content, alertConfiguration)
    }

    public func end(_ content: ActivityContent<Attributes.ContentState>? = nil, dismissalPolicy: ActivityUIDismissalPolicy = .default) async {
        _ = (content, dismissalPolicy)
    }

    public struct ActivityUpdates: AsyncSequence {
        public typealias Element = Activity<Attributes>
        public init() {}
        public func makeAsyncIterator() -> Iterator { Iterator() }
        public struct Iterator: AsyncIteratorProtocol {
            public init() {}
            public mutating func next() async -> Activity<Attributes>? { nil }
        }
    }

    public struct ContentUpdates: AsyncSequence {
        public typealias Element = ActivityContent<Attributes.ContentState>
        public init() {}
        public func makeAsyncIterator() -> Iterator { Iterator() }
        public struct Iterator: AsyncIteratorProtocol {
            public init() {}
            public mutating func next() async -> ActivityContent<Attributes.ContentState>? { nil }
        }
    }

    public struct PushTokenUpdates: AsyncSequence {
        public typealias Element = Data
        public init() {}
        public func makeAsyncIterator() -> Iterator { Iterator() }
        public struct Iterator: AsyncIteratorProtocol {
            public init() {}
            public mutating func next() async -> Data? { nil }
        }
    }

    public struct ActivityStateUpdates: AsyncSequence {
        public typealias Element = ActivityState
        public init() {}
        public func makeAsyncIterator() -> Iterator { Iterator() }
        public struct Iterator: AsyncIteratorProtocol {
            public init() {}
            public mutating func next() async -> ActivityState? { nil }
        }
    }
}
