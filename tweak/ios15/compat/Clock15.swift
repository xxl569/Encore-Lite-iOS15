// iOS 16+ Swift 标准库核心计时与时钟类型（Duration / Clock / ContinuousClock / SuspendingClock）
// 编译参数：-module-name EncoreClock15 -Xfrontend -module-abi-name Swift
// ABI 精确对齐 Apple Swift 5.7+ 标准库：
// - Duration 为 @frozen 16 字节结构体（_low: UInt64, _high: Int64，128-bit 有符号阿秒补码，经 x0/x1 寄存器直传直返）
// - ContinuousClock / SuspendingClock 及其 Instant 为 resilient 结构体（按间接地址传递）
import Darwin

private let kAttosecondsPerSecondU: UInt64 = 1_000_000_000_000_000_000
private let kAttosecondsPerSecondI: Int64 = 1_000_000_000_000_000_000
private let kAttosecondsPerNanosecondU: UInt64 = 1_000_000_000

@inline(__always)
private func add128(_ aLow: UInt64, _ aHigh: Int64, _ bLow: UInt64, _ bHigh: Int64) -> (UInt64, Int64) {
    let (low, carry) = aLow.addingReportingOverflow(bLow)
    let high = aHigh &+ bHigh &+ (carry ? 1 : 0)
    return (low, high)
}

@inline(__always)
private func sub128(_ aLow: UInt64, _ aHigh: Int64, _ bLow: UInt64, _ bHigh: Int64) -> (UInt64, Int64) {
    let (low, borrow) = aLow.subtractingReportingOverflow(bLow)
    let high = aHigh &- bHigh &- (borrow ? 1 : 0)
    return (low, high)
}

@inline(__always)
private func negate128(_ low: UInt64, _ high: Int64) -> (UInt64, Int64) {
    let (nLow, borrow) = UInt64(0).subtractingReportingOverflow(low)
    let nHigh = Int64(0) &- high &- (borrow ? 1 : 0)
    return (nLow, nHigh)
}

@inline(__always)
private func signedTo128(_ v: Int64) -> (UInt64, Int64) {
    (UInt64(bitPattern: v), v < 0 ? -1 : 0)
}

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

@frozen
public struct Duration: EncoreClock15::DurationProtocol, Hashable, Codable, CustomStringConvertible, Sendable {
    public var _low: UInt64
    public var _high: Int64

    @inlinable
    public init(_high: Int64, low: UInt64) {
        self._low = low
        self._high = _high
    }

    public init(secondsComponent: Int64, attosecondsComponent: Int64) {
        let prod = secondsComponent.multipliedFullWidth(by: kAttosecondsPerSecondI)
        let (aLow, aHigh) = signedTo128(attosecondsComponent)
        let (low, high) = add128(prod.low, prod.high, aLow, aHigh)
        self._low = low
        self._high = high
    }

    public var components: (seconds: Int64, attoseconds: Int64) {
        let negative = _high < 0
        let absLow: UInt64
        let absHigh: UInt64
        if negative {
            let (nLow, nHigh) = negate128(_low, _high)
            absLow = nLow
            absHigh = UInt64(bitPattern: nHigh)
        } else {
            absLow = _low
            absHigh = UInt64(bitPattern: _high)
        }
        let rHi = absHigh % kAttosecondsPerSecondU
        let qHi = absHigh / kAttosecondsPerSecondU
        let (qLo, rem) = kAttosecondsPerSecondU.dividingFullWidth((high: rHi, low: absLow))
        if qHi != 0 {
            return negative ? (Int64.min, 0) : (Int64.max, 0)
        }
        if negative {
            if qLo >= UInt64(Int64.max) {
                return (Int64.min, -Int64(rem))
            }
            return (-Int64(qLo), -Int64(rem))
        } else {
            let sec = qLo > UInt64(Int64.max) ? Int64.max : Int64(qLo)
            return (sec, Int64(rem))
        }
    }

    public var description: String {
        let c = components
        let frac = Double(c.attoseconds) / Double(kAttosecondsPerSecondU)
        return "\(Double(c.seconds) + frac) seconds"
    }

    public static var zero: EncoreClock15::Duration {
        EncoreClock15::Duration(_high: 0, low: 0)
    }

    public static func seconds<T: BinaryInteger>(_ seconds: T) -> EncoreClock15::Duration {
        EncoreClock15::Duration(secondsComponent: Int64(clamping: seconds), attosecondsComponent: 0)
    }

    public static func seconds(_ seconds: Double) -> EncoreClock15::Duration {
        if !seconds.isFinite { return .zero }
        let whole = Int64(seconds)
        let frac = seconds - Double(whole)
        let atto = Int64(frac * Double(kAttosecondsPerSecondU))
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
        return EncoreClock15::Duration(secondsComponent: v / 1_000_000_000, attosecondsComponent: (v % 1_000_000_000) * Int64(kAttosecondsPerNanosecondU))
    }

