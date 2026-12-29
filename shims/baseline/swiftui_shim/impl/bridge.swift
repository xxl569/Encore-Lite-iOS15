import SwiftUI

public func encoreFillBinding<Value>(
  get: @escaping @Sendable () -> Value,
  set: @escaping @Sendable (Value) -> Void,
  into out: UnsafeMutableRawPointer
) {
  let b = Binding<Value>(get: get, set: set)
  out.assumingMemoryBound(to: Binding<Value>.self).initialize(to: b)
}
