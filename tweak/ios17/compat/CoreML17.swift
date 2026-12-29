// MLShapedArray of iOS 18: initializers of the type itself that iOS 17 has only for the protocol. Module CoreML (module-abi-name).
import CoreML

extension MLShapedArray {
    public init<S: Sequence>(scalars: S, shape: [Int]) where S.Element == Scalar {
        self.init(unsafeUninitializedShape: shape) { target, _ in _ = target.initialize(from: scalars) }
    }
    public init(_ multiArray: MLMultiArray) { self.init(converting: multiArray) }
}
