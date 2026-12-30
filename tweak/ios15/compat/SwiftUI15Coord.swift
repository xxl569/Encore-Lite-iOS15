// iOS 16/17 SwiftUI 坐标空间、手势、UIHostingConfiguration、ImageRenderer、Toolbar、Hinge 与协议默认兼容层
// 编译参数：-module-name EncoreCoord15 -Xfrontend -module-abi-name SwiftUI
import Combine
import SwiftUI
import UIKit

// MARK: - CoordinateSpaceProtocol / SpatialTapGesture / GeometryProxy / DragGesture

public protocol CoordinateSpaceProtocol {
    var coordinateSpace: CoordinateSpace { get }
}

@frozen
public struct LocalCoordinateSpace: EncoreCoord15::CoordinateSpaceProtocol, Equatable, Hashable, Sendable {
    public init() {}
    public var coordinateSpace: CoordinateSpace { .local }
}

@frozen
public struct GlobalCoordinateSpace: EncoreCoord15::CoordinateSpaceProtocol, Equatable, Hashable, Sendable {
    public init() {}
    public var coordinateSpace: CoordinateSpace { .global }
}

public struct NamedCoordinateSpace: EncoreCoord15::CoordinateSpaceProtocol, Equatable, Hashable {
    @usableFromInline var _name: AnyHashable
    @usableFromInline init(_ name: AnyHashable) { self._name = name }
    public var coordinateSpace: CoordinateSpace { .named(_name) }
    public static func == (lhs: EncoreCoord15::NamedCoordinateSpace, rhs: EncoreCoord15::NamedCoordinateSpace) -> Bool {
        lhs._name == rhs._name
    }
    public func hash(into hasher: inout Hasher) {
        hasher.combine(_name)
    }
}

extension EncoreCoord15::CoordinateSpaceProtocol where Self == EncoreCoord15::LocalCoordinateSpace {
    public static var local: EncoreCoord15::LocalCoordinateSpace { EncoreCoord15::LocalCoordinateSpace() }
}

extension EncoreCoord15::CoordinateSpaceProtocol where Self == EncoreCoord15::GlobalCoordinateSpace {
    public static var global: EncoreCoord15::GlobalCoordinateSpace { EncoreCoord15::GlobalCoordinateSpace() }
}

extension EncoreCoord15::CoordinateSpaceProtocol where Self == EncoreCoord15::NamedCoordinateSpace {
    public static func named<T: Hashable>(_ name: T) -> EncoreCoord15::NamedCoordinateSpace {
        EncoreCoord15::NamedCoordinateSpace(AnyHashable(name))
    }
    public static var scrollView: EncoreCoord15::NamedCoordinateSpace {
        EncoreCoord15::NamedCoordinateSpace(AnyHashable("SwiftUI.ScrollView"))
    }
    public static func scrollView(axis: Axis) -> EncoreCoord15::NamedCoordinateSpace {
        EncoreCoord15::NamedCoordinateSpace(AnyHashable(axis == .horizontal ? "SwiftUI.ScrollView.horizontal" : "SwiftUI.ScrollView.vertical"))
    }
}

extension DragGesture {
    public init<S: EncoreCoord15::CoordinateSpaceProtocol>(minimumDistance: CGFloat = 10, coordinateSpace: S) {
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

    public init<S: EncoreCoord15::CoordinateSpaceProtocol>(count: Int = 1, coordinateSpace: S) {
        self.count = count
        self.coordinateSpace = coordinateSpace.coordinateSpace
    }

    public var body: _MapGesture<TapGesture, EncoreCoord15::SpatialTapGesture.Value> {
        TapGesture(count: count).map { _ in EncoreCoord15::SpatialTapGesture.Value(location: .zero) }
    }
}

extension GeometryProxy {
    public func frame<C: EncoreCoord15::CoordinateSpaceProtocol>(in coordinateSpace: C) -> CGRect {
        self.frame(in: coordinateSpace.coordinateSpace)
    }

