import Dispatch
import _Concurrency

@_silgen_name("encore_queue_put_if_absent")
func encore_queue_put_if_absent(_ q: UnsafeMutableRawPointer, _ w: UnsafeMutableRawPointer) -> UnsafeMutableRawPointer
@_silgen_name("encore_dbg2")
func encore_dbg2(_ tag: UnsafePointer<CChar>, _ a: UnsafeMutableRawPointer?, _ b: UnsafeMutableRawPointer?)

@available(iOS 17.0, *)
final class EncoreQueueExecutor: SerialExecutor {
  let queue: _DispatchSerialExecutorQueue
  init(_ q: _DispatchSerialExecutorQueue) { self.queue = q }
  func enqueue(_ job: UnownedJob) {
    encore_dbg2("enqueue", Unmanaged.passUnretained(self).toOpaque(), Unmanaged.passUnretained(queue).toOpaque())
    let exec = self.asUnownedSerialExecutor()
    self.queue.async {
      job.runSynchronously(on: exec)
    }
  }
  func asUnownedSerialExecutor() -> UnownedSerialExecutor {
    return UnownedSerialExecutor(ordinary: self)
  }
}

@available(iOS 17.0, *)
extension _DispatchSerialExecutorQueue {
  @_silgen_name("$sSo33OS_dispatch_queue_serial_executorC8DispatchE23asUnownedSerialExecutorSceyF")
  public func encore_asUnownedSerialExecutor() -> UnownedSerialExecutor {
    let qptr = Unmanaged.passUnretained(self).toOpaque()
    let fresh = EncoreQueueExecutor(self)
    let freshPtr = Unmanaged.passRetained(fresh).toOpaque()
    let actual = encore_queue_put_if_absent(qptr, freshPtr)
    if actual != freshPtr {
      Unmanaged<EncoreQueueExecutor>.fromOpaque(freshPtr).release()
    }
    encore_dbg2("asUnowned", qptr, actual)
    let w = Unmanaged<EncoreQueueExecutor>.fromOpaque(actual).takeUnretainedValue()
    return UnownedSerialExecutor(ordinary: w)
  }
}
