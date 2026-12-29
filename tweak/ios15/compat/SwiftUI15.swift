// iOS 16+ SwiftUI 常用基础值与修饰符兼容层（Color.resolve / Font.system / Scroll / Toolbar / PresentationDetent / lineLimit）
// 编译参数：-module-name EncoreSwiftUI15 -Xfrontend -module-abi-name SwiftUI
import CoreText
import CoreTransferable
import SwiftUI
import UIKit

public struct ScrollIndicatorVisibility: Hashable, Sendable {
    @usableFromInline let rawValue: Int
    @usableFromInline init(_ rawValue: Int) { self.rawValue = rawValue }
    public static var automatic: EncoreSwiftUI15::ScrollIndicatorVisibility { .init(0) }
    public static var visible: EncoreSwiftUI15::ScrollIndicatorVisibility { .init(1) }
    public static var hidden: EncoreSwiftUI15::ScrollIndicatorVisibility { .init(2) }
    public static var never: EncoreSwiftUI15::ScrollIndicatorVisibility { .init(3) }
}

public struct ScrollDismissesKeyboardMode: Hashable, Sendable {
    @usableFromInline let rawValue: Int
    @usableFromInline init(_ rawValue: Int) { self.rawValue = rawValue }
    public static var automatic: EncoreSwiftUI15::ScrollDismissesKeyboardMode { .init(0) }
    public static var immediately: EncoreSwiftUI15::ScrollDismissesKeyboardMode { .init(1) }
    public static var interactively: EncoreSwiftUI15::ScrollDismissesKeyboardMode { .init(2) }
    public static var never: EncoreSwiftUI15::ScrollDismissesKeyboardMode { .init(3) }
}

public struct ToolbarPlacement: Hashable, Sendable {
    @usableFromInline let rawValue: Int
    @usableFromInline init(_ rawValue: Int) { self.rawValue = rawValue }
    public static var automatic: EncoreSwiftUI15::ToolbarPlacement { .init(0) }
    public static var navigationBar: EncoreSwiftUI15::ToolbarPlacement { .init(1) }
    public static var tabBar: EncoreSwiftUI15::ToolbarPlacement { .init(2) }
    public static var bottomBar: EncoreSwiftUI15::ToolbarPlacement { .init(3) }
}

public struct PresentationDetent: Hashable, Sendable {
    @usableFromInline enum Storage: Hashable, Sendable {
        case medium
        case large
        case fraction(CGFloat)
        case height(CGFloat)
    }
    @usableFromInline let storage: Storage
    @usableFromInline init(_ storage: Storage) { self.storage = storage }

    public static var medium: EncoreSwiftUI15::PresentationDetent { .init(.medium) }
    public static var large: EncoreSwiftUI15::PresentationDetent { .init(.large) }
    public static func fraction(_ fraction: CGFloat) -> EncoreSwiftUI15::PresentationDetent { .init(.fraction(fraction)) }
    public static func height(_ height: CGFloat) -> EncoreSwiftUI15::PresentationDetent { .init(.height(height)) }
}

extension Color {
    public struct Resolved: Hashable, Sendable {
        public var red: Float
        public var green: Float
        public var blue: Float
        public var opacity: Float

        public init(red: Float, green: Float, blue: Float, opacity: Float = 1) {
            self.red = red
            self.green = green
            self.blue = blue
            self.opacity = opacity
        }

        public var cgColor: CGColor {
            UIColor(
                red: CGFloat(red),
                green: CGFloat(green),
                blue: CGFloat(blue),
                alpha: CGFloat(opacity)
            ).cgColor
        }
    }

    public func resolve(in environment: EnvironmentValues) -> Color.EncoreSwiftUI15::Resolved {
        let ui = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 1
        if ui.getRed(&r, green: &g, blue: &b, alpha: &a) {
            return Color.EncoreSwiftUI15::Resolved(red: Float(r), green: Float(g), blue: Float(b), opacity: Float(a))
        }
        var white: CGFloat = 0
        if ui.getWhite(&white, alpha: &a) {
            return Color.EncoreSwiftUI15::Resolved(red: Float(white), green: Float(white), blue: Float(white), opacity: Float(a))
        }
        return Color.EncoreSwiftUI15::Resolved(red: 0, green: 0, blue: 0, opacity: 1)
    }
}

private func _encore15UIFontWeight(_ w: Font.Weight?) -> UIFont.Weight {
    guard let w = w else { return .regular }
    switch w {
    case .ultraLight: return .ultraLight
    case .thin: return .thin
    case .light: return .light
    case .regular: return .regular
    case .medium: return .medium
    case .semibold: return .semibold
    case .bold: return .bold
    case .heavy: return .heavy
    case .black: return .black
    default: return .regular
    }
}

private func _encore15FontDesign(_ d: Font.Design?) -> UIFontDescriptor.SystemDesign {
    guard let d = d else { return .default }
    switch d {
    case .serif: return .serif
    case .rounded: return .rounded
    case .monospaced: return .monospaced
    default: return .default
    }
}

