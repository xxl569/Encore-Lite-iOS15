// iOS 16+ SwiftUI 常用基础值与修饰符兼容层（Color.resolve / Font.system / Scroll / Toolbar / PresentationDetent / lineLimit）
// 编译参数：-module-name EncoreSwiftUI15 -Xfrontend -module-abi-name SwiftUI
import Combine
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

private struct _EncoreFirstFitRoot: _VariadicView_UnaryViewRoot {
    func body(children: _VariadicView.Children) -> some View {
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
        _VariadicView.Tree(_EncoreFirstFitRoot()) { content }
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

public struct AnyShape: Shape {
    private let _path: (CGRect) -> Path

    public init<S: Shape>(_ shape: S) {
        self._path = { shape.path(in: $0) }
    }

    public func path(in rect: CGRect) -> Path {
        _path(rect)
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

public struct _GeometryActionModifier<Value: Equatable>: ViewModifier {
    public var value: (GeometryProxy) -> Value
    public var action: (Value) -> Void

    public init(value: @escaping (GeometryProxy) -> Value, action: @escaping (Value) -> Void) {
        self.value = value
        self.action = action
    }

    public func body(content: Content) -> some View {
        content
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

// MARK: - iOS 16/17 CoordinateSpaceProtocol / SpatialTapGesture / GeometryProxy / DragGesture

public protocol CoordinateSpaceProtocol {
    var coordinateSpace: CoordinateSpace { get }
}

public struct LocalCoordinateSpace: EncoreSwiftUI15::CoordinateSpaceProtocol, Equatable, Hashable, Sendable {
    public init() {}
    public var coordinateSpace: CoordinateSpace { .local }
}

public struct GlobalCoordinateSpace: EncoreSwiftUI15::CoordinateSpaceProtocol, Equatable, Hashable, Sendable {
    public init() {}
    public var coordinateSpace: CoordinateSpace { .global }
}

public struct NamedCoordinateSpace: EncoreSwiftUI15::CoordinateSpaceProtocol, Equatable, Hashable {
    @usableFromInline var _name: AnyHashable
    @usableFromInline init(_ name: AnyHashable) { self._name = name }
    public var coordinateSpace: CoordinateSpace { .named(_name) }
    public static func == (lhs: EncoreSwiftUI15::NamedCoordinateSpace, rhs: EncoreSwiftUI15::NamedCoordinateSpace) -> Bool {
        lhs._name == rhs._name
    }
    public func hash(into hasher: inout Hasher) {
        hasher.combine(_name)
    }
}

extension EncoreSwiftUI15::CoordinateSpaceProtocol where Self == EncoreSwiftUI15::LocalCoordinateSpace {
    public static var local: EncoreSwiftUI15::LocalCoordinateSpace { EncoreSwiftUI15::LocalCoordinateSpace() }
}

extension EncoreSwiftUI15::CoordinateSpaceProtocol where Self == EncoreSwiftUI15::GlobalCoordinateSpace {
    public static var global: EncoreSwiftUI15::GlobalCoordinateSpace { EncoreSwiftUI15::GlobalCoordinateSpace() }
}

extension EncoreSwiftUI15::CoordinateSpaceProtocol where Self == EncoreSwiftUI15::NamedCoordinateSpace {
    public static func named<T: Hashable>(_ name: T) -> EncoreSwiftUI15::NamedCoordinateSpace {
        EncoreSwiftUI15::NamedCoordinateSpace(AnyHashable(name))
    }
    public static var scrollView: EncoreSwiftUI15::NamedCoordinateSpace {
        EncoreSwiftUI15::NamedCoordinateSpace(AnyHashable("SwiftUI.ScrollView"))
    }
    public static func scrollView(axis: Axis) -> EncoreSwiftUI15::NamedCoordinateSpace {
        EncoreSwiftUI15::NamedCoordinateSpace(AnyHashable(axis == .horizontal ? "SwiftUI.ScrollView.horizontal" : "SwiftUI.ScrollView.vertical"))
    }
}

extension DragGesture {
    public init<S: EncoreSwiftUI15::CoordinateSpaceProtocol>(minimumDistance: CGFloat = 10, coordinateSpace: S) {
        self.init(minimumDistance: minimumDistance, coordinateSpace: coordinateSpace.coordinateSpace)
    }
}

public struct SpatialTapGesture: Gesture {
    public struct Value: Equatable {
        public var location: CGPoint
        public init(location: CGPoint = .zero) { self.location = location }
    }

    public var count: Int
    public var coordinateSpace: CoordinateSpace

    public init(count: Int = 1, coordinateSpace: CoordinateSpace = .local) {
        self.count = count
        self.coordinateSpace = coordinateSpace
    }

    public init<S: EncoreSwiftUI15::CoordinateSpaceProtocol>(count: Int = 1, coordinateSpace: S) {
        self.count = count
        self.coordinateSpace = coordinateSpace.coordinateSpace
    }

    public var body: _MapGesture<TapGesture, EncoreSwiftUI15::SpatialTapGesture.Value> {
        TapGesture(count: count).map { _ in EncoreSwiftUI15::SpatialTapGesture.Value(location: .zero) }
    }
}

extension GeometryProxy {
    public func frame<C: EncoreSwiftUI15::CoordinateSpaceProtocol>(in coordinateSpace: C) -> CGRect {
        self.frame(in: coordinateSpace.coordinateSpace)
    }

    public func bounds(of coordinateSpace: EncoreSwiftUI15::NamedCoordinateSpace) -> CGRect? {
        let named = self.frame(in: coordinateSpace.coordinateSpace)
        let here = self.frame(in: CoordinateSpace.local)
        return named == self.frame(in: CoordinateSpace.global) && named != here ? nil : named
    }
}

extension View {
    public func coordinateSpace(_ name: EncoreSwiftUI15::NamedCoordinateSpace) -> some View {
        self.coordinateSpace(name: name._name)
    }

    public func onTapGesture<S: EncoreSwiftUI15::CoordinateSpaceProtocol>(
        count: Int = 1,
        coordinateSpace: S,
        perform action: @escaping (CGPoint) -> Void
    ) -> some View {
        self.onTapGesture(count: count) { action(.zero) }
    }

    public func animation<V: View>(
        _ animation: Animation?,
        @ViewBuilder body: (SwiftUI.PlaceholderContentView<Self>) -> V
    ) -> some View {
        self
    }

    public func keyframeAnimator<Value>(
        initialValue: Value,
        trigger: some Equatable,
        @ViewBuilder content: @escaping @Sendable (SwiftUI.PlaceholderContentView<Self>, Value) -> some View,
        keyframes: @escaping (Value) -> some SwiftUI.Keyframes<Value>
    ) -> some View {
        self
    }

    public func keyframeAnimator<Value>(
        initialValue: Value,
        repeating: Bool = true,
        @ViewBuilder content: @escaping @Sendable (SwiftUI.PlaceholderContentView<Self>, Value) -> some View,
        keyframes: @escaping (Value) -> some SwiftUI.Keyframes<Value>
    ) -> some View {
        self
    }
}

// MARK: - iOS 16 Layout 协议全家桶（Layout / _LayoutRoot / AnyLayout / HStackLayout / VStackLayout / GridLayout / LayoutSubviews / LayoutValueKey）

public protocol LayoutValueKey {
    associatedtype Value
    static var defaultValue: Self.Value { get }
}

public struct LayoutProperties: Sendable {
    public var stackOrientation: Axis?
    public init() { self.stackOrientation = nil }
}

public struct ViewSpacing: Sendable {
    public static let zero = EncoreSwiftUI15::ViewSpacing()
    public init() {}
    public mutating func formUnion(_ other: EncoreSwiftUI15::ViewSpacing, edges: Edge.Set = .all) {}
    public func distance(to next: EncoreSwiftUI15::ViewSpacing, along axis: Axis) -> CGFloat { 0 }
}

public struct LayoutSubview: Equatable {
    private var _dims: ViewDimensions?
    public var priority: Double { 0 }

    public func sizeThatFits(_ proposal: EncoreSwiftUI15::ProposedViewSize) -> CGSize {
        CGSize(width: proposal.width ?? 0, height: proposal.height ?? 0)
    }

    public func dimensions(in proposal: EncoreSwiftUI15::ProposedViewSize) -> ViewDimensions {
        if let d = _dims { return d }
        fatalError("LayoutSubview.dimensions unavailable on iOS 15")
    }

    public func place(at position: CGPoint, anchor: UnitPoint = .topLeading, proposal: EncoreSwiftUI15::ProposedViewSize) {}

    public subscript<K: EncoreSwiftUI15::LayoutValueKey>(key: K.Type) -> K.Value {
        K.defaultValue
    }

    public static func == (lhs: EncoreSwiftUI15::LayoutSubview, rhs: EncoreSwiftUI15::LayoutSubview) -> Bool { true }
}

public struct LayoutSubviews: RandomAccessCollection, Equatable {
    public var layoutDirection: LayoutDirection = .leftToRight
    private var items: [EncoreSwiftUI15::LayoutSubview] = []
    public var startIndex: Int { 0 }
    public var endIndex: Int { items.count }
    public subscript(index: Int) -> EncoreSwiftUI15::LayoutSubview { items[index] }
    public static func == (lhs: EncoreSwiftUI15::LayoutSubviews, rhs: EncoreSwiftUI15::LayoutSubviews) -> Bool {
        lhs.items == rhs.items
    }
}

public protocol Layout: Animatable {
    associatedtype Cache = Void
    static var layoutProperties: EncoreSwiftUI15::LayoutProperties { get }
    func makeCache(subviews: EncoreSwiftUI15::LayoutSubviews) -> Cache
    func updateCache(_ cache: inout Cache, subviews: EncoreSwiftUI15::LayoutSubviews)
    func spacing(subviews: EncoreSwiftUI15::LayoutSubviews, cache: inout Cache) -> EncoreSwiftUI15::ViewSpacing
    func sizeThatFits(proposal: EncoreSwiftUI15::ProposedViewSize, subviews: EncoreSwiftUI15::LayoutSubviews, cache: inout Cache) -> CGSize
    func placeSubviews(in bounds: CGRect, proposal: EncoreSwiftUI15::ProposedViewSize, subviews: EncoreSwiftUI15::LayoutSubviews, cache: inout Cache)
    func explicitAlignment(of guide: HorizontalAlignment, in bounds: CGRect, proposal: EncoreSwiftUI15::ProposedViewSize, subviews: EncoreSwiftUI15::LayoutSubviews, cache: inout Cache) -> CGFloat?
    func explicitAlignment(of guide: VerticalAlignment, in bounds: CGRect, proposal: EncoreSwiftUI15::ProposedViewSize, subviews: EncoreSwiftUI15::LayoutSubviews, cache: inout Cache) -> CGFloat?
    static func _makeLayoutView(root: _GraphValue<Self>, inputs: _ViewInputs, body: (_Graph, _ViewInputs) -> _ViewListOutputs) -> _ViewOutputs
}

extension EncoreSwiftUI15::Layout {
    var _encoreEmptyLayoutView: EmptyView { EmptyView() }
    public static var layoutProperties: EncoreSwiftUI15::LayoutProperties { EncoreSwiftUI15::LayoutProperties() }
    public func updateCache(_ cache: inout Cache, subviews: EncoreSwiftUI15::LayoutSubviews) {}
    public func spacing(subviews: EncoreSwiftUI15::LayoutSubviews, cache: inout Cache) -> EncoreSwiftUI15::ViewSpacing { .zero }
    public func explicitAlignment(of guide: HorizontalAlignment, in bounds: CGRect, proposal: EncoreSwiftUI15::ProposedViewSize, subviews: EncoreSwiftUI15::LayoutSubviews, cache: inout Cache) -> CGFloat? { nil }
    public func explicitAlignment(of guide: VerticalAlignment, in bounds: CGRect, proposal: EncoreSwiftUI15::ProposedViewSize, subviews: EncoreSwiftUI15::LayoutSubviews, cache: inout Cache) -> CGFloat? { nil }
    public static func _makeLayoutView(root: _GraphValue<Self>, inputs: _ViewInputs, body: (_Graph, _ViewInputs) -> _ViewListOutputs) -> _ViewOutputs {
        EmptyView._makeView(view: root[\._encoreEmptyLayoutView], inputs: inputs)
    }
}

extension EncoreSwiftUI15::Layout where Cache == Void {
    public func makeCache(subviews: EncoreSwiftUI15::LayoutSubviews) {}
}

public struct HStackLayout: EncoreSwiftUI15::Layout {
    public var alignment: VerticalAlignment
    public var spacing: CGFloat?

    public init(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil) {
        self.alignment = alignment
        self.spacing = spacing
    }

    public static var layoutProperties: EncoreSwiftUI15::LayoutProperties {
        var p = EncoreSwiftUI15::LayoutProperties()
        p.stackOrientation = .horizontal
        return p
    }

    public func sizeThatFits(proposal: EncoreSwiftUI15::ProposedViewSize, subviews: EncoreSwiftUI15::LayoutSubviews, cache: inout Void) -> CGSize {
        CGSize(width: proposal.width ?? 0, height: proposal.height ?? 0)
    }

    public func placeSubviews(in bounds: CGRect, proposal: EncoreSwiftUI15::ProposedViewSize, subviews: EncoreSwiftUI15::LayoutSubviews, cache: inout Void) {}
}

public struct VStackLayout: EncoreSwiftUI15::Layout {
    public var alignment: HorizontalAlignment
    public var spacing: CGFloat?

    public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil) {
        self.alignment = alignment
        self.spacing = spacing
    }

    public static var layoutProperties: EncoreSwiftUI15::LayoutProperties {
        var p = EncoreSwiftUI15::LayoutProperties()
        p.stackOrientation = .vertical
        return p
    }

    public func sizeThatFits(proposal: EncoreSwiftUI15::ProposedViewSize, subviews: EncoreSwiftUI15::LayoutSubviews, cache: inout Void) -> CGSize {
        CGSize(width: proposal.width ?? 0, height: proposal.height ?? 0)
    }

    public func placeSubviews(in bounds: CGRect, proposal: EncoreSwiftUI15::ProposedViewSize, subviews: EncoreSwiftUI15::LayoutSubviews, cache: inout Void) {}
}

public struct GridLayout: EncoreSwiftUI15::Layout {
    public var alignment: Alignment
    public var horizontalSpacing: CGFloat?
    public var verticalSpacing: CGFloat?

    public init(alignment: Alignment = .center, horizontalSpacing: CGFloat? = nil, verticalSpacing: CGFloat? = nil) {
        self.alignment = alignment
        self.horizontalSpacing = horizontalSpacing
        self.verticalSpacing = verticalSpacing
    }

    public func sizeThatFits(proposal: EncoreSwiftUI15::ProposedViewSize, subviews: EncoreSwiftUI15::LayoutSubviews, cache: inout Void) -> CGSize {
        CGSize(width: proposal.width ?? 0, height: proposal.height ?? 0)
    }

    public func placeSubviews(in bounds: CGRect, proposal: EncoreSwiftUI15::ProposedViewSize, subviews: EncoreSwiftUI15::LayoutSubviews, cache: inout Void) {}
}

public struct AnyLayout: EncoreSwiftUI15::Layout {
    @usableFromInline let _renderFn: (_VariadicView.Children) -> AnyView

    public init<L: EncoreSwiftUI15::Layout>(_ layout: L) {
        if let h = layout as? EncoreSwiftUI15::HStackLayout {
            self._renderFn = { children in AnyView(HStack(alignment: h.alignment, spacing: h.spacing) { ForEach(children) { $0 } }) }
        } else if let v = layout as? EncoreSwiftUI15::VStackLayout {
            self._renderFn = { children in AnyView(VStack(alignment: v.alignment, spacing: v.spacing) { ForEach(children) { $0 } }) }
        } else if let any = layout as? EncoreSwiftUI15::AnyLayout {
            self._renderFn = any._renderFn
        } else if L.layoutProperties.stackOrientation == .horizontal {
            self._renderFn = { children in AnyView(HStack { ForEach(children) { $0 } }) }
        } else {
            self._renderFn = { children in AnyView(VStack { ForEach(children) { $0 } }) }
        }
    }

    public func sizeThatFits(proposal: EncoreSwiftUI15::ProposedViewSize, subviews: EncoreSwiftUI15::LayoutSubviews, cache: inout Void) -> CGSize {
        CGSize(width: proposal.width ?? 0, height: proposal.height ?? 0)
    }

    public func placeSubviews(in bounds: CGRect, proposal: EncoreSwiftUI15::ProposedViewSize, subviews: EncoreSwiftUI15::LayoutSubviews, cache: inout Void) {}
}

@frozen
public struct _LayoutRoot<L: EncoreSwiftUI15::Layout>: _VariadicView_UnaryViewRoot {
    public var layout: L

    public init(_ layout: L) {
        self.layout = layout
    }

    @ViewBuilder
    public func body(children: _VariadicView.Children) -> some View {
        if let h = layout as? EncoreSwiftUI15::HStackLayout {
            HStack(alignment: h.alignment, spacing: h.spacing) { ForEach(children) { $0 } }
        } else if let v = layout as? EncoreSwiftUI15::VStackLayout {
            VStack(alignment: v.alignment, spacing: v.spacing) { ForEach(children) { $0 } }
        } else if let any = layout as? EncoreSwiftUI15::AnyLayout {
            any._renderFn(children)
        } else if L.layoutProperties.stackOrientation == .horizontal {
            HStack { ForEach(children) { $0 } }
        } else {
            VStack { ForEach(children) { $0 } }
        }
    }
}

extension View {
    public func layoutValue<K: EncoreSwiftUI15::LayoutValueKey>(key: K.Type, value: K.Value) -> some View {
        self
    }
}

// MARK: - iOS 16 UIHostingConfiguration / UIHostingController.sizingOptions / ImageRenderer

extension UIHostingController {
    public var sizingOptions: EncoreSwiftUI15::UIHostingControllerSizingOptions {
        get { [] }
        set {}
    }
}

public struct _UIHostingConfigurationBackgroundView<S: ShapeStyle>: View {
    public var style: S
    public init(style: S) { self.style = style }
    public var body: some View { EmptyView() }
}

private protocol _EncoreHostingConfigProvider {
    func _encoreMakeAnyView() -> AnyView
}

private final class _EncoreHostingContentView: UIView, UIContentView {
    private var host: UIHostingController<AnyView>?
    private var _config: any UIContentConfiguration

    var configuration: any UIContentConfiguration {
        get { _config }
        set {
            _config = newValue
            if let p = newValue as? _EncoreHostingConfigProvider {
                applyView(p._encoreMakeAnyView())
            }
        }
    }

    init(configuration: any UIContentConfiguration, view: AnyView) {
        self._config = configuration
        super.init(frame: .zero)
        applyView(view)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    private func applyView(_ view: AnyView) {
        if let h = host {
            h.rootView = view
            h.view.invalidateIntrinsicContentSize()
        } else {
            let h = UIHostingController(rootView: view)
            h.view.backgroundColor = .clear
            h.view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(h.view)
            NSLayoutConstraint.activate([
                h.view.leadingAnchor.constraint(equalTo: leadingAnchor),
                h.view.trailingAnchor.constraint(equalTo: trailingAnchor),
                h.view.topAnchor.constraint(equalTo: topAnchor),
                h.view.bottomAnchor.constraint(equalTo: bottomAnchor),
            ])
            self.host = h
        }
    }
}

public struct UIHostingConfiguration<Content: View, Background: View>: UIContentConfiguration, _EncoreHostingConfigProvider {
    public var content: Content
    public var background: Background
    @usableFromInline var _insets: EdgeInsets

    @usableFromInline init(content: Content, background: Background, insets: EdgeInsets = EdgeInsets()) {
        self.content = content
        self.background = background
        self._insets = insets
    }

    func _encoreMakeAnyView() -> AnyView {
        AnyView(content.padding(_insets))
    }

    public func margins(_ edges: Edge.Set = .all, _ length: CGFloat) -> EncoreSwiftUI15::UIHostingConfiguration<Content, Background> {
        var ins = _insets
        if edges.contains(.top) { ins.top = length }
        if edges.contains(.bottom) { ins.bottom = length }
        if edges.contains(.leading) { ins.leading = length }
        if edges.contains(.trailing) { ins.trailing = length }
        return EncoreSwiftUI15::UIHostingConfiguration(content: content, background: background, insets: ins)
    }

    public func background<S: ShapeStyle>(_ style: S) -> EncoreSwiftUI15::UIHostingConfiguration<Content, EncoreSwiftUI15::_UIHostingConfigurationBackgroundView<S>> {
        EncoreSwiftUI15::UIHostingConfiguration<Content, EncoreSwiftUI15::_UIHostingConfigurationBackgroundView<S>>(
            content: content,
            background: EncoreSwiftUI15::_UIHostingConfigurationBackgroundView(style: style),
            insets: _insets
        )
    }

    @MainActor
    public func makeContentView() -> any UIView & UIContentView {
        _EncoreHostingContentView(configuration: self, view: _encoreMakeAnyView())
    }

    public func updated(for state: any UIConfigurationState) -> EncoreSwiftUI15::UIHostingConfiguration<Content, Background> { self }
}

extension EncoreSwiftUI15::UIHostingConfiguration where Background == EmptyView {
    public init(@ViewBuilder content: () -> Content) {
        self.init(content: content(), background: EmptyView())
    }
}

public final class ImageRenderer<Content: View>: ObservableObject {
    public var content: Content
    public var scale: CGFloat = 2.0
    public var isOpaque: Bool = false

    public init(content: Content) {
        self.content = content
    }

    @MainActor
    public var uiImage: UIImage? {
        let host = UIHostingController(rootView: content)
        let size = host.sizeThatFits(in: CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude))
        let w = Swift.max(1, size.width.isFinite ? size.width : 1)
        let h = Swift.max(1, size.height.isFinite ? size.height : 1)
        host.view.bounds = CGRect(x: 0, y: 0, width: w, height: h)
        host.view.backgroundColor = isOpaque ? .white : .clear
        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = scale
        fmt.opaque = isOpaque
        return UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: fmt).image { _ in
            host.view.drawHierarchy(in: host.view.bounds, afterScreenUpdates: true)
        }
    }
}

// MARK: - iOS 16/18 ToolbarContentBuilder / ToolbarItemAxisBehavior / DeviceHinge / ReservedRegion / 协议默认见证

private enum _EncoreCondChoice<First, Second> {
    case one(First)
    case other(Second)
    static func first(_ value: First) -> _ConditionalContent<First, Second> {
        unsafeBitCast(_EncoreCondChoice.one(value), to: _ConditionalContent<First, Second>.self)
    }
    static func second(_ value: Second) -> _ConditionalContent<First, Second> {
        unsafeBitCast(_EncoreCondChoice.other(value), to: _ConditionalContent<First, Second>.self)
    }
}

extension ToolbarContentBuilder {
    public static func buildIf<Content: ToolbarContent>(_ content: Content?) -> Content? { content }
    public static func buildEither<TrueContent: ToolbarContent, FalseContent: ToolbarContent>(first: TrueContent) -> _ConditionalContent<TrueContent, FalseContent> {
        _EncoreCondChoice.first(first)
    }
    public static func buildEither<TrueContent: ToolbarContent, FalseContent: ToolbarContent>(second: FalseContent) -> _ConditionalContent<TrueContent, FalseContent> {
        _EncoreCondChoice.second(second)
    }
}

public struct ToolbarItemAxisBehavior: Hashable, Sendable {
    @usableFromInline let rawValue: Int
    @usableFromInline init(_ rawValue: Int) { self.rawValue = rawValue }
    public static var verticalPreferred: EncoreSwiftUI15::ToolbarItemAxisBehavior { .init(0) }
}

extension ToolbarContent {
    public func axisBehavior(_ behavior: EncoreSwiftUI15::ToolbarItemAxisBehavior) -> some ToolbarContent { self }
}

extension EnvironmentValues {
    public var toolbarVerticalEdge: HorizontalEdge? {
        get { nil }
        set {}
    }
}

public struct DeviceHinge: Equatable, Sendable {
    public struct Status: Equatable, Sendable {
        @usableFromInline let rawValue: Int
        @usableFromInline init(_ rawValue: Int) { self.rawValue = rawValue }
        public static let flat = EncoreSwiftUI15::DeviceHinge.Status(0)
    }
    public var status: EncoreSwiftUI15::DeviceHinge.Status { .flat }
    public init() {}
}

public struct DeviceHingeContext: Equatable, Sendable {
    public var hinge: EncoreSwiftUI15::DeviceHinge? { nil }
    public init() {}
}

public struct ReservedRegion: Equatable, Sendable {
    public struct Kind: Hashable, Sendable {
        @usableFromInline let rawValue: Int
        @usableFromInline init(_ rawValue: Int) { self.rawValue = rawValue }
        public static var division: EncoreSwiftUI15::ReservedRegion.Kind { .init(0) }
    }
    public struct QueryOptions: OptionSet, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
    }
    public var frame: CGRect = .zero
    public var isActive: Bool = false
    public init() {}
}

extension GeometryProxy {
    public func reservedRegions(
        kind: EncoreSwiftUI15::ReservedRegion.Kind,
        options: EncoreSwiftUI15::ReservedRegion.QueryOptions = [],
        layoutDirectionBehavior: SwiftUI.LayoutDirectionBehavior = .mirrors
    ) -> [EncoreSwiftUI15::ReservedRegion] {
        []
    }
}

extension View {
    public func onHingeChange(
        isEnabled: Bool = true,
        _ action: @escaping (EncoreSwiftUI15::DeviceHingeContext, EncoreSwiftUI15::DeviceHingeContext) -> Void
    ) -> some View {
        self
    }
}

public struct AccessibilityZoomGestureAction: Sendable {
    public enum Direction: Equatable, Sendable {
        case zoomIn
        case zoomOut
    }
    public var direction: EncoreSwiftUI15::AccessibilityZoomGestureAction.Direction
    public init(direction: EncoreSwiftUI15::AccessibilityZoomGestureAction.Direction = .zoomIn) {
        self.direction = direction
    }
}

extension ModifiedContent where Modifier == AccessibilityAttachmentModifier {
    public func accessibilityZoomAction(_ handler: @escaping (EncoreSwiftUI15::AccessibilityZoomGestureAction) -> Void) -> ModifiedContent<Content, Modifier> {
        self
    }
}

public protocol UITraitBridgedEnvironmentKey: EnvironmentKey {
    static func read(from traitCollection: UITraitCollection) -> Self.Value
    static func write(to mutableTraits: inout any UIMutableTraits, value: Self.Value)
}

private func _encoreReadEnv<K: EnvironmentKey>(_ env: EnvironmentValues, _ key: K.Type) -> K.Value {
    env[key]
}

private func _encoreWriteEnv<K: EnvironmentKey>(_ env: inout EnvironmentValues, _ key: K.Type, _ value: K.Value) {
    env[key] = value
}

extension EnvironmentValues {
    public subscript<K: EncoreSwiftUI15::UITraitBridgedEnvironmentKey>(_ key: K.Type) -> K.Value {
        get { _encoreReadEnv(self, K.self) }
        set { _encoreWriteEnv(&self, K.self, newValue) }
    }
}

extension PreferenceKey {
    public static func _preferenceValuesEqual(_ lhs: Value, _ rhs: Value) -> Bool { false }
}

extension PreferenceKey where Value: Equatable {
    public static func _preferenceValuesEqual(_ lhs: Value, _ rhs: Value) -> Bool { lhs == rhs }
}

extension EnvironmentKey {
    public static func _valuesEqual(_ lhs: Value, _ rhs: Value) -> Bool { false }
}

extension EnvironmentKey where Value: Equatable {
    public static func _valuesEqual(_ lhs: Value, _ rhs: Value) -> Bool { lhs == rhs }
}

extension DynamicProperty {
    public static var _propertyStorageSize: Int? { nil }
}

extension UIViewRepresentable {
    public func sizeThatFits(_ proposal: EncoreSwiftUI15::ProposedViewSize, uiView: UIViewType, context: Context) -> CGSize? { nil }
}

extension UIViewControllerRepresentable {
    public func sizeThatFits(_ proposal: EncoreSwiftUI15::ProposedViewSize, uiViewController: UIViewControllerType, context: Context) -> CGSize? { nil }
}

extension Shape {
    public func sizeThatFits(_ proposal: EncoreSwiftUI15::ProposedViewSize) -> CGSize {
        CGSize(width: proposal.width ?? 10, height: proposal.height ?? 10)
    }
}
