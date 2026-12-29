public struct EncoreBindingBox<Value> {
  public var transaction: UInt64
  public var location: AnyObject?
  public var value: Value
  public init(transaction: UInt64, location: AnyObject?, value: Value) {
    self.transaction = transaction
    self.location = location
    self.value = value
  }
}

@_silgen_name("$s23EncoreSwiftUIBridgeImpl17encoreFillBinding3get3set4intoyxyYbc_yxYbcSvtlF")
public func encoreFillBinding<Value>(get: @escaping @Sendable () -> Value, set: @escaping @Sendable (Value) -> Void, into out: UnsafeMutableRawPointer)
