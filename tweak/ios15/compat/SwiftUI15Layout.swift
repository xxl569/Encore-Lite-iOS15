// iOS 16 SwiftUI Layout 协议与容器全家桶（Layout / _LayoutRoot / AnyLayout / HStackLayout / VStackLayout / GridLayout / LayoutSubviews / LayoutValueKey）
// 编译参数：-module-name EncoreLayout15 -Xfrontend -module-abi-name SwiftUI
import SwiftUI

public protocol LayoutValueKey {
    associatedtype Value
    static var defaultValue: Self.Value { get }
}

public struct LayoutProperties: Sendable {
    public var stackOrientation: Axis?
    public init() { self.stackOrientation = nil }
}

public struct ViewSpacing: Sendable {
    public static let zero = EncoreLayout15::ViewSpacing()
    public init() {}
    public mutating func formUnion(_ other: EncoreLayout15::ViewSpacing, edges: Edge.Set = .all) {}
    public func distance(to next: EncoreLayout15::ViewSpacing, along axis: Axis) -> CGFloat { 0 }
}

internal final class _EncoreLayoutPlacementBox {
    var origins: [Int: CGPoint] = [:]
    var sizes: [Int: CGSize] = [:]
}

internal final class _EncoreDimsBox: @unchecked Sendable {
    var byIndex: [Int: ViewDimensions] = [:]
    var lastAny: ViewDimensions?
}

public struct LayoutSubview: Equatable {
    internal var _index: Int = 0
    internal var _measuredSize: CGSize = .zero
    internal weak var _box: _EncoreLayoutPlacementBox?
    internal var _dims: ViewDimensions?
    public var priority: Double { 0 }

    internal init(index: Int = 0, measuredSize: CGSize = .zero, box: _EncoreLayoutPlacementBox? = nil, dims: ViewDimensions? = nil) {
        self._index = index
        self._measuredSize = measuredSize
        self._box = box
        self._dims = dims
    }

    public func sizeThatFits(_ proposal: SwiftUI.ProposedViewSize) -> CGSize {
        let w: CGFloat
        if let pw = proposal.width {
            if pw.isFinite {
                w = _measuredSize.width > 0 ? Swift.min(_measuredSize.width, pw) : pw
            } else {
                w = _measuredSize.width
            }
        } else {
            w = _measuredSize.width
        }
        let h: CGFloat
        if let ph = proposal.height {
            if ph.isFinite {
                h = _measuredSize.height > 0 ? Swift.min(_measuredSize.height, ph) : ph
            } else {
                h = _measuredSize.height
            }
        } else {
            h = _measuredSize.height
        }
        return CGSize(width: Swift.max(0, w), height: Swift.max(0, h))
    }

    public func dimensions(in proposal: SwiftUI.ProposedViewSize) -> ViewDimensions {
        if let d = _dims { return d }
        fatalError("LayoutSubview.dimensions unavailable on iOS 15")
    }

    public func place(at position: CGPoint, anchor: UnitPoint = .topLeading, proposal: SwiftUI.ProposedViewSize) {
        let sz = sizeThatFits(proposal)
        let ox = position.x - anchor.x * sz.width
        let oy = position.y - anchor.y * sz.height
        if ox.isFinite && oy.isFinite {
            _box?.origins[_index] = CGPoint(x: ox, y: oy)
            _box?.sizes[_index] = sz
        }
    }

    public subscript<K: EncoreLayout15::LayoutValueKey>(key: K.Type) -> K.Value {
        K.defaultValue
    }

    public static func == (lhs: EncoreLayout15::LayoutSubview, rhs: EncoreLayout15::LayoutSubview) -> Bool {
        lhs._index == rhs._index && lhs._measuredSize == rhs._measuredSize
    }
}

public struct LayoutSubviews: RandomAccessCollection, Equatable {
    public typealias Element = EncoreLayout15::LayoutSubview
    public typealias Index = Int
    public typealias SubSequence = EncoreLayout15::LayoutSubviews

    public var layoutDirection: LayoutDirection = .leftToRight
    internal var items: [EncoreLayout15::LayoutSubview] = []
    internal var _start: Int = 0
    internal var _end: Int = 0

    internal init(items: [EncoreLayout15::LayoutSubview] = [], layoutDirection: LayoutDirection = .leftToRight) {
        self.items = items
        self.layoutDirection = layoutDirection
        self._start = 0
        self._end = items.count
    }

    internal init(items: [EncoreLayout15::LayoutSubview], start: Int, end: Int, layoutDirection: LayoutDirection) {
        self.items = items
        self.layoutDirection = layoutDirection
        let clampedStart = Swift.max(0, Swift.min(start, items.count))
        let clampedEnd = Swift.max(clampedStart, Swift.min(end, items.count))
        self._start = clampedStart
        self._end = clampedEnd
    }

