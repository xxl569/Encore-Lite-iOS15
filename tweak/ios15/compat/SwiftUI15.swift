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

    public func overlayPreferenceValue<K: PreferenceKey, V: View>(
        _ key: K.Type = K.self,
        alignment: Alignment,
        @ViewBuilder _ transform: @escaping (K.Value) -> V
    ) -> some View {
        modifier(EncoreSwiftUI15::_OverlayPreferenceModifier<K, V>(alignment: alignment, transform: transform))
    }

    public func backgroundPreferenceValue<K: PreferenceKey, V: View>(
        _ key: K.Type = K.self,
        alignment: Alignment,
        @ViewBuilder _ transform: @escaping (K.Value) -> V
    ) -> some View {
        modifier(EncoreSwiftUI15::_BackgroundPreferenceModifier<K, V>(alignment: alignment, transform: transform))
    }

    public func tint<S: ShapeStyle>(_ tint: S?) -> some View {
        if let color = tint as? Color {
            return AnyView(self.accentColor(color))
        }
        return AnyView(self)
    }
}

// MARK: - iOS 16.0 核心容器视图与图形兼容层（ViewThatFits / NavigationStack / LabeledContent / UnevenRoundedRectangle / AnyShape / Grid / ContentTransition / ButtonMenuStyle / UIHostingControllerSizingOptions）

@frozen
public struct _SizeFittingRoot: _VariadicView_UnaryViewRoot {
    public var axes: Axis.Set

    public init(axes: Axis.Set = [.horizontal, .vertical]) {
        self.axes = axes
    }

    @ViewBuilder
    public func body(children: _VariadicView.Children) -> some View {
        if let first = children.first {
            first
        }
    }
}

public struct ViewThatFits<Content: View>: View {
    @usableFromInline let axes: Axis.Set
    @usableFromInline let content: Content

    public init(in axes: Axis.Set = [.horizontal, .vertical], @ViewBuilder content: () -> Content) {
        self.axes = axes
        self.content = content()
    }

    public var body: some View {
        _VariadicView.Tree(EncoreSwiftUI15::_SizeFittingRoot(axes: axes)) { content }
    }
}

public struct NavigationPath: Equatable {
    private var items: [AnyHashable] = []

    public init() {}
    public var count: Int { items.count }
    public var isEmpty: Bool { items.isEmpty }

    public mutating func append<V: Hashable>(_ value: V) {
        items.append(AnyHashable(value))
    }

    public mutating func removeLast(_ k: Int = 1) {
        guard k > 0 else { return }
        items.removeLast(Swift.min(k, items.count))
    }

    public static func == (lhs: EncoreSwiftUI15::NavigationPath, rhs: EncoreSwiftUI15::NavigationPath) -> Bool {
        lhs.items == rhs.items
    }
}

public struct LabeledContent<Label, Content> {
    @usableFromInline let label: Label
    @usableFromInline let content: Content
}

extension EncoreSwiftUI15::LabeledContent: View where Label: View, Content: View {
    public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.label = label()
        self.content = content()
    }

    public var body: some View {
        HStack {
            label
            Spacer()
            content
        }
    }
}

extension EncoreSwiftUI15::LabeledContent where Label == Text, Content: View {
    public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) {
        self.label = Text(title)
        self.content = content()
    }
}

extension EncoreSwiftUI15::LabeledContent where Label == Text, Content == Text {
    public init<S1: StringProtocol, S2: StringProtocol>(_ title: S1, value: S2) {
        self.label = Text(title)
        self.content = Text(value)
    }
}

public struct UnevenRoundedRectangle: InsettableShape {
    public var topLeading: CGFloat
    public var bottomLeading: CGFloat
    public var bottomTrailing: CGFloat
    public var topTrailing: CGFloat
    public var style: RoundedCornerStyle

    public struct _Inset: InsettableShape {
        public var base: EncoreSwiftUI15::UnevenRoundedRectangle
        public var amount: CGFloat

        public func inset(by more: CGFloat) -> EncoreSwiftUI15::UnevenRoundedRectangle._Inset {
            EncoreSwiftUI15::UnevenRoundedRectangle._Inset(base: base, amount: amount + more)
        }

