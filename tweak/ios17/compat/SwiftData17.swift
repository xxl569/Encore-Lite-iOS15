// What SwiftData gained with iOS 18, for the SwiftData iOS 17 has: Schema.Index and Unique, history, the author of changes and
// containers made from any configuration. The history types are those of shims/swiftdata/Newer.swift; there is no history to read.
// Stores an app writes itself are not here: iOS 17.0 has a DataStore of its own, with other requirements.
import Foundation
import ObjectiveC
import SwiftData

public protocol HistoryTransaction: Hashable, Identifiable, Sendable {
    associatedtype TokenType: Comparable, Hashable, Identifiable, Sendable
    associatedtype TransactionIdentifier: Comparable, Hashable, Sendable
    var timestamp: Date { get }
    var changes: [HistoryChange] { get }
    var token: TokenType { get }
    var transactionIdentifier: TransactionIdentifier { get }
    var storeIdentifier: String { get }
    var author: String? { get }
}
public enum HistoryChange: Sendable {
    case insert(any HistoryInsert)
    case update(any HistoryUpdate)
    case delete(any HistoryDelete)
    public var changedPersistentIdentifier: PersistentIdentifier {
        switch self {
        case .insert(let change): return change.changedPersistentIdentifier
        case .update(let change): return change.changedPersistentIdentifier
        case .delete(let change): return change.changedPersistentIdentifier
        }
    }
}
public protocol HistoryInsert<Model>: Sendable {
    associatedtype Model: PersistentModel
    associatedtype TransactionIdentifier: Comparable, Hashable, Sendable
    associatedtype ChangeIdentifier: Comparable, Hashable, Sendable
    var changeIdentifier: ChangeIdentifier { get }
    var transactionIdentifier: TransactionIdentifier { get }
    var changedPersistentIdentifier: PersistentIdentifier { get }
}
public protocol HistoryUpdate<Model>: Sendable {
    associatedtype Model: PersistentModel
    associatedtype TransactionIdentifier: Comparable, Hashable, Sendable
    associatedtype ChangeIdentifier: Comparable, Hashable, Sendable
    typealias PropertyUpdate = PartialKeyPath<Model> & Sendable
    var changeIdentifier: ChangeIdentifier { get }
    var transactionIdentifier: TransactionIdentifier { get }
    var changedPersistentIdentifier: PersistentIdentifier { get }
    var updatedAttributes: [any PartialKeyPath<Model> & Sendable] { get }
}
public protocol HistoryDelete<Model>: Sendable {
    associatedtype Model: PersistentModel
    associatedtype TransactionIdentifier: Comparable, Hashable, Sendable
    associatedtype ChangeIdentifier: Comparable, Hashable, Sendable
    var changeIdentifier: ChangeIdentifier { get }
    var transactionIdentifier: TransactionIdentifier { get }
    var changedPersistentIdentifier: PersistentIdentifier { get }
    var tombstone: HistoryTombstone<Model> { get }
}
public protocol HistoryToken: Comparable, Decodable, Encodable, Hashable, Identifiable, Sendable {
    associatedtype TokenType: Decodable, Encodable, Hashable, Sendable
    var tokenValue: TokenType? { get }
}
public struct HistoryTombstone<Model>: Sequence, @unchecked Sendable where Model: PersistentModel {
    var values: [PartialKeyPath<Model>: any Sendable] = [:]
    public struct Iterator: IteratorProtocol {
        var left: [Any]
        public mutating func next() -> Any? { left.popLast() }
        public typealias Element = Any
    }
    public subscript(keyPath: PartialKeyPath<Model>) -> (any Sendable)? { values[keyPath] }
    public func makeIterator() -> Iterator { Iterator(left: Array(values.values)) }
    public typealias Element = Any
}
public struct HistoryDescriptor<TransactionType> where TransactionType: HistoryTransaction {
    public var predicate: Predicate<TransactionType>?
    public var fetchLimit: UInt64 = 0
    public init(predicate: Predicate<TransactionType>? = nil) { self.predicate = predicate }
}
public protocol HistoryProviding {
    associatedtype HistoryType: HistoryTransaction
    static var historyType: HistoryType.Type { get }
    func fetchHistory(_ descriptor: HistoryDescriptor<HistoryType>) throws -> [HistoryType]
    func deleteHistory(_ descriptor: HistoryDescriptor<HistoryType>) throws
}
public struct DefaultHistoryTransaction: HistoryTransaction {
    public typealias TransactionIdentifier = Int64
    public typealias TokenType = DefaultHistoryToken
    public typealias ID = Int64
    public var id: Int64 { transactionIdentifier }
    public let timestamp: Date
    public let changes: [HistoryChange]
    public let token: TokenType
    public let transactionIdentifier: TransactionIdentifier
    public let storeIdentifier: String
    public let bundleIdentifier: String
    public let processIdentifier: String
    public let author: String?
    public static func == (lhs: Self, rhs: Self) -> Bool { lhs.transactionIdentifier == rhs.transactionIdentifier && lhs.storeIdentifier == rhs.storeIdentifier }
    public func hash(into hasher: inout Hasher) { hasher.combine(transactionIdentifier) }
    public var hashValue: Int { transactionIdentifier.hashValue }
}
public struct DefaultHistoryInsert<Model>: HistoryInsert where Model: PersistentModel {
    public typealias TransactionIdentifier = Int64
    public typealias ChangeIdentifier = Int64
    public let changeIdentifier: ChangeIdentifier
    public let transactionIdentifier: TransactionIdentifier
    public let changedPersistentIdentifier: PersistentIdentifier
    public static func == (lhs: Self, rhs: Self) -> Bool { lhs.changeIdentifier == rhs.changeIdentifier }
    public func hash(into hasher: inout Hasher) { hasher.combine(changeIdentifier) }
}
public struct DefaultHistoryUpdate<Model>: HistoryUpdate where Model: PersistentModel {
    public typealias TransactionIdentifier = Int64
    public typealias ChangeIdentifier = Int64
    public typealias PropertyUpdate = PartialKeyPath<Model> & Sendable
    public let changeIdentifier: ChangeIdentifier
    public let transactionIdentifier: TransactionIdentifier
    public let changedPersistentIdentifier: PersistentIdentifier
    public let updatedAttributes: [any PartialKeyPath<Model> & Sendable]
    public static func == (lhs: Self, rhs: Self) -> Bool { lhs.changeIdentifier == rhs.changeIdentifier }
    public func hash(into hasher: inout Hasher) { hasher.combine(changeIdentifier) }
}
public struct DefaultHistoryDelete<Model>: HistoryDelete where Model: PersistentModel {
    public typealias TransactionIdentifier = Int64
    public typealias ChangeIdentifier = Int64
    public let changeIdentifier: ChangeIdentifier
    public let transactionIdentifier: TransactionIdentifier
    public let changedPersistentIdentifier: PersistentIdentifier
    public let tombstone: HistoryTombstone<Model>
    public static func == (lhs: Self, rhs: Self) -> Bool { lhs.changeIdentifier == rhs.changeIdentifier }
    public func hash(into hasher: inout Hasher) { hasher.combine(changeIdentifier) }
}
public struct DefaultHistoryToken: HistoryToken, Comparable, Hashable, Identifiable, Sendable, Codable {
    public typealias TokenType = [String: Int64]
    public typealias ID = Int
    var value: TokenType?
    public var id: Int { value.hashValue }
    public var tokenValue: TokenType? { value }
    public static func == (lhs: Self, rhs: Self) -> Bool { lhs.value == rhs.value }
    public func hash(into hasher: inout Hasher) { hasher.combine(value) }
    public static func < (lhs: Self, rhs: Self) -> Bool { (lhs.value?.values.max() ?? 0) < (rhs.value?.values.max() ?? 0) }
    public var hashValue: Int { value.hashValue }
}