    public var startIndex: Int { _start }
    public var endIndex: Int { _end }

    public subscript(index: Int) -> EncoreLayout15::LayoutSubview {
        guard index >= 0 && index < items.count else {
            return EncoreLayout15::LayoutSubview()
        }
        return items[index]
    }

    public subscript(bounds: Range<Int>) -> EncoreLayout15::LayoutSubviews {
        EncoreLayout15::LayoutSubviews(
            items: items,
            start: bounds.lowerBound,
            end: bounds.upperBound,
            layoutDirection: layoutDirection
        )
    }

    public static func == (lhs: EncoreLayout15::LayoutSubviews, rhs: EncoreLayout15::LayoutSubviews) -> Bool {
        guard lhs._start == rhs._start && lhs._end == rhs._end else { return false }
        return lhs.items[lhs._start..<lhs._end] == rhs.items[rhs._start..<rhs._end]
    }
}

public protocol Layout: Animatable {
    associatedtype Cache = Void
    static var layoutProperties: EncoreLayout15::LayoutProperties { get }
    func makeCache(subviews: EncoreLayout15::LayoutSubviews) -> Cache
    func updateCache(_ cache: inout Cache, subviews: EncoreLayout15::LayoutSubviews)
    func spacing(subviews: EncoreLayout15::LayoutSubviews, cache: inout Cache) -> EncoreLayout15::ViewSpacing
    func sizeThatFits(proposal: SwiftUI.ProposedViewSize, subviews: EncoreLayout15::LayoutSubviews, cache: inout Cache) -> CGSize
    func placeSubviews(in bounds: CGRect, proposal: SwiftUI.ProposedViewSize, subviews: EncoreLayout15::LayoutSubviews, cache: inout Cache)
    func explicitAlignment(of guide: HorizontalAlignment, in bounds: CGRect, proposal: SwiftUI.ProposedViewSize, subviews: EncoreLayout15::LayoutSubviews, cache: inout Cache) -> CGFloat?
    func explicitAlignment(of guide: VerticalAlignment, in bounds: CGRect, proposal: SwiftUI.ProposedViewSize, subviews: EncoreLayout15::LayoutSubviews, cache: inout Cache) -> CGFloat?
    static func _makeLayoutView(root: _GraphValue<Self>, inputs: _ViewInputs, body: (_Graph, _ViewInputs) -> _ViewListOutputs) -> _ViewOutputs
}

extension EncoreLayout15::Layout {
    var _encoreEmptyLayoutView: EmptyView { EmptyView() }
    public static var layoutProperties: EncoreLayout15::LayoutProperties { EncoreLayout15::LayoutProperties() }
    public func updateCache(_ cache: inout Cache, subviews: EncoreLayout15::LayoutSubviews) {}
    public func spacing(subviews: EncoreLayout15::LayoutSubviews, cache: inout Cache) -> EncoreLayout15::ViewSpacing { .zero }
    public func explicitAlignment(of guide: HorizontalAlignment, in bounds: CGRect, proposal: SwiftUI.ProposedViewSize, subviews: EncoreLayout15::LayoutSubviews, cache: inout Cache) -> CGFloat? { nil }
    public func explicitAlignment(of guide: VerticalAlignment, in bounds: CGRect, proposal: SwiftUI.ProposedViewSize, subviews: EncoreLayout15::LayoutSubviews, cache: inout Cache) -> CGFloat? { nil }
    public static func _makeLayoutView(root: _GraphValue<Self>, inputs: _ViewInputs, body: (_Graph, _ViewInputs) -> _ViewListOutputs) -> _ViewOutputs {
        EmptyView._makeView(view: root[\._encoreEmptyLayoutView], inputs: inputs)
    }
}

extension EncoreLayout15::Layout where Cache == Void {
    public func makeCache(subviews: EncoreLayout15::LayoutSubviews) {}
}

@frozen
public struct HStackLayout: EncoreLayout15::Layout {
    public var alignment: VerticalAlignment
    public var spacing: CGFloat?

    public init(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil) {
        self.alignment = alignment
        self.spacing = spacing
    }

    public static var layoutProperties: EncoreLayout15::LayoutProperties {
        var p = EncoreLayout15::LayoutProperties()
        p.stackOrientation = .horizontal
        return p
    }

    public func sizeThatFits(proposal: SwiftUI.ProposedViewSize, subviews: EncoreLayout15::LayoutSubviews, cache: inout Void) -> CGSize {
        CGSize(width: proposal.width ?? 0, height: proposal.height ?? 0)
    }

