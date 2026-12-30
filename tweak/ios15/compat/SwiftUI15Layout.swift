// iOS 16 SwiftUI Layout 协议与容器全家桶（Layout / _LayoutRoot / AnyLayout / HStackLayout / VStackLayout / GridLayout / LayoutSubviews / LayoutValueKey）
// 编译参数：-module-name EncoreLayout15 -Xfrontend -module-abi-name SwiftUI
import Foundation
import SwiftUI
import UIKit

private let _encoreLayoutLogEnabled: Bool = {
    let fm = FileManager.default
    return fm.fileExists(atPath: NSTemporaryDirectory() + "encore-log-layout")
        || fm.fileExists(atPath: "/private/var/tmp/encore-log-layout")
}()
private var _encoreLayoutLogCount: Int = 0
private var _encoreLayoutTreeDumpCount: Int = 0
private func _encoreInt(_ v: CGFloat) -> Int {
    guard v.isFinite, abs(v) <= _encoreMaxDim else { return -999 }
    return Int(v.rounded())
}

private func _encoreRectStr(_ r: CGRect) -> String {
    "(\(_encoreInt(r.origin.x)),\(_encoreInt(r.origin.y)),\(_encoreInt(r.size.width))x\(_encoreInt(r.size.height)))"
}

private func _encoreDumpPlateTree(_ view: UIView, depth: Int, insidePlate: Bool, lines: inout [String]) {
    if lines.count >= 80 || depth > 24 { return }
    let cls = String(describing: type(of: view))
    let match = insidePlate || cls.contains("LiveInputPlate") || cls.contains("PlateSurface") || cls.contains("PlateButton")
    if match {
        let indent = String(repeating: " ", count: Swift.min(depth, 16))
        let g = view.convert(view.bounds, to: nil)
        lines.append("\(indent)\(cls) f=\(_encoreRectStr(view.frame)) g=\(_encoreRectStr(g)) clip=\(view.clipsToBounds ? 1 : 0)")
    }
    for sub in view.subviews {
        _encoreDumpPlateTree(sub, depth: depth + 1, insidePlate: match, lines: &lines)
    }
}

@inline(__always)
private func _encoreProbeHost(_ box: _EncoreDimsBox, _ rect: CGRect) -> Color {
    if _encoreLayoutLogEnabled { box.hostGlobal = rect }
    return Color.clear
}

@inline(__always)
private func _encoreProbeChild(_ box: _EncoreDimsBox, _ idx: Int, _ rect: CGRect) -> Color {
    if _encoreLayoutLogEnabled { box.childGlobals[idx] = rect }
    return Color.clear
}

private func _encoreMaybeDumpPlateTree(tag: String) {
    guard _encoreLayoutLogEnabled, _encoreLayoutTreeDumpCount < 4, Thread.isMainThread else { return }
    _encoreLayoutTreeDumpCount += 1
    var lines: [String] = ["--- TREE DUMP #\(_encoreLayoutTreeDumpCount) (\(tag)) ---"]
    for scene in UIApplication.shared.connectedScenes {
        if let ws = scene as? UIWindowScene {
            for win in ws.windows where !win.isHidden {
                _encoreDumpPlateTree(win, depth: 0, insidePlate: false, lines: &lines)
            }
        }
    }
    _encoreLogLayout(lines.joined(separator: "\n"))
}

private func _encoreLogLayout(_ msg: @autoclosure () -> String) {
    guard _encoreLayoutLogEnabled, _encoreLayoutLogCount < 300 else { return }
    _encoreLayoutLogCount += 1
    let line = msg() + "\n"
    let path = NSTemporaryDirectory() + "encore_layout.log"
    if let data = line.data(using: .utf8) {
        if let fh = FileHandle(forWritingAtPath: path) {
            fh.seekToEndOfFile()
            fh.write(data)
            fh.closeFile()
        } else {
            FileManager.default.createFile(atPath: path, contents: data)
        }
    }
}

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

