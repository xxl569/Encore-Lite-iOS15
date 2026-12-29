// iOS 16+ Swift 标准库核心计时与时钟类型（Duration / Clock / ContinuousClock / SuspendingClock）
// 编译参数：-module-name EncoreClock15 -Xfrontend -module-abi-name Swift
import Darwin

private let kAttosecondsPerSecond: Int64 = 1_000_000_000_000_000_000
private let kAttosecondsPerNanosecond: Int64 = 1_000_000_000

public protocol DurationProtocol: Comparable, AdditiveArithmetic, Sendable {
    static func / (lhs: Self, rhs: Int) -> Self
    static func /= (lhs: inout Self, rhs: Int)
    static func / (lhs: Self, rhs: Self) -> Double
    static func * (lhs: Self, rhs: Int) -> Self
    static func *= (lhs: inout Self, rhs: Int)
}

public protocol InstantProtocol<Duration>: Comparable, Hashable, Sendable {
    associatedtype Duration: EncoreClock15::DurationProtocol
    func advanced(by duration: Duration) -> Self
    func duration(to other: Self) -> Duration
}

public protocol Clock<Duration>: Sendable {
    associatedtype Duration: EncoreClock15::DurationProtocol
    associatedtype Instant: EncoreClock15::InstantProtocol where Instant.Duration == Duration
    var now: Instant { get }
    var minimumResolution: Duration { get }
    func sleep(until deadline: Instant, tolerance: Duration?) async throws
}

public struct Duration: EncoreClock15::DurationProtocol, Hashable, Codable, Sendable {
    public var _seconds: Int64
    public var _attoseconds: Int64

    public var components: (seconds: Int64, attoseconds: Int64) {
        (_seconds, _attoseconds)
    }

    public init(secondsComponent: Int64, attosecondsComponent: Int64) {
        var s = secondsComponent
        var a = attosecondsComponent
        if a >= kAttosecondsPerSecond || a <= -kAttosecondsPerSecond {
            s &+= a / kAttosecondsPerSecond
            a = a % kAttosecondsPerSecond
        }
        if s > 0 && a < 0 {
            s &-= 1
            a &+= kAttosecondsPerSecond
        } else if s < 0 && a > 0 {
            s &+= 1
            a &-= kAttosecondsPerSecond
        }
        self._seconds = s
        self._attoseconds = a
    }

    public static var zero: EncoreClock15::Duration {
        EncoreClock15::Duration(secondsComponent: 0, attosecondsComponent: 0)
    }

    public static func seconds<T: BinaryInteger>(_ seconds: T) -> EncoreClock15::Duration {
        EncoreClock15::Duration(secondsComponent: Int64(clamping: seconds), attosecondsComponent: 0)
    }

    public static func seconds(_ seconds: Double) -> EncoreClock15::Duration {
        if !seconds.isFinite { return .zero }
        let whole = Int64(seconds)
        let frac = seconds - Double(whole)
        let atto = Int64(frac * Double(kAttosecondsPerSecond))
        return EncoreClock15::Duration(secondsComponent: whole, attosecondsComponent: atto)
    }

    public static func milliseconds<T: BinaryInteger>(_ milliseconds: T) -> EncoreClock15::Duration {
        let v = Int64(clamping: milliseconds)
        return EncoreClock15::Duration(secondsComponent: v / 1_000, attosecondsComponent: (v % 1_000) * 1_000_000_000_000_000)
    }

    public static func milliseconds(_ milliseconds: Double) -> EncoreClock15::Duration {
        seconds(milliseconds / 1_000.0)
    }

    public static func microseconds<T: BinaryInteger>(_ microseconds: T) -> EncoreClock15::Duration {
        let v = Int64(clamping: microseconds)
        return EncoreClock15::Duration(secondsComponent: v / 1_000_000, attosecondsComponent: (v % 1_000_000) * 1_000_000_000_000)
    }

    public static func microseconds(_ microseconds: Double) -> EncoreClock15::Duration {
        seconds(microseconds / 1_000_000.0)
    }

