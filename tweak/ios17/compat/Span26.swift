// Span of iOS 26: apps bring its code with them, but not the type. Module Swift (module-abi-name).
@frozen public struct Span<Element: ~Copyable>: ~Escapable, Copyable, BitwiseCopyable {
  @usableFromInline internal let _pointer: UnsafeRawPointer?
  @usableFromInline internal let _count: Int
  @lifetime(immortal) public init() { _pointer = nil; _count = 0 }
}
