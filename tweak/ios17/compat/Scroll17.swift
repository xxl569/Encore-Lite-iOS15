// What iOS 18's ScrollPosition and onScrollTargetVisibilityChange (shims/missing/swiftui/Scrolling.swift) ask of the scroll targets, told by
// iOS 17's own scrollPosition(id:). That one knows a single target, the one at the anchor, so only that one counts as visible.
import SwiftUI

private struct Follow<ID: Hashable>: ViewModifier {
    let anchor: UnitPoint?
    let report: (AnyHashable) -> Void
    @State private var id: ID?
    func body(content: Content) -> some View {
        content.scrollPosition(id: $id, anchor: anchor).onChange(of: id) { _, id in if let id { report(AnyHashable(id)) } }
    }
}

@MainActor private func follow<ID: Hashable>(_ content: AnyView, _ type: ID.Type, _ anchor: UnitPoint?, _ report: @escaping (AnyHashable) -> Void) -> AnyView {
    AnyView(content.modifier(Follow<ID>(anchor: anchor, report: report)))
}

@_silgen_name("encore_follow_targets")
@MainActor public func followTargets(_ content: AnyView, _ type: any Hashable.Type, _ anchor: UnitPoint?, _ report: @escaping (AnyHashable, Bool) -> Void) -> AnyView {
    follow(content, type, anchor) { report($0, true) }
}

@_silgen_name("encore_watch_targets")
@MainActor public func watchTargets(_ content: AnyView, _ type: any Hashable.Type, _ threshold: Double, _ report: @escaping ([AnyHashable]) -> Void) -> AnyView {
    follow(content, type, nil) { report([$0]) }
}