private let _encoreMaxDim: CGFloat = 10_000

@inline(__always)
private func _encoreValidDim(_ v: CGFloat?) -> CGFloat? {
    guard let x = v, x.isFinite, x >= 0, x <= _encoreMaxDim else { return nil }
    return x
}

@inline(__always)
private func _encorePositiveDim(_ v: CGFloat?) -> CGFloat? {
    guard let x = v, x.isFinite, x > 0.01, x <= _encoreMaxDim else { return nil }
    return x
}

@inline(__always)
private func _encoreValidCoord(_ v: CGFloat) -> Bool {
    v.isFinite && abs(v) <= _encoreMaxDim
}

internal struct _EncorePlacedChild {
    var origin: CGPoint
    var frameWidth: CGFloat?
    var frameHeight: CGFloat?
    var alignment: Alignment
    var isHidden: Bool
}

internal final class _EncoreLayoutPlacementBox {
    var placements: [Int: _EncorePlacedChild] = [:]
}

internal final class _EncoreDimsBox: @unchecked Sendable {
    var byIndex: [Int: ViewDimensions] = [:]
    var lastAny: ViewDimensions?
    var hostGlobal: CGRect = .zero
    var childGlobals: [Int: CGRect] = [:]
}

private func _encoreAlignment(for anchor: UnitPoint) -> Alignment {
    let h: HorizontalAlignment
    if anchor.x < 0.25 {
        h = .leading
    } else if anchor.x > 0.75 {
        h = .trailing
    } else {
        h = .center
    }
    let v: VerticalAlignment
    if anchor.y < 0.25 {
        v = .top
    } else if anchor.y > 0.75 {
        v = .bottom
    } else {
        v = .center
    }
    return Alignment(horizontal: h, vertical: v)
}

public struct LayoutSubview: Equatable {
    internal var _index: Int = 0
    internal var _measuredSize: CGSize = .zero
    internal weak var _box: _EncoreLayoutPlacementBox?
    internal var _dims: ViewDimensions?
    internal var _child: _VariadicView.Children.Element?
    public var priority: Double { 0 }

    internal init(
        index: Int = 0,
        measuredSize: CGSize = .zero,
        box: _EncoreLayoutPlacementBox? = nil,
        dims: ViewDimensions? = nil,
        child: _VariadicView.Children.Element? = nil
    ) {
        self._index = index
        self._measuredSize = measuredSize
        self._box = box
        self._dims = dims
        self._child = child
    }

    public func sizeThatFits(_ proposal: SwiftUI.ProposedViewSize) -> CGSize {
        let baseW = _encoreValidDim(_measuredSize.width) ?? 0
        let baseH = _encoreValidDim(_measuredSize.height) ?? 0
        let w: CGFloat
        if let pw = _encoreValidDim(proposal.width) {
            w = baseW > 0 ? Swift.min(baseW, pw) : pw
        } else {
            w = baseW
        }
        let h: CGFloat
        if let ph = _encoreValidDim(proposal.height) {
            h = baseH > 0 ? Swift.min(baseH, ph) : ph
        } else {
            h = baseH
        }
        return CGSize(width: Swift.max(0, Swift.min(w, _encoreMaxDim)), height: Swift.max(0, Swift.min(h, _encoreMaxDim)))
    }

    public func dimensions(in proposal: SwiftUI.ProposedViewSize) -> ViewDimensions {
        if let d = _dims { return d }
        fatalError("LayoutSubview.dimensions unavailable on iOS 15")
    }

