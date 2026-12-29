// Functions of iOS 18 that iOS 17.0 has under another name.
import Foundation

extension String {
    // iOS 17 has it for every StringProtocol.
    @_silgen_name("$sSS10FoundationE4data5using20allowLossyConversionAA4DataVSgSSAAE8EncodingV_SbtF")
    public func encoreData(using encoding: String.Encoding, allowLossyConversion: Bool) -> Data? {
        Substring(self).data(using: encoding, allowLossyConversion: allowLossyConversion)
    }
}
