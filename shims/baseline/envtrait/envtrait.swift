import SwiftUI
import UIKit

@inline(never)
private func _encEnvTraitGet<K: EnvironmentKey>(_ env: EnvironmentValues, _ key: K.Type) -> K.Value {
  return env[key]
}

@inline(never)
private func _encEnvTraitSet<K: EnvironmentKey>(_ env: inout EnvironmentValues, _ key: K.Type, _ value: K.Value) {
  env[key] = value
}

@available(iOS 17.0, *)
extension EnvironmentValues {
  @_silgen_name("$s7SwiftUI17EnvironmentValuesVy5ValueQzxmcAA014UITraitBridgedC3KeyRzluig")
  public func _enc_traitGet<K: UITraitBridgedEnvironmentKey>(_ key: K.Type) -> K.Value {
    return _encEnvTraitGet(self, key)
  }

  @_silgen_name("encore_trait_subscript_set")
  public mutating func _enc_traitSet<K: UITraitBridgedEnvironmentKey>(_ key: K.Type, _ value: K.Value) {
    _encEnvTraitSet(&self, key, value)
  }
}
