import SwiftUI
import UIKit

public struct ToolbarDefaultItemKind: Equatable, Sendable {
  @usableFromInline init() {}
  public static let sidebarToggle = ToolbarDefaultItemKind()
  public static let title = ToolbarDefaultItemKind()
  public static let search = ToolbarDefaultItemKind()
  public static func == (a: ToolbarDefaultItemKind, b: ToolbarDefaultItemKind) -> Bool { return true }
}

extension View {
  @_silgen_name("$s7SwiftUI4ViewPAAE7toolbar8removingQrAA22ToolbarDefaultItemKindVSg_tF")
  public func _enc_toolbarRemoving(_ defaultItemKind: ToolbarDefaultItemKind?) -> some View {
    return self
  }
}

public struct UIGestureRecognizerRepresentableCoordinateSpaceConverter: Sendable {
  @usableFromInline init() {}
  public var localLocation: CGPoint { return .zero }
  @available(iOS 17.0, *)
  public func location<C: CoordinateSpaceProtocol>(in coordinateSpace: C) -> CGPoint { return .zero }
  @available(iOS 17.0, *)
  public func convert(globalPoint: CGPoint, to coordinateSpace: any CoordinateSpaceProtocol = LocalCoordinateSpace()) -> CGPoint { return .zero }
  @available(iOS 17.0, *)
  public func velocity<C: CoordinateSpaceProtocol>(in coordinateSpace: C) -> CGPoint? { return nil }
  @available(iOS 17.0, *)
  public func translation<C: CoordinateSpaceProtocol>(in coordinateSpace: C) -> CGPoint? { return nil }
}

public protocol UIGestureRecognizerRepresentable {
  associatedtype UIGestureRecognizerType: UIGestureRecognizer
  associatedtype Coordinator = Void
  func makeCoordinator(converter: Self.CoordinateSpaceConverter) -> Self.Coordinator
  func makeUIGestureRecognizer(context: Self.Context) -> Self.UIGestureRecognizerType
  func updateUIGestureRecognizer(_ recognizer: Self.UIGestureRecognizerType, context: Self.Context)
  func handleUIGestureRecognizerAction(_ recognizer: Self.UIGestureRecognizerType, context: Self.Context)
}

extension UIGestureRecognizerRepresentable {
  public typealias Context = UIGestureRecognizerRepresentableContext<Self>
  public typealias CoordinateSpaceConverter = UIGestureRecognizerRepresentableCoordinateSpaceConverter
}

extension UIGestureRecognizerRepresentable {
  public func updateUIGestureRecognizer(_ recognizer: Self.UIGestureRecognizerType, context: Self.Context) {}
  public func handleUIGestureRecognizerAction(_ recognizer: Self.UIGestureRecognizerType, context: Self.Context) {}
}

extension UIGestureRecognizerRepresentable where Coordinator == Void {
  public func makeCoordinator(converter: Self.CoordinateSpaceConverter) {}
}

public struct UIGestureRecognizerRepresentableContext<Representable: UIGestureRecognizerRepresentable> {
  public let coordinator: Representable.Coordinator
  public let converter: UIGestureRecognizerRepresentableCoordinateSpaceConverter
}

extension View {
  @_silgen_name("$s7SwiftUI4ViewPAAE7gestureyQrqd__AA32UIGestureRecognizerRepresentableRd__lF")
  public func _enc_gesture<G: UIGestureRecognizerRepresentable>(_ gesture: G) -> some View {
    return self
  }
}
