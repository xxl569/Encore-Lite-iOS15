// Module Vision (module-abi-name): beside shims/missing/frameworks/Vision.swift.
import CoreGraphics
import Vision

extension NormalizedPoint {
    public func toImageCoordinates(_ imageSize: CGSize, origin: CoordinateOrigin = .lowerLeft) -> CGPoint {
        CGPoint(x: x * imageSize.width, y: (origin == .lowerLeft ? y : 1 - y) * imageSize.height)
    }
}