    public func place(at position: CGPoint, anchor: UnitPoint = .topLeading, proposal: SwiftUI.ProposedViewSize) {
        guard _encoreValidCoord(position.x), _encoreValidCoord(position.y) else { return }
        let ax = _encoreValidCoord(anchor.x) ? anchor.x : 0
        let ay = _encoreValidCoord(anchor.y) ? anchor.y : 0
        let fitSize = sizeThatFits(proposal)
        let validPW = _encoreValidDim(proposal.width)
        let validPH = _encoreValidDim(proposal.height)
        let hidden = (validPW != nil && validPW! <= 0.01) || (validPH != nil && validPH! <= 0.01)
        let fw: CGFloat? = hidden ? nil : _encorePositiveDim(validPW)
        let fh: CGFloat? = hidden ? nil : _encorePositiveDim(validPH)
        let boxW = validPW ?? fitSize.width
        let boxH = validPH ?? fitSize.height
        let ox = position.x - ax * boxW
        let oy = position.y - ay * boxH
        guard _encoreValidCoord(ox), _encoreValidCoord(oy) else { return }
        _box?.placements[_index] = _EncorePlacedChild(
            origin: CGPoint(x: ox, y: oy),
            frameWidth: fw,
            frameHeight: fh,
            alignment: _encoreAlignment(for: anchor),
            isHidden: hidden
        )
    }

    public subscript<K: EncoreLayout15::LayoutValueKey>(key: K.Type) -> K.Value {
        if let child = _child {
            return child[EncoreLayout15::_LayoutTrait<K>.self]
        }
        return K.defaultValue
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
        guard !subviews.isEmpty else { return .zero }
        let sp = spacing ?? 8
        var totalW: CGFloat = 0
        var maxH: CGFloat = 0
        for (i, sub) in subviews.enumerated() {
            let sz = sub.sizeThatFits(.unspecified)
            totalW += sz.width
            if i > 0 { totalW += sp }
            if sz.height > maxH { maxH = sz.height }
        }
        let w = _encoreValidDim(proposal.width).map { Swift.min(totalW, $0) } ?? totalW
        return CGSize(width: Swift.min(w, _encoreMaxDim), height: Swift.min(maxH, _encoreMaxDim))
    }

    public func placeSubviews(in bounds: CGRect, proposal: SwiftUI.ProposedViewSize, subviews: EncoreLayout15::LayoutSubviews, cache: inout Void) {
        guard !subviews.isEmpty, _encoreValidCoord(bounds.minX), _encoreValidCoord(bounds.midY) else { return }
        let sp = spacing ?? 8
        var x = bounds.minX
        for sub in subviews {
            let sz = sub.sizeThatFits(.unspecified)
            let y: CGFloat
            let anchor: UnitPoint
            if alignment == .top {
                y = bounds.minY
                anchor = .topLeading
            } else if alignment == .bottom {
                y = bounds.maxY
                anchor = .bottomLeading
            } else {
                y = bounds.midY
                anchor = .leading
            }
            sub.place(at: CGPoint(x: x, y: y), anchor: anchor, proposal: SwiftUI.ProposedViewSize(width: sz.width, height: sz.height))
            x += sz.width + sp
        }
    }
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
        guard !subviews.isEmpty else { return .zero }
        let sp = spacing ?? 8
        var maxW: CGFloat = 0
        var totalH: CGFloat = 0
        for (i, sub) in subviews.enumerated() {
            let sz = sub.sizeThatFits(SwiftUI.ProposedViewSize(width: proposal.width, height: nil))
            if sz.width > maxW { maxW = sz.width }
            totalH += sz.height
            if i > 0 { totalH += sp }
        }
        return CGSize(width: Swift.min(maxW, _encoreMaxDim), height: Swift.min(totalH, _encoreMaxDim))
    }

    public func placeSubviews(in bounds: CGRect, proposal: SwiftUI.ProposedViewSize, subviews: EncoreLayout15::LayoutSubviews, cache: inout Void) {
        guard !subviews.isEmpty, _encoreValidCoord(bounds.minY), _encoreValidCoord(bounds.midX) else { return }
        let sp = spacing ?? 8
        var y = bounds.minY
        for sub in subviews {
            let sz = sub.sizeThatFits(SwiftUI.ProposedViewSize(width: bounds.width, height: nil))
            let x: CGFloat
            let anchor: UnitPoint
            if alignment == .leading {
                x = bounds.minX
                anchor = .topLeading
            } else if alignment == .trailing {
                x = bounds.maxX
                anchor = .topTrailing
            } else {
                x = bounds.midX
                anchor = .top
            }
            sub.place(at: CGPoint(x: x, y: y), anchor: anchor, proposal: SwiftUI.ProposedViewSize(width: sz.width, height: sz.height))
            y += sz.height + sp
        }
    }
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
        } else {
            self.storage = _EncoreAnyLayoutBox { children in
                AnyView(_EncoreCustomLayoutHost(layout: layout, children: children))
            }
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
            if _encoreValidDim(v.width) != nil && _encoreValidDim(v.height) != nil {
                value[k] = v
            }
        }
    }
}

