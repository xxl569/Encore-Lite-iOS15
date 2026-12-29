// swiftc -parse-as-library shims/missing/runtime/JobPriority.swift tests/runtime/JobPriorityTest.swift -o /tmp/priority
import Dispatch

// Check the offset against real jobs as well as synthetic flag words. Use
// UnownedJob.priority as the reference so it calls the host's own getter.
@available(macOS 14, iOS 17, *)
private final class PriorityExecutor: SerialExecutor {
    private let queue = DispatchQueue(label: "JobPriorityTest")

    func enqueue(_ job: consuming ExecutorJob) {
        let unowned = UnownedJob(job)
        let pointer = unsafeBitCast(unowned, to: UnsafeRawPointer.self)
        precondition(encoreExecutorJobPriority(pointer) == unowned.priority.rawValue)
        queue.async { unowned.runSynchronously(on: self.asUnownedSerialExecutor()) }
    }
}

@available(macOS 14, iOS 17, *)
private actor Worker {
    nonisolated let executor = PriorityExecutor()
    nonisolated var unownedExecutor: UnownedSerialExecutor { executor.asUnownedSerialExecutor() }
    func ping() {}
}

@main struct JobPriorityTest {
    static func main() async {
        var words = [UInt](repeating: 0, count: 5)
        for priority in UInt8.min...UInt8.max {
            // Vary the kind independently and set unrelated high flag bits.
            for kind: UInt in [0, 1, 0xff] {
                words[4] = 0xa5010000 | UInt(priority) << 8 | kind
                words.withUnsafeBytes { buffer in
                    precondition(encoreExecutorJobPriority(buffer.baseAddress!) == priority)
                }
            }
        }
        if #available(macOS 14, iOS 17, *) {
            let worker = Worker()
            let tasks = [TaskPriority.background, .low, .medium, .high].map { priority in
                Task.detached(priority: priority) { await worker.ping() }
            }
            for task in tasks { await task.value }
        }
        print("Job priorities passed")
    }
}