        public func path(in rect: CGRect) -> Path {
            base.path(in: rect.insetBy(dx: amount, dy: amount))
        }
    }

    public init(
        topLeadingRadius: CGFloat = 0,
        bottomLeadingRadius: CGFloat = 0,
        bottomTrailingRadius: CGFloat = 0,
        topTrailingRadius: CGFloat = 0,
        style: RoundedCornerStyle = .continuous
    ) {
        self.topLeading = topLeadingRadius
        self.bottomLeading = bottomLeadingRadius
        self.bottomTrailing = bottomTrailingRadius
        self.topTrailing = topTrailingRadius
        self.style = style
    }

    public func inset(by amount: CGFloat) -> EncoreSwiftUI15::UnevenRoundedRectangle._Inset {
        EncoreSwiftUI15::UnevenRoundedRectangle._Inset(base: self, amount: amount)
    }

    public func path(in rect: CGRect) -> Path {
        let maxR = Swift.min(rect.width, rect.height) / 2
        let tl = Swift.min(Swift.max(0, topLeading), maxR)
        let tr = Swift.min(Swift.max(0, topTrailing), maxR)
        let br = Swift.min(Swift.max(0, bottomTrailing), maxR)
        let bl = Swift.min(Swift.max(0, bottomLeading), maxR)
        var p = Path()
        p.move(to: CGPoint(x: rect.minX + tl, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - tr, y: rect.minY))
        if tr > 0 { p.addArc(center: CGPoint(x: rect.maxX - tr, y: rect.minY + tr), radius: tr, startAngle: .degrees(-90), endAngle: .degrees(0), clockwise: false) }
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - br))
        if br > 0 { p.addArc(center: CGPoint(x: rect.maxX - br, y: rect.maxY - br), radius: br, startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false) }
        p.addLine(to: CGPoint(x: rect.minX + bl, y: rect.maxY))
        if bl > 0 { p.addArc(center: CGPoint(x: rect.minX + bl, y: rect.maxY - bl), radius: bl, startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false) }
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + tl))
        if tl > 0 { p.addArc(center: CGPoint(x: rect.minX + tl, y: rect.minY + tl), radius: tl, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false) }
        p.closeSubpath()
        return p
    }
}

@usableFromInline
internal final class _EncoreAnyShapeBox {
    @usableFromInline let _path: (CGRect) -> Path
    @usableFromInline init(_ path: @escaping (CGRect) -> Path) {
        self._path = path
    }
}

@frozen
public struct AnyShape: Shape {
    @usableFromInline let storage: _EncoreAnyShapeBox

    public init<S: Shape>(_ shape: S) {
        if let any = shape as? EncoreSwiftUI15::AnyShape {
            self.storage = any.storage
        } else {
            self.storage = _EncoreAnyShapeBox { shape.path(in: $0) }
        }
    }

    public func path(in rect: CGRect) -> Path {
        storage._path(rect)
    }
}

private struct _EncoreTintKey: EnvironmentKey {
    static let defaultValue: AnyShapeStyle? = nil
}

extension EnvironmentValues {
    public var tint: AnyShapeStyle? {
        get { self[_EncoreTintKey.self] }
        set { self[_EncoreTintKey.self] = newValue }
    }
}

public struct Grid<Content: View>: View {
    @usableFromInline let content: Content

    public init(alignment: Alignment = .center, horizontalSpacing: CGFloat? = nil, verticalSpacing: CGFloat? = nil, @ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        VStack { content }
    }
}

public struct GridRow<Content: View>: View {
    @usableFromInline let content: Content

    public init(alignment: VerticalAlignment? = nil, @ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        HStack { content }
    }
}

@frozen
public struct _GridUnsizedAxesModifier: ViewModifier {
    public var axes: Axis.Set

    public init(axes: Axis.Set) {
        self.axes = axes
    }

    public func body(content: Content) -> some View {
        content
    }
}

public struct ContentTransition: Equatable, Sendable {
    @usableFromInline let kind: Int
    @usableFromInline init(_ kind: Int) { self.kind = kind }
    public static var identity: EncoreSwiftUI15::ContentTransition { .init(0) }
    public static var opacity: EncoreSwiftUI15::ContentTransition { .init(1) }
    public static var interpolate: EncoreSwiftUI15::ContentTransition { .init(2) }
    public static func numericText(countsDown: Bool = false) -> EncoreSwiftUI15::ContentTransition { .init(countsDown ? 4 : 3) }
}