    public static func nanoseconds<T: BinaryInteger>(_ nanoseconds: T) -> EncoreClock15::Duration {
        let v = Int64(clamping: nanoseconds)
        return EncoreClock15::Duration(secondsComponent: v / 1_000_000_000, attosecondsComponent: (v % 1_000_000_000) * kAttosecondsPerNanosecond)
    }

    public static func == (lhs: EncoreClock15::Duration, rhs: EncoreClock15::Duration) -> Bool {
        lhs._seconds == rhs._seconds && lhs._attoseconds == rhs._attoseconds
    }

    public static func < (lhs: EncoreClock15::Duration, rhs: EncoreClock15::Duration) -> Bool {
        if lhs._seconds != rhs._seconds { return lhs._seconds < rhs._seconds }
        return lhs._attoseconds < rhs._attoseconds
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(_seconds)
        hasher.combine(_attoseconds)
    }

    public static func + (lhs: EncoreClock15::Duration, rhs: EncoreClock15::Duration) -> EncoreClock15::Duration {
        EncoreClock15::Duration(secondsComponent: lhs._seconds &+ rhs._seconds, attosecondsComponent: lhs._attoseconds &+ rhs._attoseconds)
    }

    public static func - (lhs: EncoreClock15::Duration, rhs: EncoreClock15::Duration) -> EncoreClock15::Duration {
        EncoreClock15::Duration(secondsComponent: lhs._seconds &- rhs._seconds, attosecondsComponent: lhs._attoseconds &- rhs._attoseconds)
    }

    public static func / (lhs: EncoreClock15::Duration, rhs: Double) -> EncoreClock15::Duration {
        let total = Double(lhs._seconds) + Double(lhs._attoseconds) / Double(kAttosecondsPerSecond)
        return seconds(total / rhs)
    }

    public static func /= (lhs: inout EncoreClock15::Duration, rhs: Double) {
        lhs = lhs / rhs
    }

    public static func / (lhs: EncoreClock15::Duration, rhs: Int) -> EncoreClock15::Duration {
        lhs / Double(rhs)
    }

    public static func /= (lhs: inout EncoreClock15::Duration, rhs: Int) {
        lhs = lhs / rhs
    }

    public static func / (lhs: EncoreClock15::Duration, rhs: EncoreClock15::Duration) -> Double {
        let a = Double(lhs._seconds) + Double(lhs._attoseconds) / Double(kAttosecondsPerSecond)
        let b = Double(rhs._seconds) + Double(rhs._attoseconds) / Double(kAttosecondsPerSecond)
        return a / b
    }

    public static func * (lhs: EncoreClock15::Duration, rhs: Double) -> EncoreClock15::Duration {
        let total = Double(lhs._seconds) + Double(lhs._attoseconds) / Double(kAttosecondsPerSecond)
        return seconds(total * rhs)
    }

    public static func *= (lhs: inout EncoreClock15::Duration, rhs: Double) {
        lhs = lhs * rhs
    }

    public static func * (lhs: EncoreClock15::Duration, rhs: Int) -> EncoreClock15::Duration {
        lhs * Double(rhs)
    }

    public static func *= (lhs: inout EncoreClock15::Duration, rhs: Int) {
        lhs = lhs * rhs
    }

    fileprivate var nanosecondsUInt64: UInt64 {
        if _seconds < 0 || (_seconds == 0 && _attoseconds <= 0) { return 0 }
        let secNs = UInt64(_seconds).multipliedReportingOverflow(by: 1_000_000_000)
        if secNs.overflow { return UInt64.max }
        let remNs = UInt64(max(0, _attoseconds)) / UInt64(kAttosecondsPerNanosecond)
        let sum = secNs.partialValue.addingReportingOverflow(remNs)
        return sum.overflow ? UInt64.max : sum.partialValue
    }
}

public struct ContinuousClock: EncoreClock15::Clock, Sendable {
    public struct Instant: EncoreClock15::InstantProtocol, Codable, Sendable {
        public typealias Duration = EncoreClock15::Duration
        public var _value: EncoreClock15::Duration

        public static var now: EncoreClock15::ContinuousClock.Instant {
            EncoreClock15::ContinuousClock().now
        }

