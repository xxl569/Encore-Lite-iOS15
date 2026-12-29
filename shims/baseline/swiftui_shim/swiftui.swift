import Observation
import EncoreBindingSupport

public struct Bindable<Value> {
  public var wrappedValue: Value
  public var projectedValue: Bindable<Value> { return self }
}

extension Bindable where Value: AnyObject & Observable {
  public init(wrappedValue: Value) { self.wrappedValue = wrappedValue }
  public init(_ wrappedValue: Value) { self.wrappedValue = wrappedValue }
}

extension Bindable where Value: AnyObject {
  @_silgen_name("$s7SwiftUI8BindableVAARlzClE13dynamicMemberAA7BindingVyqd__Gs24ReferenceWritableKeyPathCyxqd__G_tcluig")
  public func encoreDynamicMember<Subject>(_ keyPath: ReferenceWritableKeyPath<Value, Subject>) -> EncoreBindingBox<Subject> {
    let base = wrappedValue
    let p = UnsafeMutablePointer<EncoreBindingBox<Subject>>.allocate(capacity: 1)
    encoreFillBinding(get: { base[keyPath: keyPath] }, set: { base[keyPath: keyPath] = $0 }, into: UnsafeMutableRawPointer(p))
    return p.move()
  }
}
