// iOS 16+ os.OSAllocatedUnfairLock 兼容实现（基于 iOS 15 原生 os_unfair_lock）
// 编译参数：-module-name EncoreOS15 -Xfrontend -module-abi-name os
import Darwin

public struct OSAllocatedUnfairLock<State>: @unchecked Sendable {
    private final class Storage {
        var lock = os_unfair_lock()
        var state: State
        init(_ state: State) { self.state = state }
    }

    private let _storage: Storage

    public init(initialState: State) {
        _storage = Storage(initialState)
    }

    public init(uncheckedState initialState: State) {
        _storage = Storage(initialState)
    }

    public func withLock<R>(_ body: @Sendable (inout State) throws -> R) rethrows -> R {
        os_unfair_lock_lock(&_storage.lock)
        defer { os_unfair_lock_unlock(&_storage.lock) }
        return try body(&_storage.state)
    }

    public func withLockUnchecked<R>(_ body: (inout State) throws -> R) rethrows -> R {
        os_unfair_lock_lock(&_storage.lock)
        defer { os_unfair_lock_unlock(&_storage.lock) }
        return try body(&_storage.state)
    }

    public func withLockIfAvailable<R>(_ body: @Sendable (inout State) throws -> R) rethrows -> R? {
        guard os_unfair_lock_trylock(&_storage.lock) else { return nil }
        defer { os_unfair_lock_unlock(&_storage.lock) }
        return try body(&_storage.state)
    }

    public func withLockIfAvailableUnchecked<R>(_ body: (inout State) throws -> R) rethrows -> R? {
        guard os_unfair_lock_trylock(&_storage.lock) else { return nil }
        defer { os_unfair_lock_unlock(&_storage.lock) }
        return try body(&_storage.state)
    }

    public func lock() { os_unfair_lock_lock(&_storage.lock) }
    public func unlock() { os_unfair_lock_unlock(&_storage.lock) }
    public func lockIfAvailable() -> Bool { os_unfair_lock_trylock(&_storage.lock) }
    public func precondition(_ condition: Ownership) {}

    public enum Ownership: Sendable {
        case owner
        case notOwner
    }
}

extension EncoreOS15::OSAllocatedUnfairLock where State == () {
    public init() {
        self.init(initialState: ())
    }

    public func withLock<R>(_ body: @Sendable () throws -> R) rethrows -> R {
        os_unfair_lock_lock(&_storage.lock)
        defer { os_unfair_lock_unlock(&_storage.lock) }
        return try body()
    }

    public func withLockUnchecked<R>(_ body: () throws -> R) rethrows -> R {
        os_unfair_lock_lock(&_storage.lock)
        defer { os_unfair_lock_unlock(&_storage.lock) }
        return try body()
    }
}