public struct EditingState: Identifiable, Sendable {
    public typealias ID = UUID
    public let id: UUID
    public var author: String?
    init() { id = UUID() }
}
public enum DataStoreError: Error { case unsupportedFeature, preferInMemoryFilter, preferInMemorySort, invalidPredicate }
private var authorKey: UInt8 = 0
private var editingKey: UInt8 = 0
private final class Box<T> { var value: T; init(_ value: T) { self.value = value } }
extension ModelContext {
    public var author: String? {
        get { (objc_getAssociatedObject(self, &authorKey) as? Box<String?>)?.value }
        set { objc_setAssociatedObject(self, &authorKey, Box(newValue), .OBJC_ASSOCIATION_RETAIN) }
    }
    public var editingState: EditingState {
        get {
            if let box = objc_getAssociatedObject(self, &editingKey) as? Box<EditingState> { return box.value }
            let made = EditingState()
            objc_setAssociatedObject(self, &editingKey, Box(made), .OBJC_ASSOCIATION_RETAIN)
            return made
        }
        set { objc_setAssociatedObject(self, &editingKey, Box(newValue), .OBJC_ASSOCIATION_RETAIN) }
    }
    public func fetchHistory<T>(_ descriptor: HistoryDescriptor<T>) throws -> [T] where T: HistoryTransaction { [] }
    public func deleteHistory<T>(_ descriptor: HistoryDescriptor<T>) throws where T: HistoryTransaction {}
}

public protocol EncoreDataStore: AnyObject {}
public final class DefaultStore: EncoreDataStore {}
public protocol DataStoreConfiguration: Hashable {
    associatedtype Store: EncoreDataStore
    var name: String { get }
    var schema: Schema? { get set }
    func validate() throws
}
extension DataStoreConfiguration { public func validate() throws {} }
extension ModelConfiguration: DataStoreConfiguration { public typealias Store = DefaultStore }

extension ModelContainer {
    private static func known(_ configurations: [any DataStoreConfiguration]) throws -> [ModelConfiguration] {
        try configurations.map { guard let one = $0 as? ModelConfiguration else { throw DataStoreError.unsupportedFeature }; return one }
    }
    public convenience init(for forTypes: any PersistentModel.Type..., configurations: any DataStoreConfiguration...) throws {
        try self.init(for: Schema(forTypes), migrationPlan: nil, configurations: Self.known(configurations))
    }
    public convenience init(for givenSchema: Schema, configurations: [any DataStoreConfiguration]) throws {
        try self.init(for: givenSchema, migrationPlan: nil, configurations: Self.known(configurations))
    }
}