private struct _EncoreProposedWidthKey: PreferenceKey {
    static var defaultValue: CGFloat { 0 }
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        if let n = _encorePositiveDim(nextValue()) {
            value = n
        }
    }
}

private struct _EncoreCustomLayoutHost<L: EncoreLayout15::Layout>: View {
    let layout: L
    let children: _VariadicView.Children
    @Environment(\.layoutDirection) private var layoutDirection
    @State private var childSizes: [Int: CGSize] = [:]
    @State private var proposedWidth: CGFloat? = nil
    @State private var dimsBox = _EncoreDimsBox()

    private struct _LayoutResult {
        var containerSize: CGSize?
        var bounds: CGRect
        var placements: [Int: _EncorePlacedChild]
        var isFlexibleWidth: Bool
    }

    private func computeLayout(childList: [_VariadicView.Children.Element]) -> _LayoutResult {
        let count = childList.count
        guard count > 0 else {
            return _LayoutResult(containerSize: nil, bounds: .zero, placements: [:], isFlexibleWidth: true)
        }
        let hasMeasured = childSizes.values.contains { $0.width > 0 || $0.height > 0 }
        guard hasMeasured else {
            return _LayoutResult(containerSize: nil, bounds: .zero, placements: [:], isFlexibleWidth: true)
        }

        let box = _EncoreLayoutPlacementBox()
        var subs: [EncoreLayout15::LayoutSubview] = []
        subs.reserveCapacity(count)
        var maxW: CGFloat = 0
        var maxH: CGFloat = 0
        var sumW: CGFloat = 0
        for idx in 0..<count {
            let sz = childSizes[idx] ?? .zero
            if sz.width > maxW { maxW = sz.width }
            if sz.height > maxH { maxH = sz.height }
            sumW += sz.width
            let d = dimsBox.byIndex[idx] ?? dimsBox.lastAny
            subs.append(EncoreLayout15::LayoutSubview(
                index: idx,
                measuredSize: sz,
                box: box,
                dims: d,
                child: childList[idx]
            ))
        }
        let subviews = EncoreLayout15::LayoutSubviews(items: subs, layoutDirection: layoutDirection)
        var cache = layout.makeCache(subviews: subviews)

        // 若父容器处于水平 fixedSize（.unspecified），Color.clear 仅返回 10pt 占位宽，识别后回退为 nil
        let effectiveProposedW: CGFloat?
        if let pw = _encorePositiveDim(proposedWidth), pw > 10.5 {
            effectiveProposedW = pw
        } else if let pw = _encorePositiveDim(proposedWidth), sumW <= 10.5 {
            effectiveProposedW = pw
        } else {
            effectiveProposedW = nil
        }

        let proposal = SwiftUI.ProposedViewSize(width: effectiveProposedW, height: nil)
        let fit = layout.sizeThatFits(proposal: proposal, subviews: subviews, cache: &cache)
        let validW = _encorePositiveDim(fit.width)
        let validH = _encorePositiveDim(fit.height)
        let boundsW = validW ?? (effectiveProposedW ?? (maxW > 0 ? Swift.min(maxW, _encoreMaxDim) : 320))
        let boundsH = validH ?? (maxH > 0 ? Swift.min(maxH, _encoreMaxDim) : 44)
        let bounds = CGRect(x: 0, y: 0, width: boundsW, height: boundsH)

        layout.placeSubviews(
            in: bounds,
            proposal: SwiftUI.ProposedViewSize(width: bounds.width, height: bounds.height),
            subviews: subviews,
            cache: &cache
        )

        let flexibleW: Bool
        if let epw = effectiveProposedW, let vw = validW {
            let fitIdeal = layout.sizeThatFits(proposal: .unspecified, subviews: subviews, cache: &cache)
            let idealW = _encorePositiveDim(fitIdeal.width)
            if let iw = idealW, iw < epw - 1.0 && vw <= iw + 1.0 {
                flexibleW = false
            } else {
                flexibleW = vw >= epw - 1.0
            }
        } else {
            flexibleW = effectiveProposedW == nil
        }
        let containerSize: CGSize? = (validW != nil || validH != nil) ? CGSize(width: boundsW, height: boundsH) : nil
        if _encoreLayoutLogEnabled {
            let typeName = String(describing: L.self)
            if typeName.contains("LiveInput") || typeName.contains("FlexTitle") || typeName.contains("Toolbar") || typeName.contains("ModePicker") {
                let szStr = (0..<count).map { i -> String in
                    let s = childSizes[i] ?? .zero
                    return "\(i):(\(_encoreInt(s.width))x\(_encoreInt(s.height)))"
                }.joined(separator: ",")
                let plStr = (0..<count).map { i -> String in
                    if let p = box.placements[i] {
                        let wStr = p.frameWidth.map { "\(_encoreInt($0))" } ?? "nil"
                        let hStr = p.frameHeight.map { "\(_encoreInt($0))" } ?? "nil"
                        return "\(i):@(\(_encoreInt(p.origin.x)),\(_encoreInt(p.origin.y)))[\(wStr)x\(hStr)\(p.isHidden ? ",H" : "")]"
                    }
                    return "\(i):NONE"
                }.joined(separator: " ")
                let gStr = (0..<count).compactMap { i -> String? in
                    guard let gr = dimsBox.childGlobals[i] else { return nil }
                    return "\(i):\(_encoreRectStr(gr))"
                }.joined(separator: " ")
                _encoreLogLayout("[\(typeName)] propW=\(effectiveProposedW.map { _encoreInt($0) } ?? -1) flex=\(flexibleW ? 1 : 0) fit=(\(_encoreInt(fit.width))x\(_encoreInt(fit.height))) bnd=(\(_encoreInt(boundsW))x\(_encoreInt(boundsH))) hostG=\(_encoreRectStr(dimsBox.hostGlobal)) kids=[\(szStr)] place=[\(plStr)] kG=[\(gStr)]")
                if typeName.contains("LiveInputPlateContentLayout") && (_encoreLayoutLogCount == 7 || _encoreLayoutLogCount == 19 || _encoreLayoutLogCount == 24) {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                        _encoreMaybeDumpPlateTree(tag: "count=\(_encoreLayoutLogCount) propW=\(effectiveProposedW.map { _encoreInt($0) } ?? -1)")
                    }
                }
            }
        }
        return _LayoutResult(containerSize: containerSize, bounds: bounds, placements: box.placements, isFlexibleWidth: flexibleW)
    }

    var body: some View {
        let childList = Array(children)
        let result = computeLayout(childList: childList)
        let indexed = Array(childList.enumerated())
        let cacheBox = dimsBox
        ZStack(alignment: .topLeading) {
            // 零高度父容器宽度探针：隐藏渲染且禁用命中测试，避免在 UIHostingPassthroughView 下生成拦截层
            Color.clear
                .frame(
                    width: (!result.isFlexibleWidth && result.containerSize != nil && result.containerSize!.width > 0) ? result.containerSize!.width : nil,
                    height: 0
                )
                .hidden()
                .allowsHitTesting(false)
                .background(
                    GeometryReader { g in
                        _encoreProbeHost(cacheBox, g.frame(in: .global))
                            .hidden()
                            .preference(key: _EncoreProposedWidthKey.self, value: g.size.width)
                    }
                    .allowsHitTesting(false)
                )
            if let cs = result.containerSize, cs.width > 0, cs.height > 0 {
                if result.isFlexibleWidth {
                    Color.clear.frame(height: cs.height).hidden().allowsHitTesting(false)
                } else {
                    Color.clear.frame(width: cs.width, height: cs.height).hidden().allowsHitTesting(false)
                }
            }
            ForEach(indexed, id: \.element.id) { idx, child in
                let placed = result.placements[idx]
                let fallbackOrigin: CGPoint = {
                    if !result.placements.isEmpty, result.bounds.width > 0, result.bounds.height > 0 {
                        let sz = childSizes[idx] ?? .zero
                        return CGPoint(
                            x: Swift.max(0, (result.bounds.width - sz.width) * 0.5),
                            y: Swift.max(0, (result.bounds.height - sz.height) * 0.5)
                        )
                    }
                    return .zero
                }()
                let origin = placed?.origin ?? fallbackOrigin
                let isHidden = placed?.isHidden ?? false
                child
                    .background(
                        Color.clear
                            .hidden()
                            .allowsHitTesting(false)
                            .alignmentGuide(.leading) { d in
                                cacheBox.byIndex[idx] = d
                                cacheBox.lastAny = d
                                return d[.leading]
                            }
                    )
                    .background(
                        GeometryReader { g in
                            _encoreProbeChild(cacheBox, idx, g.frame(in: .global))
                                .hidden()
                                .preference(key: _EncoreChildSizeKey.self, value: [idx: g.size])
                        }
                        .allowsHitTesting(false)
                    )
                    .frame(
                        width: isHidden ? 1 : placed?.frameWidth,
                        height: isHidden ? 1 : placed?.frameHeight,
                        alignment: placed?.alignment ?? .topLeading
                    )
                    .opacity(isHidden ? 0 : 1)
                    .allowsHitTesting(!isHidden)
                    .offset(
                        x: isHidden ? 0 : (_encoreValidCoord(origin.x) ? origin.x : 0),
                        y: isHidden ? 0 : (_encoreValidCoord(origin.y) ? origin.y : 0)
                    )
            }
        }
        .frame(
            width: (!result.isFlexibleWidth && result.containerSize != nil && result.containerSize!.width > 0) ? result.containerSize!.width : nil,
            height: (result.containerSize != nil && result.containerSize!.height > 0) ? result.containerSize!.height : nil,
            alignment: .topLeading
        )
        .onPreferenceChange(_EncoreProposedWidthKey.self) { w in
            guard let validW = _encorePositiveDim(w) else { return }
            if let cur = proposedWidth {
                if (result.isFlexibleWidth && abs(validW - cur) > 0.5) || validW > cur + 0.5 {
                    proposedWidth = validW
                }
            } else {
                proposedWidth = validW
            }
        }
        .onPreferenceChange(_EncoreChildSizeKey.self) { measured in
            var next = childSizes
            var changed = false
            for (idx, sz) in measured {
                guard _encoreValidDim(sz.width) != nil, _encoreValidDim(sz.height) != nil else { continue }
                if (sz.width <= 1.5 && sz.height <= 1.5), let old = next[idx], (old.width > 1.5 || old.height > 1.5) {
                    continue
                }
                if let old = next[idx] {
                    if abs(old.width - sz.width) > 0.5 || abs(old.height - sz.height) > 0.5 {
                        next[idx] = sz
                        changed = true
                    }
                } else {
                    next[idx] = sz
                    changed = true
                }
            }
            if next.count > childList.count {
                next = next.filter { $0.key < childList.count }
                changed = true
            }
            if changed {
                childSizes = next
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
        self._trait(EncoreLayout15::_LayoutTrait<K>.self, value)
    }
}