public struct ButtonMenuStyle: MenuStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        Menu(configuration)
    }
}

public struct UIHostingControllerSizingOptions: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static let intrinsicContentSize = EncoreSwiftUI15::UIHostingControllerSizingOptions(rawValue: 1 << 0)
    public static let preferredContentSize = EncoreSwiftUI15::UIHostingControllerSizingOptions(rawValue: 1 << 1)
}

@frozen
public struct _OverlayPreferenceModifier<Key: PreferenceKey, Value: View>: ViewModifier {
    public var transform: (Key.Value) -> Value
    public var alignment: Alignment

    public init(alignment: Alignment = .center, transform: @escaping (Key.Value) -> Value) {
        self.transform = transform
        self.alignment = alignment
    }

    public func body(content: Content) -> some View {
        content.overlayPreferenceValue(Key.self) { val in
            transform(val)
        }
    }
}

@frozen
public struct _BackgroundPreferenceModifier<Key: PreferenceKey, Value: View>: ViewModifier {
    public var transform: (Key.Value) -> Value
    public var alignment: Alignment

    public init(alignment: Alignment = .center, transform: @escaping (Key.Value) -> Value) {
        self.transform = transform
        self.alignment = alignment
    }

    public func body(content: Content) -> some View {
        content.backgroundPreferenceValue(Key.self) { val in
            transform(val)
        }
    }
}

private struct _EncoreGeomPrefKey<V: Equatable>: PreferenceKey {
    static var defaultValue: V? { nil }
    static func reduce(value: inout V?, nextValue: () -> V?) {
        if let next = nextValue() {
            value = next
        }
    }
}

@frozen
public struct _GeometryActionModifier<Value: Equatable>: ViewModifier {
    public var value: (GeometryProxy) -> Value
    public var action: (Value) -> Void

    public init(value: @escaping (GeometryProxy) -> Value, action: @escaping (Value) -> Void) {
        self.value = value
        self.action = action
    }

    public func body(content: Content) -> some View {
        content
            .background(
                GeometryReader { proxy in
                    Color.clear.preference(key: _EncoreGeomPrefKey<Value>.self, value: value(proxy))
                }
            )
            .onPreferenceChange(_EncoreGeomPrefKey<Value>.self) { newValue in
                if let newValue {
                    action(newValue)
                }
            }
    }
}

public struct GroupedFormStyle: FormStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        EmptyView()
    }
}

public struct NavigationSplitViewVisibility: Equatable, Sendable {
    @usableFromInline let rawValue: Int
    @usableFromInline init(_ rawValue: Int) { self.rawValue = rawValue }
    public static var automatic: EncoreSwiftUI15::NavigationSplitViewVisibility { .init(0) }
    public static var all: EncoreSwiftUI15::NavigationSplitViewVisibility { .init(1) }
    public static var doubleColumn: EncoreSwiftUI15::NavigationSplitViewVisibility { .init(2) }
    public static var detailOnly: EncoreSwiftUI15::NavigationSplitViewVisibility { .init(3) }
    public static func == (lhs: EncoreSwiftUI15::NavigationSplitViewVisibility, rhs: EncoreSwiftUI15::NavigationSplitViewVisibility) -> Bool {
        lhs.rawValue == rhs.rawValue
    }
}

public struct NavigationSplitView<Sidebar: View, Content: View, Detail: View>: View {
    @usableFromInline let sidebar: Sidebar
    @usableFromInline let detail: Detail

    public init(
        columnVisibility: Binding<EncoreSwiftUI15::NavigationSplitViewVisibility>,
        @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder detail: () -> Detail
    ) where Content == EmptyView {
        self.sidebar = sidebar()
        self.detail = detail()
    }

    public var body: some View {
        NavigationView {
            sidebar
            detail
        }
    }
}

// MARK: - iOS 16.0 高频控件与基础值补齐（TextField axis / Image / Environment / Alignment / FormStyle / Gradient.ColorSpace / ProposedViewSize / RectangleCornerRadii）

