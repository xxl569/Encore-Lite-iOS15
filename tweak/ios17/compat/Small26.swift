// Single functions of iOS 26 in several frameworks.
import Foundation

extension Bundle {
    // What #bundle asks for: the bundle of the program or library this address is in.
    @_silgen_name("$sSo8NSBundleC10FoundationE11__dsoHandleABSgSV_tcfC")
    public static func encoreBundle(dsoHandle: UnsafeRawPointer) -> Bundle? {
        var found = Dl_info()
        guard dladdr(dsoHandle, &found) != 0, let path = found.dli_fname else { return nil }
        return Bundle(url: URL(fileURLWithPath: String(cString: path)).deletingLastPathComponent())
    }
}