    public func placeSubviews(in bounds: CGRect, proposal: SwiftUI.ProposedViewSize, subviews: EncoreLayout15::LayoutSubviews, cache: inout Void) {}
}

@frozen
public struct VStackLayout: EncoreLayout15::Layout {
    public var alignment: HorizontalAlignment
    public var spacing: CGFloat?

    public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil) {
        self.alignment = alignment
        self.spacing = spacing
    }

    public static var layoutProperties: EncoreLayout15::LayoutProperties {
        var p = EncoreLayout15::LayoutProperties()
        p.stackOrientation = .vertical
        return p
    }

    public func sizeThatFits(proposal: SwiftUI.ProposedViewSize, subviews: EncoreLayout15::LayoutSubviews, cache: inout Void) -> CGSize {
        CGSize(width: proposal.width ?? 0, height: proposal.height ?? 0)
    }

    public func placeSubviews(in bounds: CGRect, proposal: SwiftUI.ProposedViewSize, subviews: EncoreLayout15::LayoutSubviews, cache: inout Void) {}
}

@frozen
public struct GridLayout: EncoreLayout15::Layout {
    public var alignment: Alignment
    public var horizontalSpacing: CGFloat?
    public var verticalSpacing: CGFloat?

    public init(alignment: Alignment = .center, horizontalSpacing: CGFloat? = nil, verticalSpacing: CGFloat? = nil) {
        self.alignment = alignment
        self.horizontalSpacing = horizontalSpacing
        self.verticalSpacing = verticalSpacing
    }

    public func sizeThatFits(proposal: SwiftUI.ProposedViewSize, subviews: EncoreLayout15::LayoutSubviews, cache: inout Void) -> CGSize {
        CGSize(width: proposal.width ?? 0, height: proposal.height ?? 0)
    }

    public func placeSubviews(in bounds: CGRect, proposal: SwiftUI.ProposedViewSize, subviews: EncoreLayout15::LayoutSubviews, cache: inout Void) {}
}

@usableFromInline
internal final class _EncoreAnyLayoutBox {
    @usableFromInline let renderFn: (_VariadicView.Children) -> AnyView
    @usableFromInline init(_ renderFn: @escaping (_VariadicView.Children) -> AnyView) {
        self.renderFn = renderFn
    }
}

@frozen
public struct AnyLayout: EncoreLayout15::Layout {
    @usableFromInline let storage: _EncoreAnyLayoutBox

    public init<L: EncoreLayout15::Layout>(_ layout: L) {
        if let h = layout as? EncoreLayout15::HStackLayout {
            self.storage = _EncoreAnyLayoutBox { children in AnyView(HStack(alignment: h.alignment, spacing: h.spacing) { ForEach(children) { $0 } }) }
        } else if let v = layout as? EncoreLayout15::VStackLayout {
            self.storage = _EncoreAnyLayoutBox { children in AnyView(VStack(alignment: v.alignment, spacing: v.spacing) { ForEach(children) { $0 } }) }
        } else if let any = layout as? EncoreLayout15::AnyLayout {
            self.storage = any.storage
        } else if L.layoutProperties.stackOrientation == .horizontal {
            self.storage = _EncoreAnyLayoutBox { children in AnyView(HStack { ForEach(children) { $0 } }) }
        } else {
            self.storage = _EncoreAnyLayoutBox { children in AnyView(VStack { ForEach(children) { $0 } }) }
        }
    }

    public func sizeThatFits(proposal: SwiftUI.ProposedViewSize, subviews: EncoreLayout15::LayoutSubviews, cache: inout Void) -> CGSize {
        CGSize(width: proposal.width ?? 0, height: proposal.height ?? 0)
    }

    public func placeSubviews(in bounds: CGRect, proposal: SwiftUI.ProposedViewSize, subviews: EncoreLayout15::LayoutSubviews, cache: inout Void) {}
}

private struct _EncoreChildSizeKey: PreferenceKey {
    static var defaultValue: [Int: CGSize] { [:] }
    static func reduce(value: inout [Int: CGSize], nextValue: () -> [Int: CGSize]) {
        for (k, v) in nextValue() {
            value[k] = v
        }
    }
}

private struct _EncoreCustomLayoutHost<L: EncoreLayout15::Layout>: View {
    let layout: L
    let children: _VariadicView.Children
    @Environment(\.layoutDirection) private var layoutDirection
    @State private var childSizes: [Int: CGSize] = [:]
    @State private var dimsBox = _EncoreDimsBox()