extension TextField where Label == Text {
    public init(_ titleKey: LocalizedStringKey, text: Binding<String>, axis: Axis) {
        self.init(titleKey, text: text)
    }

    public init<S: StringProtocol>(_ title: S, text: Binding<String>, axis: Axis) {
        self.init(title, text: text)
    }

    public init(_ titleKey: LocalizedStringKey, text: Binding<String>, prompt: Text?, axis: Axis) {
        self.init(titleKey, text: text, prompt: prompt)
    }

    public init<S: StringProtocol>(_ title: S, text: Binding<String>, prompt: Text?, axis: Axis) {
        self.init(title, text: text, prompt: prompt)
    }
}

extension Image {
    public init(_ name: String, variableValue: Double?, bundle: Bundle? = nil) {
        self.init(name, bundle: bundle)
    }

    public init(
        size: CGSize,
        label: Text? = nil,
        opaque: Bool = false,
        colorMode: ColorRenderingMode = .nonLinear,
        renderer: @escaping (inout GraphicsContext) -> Void
    ) {
        let w = Swift.max(1, size.width)
        let h = Swift.max(1, size.height)
        let format = UIGraphicsImageRendererFormat()
        format.opaque = opaque
        let img = UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: format).image { _ in }
        self.init(uiImage: img)
    }
}

private struct _EncoreContentTransitionKey: EnvironmentKey {
    static let defaultValue: EncoreSwiftUI15::ContentTransition = .identity
}

extension EnvironmentValues {
    public var contentTransition: EncoreSwiftUI15::ContentTransition {
        get { self[_EncoreContentTransitionKey.self] }
        set { self[_EncoreContentTransitionKey.self] = newValue }
    }
}

extension HorizontalAlignment {
    public static var listRowSeparatorLeading: HorizontalAlignment { .leading }
    public static var listRowSeparatorTrailing: HorizontalAlignment { .trailing }
}

extension FormStyle where Self == EncoreSwiftUI15::GroupedFormStyle {
    public static var grouped: EncoreSwiftUI15::GroupedFormStyle { EncoreSwiftUI15::GroupedFormStyle() }
}

extension Gradient {
    public struct ColorSpace: Hashable, Sendable {
        @usableFromInline let rawValue: Int
        @usableFromInline init(_ rawValue: Int) { self.rawValue = rawValue }
        public static var device: Gradient.EncoreSwiftUI15::ColorSpace { .init(0) }
        public static var perceptual: Gradient.EncoreSwiftUI15::ColorSpace { .init(1) }
    }
}

@frozen
public struct ProposedViewSize: Equatable, Sendable {
    public var width: CGFloat?
    public var height: CGFloat?

    public init(width: CGFloat?, height: CGFloat?) {
        self.width = width
        self.height = height
    }

    public init(_ size: CGSize) {
        self.width = size.width
        self.height = size.height
    }

    public static let zero = EncoreSwiftUI15::ProposedViewSize(width: 0, height: 0)
    public static let unspecified = EncoreSwiftUI15::ProposedViewSize(width: nil, height: nil)
    public static let infinity = EncoreSwiftUI15::ProposedViewSize(width: .infinity, height: .infinity)
}

@frozen
public struct RectangleCornerRadii: Equatable, Sendable {
    public var topLeading: CGFloat
    public var bottomLeading: CGFloat
    public var bottomTrailing: CGFloat
    public var topTrailing: CGFloat

    public init(
        topLeading: CGFloat = 0,
        bottomLeading: CGFloat = 0,
        bottomTrailing: CGFloat = 0,
        topTrailing: CGFloat = 0
    ) {
        self.topLeading = topLeading
        self.bottomLeading = bottomLeading
        self.bottomTrailing = bottomTrailing
        self.topTrailing = topTrailing
    }

    public init(topLeft: CGFloat = 0, topRight: CGFloat = 0, bottomRight: CGFloat = 0, bottomLeft: CGFloat = 0) {
        self.topLeading = topLeft
        self.topTrailing = topRight
        self.bottomTrailing = bottomRight
        self.bottomLeading = bottomLeft
    }
}
