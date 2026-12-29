// swiftc -parse-as-library shims/missing/small/HealthAccess.swift tests/mobile/HealthAccessTest.swift -o /tmp/access
import Foundation
import HealthKit

@main struct HealthAccessTest {
    static func main() {
        let read = "NSHealthShareUsageDescription", write = "NSHealthUpdateUsageDescription"
        func check(_ reading: Bool, _ writing: Bool, _ values: [String: Any], missing: String? = nil) {
            let done = DispatchSemaphore(value: 0)
            let shouldAsk = (reading || writing) && missing == nil
            let ask = canRequestHealthAccess(read: reading, write: writing, purpose: { values[$0] }) { result in
                precondition(!shouldAsk && !Thread.isMainThread)
                switch result {
                case .success(let finished):
                    precondition(!reading && !writing && finished)
                case .failure(let error):
                    guard let missing else { preconditionFailure("Unexpected rejection") }
                    precondition((error as NSError).domain == HKErrorDomain)
                    precondition(error.localizedDescription.contains(missing))
                }
                done.signal()
            }
            precondition(ask == shouldAsk)
            if !ask { precondition(done.wait(timeout: .now() + 2) == .success) }
        }
        check(false, false, [:])
        check(true, false, [read: "读取"])
        check(false, true, [write: "写入"])
        check(true, true, [read: "Read", write: "Write"])
        check(true, true, [write: "Write"], missing: read)
        check(true, true, [read: "Read", write: " \n"], missing: write)
        check(false, true, [write: 42], missing: write)
        print("Health purpose tests passed")
    }
}
