import CDispatchShim

extension OS_dispatch_queue_serial {
  public struct Attributes: OptionSet, Sendable {
    public let rawValue: UInt64
    public init(rawValue: UInt64) { self.rawValue = rawValue }
    public static let initiallyInactive = Attributes(rawValue: 4)
  }
}
