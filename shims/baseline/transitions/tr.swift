import SwiftUI
import UIKit

public struct TransitionProperties: Sendable {
  public var hasMotion: Bool
  public init(hasMotion: Bool = true) { self.hasMotion = hasMotion }
}

@frozen
public enum TransitionPhase: Equatable, Hashable, Sendable {
  case willAppear
  case identity
  case didDisappear
  public var isIdentity: Bool { return self == .identity }
  public var value: Double {
    switch self {
    case .willAppear: return 0
    case .identity: return 1
    case .didDisappear: return 2
    }
  }
}

public struct _Transition_ContentTransition {
  public init() {}
}

public struct PlaceholderContentView<Value>: View {
  public typealias Body = Never
  public var body: Never { fatalError() }
}

public protocol Transition {
  associatedtype Body: View
  typealias Content = PlaceholderContentView<Self>
  @ViewBuilder func body(content: Self.Content, phase: TransitionPhase) -> Self.Body
  static var properties: TransitionProperties { get }
  func _makeContentTransition(transition: inout _Transition_ContentTransition)
}

extension Transition {
  public static var properties: TransitionProperties { return TransitionProperties() }
  public func _makeContentTransition(transition: inout _Transition_ContentTransition) {}
  @ViewBuilder public func apply<V: View>(content: V, phase: TransitionPhase) -> some View {
    return content
  }
  public func combined<T: Transition>(with other: T) -> some Transition {
    return self
  }
  public func animation(_ animation: Animation?) -> some Transition {
    return self
  }
}

public struct IdentityTransition: Transition {
  public init() {}
  public func body(content: Content, phase: TransitionPhase) -> Content { return content }
  public static let properties = TransitionProperties()
  public func _makeContentTransition(transition: inout _Transition_ContentTransition) {}
}

public struct OpacityTransition: Transition {
  public init() {}
  public func body(content: Content, phase: TransitionPhase) -> some View { return content }
  public static let properties = TransitionProperties()
  public func _makeContentTransition(transition: inout _Transition_ContentTransition) {}
}

public struct MoveTransition: Transition {
  public var edge: Edge
  public init(edge: Edge) { self.edge = edge }
  public func body(content: Content, phase: TransitionPhase) -> some View { return content }
  public func _makeContentTransition(transition: inout _Transition_ContentTransition) {}
}

public struct PushTransition: Transition {
  public var edge: Edge
  public init(edge: Edge) { self.edge = edge }
  public func body(content: Content, phase: TransitionPhase) -> some View { return content }
  public func _makeContentTransition(transition: inout _Transition_ContentTransition) {}
}

public struct ScaleTransition: Transition {
  public var scale: Double
  public var anchor: UnitPoint
  public init(_ scale: Double, anchor: UnitPoint = .center) {
    self.scale = scale
    self.anchor = anchor
  }
  public func body(content: Content, phase: TransitionPhase) -> some View { return content }
  public func _makeContentTransition(transition: inout _Transition_ContentTransition) {}
}

public struct OffsetTransition: Transition {
  public var offset: CGSize
  public init(_ offset: CGSize) { self.offset = offset }
  public func body(content: Content, phase: TransitionPhase) -> some View { return content }
  public func _makeContentTransition(transition: inout _Transition_ContentTransition) {}
}

public struct BlurReplaceTransition: Transition {
  public struct Configuration: Equatable, Sendable {
    @usableFromInline var _downUp: Bool
    @usableFromInline init(_ downUp: Bool) { self._downUp = downUp }
    public static let downUp = Configuration(true)
    public static let upUp = Configuration(false)
    public static func == (a: Configuration, b: Configuration) -> Bool { return a._downUp == b._downUp }
  }
  public var configuration: Configuration
  public init(configuration: Configuration) { self.configuration = configuration }
  public func body(content: Content, phase: TransitionPhase) -> some View { return content }
  public func _makeContentTransition(transition: inout _Transition_ContentTransition) {}
}

public struct AsymmetricTransition<Insertion: Transition, Removal: Transition>: Transition {
  public var insertion: Insertion
  public var removal: Removal
  public init(insertion: Insertion, removal: Removal) {
    self.insertion = insertion
    self.removal = removal
  }
  public func body(content: Content, phase: TransitionPhase) -> some View { return content }
  public static var properties: TransitionProperties { return TransitionProperties() }
  public func _makeContentTransition(transition: inout _Transition_ContentTransition) {}
}

extension AnyTransition {
  @_silgen_name("$s7SwiftUI13AnyTransitionVyACxcAA0D0RzlufC")
  public init<T: Transition>(_ transition: T) {
    if transition is IdentityTransition {
      self = .identity
    } else if transition is OpacityTransition {
      self = .opacity
    } else if let t = transition as? MoveTransition {
      self = .move(edge: t.edge)
    } else if let t = transition as? PushTransition {
      self = .push(from: t.edge)
    } else if let t = transition as? ScaleTransition {
      self = .scale(scale: t.scale, anchor: t.anchor)
    } else if let t = transition as? OffsetTransition {
      self = .offset(x: t.offset.width, y: t.offset.height)
    } else if transition is BlurReplaceTransition {
      self = .opacity
    } else {
      self = .opacity
    }
  }
}
