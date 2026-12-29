import SwiftUI

@frozen
public struct EncUnitCurve: Sendable {
  @usableFromInline var _kind: UInt8
  @usableFromInline var _x1: Double
  @usableFromInline var _y1: Double
  @usableFromInline var _x2: Double
  @usableFromInline var _y2: Double

  @usableFromInline init(kind: UInt8, x1: Double, y1: Double, x2: Double, y2: Double) {
    self._kind = kind
    self._x1 = x1
    self._y1 = y1
    self._x2 = x2
    self._y2 = y2
  }

  public static func bezier(startControlPoint: UnitPoint, endControlPoint: UnitPoint) -> EncUnitCurve {
    return EncUnitCurve(kind: 0, x1: Double(startControlPoint.x), y1: Double(startControlPoint.y),
                        x2: Double(endControlPoint.x), y2: Double(endControlPoint.y))
  }

  public static var linear: EncUnitCurve {
    return EncUnitCurve(kind: 1, x1: 0, y1: 0, x2: 1, y2: 1)
  }

  public static var easeIn: EncUnitCurve {
    return EncUnitCurve(kind: 0, x1: 0.42, y1: 0.0, x2: 1.0, y2: 1.0)
  }

  public static var easeOut: EncUnitCurve {
    return EncUnitCurve(kind: 0, x1: 0.0, y1: 0.0, x2: 0.58, y2: 1.0)
  }

  public static var easeInOut: EncUnitCurve {
    return EncUnitCurve(kind: 0, x1: 0.42, y1: 0.0, x2: 0.58, y2: 1.0)
  }

  public var inverse: EncUnitCurve {
    if _kind == 1 { return self }
    return EncUnitCurve(kind: 0, x1: _y1, y1: _x1, x2: _y2, y2: _x2)
  }

  private static func _bezier(_ t: Double, _ p1: Double, _ p2: Double) -> Double {
    let mt = 1.0 - t
    return 3.0 * mt * mt * t * p1 + 3.0 * mt * t * t * p2 + t * t * t
  }

  private static func _solveT(x: Double, x1: Double, x2: Double) -> Double {
    if x <= 0 { return 0 }
    if x >= 1 { return 1 }
    var lo = 0.0
    var hi = 1.0
    var t = x
    for _ in 0..<8 {
      let cx = _bezier(t, x1, x2)
      let dx = 3.0 * (1.0 - t) * (1.0 - t) * x1 + 6.0 * (1.0 - t) * t * (x2 - x1) + 3.0 * t * t * (1.0 - x2)
      if abs(cx - x) < 1e-9 { return t }
      if cx < x { lo = t } else { hi = t }
      if abs(dx) > 1e-6 {
        let nt = t - (cx - x) / dx
        if nt > lo && nt < hi { t = nt } else { t = (lo + hi) * 0.5 }
      } else {
        t = (lo + hi) * 0.5
      }
    }
    return (lo + hi) * 0.5
  }

  public func value(at progress: Double) -> Double {
    if _kind == 1 { return progress }
    if progress <= 0 { return 0 }
    if progress >= 1 { return 1 }
    let t = EncUnitCurve._solveT(x: progress, x1: _x1, x2: _x2)
    return EncUnitCurve._bezier(t, _y1, _y2)
  }

  public static func == (a: EncUnitCurve, b: EncUnitCurve) -> Bool {
    return a._kind == b._kind && a._x1 == b._x1 && a._y1 == b._y1 && a._x2 == b._x2 && a._y2 == b._y2
  }
}
