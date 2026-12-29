import Foundation

@_silgen_name("encore_make_dynamic_array")
public func encore_make_dynamic_array<Element>(_ array: Array<Element>) -> Array<Element> {
  var copy = [Element]()
  copy.reserveCapacity(array.count)
  for e in array {
    copy.append(e)
  }
  return copy
}
