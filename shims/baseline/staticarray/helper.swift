final class EncDummy {}

@_silgen_name("encore_get_contig_metadata")
public func encore_get_contig_metadata() -> UnsafeMutableRawPointer {
  var arr: [AnyObject] = [EncDummy()]
  let storage = withUnsafeBytes(of: &arr) { $0.load(as: UnsafeMutableRawPointer.self) }
  return storage.load(as: UnsafeMutableRawPointer.self)
}