    public static func == (lhs: EncoreClock15::Duration, rhs: EncoreClock15::Duration) -> Bool {
        lhs._high == rhs._high && lhs._low == rhs._low
    }

    public static func < (lhs: EncoreClock15::Duration, rhs: EncoreClock15::Duration) -> Bool {
        if lhs._high != rhs._high { return lhs._high < rhs._high }
        return lhs._low < rhs._low
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(_low)
        hasher.combine(_high)
    }

    public static func + (lhs: EncoreClock15::Duration, rhs: EncoreClock15::Duration) -> EncoreClock15::Duration {
        let (low, high) = add128(lhs._low, lhs._high, rhs._low, rhs._high)
        return EncoreClock15::Duration(_high: high, low: low)
    }

    public static func - (lhs: EncoreClock15::Duration, rhs: EncoreClock15::Duration) -> EncoreClock15::Duration {
        let (low, high) = sub128(lhs._low, lhs._high, rhs._low, rhs._high)
        return EncoreClock15::Duration(_high: high, low: low)
    }

    private var asSecondsDouble: Double {
        let c = components
        return Double(c.seconds) + Double(c.attoseconds) / Double(kAttosecondsPerSecondU)
    }

    public static func / (lhs: EncoreClock15::Duration, rhs: Double) -> EncoreClock15::Duration {
        seconds(lhs.asSecondsDouble / rhs)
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

    public static func / <T: BinaryInteger>(lhs: EncoreClock15::Duration, rhs: T) -> EncoreClock15::Duration {
        lhs / Double(Int64(clamping: rhs))
    }

    public static func /= <T: BinaryInteger>(lhs: inout EncoreClock15::Duration, rhs: T) {
        lhs = lhs / rhs
    }

    public static func / (lhs: EncoreClock15::Duration, rhs: EncoreClock15::Duration) -> Double {
        lhs.asSecondsDouble / rhs.asSecondsDouble
    }

    public static func * (lhs: EncoreClock15::Duration, rhs: Double) -> EncoreClock15::Duration {
        seconds(lhs.asSecondsDouble * rhs)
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

    public static func * <T: BinaryInteger>(lhs: EncoreClock15::Duration, rhs: T) -> EncoreClock15::Duration {
        lhs * Double(Int64(clamping: rhs))
    }

    public static func *= <T: BinaryInteger>(lhs: inout EncoreClock15::Duration, rhs: T) {
        lhs = lhs * rhs
    }

    fileprivate var nanosecondsUInt64: UInt64 {
        if _high < 0 || (_high == 0 && _low == 0) { return 0 }
        let c = components
        if c.seconds < 0 || (c.seconds == 0 && c.attoseconds <= 0) { return 0 }
        let secNs = UInt64(c.seconds).multipliedReportingOverflow(by: 1_000_000_000)
        if secNs.overflow { return UInt64.max }
        let remNs = UInt64(max(0, c.attoseconds)) / kAttosecondsPerNanosecondU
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

    public static var now: EncoreClock15::ContinuousClock.Instant {
        EncoreClock15::ContinuousClock().now
    }

    public var now: EncoreClock15::ContinuousClock.Instant {
        let ns = clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)
        let s = Int64(ns / 1_000_000_000)
        let a = Int64(ns % 1_000_000_000) * Int64(kAttosecondsPerNanosecondU)
        return EncoreClock15::ContinuousClock.Instant(_value: EncoreClock15::Duration(secondsComponent: s, attosecondsComponent: a))
    }

    public var minimumResolution: EncoreClock15::Duration {
        EncoreClock15::Duration(secondsComponent: 0, attosecondsComponent: Int64(kAttosecondsPerNanosecondU))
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

    public static var now: EncoreClock15::SuspendingClock.Instant {
        EncoreClock15::SuspendingClock().now
    }

    public var now: EncoreClock15::SuspendingClock.Instant {
        let ns = clock_gettime_nsec_np(CLOCK_UPTIME_RAW)
        let s = Int64(ns / 1_000_000_000)
        let a = Int64(ns % 1_000_000_000) * Int64(kAttosecondsPerNanosecondU)
        return EncoreClock15::SuspendingClock.Instant(_value: EncoreClock15::Duration(secondsComponent: s, attosecondsComponent: a))
    }

    public var minimumResolution: EncoreClock15::Duration {
        EncoreClock15::Duration(secondsComponent: 0, attosecondsComponent: Int64(kAttosecondsPerNanosecondU))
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