extension Schema {
    final public class Index<T>: SchemaProperty, CustomDebugStringConvertible, Hashable, Codable where T: PersistentModel {
        public enum Types<P> where P: PersistentModel {
            case binary([PartialKeyPath<P>])
            case rtree([PartialKeyPath<P>])
        }
        final public var name = ""
        final public var originalName = ""
        final public var valueType: any Any.Type = Any.self
        final public var isUnique: Bool { false }
        final public let indices: [Types<T>]
        private var paths: [[PartialKeyPath<T>]] { indices.map { switch $0 { case .binary(let paths), .rtree(let paths): return paths } } }
        public init(_ indices: Types<T>...) { self.indices = indices }
        public init(_ binaryIndices: [PartialKeyPath<T>]...) { indices = binaryIndices.map { .binary($0) } }
        public static func == (lhs: Schema.EncoreData::Index<T>, rhs: Schema.EncoreData::Index<T>) -> Bool { lhs.paths == rhs.paths }
        final public func hash(into hasher: inout Hasher) { hasher.combine(paths) }
        final public var hashValue: Int { paths.hashValue }
        final public var debugDescription: String { "Index(\(paths))" }
        public enum CodingKeys: CodingKey { case indices }
        final public func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(paths.map { $0.map { "\($0)" } }, forKey: .indices)
        }
        public init(from decoder: any Decoder) throws { indices = [] }
    }
    final public class Unique<T>: SchemaProperty, CustomDebugStringConvertible, Hashable, Codable where T: PersistentModel {
        final public var name = ""
        final public var originalName = ""
        final public var valueType: any Any.Type = Any.self
        final public var isUnique: Bool { true }
        final public let constraints: [[PartialKeyPath<T>]]
        public init(_ constraints: [PartialKeyPath<T>]...) { self.constraints = constraints }
        public static func == (lhs: Schema.EncoreData::Unique<T>, rhs: Schema.EncoreData::Unique<T>) -> Bool { lhs.constraints == rhs.constraints }
        final public func hash(into hasher: inout Hasher) { hasher.combine(constraints) }
        final public var hashValue: Int { constraints.hashValue }
        final public var debugDescription: String { "Unique(\(constraints))" }
        public enum CodingKeys: CodingKey { case constraints }
        final public func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(constraints.map { $0.map { "\($0)" } }, forKey: .constraints)
        }
        public init(from decoder: any Decoder) throws { constraints = [] }
    }
}

// #Index and #Unique put an entry of their own into a model's list of properties. SwiftData of iOS 17 takes it for a property without a
// value, and then every save fails. The entry becomes a repetition of a property the model has, which changes nothing there; a #Unique
// of one property becomes that property's .unique. Constraints of more than one property and indexes have no equivalent.
// An initializer owns what it is given: hence __owned.
@_silgen_name("encore_system_property_metadata")
private func systemPropertyMetadata(_ name: __owned String, _ keypath: __owned AnyKeyPath, _ defaultValue: __owned Any?, _ metadata: __owned (any SchemaProperty)?) -> Schema.PropertyMetadata
private protocol SingleUnique { var single: [AnyKeyPath] { get } }
extension Schema.EncoreData::Unique: SingleUnique { fileprivate var single: [AnyKeyPath] { constraints.filter { $0.count == 1 }.map { $0[0] } } }
private final class Seen { var entries: [(name: String, keypath: AnyKeyPath, value: Any?, metadata: (any SchemaProperty)?)] = [] }

@_silgen_name("$s9SwiftData6SchemaC16PropertyMetadataV4name7keypath12defaultValue8metadataAESS_s10AnyKeyPathCypSgAA0cD0_pSgtcfC")
public func encorePropertyMetadata(_ name: __owned String, _ keypath: __owned AnyKeyPath, _ defaultValue: __owned Any?, _ metadata: __owned (any SchemaProperty)?) -> Schema.PropertyMetadata {
    let thread = Thread.current.threadDictionary
    let seen = thread["encore.swiftdata"] as? Seen ?? { let made = Seen(); thread["encore.swiftdata"] = made; return made }()
    if name == "SwiftData.Schema.Index" || name == "SwiftData.Schema.Unique", let last = seen.entries.last {
        if let single = (metadata as? any SingleUnique)?.single,
           let property = seen.entries.last(where: { entry in entry.metadata == nil && single.contains(entry.keypath) }) {
            return systemPropertyMetadata(property.name, property.keypath, property.value, Schema.Attribute(.unique))
        }
        return systemPropertyMetadata(last.name, last.keypath, last.value, last.metadata)
    }
    if seen.entries.count >= 256 { seen.entries.removeFirst(128) }
    seen.entries.append((name, keypath, defaultValue, metadata))
    return systemPropertyMetadata(name, keypath, defaultValue, metadata)
}