private func _encore15TextStyle(_ s: Font.TextStyle) -> UIFont.TextStyle {
    switch s {
    case .largeTitle: return .largeTitle
    case .title: return .title1
    case .title2: return .title2
    case .title3: return .title3
    case .headline: return .headline
    case .subheadline: return .subheadline
    case .body: return .body
    case .callout: return .callout
    case .footnote: return .footnote
    case .caption: return .caption1
    case .caption2: return .caption2
    @unknown default: return .body
    }
}

private func _encore15MakeSystemFont(size: CGFloat, weight: Font.Weight?, design: Font.Design?) -> Font {
    let base = UIFont.systemFont(ofSize: size, weight: _encore15UIFontWeight(weight))
    let sysDesign = _encore15FontDesign(design)
    if sysDesign != .default, let desc = base.fontDescriptor.withDesign(sysDesign) {
        return Font(UIFont(descriptor: desc, size: size) as CTFont)
    }
    return Font(base as CTFont)
}

extension Font {
    public static func system(size: CGFloat, weight: Font.Weight? = nil, design: Font.Design? = nil) -> Font {
        return _encore15MakeSystemFont(size: size, weight: weight, design: design)
    }

    public static func system(_ style: Font.TextStyle, design: Font.Design? = nil, weight: Font.Weight? = nil) -> Font {
        let preferred = UIFont.preferredFont(forTextStyle: _encore15TextStyle(style))
        if weight == nil && (design == nil || design == .default) {
            return Font(preferred as CTFont)
        }
        return _encore15MakeSystemFont(size: preferred.pointSize, weight: weight, design: design)
    }
}

extension View {
    public func fontWeight(_ weight: Font.Weight?) -> some View { self }
    public func monospaced(_ isActive: Bool = true) -> some View { self }
    public func italic(_ isActive: Bool = true) -> some View { self }
    public func kerning(_ kerning: CGFloat) -> some View { self }
    public func tracking(_ tracking: CGFloat) -> some View { self }
    public func scrollDisabled(_ disabled: Bool) -> some View { self }
    public func scrollIndicators(_ visibility: EncoreSwiftUI15::ScrollIndicatorVisibility, axes: Axis.Set = [.vertical, .horizontal]) -> some View { self }
    public func scrollDismissesKeyboard(_ mode: EncoreSwiftUI15::ScrollDismissesKeyboardMode) -> some View { self }
    public func scrollContentBackground(_ visibility: Visibility) -> some View { self }
    public func toolbar(_ visibility: Visibility, for bars: EncoreSwiftUI15::ToolbarPlacement...) -> some View { self }
    public func toolbarBackground(_ visibility: Visibility, for bars: EncoreSwiftUI15::ToolbarPlacement...) -> some View { self }
    public func toolbarBackground<S: ShapeStyle>(_ style: S, for bars: EncoreSwiftUI15::ToolbarPlacement...) -> some View { self }
    public func toolbarColorScheme(_ colorScheme: ColorScheme?, for bars: EncoreSwiftUI15::ToolbarPlacement...) -> some View { self }
    public func presentationDetents(_ detents: Set<EncoreSwiftUI15::PresentationDetent>) -> some View { self }
    public func presentationDetents(_ detents: Set<EncoreSwiftUI15::PresentationDetent>, selection: Binding<EncoreSwiftUI15::PresentationDetent>) -> some View { self }
    public func presentationDragIndicator(_ visibility: Visibility) -> some View { self }
    public func lineLimit(_ limit: ClosedRange<Int>) -> some View { self.lineLimit(limit.upperBound) }
    public func lineLimit(_ limit: PartialRangeFrom<Int>) -> some View { self.lineLimit(nil) }
    public func navigationDestination<D: Hashable, C: View>(for data: D.Type, @ViewBuilder destination: @escaping (D) -> C) -> some View { self }
    public func accessibilityActions<Content: View>(@ViewBuilder _ content: () -> Content) -> some View { self }
    public func underline(_ isActive: Bool = true, pattern: Text.LineStyle.Pattern = .solid, color: Color? = nil) -> some View { self }
    public func strikethrough(_ isActive: Bool = true, pattern: Text.LineStyle.Pattern = .solid, color: Color? = nil) -> some View { self }
    public func navigationSplitViewColumnWidth(_ width: CGFloat) -> some View { self }
    public func draggable<T: Transferable>(_ payload: @autoclosure @escaping () -> T) -> some View { self }
    public func dropDestination<T: Transferable>(for payloadType: T.Type = T.self, action: @escaping ([T], CGPoint) -> Bool, isTargeted: @escaping (Bool) -> Void = { _ in }) -> some View { self }
    public func formStyle<S: FormStyle>(_ style: S) -> some View { self }
    public func scrollTargetLayout(isEnabled: Bool = true) -> some View { self }
    public func scrollPosition<T: Hashable>(id: Binding<T?>, anchor: UnitPoint? = nil) -> some View { self }
}
