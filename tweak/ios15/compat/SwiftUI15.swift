// iOS 16+ SwiftUI 常用基础值与修饰符兼容层（Color.resolve / Font.system / Scroll / Toolbar / PresentationDetent / lineLimit）
// 编译参数：-module-name EncoreSwiftUI15 -Xfrontend -module-abi-name SwiftUI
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

extension Font {
    public static func system(size: CGFloat, weight: Font.Weight? = nil, design: Font.Design? = nil) -> Font {
        return Font.system(size: size, weight: weight ?? .regular, design: design ?? .default)
    }

    public static func system(_ style: Font.TextStyle, design: Font.Design? = nil, weight: Font.Weight? = nil) -> Font {
        let base = Font.system(style, design: design ?? .default)
        if let weight = weight {
            return base.weight(weight)
        }
        return base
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
}
