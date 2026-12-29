import Dispatch

public struct EncoreAttributes {
  public var rawValue: UInt64
  public init(rawValue: UInt64) { self.rawValue = rawValue }
}

extension DispatchQueue {
  @_silgen_name("$sSo24OS_dispatch_queue_serialC8DispatchE5label3qos10attributes20autoreleaseFrequency6targetABSS_AC0E3QoSVAbCE10AttributesVSo0a1_b1_C0CACE011AutoreleaseJ0OANSgtcfC")
  public convenience init(encoreSerialLabel label: String, qos: DispatchQoS, attributes: EncoreAttributes, autoreleaseFrequency: DispatchQueue.AutoreleaseFrequency, target: DispatchQueue?) {
    self.init(label: label, qos: qos, attributes: DispatchQueue.Attributes(rawValue: attributes.rawValue), autoreleaseFrequency: autoreleaseFrequency, target: target)
  }
}