        public func advanced(by duration: EncoreClock15::Duration) -> EncoreClock15::ContinuousClock.Instant {
            EncoreClock15::ContinuousClock.Instant(_value: _value + duration)
        }

        public func duration(to other: EncoreClock15::ContinuousClock.Instant) -> EncoreClock15::Duration {
            other._value - _value
        }

        public static func < (lhs: Self, rhs: Self) -> Bool { lhs._value < rhs._value }
        public static func == (lhs: Self, rhs: Self) -> Bool { lhs._value == rhs._value }
        public func hash(into hasher: inout Hasher) { _value.hash(into: &hasher) }
    }

    public init() {}

    public var now: EncoreClock15::ContinuousClock.Instant {
        let ns = clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)
        let s = Int64(ns / 1_000_000_000)
        let a = Int64(ns % 1_000_000_000) * kAttosecondsPerNanosecond
        return EncoreClock15::ContinuousClock.Instant(_value: EncoreClock15::Duration(secondsComponent: s, attosecondsComponent: a))
    }

    public var minimumResolution: EncoreClock15::Duration {
        EncoreClock15::Duration(secondsComponent: 0, attosecondsComponent: kAttosecondsPerNanosecond)
    }

    public func sleep(until deadline: EncoreClock15::ContinuousClock.Instant, tolerance: EncoreClock15::Duration? = nil) async throws {
        let delta = self.now.duration(to: deadline)
        let ns = delta.nanosecondsUInt64
        if ns > 0 { try await Task.sleep(nanoseconds: ns) }
    }
}

public struct SuspendingClock: EncoreClock15::Clock, Sendable {
    public struct Instant: EncoreClock15::InstantProtocol, Codable, Sendable {
        public typealias Duration = EncoreClock15::Duration
        public var _value: EncoreClock15::Duration

        public static var now: EncoreClock15::SuspendingClock.Instant {
            EncoreClock15::SuspendingClock().now
        }

        public func advanced(by duration: EncoreClock15::Duration) -> EncoreClock15::SuspendingClock.Instant {
            EncoreClock15::SuspendingClock.Instant(_value: _value + duration)
        }

        public func duration(to other: EncoreClock15::SuspendingClock.Instant) -> EncoreClock15::Duration {
            other._value - _value
        }

        public static func < (lhs: Self, rhs: Self) -> Bool { lhs._value < rhs._value }
        public static func == (lhs: Self, rhs: Self) -> Bool { lhs._value == rhs._value }
        public func hash(into hasher: inout Hasher) { _value.hash(into: &hasher) }
    }

    public init() {}

    public var now: EncoreClock15::SuspendingClock.Instant {
        let ns = clock_gettime_nsec_np(CLOCK_UPTIME_RAW)
        let s = Int64(ns / 1_000_000_000)
        let a = Int64(ns % 1_000_000_000) * kAttosecondsPerNanosecond
        return EncoreClock15::SuspendingClock.Instant(_value: EncoreClock15::Duration(secondsComponent: s, attosecondsComponent: a))
    }

    public var minimumResolution: EncoreClock15::Duration {
        EncoreClock15::Duration(secondsComponent: 0, attosecondsComponent: kAttosecondsPerNanosecond)
    }

    public func sleep(until deadline: EncoreClock15::SuspendingClock.Instant, tolerance: EncoreClock15::Duration? = nil) async throws {
        let delta = self.now.duration(to: deadline)
        let ns = delta.nanosecondsUInt64
        if ns > 0 { try await Task.sleep(nanoseconds: ns) }
    }
}

extension EncoreClock15::Clock where Self == EncoreClock15::ContinuousClock {
    public static var continuous: EncoreClock15::ContinuousClock { EncoreClock15::ContinuousClock() }
}

extension EncoreClock15::Clock where Self == EncoreClock15::SuspendingClock {
    public static var suspending: EncoreClock15::SuspendingClock { EncoreClock15::SuspendingClock() }
}

extension EncoreClock15::Clock {
    public func sleep(for duration: Duration, tolerance: Duration? = nil) async throws {
        try await sleep(until: now.advanced(by: duration), tolerance: tolerance)
    }
}