    public func bounds(of coordinateSpace: EncoreCoord15::NamedCoordinateSpace) -> CGRect? {
        let named = self.frame(in: coordinateSpace.coordinateSpace)
        let here = self.frame(in: CoordinateSpace.local)
        return named == self.frame(in: CoordinateSpace.global) && named != here ? nil : named
    }
}

extension View {
    public func coordinateSpace(_ name: EncoreCoord15::NamedCoordinateSpace) -> some View {
        self.coordinateSpace(name: name._name)
    }

    public func onTapGesture<S: EncoreCoord15::CoordinateSpaceProtocol>(
        count: Int = 1,
        coordinateSpace: S,
        perform action: @escaping (CGPoint) -> Void
    ) -> some View {
        self.onTapGesture(count: count) { action(.zero) }
    }
}

// MARK: - UIHostingConfiguration / UIHostingController.sizingOptions / ImageRenderer

private let _encoreSizingOptionsKey = UnsafeRawPointer(bitPattern: 0x454E4331)!

extension UIHostingController {
    public var sizingOptions: SwiftUI.UIHostingControllerSizingOptions {
        get {
            let raw = (objc_getAssociatedObject(self, _encoreSizingOptionsKey) as? Int) ?? 0
            return SwiftUI.UIHostingControllerSizingOptions(rawValue: raw)
        }
        set {
            objc_setAssociatedObject(self, _encoreSizingOptionsKey, newValue.rawValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
            if let v = self.viewIfLoaded {
                v.invalidateIntrinsicContentSize()
                v.setNeedsLayout()
            }
            if newValue.contains(.preferredContentSize) {
                let fit = self.sizeThatFits(in: UIScreen.main.bounds.size)
                if fit.width.isFinite && fit.height.isFinite && (fit.width > 0 || fit.height > 0) {
                    self.preferredContentSize = fit
                }
            }
        }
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
    private var _lastMeasuredWidth: CGFloat = 0
    private var _lastFittedHeight: CGFloat = 0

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

    private func measureHost(forWidth rawWidth: CGFloat) -> CGSize {
        let w: CGFloat
        if rawWidth.isFinite && rawWidth > 1 && rawWidth < 10_000 {
            w = rawWidth
        } else if bounds.width > 1 && bounds.width < 10_000 {
            w = bounds.width
        } else {
            w = UIScreen.main.bounds.width
        }
        guard let h = host else { return CGSize(width: w, height: 0) }
        var fit = h.sizeThatFits(in: CGSize(width: w, height: 10_000))
        if !fit.height.isFinite || fit.height >= 9_990 {
            let compressed = h.sizeThatFits(in: CGSize(width: w, height: 0))
            if compressed.height.isFinite && compressed.height > 0 && compressed.height < 9_990 {
                fit = compressed
            } else {
                fit.height = (bounds.height.isFinite && bounds.height > 1 && bounds.height < 9_990) ? bounds.height : 44
            }
        }
        let outW = (fit.width.isFinite && fit.width > 0 && fit.width < 9_990) ? min(fit.width, w) : w
        let outH = (fit.height.isFinite && fit.height > 0 && fit.height < 9_990) ? fit.height : 0
        return CGSize(width: outW, height: outH)
    }

    private func notifyCellIfNeeded() {
        invalidateIntrinsicContentSize()
        setNeedsLayout()
        var cur: UIView? = superview
        var depth = 0
        while let v = cur, depth < 6 {
            if let cell = v as? UICollectionViewCell {
                cell.invalidateIntrinsicContentSize()
                break
            }
            cur = v.superview
            depth += 1
        }
    }

    override var intrinsicContentSize: CGSize {
        let fit = measureHost(forWidth: bounds.width)
        return CGSize(width: UIView.noIntrinsicMetric, height: fit.height)
    }

    override func sizeThatFits(_ size: CGSize) -> CGSize {
        let fit = measureHost(forWidth: size.width)
        let w = (size.width.isFinite && size.width > 1 && size.width < 10_000) ? size.width : fit.width
        return CGSize(width: w, height: fit.height)
    }

    override func systemLayoutSizeFitting(
        _ targetSize: CGSize,
        withHorizontalFittingPriority horizontalFittingPriority: UILayoutPriority,
        verticalFittingPriority: UILayoutPriority
    ) -> CGSize {
        let w = (targetSize.width.isFinite && targetSize.width > 1 && targetSize.width < 10_000)
            ? targetSize.width
            : (bounds.width > 1 ? bounds.width : UIScreen.main.bounds.width)
        let fit = measureHost(forWidth: w)
        let outW = (horizontalFittingPriority == .required) ? w : fit.width
        return CGSize(width: outW, height: fit.height)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if bounds.width > 1 {
            let fit = measureHost(forWidth: bounds.width)
            if abs(bounds.width - _lastMeasuredWidth) > 1.0 ||
               (abs(fit.height - bounds.height) > 2.0 && abs(fit.height - _lastFittedHeight) > 1.0) {
                _lastMeasuredWidth = bounds.width
                _lastFittedHeight = fit.height
                notifyCellIfNeeded()
            }
        }
    }

    private func applyView(_ view: AnyView) {
        if let h = host {
            h.rootView = view
            h.view.invalidateIntrinsicContentSize()
            h.view.setNeedsLayout()
            notifyCellIfNeeded()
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
            notifyCellIfNeeded()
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

    public func margins(_ edges: Edge.Set = .all, _ length: CGFloat) -> EncoreCoord15::UIHostingConfiguration<Content, Background> {
        var ins = _insets
        if edges.contains(.top) { ins.top = length }
        if edges.contains(.bottom) { ins.bottom = length }
        if edges.contains(.leading) { ins.leading = length }
        if edges.contains(.trailing) { ins.trailing = length }
        return EncoreCoord15::UIHostingConfiguration(content: content, background: background, insets: ins)
    }

    public func background<S: ShapeStyle>(_ style: S) -> EncoreCoord15::UIHostingConfiguration<Content, EncoreCoord15::_UIHostingConfigurationBackgroundView<S>> {
        EncoreCoord15::UIHostingConfiguration<Content, EncoreCoord15::_UIHostingConfigurationBackgroundView<S>>(
            content: content,
            background: EncoreCoord15::_UIHostingConfigurationBackgroundView(style: style),
            insets: _insets
        )
    }

    @MainActor
    public func makeContentView() -> any UIView & UIContentView {
        _EncoreHostingContentView(configuration: self, view: _encoreMakeAnyView())
    }

    public func updated(for state: any UIConfigurationState) -> EncoreCoord15::UIHostingConfiguration<Content, Background> { self }
}

extension EncoreCoord15::UIHostingConfiguration where Background == EmptyView {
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

// MARK: - ToolbarContentBuilder / ToolbarItemAxisBehavior / DeviceHinge / ReservedRegion / 协议默认见证

private enum _EncoreCondChoice<First, Second> {
    case one(First)
    case other(Second)
    static func first(_ value: First) -> _ConditionalContent<First, Second> {
        let sz = Swift.max(MemoryLayout<_EncoreCondChoice<First, Second>>.size, MemoryLayout<_ConditionalContent<First, Second>>.size)
        let al = Swift.max(MemoryLayout<_EncoreCondChoice<First, Second>>.alignment, MemoryLayout<_ConditionalContent<First, Second>>.alignment)
        let raw = UnsafeMutableRawPointer.allocate(byteCount: Swift.max(1, sz), alignment: Swift.max(1, al))
        defer { raw.deallocate() }
        raw.assumingMemoryBound(to: _EncoreCondChoice<First, Second>.self).initialize(to: .one(value))
        return raw.assumingMemoryBound(to: _ConditionalContent<First, Second>.self).move()
    }
    static func second(_ value: Second) -> _ConditionalContent<First, Second> {
        let sz = Swift.max(MemoryLayout<_EncoreCondChoice<First, Second>>.size, MemoryLayout<_ConditionalContent<First, Second>>.size)
        let al = Swift.max(MemoryLayout<_EncoreCondChoice<First, Second>>.alignment, MemoryLayout<_ConditionalContent<First, Second>>.alignment)
        let raw = UnsafeMutableRawPointer.allocate(byteCount: Swift.max(1, sz), alignment: Swift.max(1, al))
        defer { raw.deallocate() }
        raw.assumingMemoryBound(to: _EncoreCondChoice<First, Second>.self).initialize(to: .other(value))
        return raw.assumingMemoryBound(to: _ConditionalContent<First, Second>.self).move()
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
    public static var verticalPreferred: EncoreCoord15::ToolbarItemAxisBehavior { .init(0) }
}

extension ToolbarContent {
    public func axisBehavior(_ behavior: EncoreCoord15::ToolbarItemAxisBehavior) -> some ToolbarContent { self }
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
        public static let flat = EncoreCoord15::DeviceHinge.Status(0)
    }
    public var status: EncoreCoord15::DeviceHinge.Status { .flat }
    public init() {}
}

public struct DeviceHingeContext: Equatable, Sendable {
    public var hinge: EncoreCoord15::DeviceHinge? { nil }
    public init() {}
}

public struct ReservedRegion: Equatable, Sendable {
    public struct Kind: Hashable, Sendable {
        @usableFromInline let rawValue: Int
        @usableFromInline init(_ rawValue: Int) { self.rawValue = rawValue }
        public static var division: EncoreCoord15::ReservedRegion.Kind { .init(0) }
    }
    @frozen
    public struct QueryOptions: OptionSet, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
    }
    public var frame: CGRect = .zero
    public var isActive: Bool = false
    public init() {}
}

extension GeometryProxy {
    @_silgen_name("$s7SwiftUI13GeometryProxyV15reservedRegions4kind7options23layoutDirectionBehaviorSayAA14ReservedRegionVGAI4KindV_AI12QueryOptionsVAA06LayoutjK0OtF")
    public func reservedRegions(
        kind: EncoreCoord15::ReservedRegion.Kind,
        options: EncoreCoord15::ReservedRegion.QueryOptions = [],
        layoutDirectionBehavior: SwiftUI.LayoutDirectionBehavior = .mirrors
    ) -> [EncoreCoord15::ReservedRegion] {
        []
    }
}

extension View {
    public func onHingeChange(
        isEnabled: Bool = true,
        _ action: @escaping (EncoreCoord15::DeviceHingeContext, EncoreCoord15::DeviceHingeContext) -> Void
    ) -> some View {
        self
    }
}

public struct AccessibilityZoomGestureAction: Sendable {
    public enum Direction: Equatable, Sendable {
        case zoomIn
        case zoomOut
    }
    public var direction: EncoreCoord15::AccessibilityZoomGestureAction.Direction
    public init(direction: EncoreCoord15::AccessibilityZoomGestureAction.Direction = .zoomIn) {
        self.direction = direction
    }
}

extension ModifiedContent where Modifier == AccessibilityAttachmentModifier {
    public func accessibilityZoomAction(_ handler: @escaping (EncoreCoord15::AccessibilityZoomGestureAction) -> Void) -> ModifiedContent<Content, Modifier> {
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
    public subscript<K: EncoreCoord15::UITraitBridgedEnvironmentKey>(_ key: K.Type) -> K.Value {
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
    public func sizeThatFits(_ proposal: SwiftUI.ProposedViewSize, uiView: UIViewType, context: Context) -> CGSize? { nil }
}

extension UIViewControllerRepresentable {
    public func sizeThatFits(_ proposal: SwiftUI.ProposedViewSize, uiViewController: UIViewControllerType, context: Context) -> CGSize? { nil }
}

extension Shape {
    public func sizeThatFits(_ proposal: SwiftUI.ProposedViewSize) -> CGSize {
        CGSize(width: proposal.width ?? 10, height: proposal.height ?? 10)
    }
}