    private func computeLayout() -> (CGSize?, [Int: CGPoint], [Int: CGSize]) {
        let count = children.count
        guard count > 0 else { return (nil, [:], [:]) }
        let hasMeasured = childSizes.values.contains { $0.width > 0 || $0.height > 0 }
        guard hasMeasured else { return (nil, [:], [:]) }

        let box = _EncoreLayoutPlacementBox()
        var subs: [EncoreLayout15::LayoutSubview] = []
        subs.reserveCapacity(count)
        var maxW: CGFloat = 0
        for idx in 0..<count {
            let sz = childSizes[idx] ?? .zero
            if sz.width > maxW { maxW = sz.width }
            let d = dimsBox.byIndex[idx] ?? dimsBox.lastAny
            subs.append(EncoreLayout15::LayoutSubview(index: idx, measuredSize: sz, box: box, dims: d))
        }
        let subviews = EncoreLayout15::LayoutSubviews(items: subs, layoutDirection: layoutDirection)
        var cache = layout.makeCache(subviews: subviews)
        let proposal = SwiftUI.ProposedViewSize(width: maxW > 0 ? maxW : nil, height: nil)
        let fit = layout.sizeThatFits(proposal: proposal, subviews: subviews, cache: &cache)
        let validW = fit.width.isFinite && fit.width > 0 ? fit.width : nil
        let validH = fit.height.isFinite && fit.height > 0 ? fit.height : nil
        let bounds = CGRect(
            x: 0,
            y: 0,
            width: validW ?? (maxW > 0 ? maxW : 320),
            height: validH ?? 100
        )
        layout.placeSubviews(
            in: bounds,
            proposal: SwiftUI.ProposedViewSize(width: bounds.width, height: bounds.height),
            subviews: subviews,
            cache: &cache
        )
        let containerSize: CGSize? = (validW != nil || validH != nil) ? CGSize(width: validW ?? 0, height: validH ?? 0) : nil
        return (containerSize, box.origins, box.sizes)
    }

    var body: some View {
        let (containerSize, origins, placedSizes) = computeLayout()
        let indexed = Array(children.enumerated())
        let cacheBox = dimsBox
        ZStack(alignment: .topLeading) {
            ForEach(indexed, id: \.element.id) { idx, child in
                let origin = origins[idx] ?? .zero
                let pSize = placedSizes[idx]
                child
                    .alignmentGuide(.leading) { d in
                        cacheBox.byIndex[idx] = d
                        cacheBox.lastAny = d
                        return d[.leading]
                    }
                    .background(
                        GeometryReader { g in
                            Color.clear.preference(key: _EncoreChildSizeKey.self, value: [idx: g.size])
                        }
                    )
                    .frame(
                        width: (pSize != nil && pSize!.width > 0 && pSize!.width.isFinite) ? pSize!.width : nil,
                        height: (pSize != nil && pSize!.height > 0 && pSize!.height.isFinite) ? pSize!.height : nil,
                        alignment: .topLeading
                    )
                    .offset(
                        x: origin.x.isFinite ? origin.x : 0,
                        y: origin.y.isFinite ? origin.y : 0
                    )
            }
        }
        .frame(
            width: (containerSize != nil && containerSize!.width > 0) ? containerSize!.width : nil,
            height: (containerSize != nil && containerSize!.height > 0) ? containerSize!.height : nil,
            alignment: .topLeading
        )
        .onPreferenceChange(_EncoreChildSizeKey.self) { measured in
            if measured != childSizes {
                childSizes = measured
            }
        }
    }
}

@frozen
public struct _LayoutRoot<L: EncoreLayout15::Layout>: _VariadicView_UnaryViewRoot {
    public var layout: L

    public init(_ layout: L) {
        self.layout = layout
    }

    @ViewBuilder
    public func body(children: _VariadicView.Children) -> some View {
        if let h = layout as? EncoreLayout15::HStackLayout {
            HStack(alignment: h.alignment, spacing: h.spacing) { ForEach(children) { $0 } }
        } else if let v = layout as? EncoreLayout15::VStackLayout {
            VStack(alignment: v.alignment, spacing: v.spacing) { ForEach(children) { $0 } }
        } else if let any = layout as? EncoreLayout15::AnyLayout {
            any.storage.renderFn(children)
        } else {
            _EncoreCustomLayoutHost(layout: layout, children: children)
        }
    }
}

@frozen
public struct _LayoutTrait<Key: EncoreLayout15::LayoutValueKey>: _ViewTraitKey {
    public typealias Value = Key.Value
    public static var defaultValue: Key.Value { Key.defaultValue }
}

extension View {
    public func layoutValue<K: EncoreLayout15::LayoutValueKey>(key: K.Type, value: K.Value) -> some View {
        self
    }
}
