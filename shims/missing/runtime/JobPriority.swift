// Swift 5.7 ABI, Task.h and MetadataValues.h. A job has a two-word heap
// header and two scheduler words. JobFlags stores kind in bits 0...7,
// priority in bits 8...15 and other flags above them. Both getters take
// one job pointer and return the single byte of frozen JobPriority.
@_silgen_name("$ss11ExecutorJobV8prioritys0B8PriorityVvg")
public func encoreExecutorJobPriority(_ job: UnsafeRawPointer) -> UInt8 {
    let flags = job.load(fromByteOffset: 4 * MemoryLayout<UInt>.stride, as: UInt32.self)
    return UInt8(truncatingIfNeeded: flags >> 8)
}
