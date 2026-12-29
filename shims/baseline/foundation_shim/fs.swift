import Foundation
extension String {
  @_silgen_name("$sSS10FoundationE4data5using20allowLossyConversionAA4DataVSgSSAAE8EncodingV_SbtF")
  public func encore_data(using encoding: String.Encoding, allowLossyConversion: Bool) -> Data? {
    let s = NSString(string: self)
    return s.data(using: encoding.rawValue, allowLossyConversion: allowLossyConversion)
  }
}
